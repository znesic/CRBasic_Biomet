[~,~,~,dataOut] = fr_read_TOA5_file("C:\Campbellsci\PC400\CR1000XSeries_Table_30m.dat");
tv = datetime(dataOut.TimeVector, 'convertfrom', 'datenum');

%% ===== Data Quality Check =====
fprintf('===== Data Quality Report =====\n\n');

% --- 1. Time Gap Detection ---
dt = diff(datenum(tv));
gap_idx = find(dt > 31/1440);
fprintf('[Time Gaps] Total: %d\n', length(gap_idx));
for i = 1:length(gap_idx)
    fprintf('  %s → %s (missing %.0f min)\n', ...
        string(tv(gap_idx(i))), string(tv(gap_idx(i)+1)), dt(gap_idx(i))*1440);
end

% --- 2. Battery Voltage Check ---
batt_low = dataOut.BattV_Avg < 11.5;
batt_high = dataOut.BattV_Avg > 15.0;
fprintf('\n[Battery Voltage Anomaly] Total: %d\n', sum(batt_low | batt_high));
if any(batt_low)
    fprintf('  Low voltage (<11.5V):\n');
    disp(tv(batt_low));
end
if any(batt_high)
    fprintf('  High voltage (>15.0V):\n');
    disp(tv(batt_high));
end

% --- 3. LI-710 Sequence Continuity Check ---
seq = dataOut.seq_l;
seq_diff = diff(seq);
seq_skip = find(seq_diff ~= 1 & seq_diff ~= 0);
seq_repeat = find(seq_diff == 0);
fprintf('\n[LI-710 Communication Errors]\n');
fprintf('  Missing packets: %d\n', sum(seq_diff > 1));
for i = 1:length(seq_skip)
    if seq_diff(seq_skip(i)) > 1
        fprintf('    %s: seq %d → %d (dropped %d packet(s))\n', ...
            string(tv(seq_skip(i))), seq(seq_skip(i)), seq(seq_skip(i)+1), ...
            seq_diff(seq_skip(i))-1);
    end
end
fprintf('  Duplicate packets: %d\n', length(seq_repeat));
for i = 1:length(seq_repeat)
    fprintf('    %s: seq %d repeated\n', string(tv(seq_repeat(i))), seq(seq_repeat(i)));
end

% --- 4. LI-710 Diagnostic Flag Check ---
diag_err = dataOut.diag_l ~= 0;
fprintf('\n[LI-710 Diagnostic Errors] Total: %d\n', sum(diag_err));
if any(diag_err)
    disp(tv(diag_err));
    disp(dataOut.diag_l(diag_err));
    diag_vals = unique(dataOut.diag_l(diag_err));
    for d = 1:length(diag_vals)
        v = diag_vals(d);
        fprintf('  diag = %d: ', v);
        if bitand(v, 1),    fprintf('Flow out of range | '); end
        if bitand(v, 8),    fprintf('Low RH sensor voltage | '); end
        if bitand(v, 16),   fprintf('Cell temperature out of range | '); end
        if bitand(v, 64),   fprintf('No sonic | '); end
        if bitand(v, 128),  fprintf('Poor sonic signal | '); end
        if bitand(v, 256),  fprintf('Rain detected | '); end
        if bitand(v, 512),  fprintf('High humidity shutdown | '); end
        if bitand(v, 1024), fprintf('Cold temperature shutdown | '); end
        fprintf('\n');
    end
end

% --- 5. Physical Plausibility Check ---
fprintf('\n[Physical Plausibility Check]\n');
checks = {
    'ET',   dataOut.et_l,    5,    'mm/30min';
    'H',    dataOut.h_l,     1000, 'W/m2';
    'LE',   dataOut.le_l,    1500, 'W/m2';
    'VPD',  dataOut.vpd_l,   10,   'kPa';
    'Ta',   dataOut.ta_l,    60,   'deg C';
    'RH',   dataOut.rh_l,    100,  '%';
    'Rn',   dataOut.Rn_Avg,  1500, 'W/m2';
};
for i = 1:size(checks, 1)
    name   = checks{i,1};
    data   = checks{i,2};
    thresh = checks{i,3};
    unit   = checks{i,4};
    bad = abs(data) > thresh;
    fprintf('  %s (threshold ±%g %s): %d outlier(s)\n', name, thresh, unit, sum(bad));
    if any(bad)
        disp(tv(bad));
    end
end
fprintf('\n===== Check Complete =====\n');

%% ===== Group 1: Radiation =====
% Figure 1 — Shortwave & Longwave Components
figure(1)
subplot(2,1,1)
plot(tv, dataOut.SWin_Avg, 'r-'); hold on;
plot(tv, dataOut.SWout_Avg, 'b-');
ylabel('W m^{-2}'); legend('SW_{in}', 'SW_{out}');
title('Shortwave Radiation'); grid on;
ylim([-50 1000]);
subplot(2,1,2)
plot(tv, dataOut.LWin_Avg, 'r-'); hold on;
plot(tv, dataOut.LWout_Avg, 'b-');
ylabel('W m^{-2}'); legend('LW_{in}', 'LW_{out}');
title('Longwave Radiation'); grid on;
ylim([-50 1000]);

% Figure 2 — Net Radiation
figure(2)
Rnet = (dataOut.SWin_Avg - dataOut.SWout_Avg) + (dataOut.LWin_Avg - dataOut.LWout_Avg);
plot(tv, Rnet, 'k-', 'LineWidth', 1.2);
ylabel('W m^{-2}');
title('Net Radiation (Rn)');
grid on;

%% ===== Group 2: Meteorological =====
% Figure 3 — Air Temperature, RH, VPD
figure(3)
subplot(3,1,1)
plot(tv, dataOut.ta_l, 'r-');
ylabel('°C'); title('Air Temperature'); grid on;
subplot(3,1,2)
plot(tv, dataOut.rh_l, 'b-');
ylabel('%'); title('Relative Humidity'); grid on;
subplot(3,1,3)
plot(tv, dataOut.vpd_l, 'm-');
ylabel('kPa'); title('VPD'); grid on;

%% ===== Group 3: Turbulent Fluxes =====
% --- Clean data (shared across this group) ---
et_clean = dataOut.et_l;
et_clean(abs(et_clean) > 5) = NaN;
le_clean = dataOut.le_l;
le_clean(abs(le_clean) > 1500) = NaN;
h_clean = dataOut.h_l;
h_clean(abs(h_clean) > 1000) = NaN;

% Figure 4 — ET (30 min)
figure(4)
plot(tv, et_clean, 'm-');
ylabel('ET (mm 30min^{-1})');
title('Evapotranspiration (30 min)');
grid on;

% Figure 5 — Sensible Heat Flux H (30 min)
figure(5)
plot(tv, h_clean, 'm-');
ylabel('H (W m^{-2})');
title('Sensible Heat Flux H (30 min)');
grid on;

% Figure 6 — ET & H Hourly
tv_hour = dateshift(tv, 'start', 'hour');
tv_hour_unique = unique(tv_hour);
et_hour_sum = accumarray(findgroups(tv_hour), et_clean, [], @sum);    % mm/hr (两个30min加起来)
et_hour_x2  = et_clean * 2;                                           % mm/hr (30min × 2 近似)
h_hour = accumarray(findgroups(tv_hour), h_clean, [], @nanmean);

figure(6)
subplot(3,1,1)
plot(tv_hour_unique, et_hour_sum, 'm-');
ylabel('ET (mm hr^{-1})');
title('ET Hourly (sum of two 30-min)');
grid on;

subplot(3,1,2)
plot(tv, et_hour_x2, 'b-');
ylabel('ET (mm hr^{-1})');
title('ET Hourly Rate (30-min × 2)');
grid on;

subplot(3,1,3)
plot(tv_hour_unique, h_hour, 'm-');
ylabel('H (W m^{-2})');
title('Sensible Heat Flux H (Hourly Average)');
grid on;

% Figure 7 — ET & LE Dual Axis (aligned)
figure(7)
lambda = 2.45e6;    % J/kg
dt     = 1800;      % s
C      = lambda / dt;   % ≈ 1361 W/m² per mm/30min

yyaxis left
plot(tv, le_clean, 'b-', 'LineWidth', 0.8);
ylabel('LE (W m^{-2})');

yyaxis right
plot(tv, et_clean, 'r-', 'LineWidth', 0.8);
ylabel('ET (mm 30min^{-1})');

le_lim = [-50 300];
yyaxis left;  ylim(le_lim);
yyaxis right; ylim(le_lim / C);

xlabel('Time');
title('Latent Heat Flux (LE) and Evapotranspiration (ET)');
legend('LE', 'ET', 'Location', 'northwest');
grid on;

% Figure 8 — Lambda vs Temperature
Ta = dataOut.ta_l;
lambda_T = (2.501 - 0.00237 * Ta) * 1e6;   % J/kg

figure(8)
subplot(2,1,1)
plot(tv, Ta, 'r-');
ylabel('T_a (°C)'); title('Air Temperature'); grid on;

subplot(2,1,2)
plot(tv, lambda_T / 1e6, 'b-');
ylabel('\lambda (MJ kg^{-1})');
title('Latent Heat of Vaporization');
xlabel('Time'); grid on;

fprintf('\nLambda range: %.4f ~ %.4f MJ/kg\n', ...
    min(lambda_T/1e6, [], 'omitnan'), max(lambda_T/1e6, [], 'omitnan'));
fprintf('Relative variation: %.2f%%\n', ...
    (max(lambda_T,[],'omitnan')-min(lambda_T,[],'omitnan'))/mean(lambda_T,'omitnan')*100);

% Figure 9 — LE Verification: LI-710 output vs ET × lambda(T) / dt
LE_calc = et_clean .* lambda_T / dt;   % W/m²

figure(9)
plot(tv, le_clean, 'b-'); hold on;
plot(tv, LE_calc, 'r--');
ylabel('W m^{-2}'); xlabel('Time');
legend('LE (LI-710 output)', 'LE (from ET × \lambda(T) / \Deltat)');
title('LE Verification'); grid on;

diff_LE = le_clean - LE_calc;
fprintf('LE verification — Mean difference: %.2f W/m²\n', mean(diff_LE, 'omitnan'));

%% ===== Group 4: Soil Heat Flux =====
% Figure 10 — SHF Plate Comparison
figure(10)
SHF_ch3_corr = -dataOut.SHF_ch3_Avg;
SHF_ch5_corr = -dataOut.SHF_ch5_Avg;
SHF_Avg_corr = (dataOut.SHF_ch2_Avg + SHF_ch3_corr + dataOut.SHF_ch4_Avg ...
              + SHF_ch5_corr + dataOut.SHF_ch6_Avg + dataOut.SHF_ch7_Avg) / 6;
plot(tv, dataOut.SHF_Ref_Avg, 'k-', 'LineWidth', 1.5); hold on;
plot(tv, dataOut.SHF_ch2_Avg, '-');
plot(tv, SHF_ch3_corr, '-');
plot(tv, dataOut.SHF_ch4_Avg, '-');
plot(tv, SHF_ch5_corr, '-');
plot(tv, dataOut.SHF_ch6_Avg, '-');
plot(tv, dataOut.SHF_ch7_Avg, '-');
plot(tv, SHF_Avg_corr, 'k--', 'LineWidth', 2);
ylabel('W m^{-2}'); title('Soil Heat Flux Plates');
legend('SHF\_Ref (HFP01)', 'SHF\_ch2', 'SHF\_ch3', 'SHF\_ch4', ...
       'SHF\_ch5', 'SHF\_ch6', 'SHF\_ch7', 'Average');
grid on;

% Figure 11 — Flux Ratio Time Series
t_start = datetime(2026, 6, 4, 17, 0, 0);
idx = tv >= t_start;
ref = dataOut.SHF_Ref_Avg(idx);
tv_cal = tv(idx);
channels = {'ch2','ch3','ch4','ch5','ch6','ch7'};
flip_ch = [1, -1, 1, -1, 1, 1];

figure(11)
hold on;
for i = 1:6
    chName = ['SHF_' channels{i} '_Avg'];
    ch_flux = flip_ch(i) * dataOut.(chName)(idx);
    ratio = ch_flux ./ ref;
    plot(tv_cal, ratio, '-', 'DisplayName', channels{i});
end
yline(1, 'k--', 'LineWidth', 1.5, 'DisplayName', 'Ideal (1:1)');
ylabel('SHF\_chX / SHF\_Ref');
xlabel('Time');
title('Flux Ratio: Peltier Plates vs HFP01 Reference');
legend('Location', 'best');
grid on;

%% ===== Group 5: Calibration =====
% Figure 12 — Calibration Regression (Yao's method)
t_start = datetime(2026, 6, 4, 17, 0, 0);
idx = tv >= t_start;
ref = dataOut.SHF_Ref_Avg(idx);
channels = {'ch2','ch3','ch4','ch5','ch6','ch7'};
flip_sign = [1, 1, 1, 1, 1, 1];
current_mult = 7.0;

mults       = zeros(1,6);
mult_lowers = zeros(1,6);
mult_uppers = zeros(1,6);

figure(12)
sgtitle('SHF Calibration Regression');

for i = 1:6
    chName = ['SHF_' channels{i} '_Avg'];
    raw_mV = flip_sign(i) * dataOut.(chName)(idx) / current_mult;
    valid_cal = ~isnan(ref) & ~isnan(raw_mV);
    x = ref(valid_cal);
    y = raw_mV(valid_cal);
    n = sum(valid_cal);

    k = x \ y;
    new_mult = 1 / k;
    y_pred = k * x;
    SS_res = sum((y - y_pred).^2);
    SS_tot = sum((y - mean(y)).^2);
    R2 = 1 - SS_res / SS_tot;

    syx_mV  = sqrt(SS_res / (n - 1));
    syx_Wm2 = syx_mV * new_mult;

    SE_k    = syx_mV / sqrt(sum(x.^2));
    t_crit  = tinv(0.975, n - 1);
    k_lower = k - t_crit * SE_k;
    k_upper = k + t_crit * SE_k;
    mult_lower = 1 / k_upper;
    mult_upper = 1 / k_lower;

    mults(i)       = new_mult;
    mult_lowers(i) = mult_lower;
    mult_uppers(i) = mult_upper;

    p = polyfit(x, y, 1);

    subplot(2,3,i);
    scatter(x, y, 8, '.');
    hold on;
    xx = linspace(min(x), max(x), 100);
    plot(xx, k*xx, 'r-', 'LineWidth', 1.5);
    title(sprintf('%s: mult=%.3f, R^2=%.4f\ns_{yx}=%.4f mV (%.3f W/m^2)', ...
        channels{i}, new_mult, R2, syx_mV, syx_Wm2));
    xlabel('SHF\_Ref (W m^{-2})');
    ylabel('raw mV');
    grid on;

    fprintf('%s: mult=%.4f, 95%% CI=[%.4f, %.4f], R2=%.4f, syx=%.4f mV (%.3f W/m2), intercept=%.4f mV\n', ...
        channels{i}, new_mult, mult_lower, mult_upper, R2, syx_mV, syx_Wm2, p(2));
end

% Figure 13 — Calibration Coefficients with 95% CI
figure(13)
hold on;
for i = 1:6
    errorbar(i, mults(i), mults(i)-mult_lowers(i), mult_uppers(i)-mults(i), ...
        'o', 'MarkerSize', 8, 'LineWidth', 1.5);
end
xticks(1:6);
xticklabels(channels);
ylabel('Calibration Multiplier (W m^{-2} mV^{-1})');
title('Calibration Coefficients with 95% Confidence Intervals');
grid on;

%% ===== Group 6: Energy Balance Closure =====
LE = dataOut.le_l;
H  = dataOut.h_l;
G  = SHF_Avg_corr;

% --- 30-min EBC ---
valid = ~isnan(LE) & ~isnan(H) & ~isnan(Rnet) & ~isnan(G) ...
      & Rnet > 50 & abs(LE) < 1500 & abs(H) < 1000;

EBC_noG = (LE(valid) + H(valid)) ./ Rnet(valid);
EBC_wG  = (LE(valid) + H(valid)) ./ (Rnet(valid) - G(valid));

fprintf('\n===== Energy Balance Closure (30-min) =====\n');
fprintf('Without G:  mean=%.3f  median=%.3f  std=%.3f  (n=%d)\n', ...
    mean(EBC_noG,'omitnan'), median(EBC_noG,'omitnan'), std(EBC_noG,'omitnan'), sum(valid));
fprintf('With G:     mean=%.3f  median=%.3f  std=%.3f  (n=%d)\n', ...
    mean(EBC_wG,'omitnan'), median(EBC_wG,'omitnan'), std(EBC_wG,'omitnan'), sum(valid));

% Figure 14 — EBC ratio time series (30 min)
figure(14)
subplot(2,1,1)
plot(tv(valid), EBC_noG, '.', 'MarkerSize', 4, 'Color', [0.2 0.4 0.8]);
yline(1, 'r--', 'LineWidth', 1.5);
ylabel('(LE+H) / Rn');
title(sprintf('EBC without G  (mean = %.3f)', mean(EBC_noG,'omitnan')));
ylim([0 2]); grid on;

subplot(2,1,2)
plot(tv(valid), EBC_wG, '.', 'MarkerSize', 4, 'Color', [0.8 0.3 0.2]);
yline(1, 'r--', 'LineWidth', 1.5);
ylabel('(LE+H) / (Rn-G)');
title(sprintf('EBC with G  (mean = %.3f)', mean(EBC_wG,'omitnan')));
xlabel('Time'); ylim([0 2]); grid on;
sgtitle('Energy Balance Closure Ratio (30-min)');

% Figure 15 — EBC scatter plot
TF = LE(valid) + H(valid);

figure(15)
subplot(1,2,1)
scatter(Rnet(valid), TF, 8, 'filled', 'MarkerFaceAlpha', 0.4);
hold on;
p1 = polyfit(Rnet(valid), TF, 1);
xl = xlim;
plot(xl, polyval(p1, xl), 'r-', 'LineWidth', 1.5);
plot(xl, xl, 'k--', 'LineWidth', 1);
hold off;
xlabel('Rn (W m^{-2})'); ylabel('LE + H (W m^{-2})');
R2_noG = corr(Rnet(valid), TF)^2;
title(sprintf('Without G\ny = %.2fx %+.1f,  R^2 = %.3f', p1(1), p1(2), R2_noG));
legend('Data','Fit','1:1','Location','northwest');
axis equal; grid on;

subplot(1,2,2)
AE = Rnet(valid) - G(valid);
scatter(AE, TF, 8, 'filled', 'MarkerFaceAlpha', 0.4);
hold on;
p2 = polyfit(AE, TF, 1);
xl = xlim;
plot(xl, polyval(p2, xl), 'r-', 'LineWidth', 1.5);
plot(xl, xl, 'k--', 'LineWidth', 1);
hold off;
xlabel('Rn - G (W m^{-2})'); ylabel('LE + H (W m^{-2})');
R2_wG = corr(AE, TF)^2;
title(sprintf('With G\ny = %.2fx %+.1f,  R^2 = %.3f', p2(1), p2(2), R2_wG));
legend('Data','Fit','1:1','Location','northwest');
axis equal; grid on;

sgtitle('Energy Balance Closure: Scatter');

% --- Hourly EBC ---
tv_hour_ebc = dateshift(tv, 'start', 'hour');
[grp_ebc, tv_hr_ebc] = findgroups(tv_hour_ebc);

LE_hr  = splitapply(@(x) mean(x,'omitnan'), LE,    grp_ebc);
H_hr   = splitapply(@(x) mean(x,'omitnan'), H,     grp_ebc);
Rn_hr  = splitapply(@(x) mean(x,'omitnan'), Rnet,  grp_ebc);
G_hr   = splitapply(@(x) mean(x,'omitnan'), G,     grp_ebc);

valid_hr = ~isnan(LE_hr) & ~isnan(H_hr) & ~isnan(Rn_hr) & Rn_hr > 50 ...
         & abs(LE_hr) < 1500 & abs(H_hr) < 1000;

EBC_hr_noG = (LE_hr(valid_hr) + H_hr(valid_hr)) ./ Rn_hr(valid_hr);
EBC_hr_wG  = (LE_hr(valid_hr) + H_hr(valid_hr)) ./ (Rn_hr(valid_hr) - G_hr(valid_hr));

fprintf('\n===== Energy Balance Closure (Hourly) =====\n');
fprintf('Without G:  mean=%.3f  median=%.3f  (n=%d)\n', ...
    mean(EBC_hr_noG,'omitnan'), median(EBC_hr_noG,'omitnan'), sum(valid_hr));
fprintf('With G:     mean=%.3f  median=%.3f  (n=%d)\n', ...
    mean(EBC_hr_wG,'omitnan'), median(EBC_hr_wG,'omitnan'), sum(valid_hr));

% Figure 16 — Hourly EBC ratio time series
figure(16)
subplot(2,1,1)
plot(tv_hr_ebc(valid_hr), EBC_hr_noG, 'o-', 'MarkerSize', 5, 'Color', [0.2 0.4 0.8]);
yline(1, 'r--', 'LineWidth', 1.5);
ylabel('(LE+H) / Rn');
title(sprintf('Hourly EBC without G  (mean = %.3f)', mean(EBC_hr_noG,'omitnan')));
ylim([0 2]); grid on;

subplot(2,1,2)
plot(tv_hr_ebc(valid_hr), EBC_hr_wG, 'o-', 'MarkerSize', 5, 'Color', [0.8 0.3 0.2]);
yline(1, 'r--', 'LineWidth', 1.5);
ylabel('(LE+H) / (Rn-G)');
title(sprintf('Hourly EBC with G  (mean = %.3f)', mean(EBC_hr_wG,'omitnan')));
xlabel('Time'); ylim([0 2]); grid on;
sgtitle('Hourly Energy Balance Closure Ratio');
%%