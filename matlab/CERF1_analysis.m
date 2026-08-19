%% =====================================================================
%  Totem Field Station Analysis — v3 (New Deployment)
%  Author: Xuanyu Bao (Shelly)
%  Date:   2026-06-24
%
%  Sensor configuration (CRBasic v2):
%    - SN-500 Net Radiometer (SDI-12 Addr 1)
%    - SHF ch2–ch4: 3 Peltier plates on Diff 2–4 (pre-calibrated in logger)
%    - No HFP01 reference plate
%    - 5TM Soil Moisture/Temperature (SDI-12 Addr G)
%    - LI-710 ET sensor (SDI-12 Addr 0)
%    - RM Young 05103 Wind Monitor (P1 + SE1/VX1)
%    - TR-525USW Rain Gauge (P2)
%
%  Period: 2026-06-23 17:00 → present
% =====================================================================
clear; close all; clc;

%% ===== 0. Load Data (read_bor from network database) =====
path_cerf1 = '\\annex001.landfood.ubc.ca\Database\2026\CERF1\Met';

% Time vector
tv_raw = read_bor(fullfile(path_cerf1, 'TimeVector'), 8);
tv = datetime(tv_raw, 'ConvertFrom', 'datenum');

t_start = datetime(2026, 6, 23);
t_end   = datetime(2026, 7, 29);
idx_period = tv >= t_start & tv <= t_end;

% Build dataOut struct (field names match existing code)
dataOut.TimeVector = tv_raw;

% LI-710 Group 0 (M0!)
dataOut.et_l   = read_bor(fullfile(path_cerf1, 'et_l'));
dataOut.le_l   = read_bor(fullfile(path_cerf1, 'le_l'));
dataOut.h_l    = read_bor(fullfile(path_cerf1, 'h_l'));
dataOut.vpd_l  = read_bor(fullfile(path_cerf1, 'vpd_l'));
dataOut.pa_l   = read_bor(fullfile(path_cerf1, 'pa_l'));
dataOut.ta_l   = read_bor(fullfile(path_cerf1, 'ta_l'));
dataOut.rh_l   = read_bor(fullfile(path_cerf1, 'rh_l'));
dataOut.seq_l  = read_bor(fullfile(path_cerf1, 'seq_l'));
dataOut.diag_l = read_bor(fullfile(path_cerf1, 'diag_l'));

% LI-710 Group 3 (M3! → LI710D)
dataOut.LI710D8 = read_bor(fullfile(path_cerf1, 'LI710D_8'));

% LI-710 Group 4 (M4! → LI710E)
dataOut.LI710E1 = read_bor(fullfile(path_cerf1, 'LI710E_1'));
dataOut.LI710E2 = read_bor(fullfile(path_cerf1, 'LI710E_2'));
dataOut.LI710E3 = read_bor(fullfile(path_cerf1, 'LI710E_3'));

% SN-500 Radiation
dataOut.SWin_Avg  = read_bor(fullfile(path_cerf1, 'SWin_Avg'));
dataOut.SWout_Avg = read_bor(fullfile(path_cerf1, 'SWout_Avg'));
dataOut.LWin_Avg  = read_bor(fullfile(path_cerf1, 'LWin_Avg'));
dataOut.LWout_Avg = read_bor(fullfile(path_cerf1, 'LWout_Avg'));
dataOut.Rn_Avg    = read_bor(fullfile(path_cerf1, 'Rn_Avg'));

% Soil Heat Flux (3 Peltier plates)
dataOut.SHF_ch2_Avg = read_bor(fullfile(path_cerf1, 'SHF_ch2_Avg'));
dataOut.SHF_ch3_Avg = read_bor(fullfile(path_cerf1, 'SHF_ch3_Avg'));
dataOut.SHF_ch4_Avg = read_bor(fullfile(path_cerf1, 'SHF_ch4_Avg'));

% Soil moisture / temperature (5TM)
dataOut.SoilTemp_5TM_Avg = read_bor(fullfile(path_cerf1, 'SoilTemp_5TM_Avg'));
dataOut.VWC_Avg          = read_bor(fullfile(path_cerf1, 'VWC_Avg'));

% Wind (RM Young 05103)
dataOut.WS_ms_Avg  = read_bor(fullfile(path_cerf1, 'WS_ms_Avg'));
dataOut.WS_ms_WVc2 = read_bor(fullfile(path_cerf1, 'WS_ms_WVc_2'));

% Rain (TR-525USW)
dataOut.Rain_mm_Tot = read_bor(fullfile(path_cerf1, 'Rain_mm_Tot'));

% Housekeeping
dataOut.BattV_Avg   = read_bor(fullfile(path_cerf1, 'BattV_Avg'));
dataOut.PTemp_C_Avg = read_bor(fullfile(path_cerf1, 'PTemp_C_Avg'));

% --- diag conversion (same as before) ---
diag_raw = dataOut.diag_l;
diag_raw(isnan(diag_raw)) = 0;
diag_int = uint32(max(diag_raw, 0));

fprintf('Data loaded: %s → %s\n', string(tv(1)), string(tv(end)));
fprintf('Analysis period: %s → %s  (%d records)\n', ...
    string(t_start), string(tv(end)), sum(idx_period));

fig_num = 0;
%% ===== 1. Data Quality Check =====
fprintf('\n===== Data Quality Report =====\n');

% --- 1a. Time Gap Detection ---
tv_p = tv(idx_period);
dt = diff(datenum(tv_p));
gap_idx = find(dt > 31/1440);
fprintf('\n[Time Gaps] Total: %d\n', length(gap_idx));
for i = 1:length(gap_idx)
    fprintf('  %s → %s (missing %.0f min)\n', ...
        string(tv_p(gap_idx(i))), string(tv_p(gap_idx(i)+1)), dt(gap_idx(i))*1440);
end

% --- 1b. Battery Voltage ---
batt = dataOut.BattV_Avg(idx_period);
batt_low  = batt < 11.5;
batt_high = batt > 15.0;
fprintf('\n[Battery] Low (<11.5V): %d,  High (>15.0V): %d\n', sum(batt_low), sum(batt_high));
if any(batt_low), disp(tv_p(batt_low)); end

% --- 1c. LI-710 Sequence Continuity ---
seq = dataOut.seq_l(idx_period);
seq_diff = diff(seq);
fprintf('\n[LI-710 Seq] Missing packets: %d,  Duplicates: %d\n', ...
    sum(seq_diff > 1), sum(seq_diff == 0));
seq_skip = find(seq_diff > 1);
for i = 1:length(seq_skip)
    fprintf('  %s: seq %d → %d (dropped %d)\n', ...
        string(tv_p(seq_skip(i))), seq(seq_skip(i)), seq(seq_skip(i)+1), ...
        seq_diff(seq_skip(i))-1);
end

% --- 1d. LI-710 Diagnostic Flags ---
diag_p = diag_int(idx_period);
diag_err = diag_p ~= 0;
fprintf('\n[LI-710 Diagnostic Errors] Total: %d\n', sum(diag_err));
if any(diag_err)
    diag_vals = unique(diag_p(diag_err));
    for d = 1:length(diag_vals)
        v = diag_vals(d);
        n_v = sum(diag_p == v);
        fprintf('  diag=%d (n=%d): ', v, n_v);
        if bitand(v, 1),    fprintf('Flow OOR | '); end
        if bitand(v, 8),    fprintf('Low RH voltage | '); end
        if bitand(v, 16),   fprintf('Cell temp OOR | '); end
        if bitand(v, 64),   fprintf('No sonic | '); end
        if bitand(v, 128),  fprintf('Poor sonic | '); end
        if bitand(v, 256),  fprintf('Rain | '); end
        if bitand(v, 512),  fprintf('High humidity shutdown | '); end
        if bitand(v, 1024), fprintf('Cold shutdown | '); end
        fprintf('\n');
    end
end

% --- 1e. Physical Plausibility ---
fprintf('\n[Physical Plausibility]\n');
checks = {
    'ET',    dataOut.et_l,           5,    'mm/30min';
    'H',     dataOut.h_l,            1000, 'W/m2';
    'LE',    dataOut.le_l,           1500, 'W/m2';
    'VPD',   dataOut.vpd_l,          10,   'kPa';
    'Ta',    dataOut.ta_l,           60,   'deg C';
    'RH',    dataOut.rh_l,           100,  '%';
    'Rn',    dataOut.Rn_Avg,         1500, 'W/m2';
    'SHF2',  dataOut.SHF_ch2_Avg,    500,  'W/m2';
    'SHF3',  dataOut.SHF_ch3_Avg,    500,  'W/m2';
    'SHF4',  dataOut.SHF_ch4_Avg,    500,  'W/m2';
    'WS',    dataOut.WS_ms_Avg,      50,   'm/s';
};
for i = 1:size(checks, 1)
    data = checks{i,2}(idx_period);
    bad = abs(data) > checks{i,3};
    fprintf('  %-6s (±%g %s): %d outlier(s)\n', checks{i,1}, checks{i,3}, checks{i,4}, sum(bad));
end
fprintf('\n===== Quality Check Complete =====\n');

%% ===== 2. Extract Variables =====
LE   = dataOut.le_l;
H    = dataOut.h_l;
Ta   = dataOut.ta_l;
ET   = dataOut.et_l;
Rnet = (dataOut.SWin_Avg - dataOut.SWout_Avg) ...
     + (dataOut.LWin_Avg - dataOut.LWout_Avg);

% G: average of 3 calibrated plates (no HFP01 reference in this deployment)
G_plate = (dataOut.SHF_ch2_Avg + dataOut.SHF_ch3_Avg + dataOut.SHF_ch4_Avg) / 3;

lambda_T = (2.501 - 0.00237 * Ta) * 1e6;   % J/kg
dt_sec   = 1800;

w_sigma  = dataOut.LI710E1;    % σ_w (m/s)
data_qc  = dataOut.LI710D8;    % DATA_QC (%)

%% ===== 3. Soil Heat Storage Correction =====
Ts    = dataOut.SoilTemp_5TM_Avg;
theta = dataOut.VWC_Avg;

rho_b = 1300;       % bulk soil density (kg/m³)
c_min = 840;        % specific heat of dry mineral soil (J/(kg·K))
rho_w = 1000;       % density of water (kg/m³)
c_w   = 4186;       % specific heat of water (J/(kg·K))
dz    = 0.04;       % plate burial depth (m)

Cv    = rho_b * c_min + theta * rho_w * c_w;   % J/(m³·K)
dTs_dt = [NaN; (Ts(3:end) - Ts(1:end-2)) / (2*dt_sec); NaN];
delta_S = Cv .* dz .* dTs_dt;
G_surface = G_plate + delta_S;

fprintf('\n===== Soil Heat Storage Correction =====\n');
fprintf('Mean |ΔS|: %.1f W/m²\n', mean(abs(delta_S(idx_period)), 'omitnan'));
fprintf('Mean G_plate: %.1f W/m²   Mean G_surface: %.1f W/m²\n', ...
    mean(G_plate(idx_period),'omitnan'), mean(G_surface(idx_period),'omitnan'));

fig_num = fig_num + 1; figure(fig_num)
plot(tv(idx_period), dTs_dt(idx_period), '.-', 'MarkerSize', 6);
yline(0, 'k--');
ylabel('dT_s/dt (°C/s)');
xlabel('Time');
title('Soil Temperature Rate of Change (central difference)');
grid on;

%% ===== 4. Quality Filtering =====
make_valid = @(idx) idx ...
    & ~isnan(LE) & ~isnan(H) & ~isnan(Rnet) & ~isnan(G_plate) ...
    & Rnet > 50 ...
    & abs(LE) < 1500 & abs(H) < 1000 ...
    & ~logical(bitand(diag_int, 256)) ...
    & w_sigma > 0.1 ...
    & data_qc < 30;

make_valid_allday = @(idx) idx ...
    & ~isnan(LE) & ~isnan(H) & ~isnan(Rnet) & ~isnan(G_plate) ...
    & abs(LE) < 1500 & abs(H) < 1000 ...
    & ~logical(bitand(diag_int, 256));

n_total   = sum(idx_period);
n_daytime = sum(idx_period & Rnet > 50);
n_rain    = sum(idx_period & logical(bitand(diag_int, 256)));
n_low_sw  = sum(idx_period & w_sigma <= 0.1 & ~isnan(w_sigma));
n_bad_qc  = sum(idx_period & data_qc >= 30 & ~isnan(data_qc));
n_valid   = sum(make_valid(idx_period));

fprintf('\n===== Quality Filtering Summary =====\n');
fprintf('Total 30-min records:              %d\n', n_total);
fprintf('Daytime (Rn > 50):                 %d\n', n_daytime);
fprintf('Removed — rain (diag bit 256):     %d\n', n_rain);
fprintf('Removed — low σ_w (≤0.1 m/s):     %d\n', n_low_sw);
fprintf('Removed — DATA_QC ≥ 30%%:           %d\n', n_bad_qc);
fprintf('Final valid (daytime, filtered):    %d\n', n_valid);

%% ===== Group 1: Radiation =====
fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
plot(tv(idx_period), dataOut.SWin_Avg(idx_period), 'r-'); hold on;
plot(tv(idx_period), dataOut.SWout_Avg(idx_period), 'b-');
ylabel('W m^{-2}'); legend('SW_{in}', 'SW_{out}');
title('Shortwave Radiation'); grid on; ylim([-50 1200]);

subplot(2,1,2)
plot(tv(idx_period), dataOut.LWin_Avg(idx_period), 'r-'); hold on;
plot(tv(idx_period), dataOut.LWout_Avg(idx_period), 'b-');
ylabel('W m^{-2}'); legend('LW_{in}', 'LW_{out}');
title('Longwave Radiation'); grid on; ylim([200 600]);
sgtitle('Radiation Components');

fig_num = fig_num + 1; figure(fig_num)
plot(tv(idx_period), Rnet(idx_period), 'k-', 'LineWidth', 1.2);
ylabel('W m^{-2}'); title('Net Radiation (Rn)'); grid on;

%% ===== Group 2: Meteorological =====
fig_num = fig_num + 1; figure(fig_num)
subplot(4,1,1)
plot(tv(idx_period), dataOut.ta_l(idx_period), 'r-');
ylabel('°C'); title('Air Temperature'); grid on;

subplot(4,1,2)
plot(tv(idx_period), dataOut.rh_l(idx_period), 'b-');
ylabel('%'); title('Relative Humidity'); grid on;

subplot(4,1,3)
plot(tv(idx_period), dataOut.vpd_l(idx_period), 'm-');
ylabel('kPa'); title('VPD'); grid on;

subplot(4,1,4)
plot(tv(idx_period), dataOut.WS_ms_Avg(idx_period), 'Color', [0.2 0.5 0.3]);
ylabel('m s^{-1}'); title('Wind Speed'); grid on;
xlabel('Time');
sgtitle('Meteorological Variables');

%% ===== Group 3: Turbulent Fluxes =====
et_clean = ET; et_clean(abs(et_clean) > 5) = NaN;
le_clean = LE; le_clean(abs(le_clean) > 1500) = NaN;
h_clean  = H;  h_clean(abs(h_clean) > 1000) = NaN;

fig_num = fig_num + 1; figure(fig_num)
subplot(3,1,1)
plot(tv(idx_period), et_clean(idx_period), 'm-');
ylabel('mm 30min^{-1}'); title('ET (30 min)'); grid on;

subplot(3,1,2)
plot(tv(idx_period), le_clean(idx_period), 'b-');
ylabel('W m^{-2}'); title('LE (30 min)'); grid on;

subplot(3,1,3)
plot(tv(idx_period), h_clean(idx_period), 'r-');
ylabel('W m^{-2}'); title('H (30 min)'); grid on;
xlabel('Time');
sgtitle('Turbulent Fluxes');

% LE vs ET dual axis
fig_num = fig_num + 1; figure(fig_num)
C_conv = 2.45e6 / dt_sec;
yyaxis left
plot(tv(idx_period), le_clean(idx_period), 'b-', 'LineWidth', 0.8);
ylabel('LE (W m^{-2})');
yyaxis right
plot(tv(idx_period), et_clean(idx_period), 'r-', 'LineWidth', 0.8);
ylabel('ET (mm 30min^{-1})');
le_lim = [-50 400];
yyaxis left;  ylim(le_lim);
yyaxis right; ylim(le_lim / C_conv);
title('LE and ET'); legend('LE', 'ET', 'Location', 'northwest'); grid on;
%% ===== Daily ET =====
et_p = dataOut.et_l(idx_period);
et_p(et_p < 0 | et_p > 5) = NaN;

tv_day_p = dateshift(tv_p, 'start', 'day');
[grp_d, days_d] = findgroups(tv_day_p);
daily_ET = splitapply(@(x) sum(x,'omitnan'), et_p, grp_d);

fig_num = fig_num + 1; figure(fig_num);
bar(days_d, daily_ET, 'FaceColor', [0.2 0.5 0.8]);
ylabel('ET (mm/day)');
xlabel('Date');
title(sprintf('Daily Evapotranspiration (Total = %.1f mm)', sum(daily_ET,'omitnan')));
grid on;
for i = 1:length(days_d)
    text(days_d(i), daily_ET(i), sprintf('%.1f', daily_ET(i)), ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
        'FontSize', 10, 'FontWeight', 'bold');
end

%% ===== Group 4: Soil Heat Flux =====
fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
plot(tv(idx_period), dataOut.SHF_ch2_Avg(idx_period), '-'); hold on;
plot(tv(idx_period), dataOut.SHF_ch3_Avg(idx_period), '-');
plot(tv(idx_period), dataOut.SHF_ch4_Avg(idx_period), '-');
plot(tv(idx_period), G_plate(idx_period), 'k--', 'LineWidth', 2);
ylabel('W m^{-2}'); title('Soil Heat Flux Plates (calibrated)');
legend('ch2', 'ch3', 'ch4', 'Avg(3)', 'Location', 'best'); grid on;

subplot(2,1,2)
plot(tv(idx_period), G_plate(idx_period), 'b-'); hold on;
plot(tv(idx_period), G_surface(idx_period), 'r-');
ylabel('W m^{-2}'); title('G_{plate} vs G_{surface} (storage-corrected)');
legend('G_{plate}', 'G_{surface}', 'Location', 'best'); grid on;
xlabel('Time');
sgtitle('Soil Heat Flux');

% --- ΔS and cumulative energy in 0–4 cm layer ---
dS_p  = delta_S(idx_period);
tv_p2 = tv(idx_period);

fig_num = fig_num + 1; figure(fig_num)
subplot(3,1,1)
plot(tv_p2, dS_p, '.-', 'MarkerSize', 6, 'Color', [0.8 0.2 0.2]);
yline(0, 'k--');
ylabel('ΔS (W m^{-2})');
title('Soil Heat Storage Change (G_{surface} − G_{plate})');
grid on;

subplot(3,1,2)
E_cum = cumsum(dS_p * dt_sec / 1e6, 'omitnan');   % MJ/m²
plot(tv_p2, E_cum, '-', 'LineWidth', 1.2, 'Color', [0.2 0.4 0.8]);
yline(0, 'k--');
ylabel('Cumulative Energy (MJ m^{-2})');
title('Cumulative Heat Storage in 0–4 cm Layer');
grid on;

subplot(3,1,3)
stem(tv_p2, dS_p * dt_sec / 1e3, 'filled', 'MarkerSize', 3, 'Color', [0.3 0.6 0.4]);
ylabel('Energy per 30-min (kJ m^{-2})');
xlabel('Time');
title('30-min Energy Storage');
grid on;
sgtitle('Soil Heat Storage — 0 to 4 cm Layer');

% --- Print energy by day/night periods ---
rn_p   = Rnet(idx_period);
is_day_p   = rn_p > 50;
is_night_p = rn_p <= 0;

tv_day_p = dateshift(tv_p2, 'start', 'day');
[grp_p, days_p] = findgroups(tv_day_p);

fprintf('\n===== Soil Heat Storage by Period (0–4 cm) =====\n');
fprintf('%-12s %12s %12s %12s %10s\n', ...
    'Date', 'Day(kJ/m²)', 'Night(kJ/m²)', 'Total(kJ/m²)', 'Mean ΔS(W/m²)');
fprintf('%s\n', repmat('-', 1, 62));
for i = 1:length(days_p)
    mask_i = grp_p == i;
    E_day_i   = sum(dS_p(mask_i & is_day_p)   * dt_sec, 'omitnan') / 1e3;
    E_night_i = sum(dS_p(mask_i & is_night_p) * dt_sec, 'omitnan') / 1e3;
    E_total_i = sum(dS_p(mask_i)               * dt_sec, 'omitnan') / 1e3;
    dS_mean_i = mean(dS_p(mask_i), 'omitnan');
    fprintf('%-12s %12.1f %12.1f %12.1f %10.1f\n', ...
        datestr(days_p(i), 'yyyy-mm-dd'), E_day_i, E_night_i, E_total_i, dS_mean_i);
end
E_total_all = sum(dS_p * dt_sec, 'omitnan') / 1e3;
fprintf('%-12s %12s %12s %12.1f %10.1f\n', 'TOTAL', '', '', ...
    E_total_all, mean(dS_p, 'omitnan'));

%% ===== Group 5: Inter-plate Consistency =====
fig_num = fig_num + 1; figure(fig_num)
subplot(1,3,1)
ch2 = dataOut.SHF_ch2_Avg(idx_period);
ch3 = dataOut.SHF_ch3_Avg(idx_period);
v = ~isnan(ch2) & ~isnan(ch3);
scatter(ch2(v), ch3(v), 8, 'filled', 'MarkerFaceAlpha', 0.5);
hold on; xl = xlim; plot(xl, xl, 'k--'); grid on; axis equal;
p = polyfit(ch2(v), ch3(v), 1);
R2 = corr(ch2(v), ch3(v))^2;
title(sprintf('ch3 vs ch2\ny=%.3fx%+.1f  R^2=%.3f', p(1), p(2), R2));
xlabel('ch2 (W/m²)'); ylabel('ch3 (W/m²)');

subplot(1,3,2)
ch4 = dataOut.SHF_ch4_Avg(idx_period);
v = ~isnan(ch2) & ~isnan(ch4);
scatter(ch2(v), ch4(v), 8, 'filled', 'MarkerFaceAlpha', 0.5);
hold on; xl = xlim; plot(xl, xl, 'k--'); grid on; axis equal;
p = polyfit(ch2(v), ch4(v), 1);
R2 = corr(ch2(v), ch4(v))^2;
title(sprintf('ch4 vs ch2\ny=%.3fx%+.1f  R^2=%.3f', p(1), p(2), R2));
xlabel('ch2 (W/m²)'); ylabel('ch4 (W/m²)');

subplot(1,3,3)
v = ~isnan(ch3) & ~isnan(ch4);
scatter(ch3(v), ch4(v), 8, 'filled', 'MarkerFaceAlpha', 0.5);
hold on; xl = xlim; plot(xl, xl, 'k--'); grid on; axis equal;
p = polyfit(ch3(v), ch4(v), 1);
R2 = corr(ch3(v), ch4(v))^2;
title(sprintf('ch4 vs ch3\ny=%.3fx%+.1f  R^2=%.3f', p(1), p(2), R2));
xlabel('ch3 (W/m²)'); ylabel('ch4 (W/m²)');
sgtitle('SHF Plate Inter-comparison (calibrated W/m²)');

%% ===== Group 6: Energy Balance Closure (30-min) =====
valid = make_valid(idx_period);
npts  = sum(valid);

le_v = LE(valid);   h_v = H(valid);
rn_v = Rnet(valid);  gp_v = G_plate(valid);
tv_v = tv(valid);    ta_v = Ta(valid);
et_v = ET(valid);    lam_v = lambda_T(valid);

TF = le_v + h_v;
AE = rn_v - gp_v;
EBC_ratio = TF ./ AE;
ok = EBC_ratio > 0 & EBC_ratio < 3;

fprintf('\n===== Energy Balance Closure (30-min, daytime) =====\n');
fprintf('Valid points: %d\n', npts);
fprintf('EBC:  mean=%.3f  median=%.3f  std=%.3f\n', ...
    mean(EBC_ratio(ok),'omitnan'), median(EBC_ratio(ok),'omitnan'), std(EBC_ratio(ok),'omitnan'));

% --- EBC Ratio time series ---
fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
plot(tv_v, EBC_ratio, '.', 'MarkerSize', 6, 'Color', [0.2 0.4 0.8]);
yline(1, 'r--', 'LineWidth', 1.5);
ylabel('(LE+H) / (Rn−G)'); ylim([0 2.5]); grid on;
title(sprintf('30-min EBC Ratio (mean=%.3f)', mean(EBC_ratio(ok),'omitnan')));

% --- Bowen Ratio Correction ---
B = h_v ./ le_v;
B_ok = abs(B + 1) > 0.5;

LE_corr = AE ./ (1 + B);
LE_corr(~B_ok) = NaN;
LE_corr(LE_corr > 1000 | LE_corr < -100) = NaN;
ET_corr = LE_corr .* dt_sec ./ lam_v;

subplot(2,1,2)
plot(tv_v, le_v, 'b-', 'LineWidth', 0.8); hold on;
plot(tv_v, LE_corr, 'r-', 'LineWidth', 0.8);
ylabel('W m^{-2}'); grid on;
legend('LE (raw)', 'LE (BR corrected)');
title('LE: Raw vs Bowen Ratio Corrected');
xlabel('Time');

fprintf('LE (raw):     mean=%.1f W/m²\n', mean(le_v,'omitnan'));
fprintf('LE (BR corr): mean=%.1f W/m²\n', mean(LE_corr,'omitnan'));
fprintf('ET (raw):     sum=%.2f mm\n',  sum(et_v,'omitnan'));
fprintf('ET (BR corr): sum=%.2f mm\n',  sum(ET_corr,'omitnan'));

%% ===== EBC Scatter: Daytime vs Nighttime =====
valid_scatter = idx_period ...
    & ~isnan(LE) & ~isnan(H) & ~isnan(Rnet) & ~isnan(G_plate) ...
    & abs(LE) < 1500 & abs(H) < 1000 ...
    & ~logical(bitand(diag_int, 256)) ...
    & w_sigma > 0.1 ...
    & data_qc < 30;

sc_TF = LE(valid_scatter) + H(valid_scatter);
sc_AE = Rnet(valid_scatter) - G_plate(valid_scatter);
sc_Rn = Rnet(valid_scatter);

day_mask   = sc_Rn > 50;
night_mask = ~day_mask;

fig_num = fig_num + 1; figure(fig_num)
subplot(1,2,1)
scatter(sc_AE(day_mask), sc_TF(day_mask), 10, 'filled', ...
    'MarkerFaceColor', [0.9 0.6 0.1], 'MarkerFaceAlpha', 0.5);
hold on;
p_day = polyfit(sc_AE(day_mask), sc_TF(day_mask), 1);
xl = xlim;
plot(xl, polyval(p_day, xl), 'r-', 'LineWidth', 1.5);
plot(xl, xl, 'k--', 'LineWidth', 1);
R2_day = corr(sc_AE(day_mask), sc_TF(day_mask))^2;
xlabel('Rn − G (W m^{-2})'); ylabel('LE + H (W m^{-2})');
title(sprintf('Daytime (Rn>50)\ny=%.3fx%+.1f, R^2=%.3f (n=%d)', ...
    p_day(1), p_day(2), R2_day, sum(day_mask)));
legend('Data','Fit','1:1','Location','northwest');
axis equal; grid on;

subplot(1,2,2)
if sum(night_mask) > 5
    scatter(sc_AE(night_mask), sc_TF(night_mask), 10, 'filled', ...
        'MarkerFaceColor', [0.2 0.2 0.7], 'MarkerFaceAlpha', 0.5);
    hold on;
    p_ngt = polyfit(sc_AE(night_mask), sc_TF(night_mask), 1);
    xl = xlim;
    plot(xl, polyval(p_ngt, xl), 'r-', 'LineWidth', 1.5);
    plot(xl, xl, 'k--', 'LineWidth', 1);
    R2_ngt = corr(sc_AE(night_mask), sc_TF(night_mask))^2;
    xlabel('Rn − G (W m^{-2})'); ylabel('LE + H (W m^{-2})');
    title(sprintf('Nighttime (Rn≤50)\ny=%.3fx%+.1f, R^2=%.3f (n=%d)', ...
        p_ngt(1), p_ngt(2), R2_ngt, sum(night_mask)));
    legend('Data','Fit','1:1','Location','northwest');
    axis equal; grid on;
else
    title('Nighttime — insufficient data');
    p_ngt = [NaN NaN]; R2_ngt = NaN;
end
sgtitle('Energy Balance Closure Scatter');

%% ===== Energy Balance Components (24 hr) =====
valid_allday = make_valid_allday(idx_period);
tv_ad  = tv(valid_allday);
le_ad  = LE(valid_allday);
h_ad   = H(valid_allday);
rn_ad  = Rnet(valid_allday);
gp_ad  = G_plate(valid_allday);

Wm2_to_mmh = 3600 / 2.45e6;

fig_num = fig_num + 1; figure(fig_num)
yyaxis left
plot(tv_ad, rn_ad, 'k-', 'LineWidth', 1.5); hold on;
plot(tv_ad, le_ad, 'b-');
plot(tv_ad, h_ad,  'r-');
plot(tv_ad, gp_ad, 'g-');
plot(tv_ad, le_ad + h_ad + gp_ad, 'm--', 'LineWidth', 1.2);
ylabel('W m^{-2}');
set(gca, 'YColor', 'k');

yyaxis right
ylim_Wm2 = ylim;
yyaxis right
ylim(ylim_Wm2 * Wm2_to_mmh);
ylabel('mm h^{-1} (water equivalent)');
set(gca, 'YColor', [0.3 0.3 0.3]);

grid on;
legend('Rn', 'LE', 'H', 'G (3-plate avg)', 'LE+H+G', 'Location', 'best');
title('Energy Balance Components (24 hr)');
xlabel('Time');

%% ===== Hourly EBC =====
tv_sel  = tv(valid);
LE_sel  = LE(valid);    H_sel  = H(valid);
Rn_sel  = Rnet(valid);  Gp_sel = G_plate(valid);

tv_hr       = dateshift(tv_sel, 'start', 'hour');
[grp, tv_u] = findgroups(tv_hr);

LE_hr = splitapply(@(x) mean(x,'omitnan'), LE_sel, grp);
H_hr  = splitapply(@(x) mean(x,'omitnan'), H_sel,  grp);
Rn_hr = splitapply(@(x) mean(x,'omitnan'), Rn_sel, grp);
Gp_hr = splitapply(@(x) mean(x,'omitnan'), Gp_sel, grp);

ok_hr = ~isnan(LE_hr) & ~isnan(H_hr) & Rn_hr > 50;
EBC_hr = (LE_hr(ok_hr) + H_hr(ok_hr)) ./ (Rn_hr(ok_hr) - Gp_hr(ok_hr));

fprintf('\n===== Hourly EBC =====\n');
fprintf('mean=%.3f  median=%.3f  (n=%d)\n', ...
    mean(EBC_hr,'omitnan'), median(EBC_hr,'omitnan'), sum(ok_hr));

fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
plot(tv_u(ok_hr), EBC_hr, 'o-', 'MarkerSize', 4, 'Color', [0.2 0.4 0.8]);
yline(1, 'r--', 'LineWidth', 1.5);
ylabel('(LE+H)/(Rn−G)'); ylim([0 2.5]); grid on;
title(sprintf('Hourly EBC (mean=%.3f)', mean(EBC_hr,'omitnan')));

ebc30_mean = mean(EBC_ratio(ok), 'omitnan');
subplot(2,1,2)
bar(categorical({'30-min','Hourly'}), ...
    [ebc30_mean, mean(EBC_hr,'omitnan')], ...
    'FaceColor', [0.2 0.4 0.8]);
yline(1, 'r--', 'LineWidth', 1.5);
ylabel('Mean EBC Ratio'); grid on;
title('EBC: 30-min vs Hourly');
sgtitle('Hourly Energy Balance Closure');

%% ===== Daily EBC =====
tv_day      = dateshift(tv_sel, 'start', 'day');
[grp_d, tv_d] = findgroups(tv_day);

LE_day = splitapply(@(x) mean(x,'omitnan'), LE_sel, grp_d);
H_day  = splitapply(@(x) mean(x,'omitnan'), H_sel,  grp_d);
Rn_day = splitapply(@(x) mean(x,'omitnan'), Rn_sel, grp_d);
Gp_day = splitapply(@(x) mean(x,'omitnan'), Gp_sel, grp_d);

EBC_day = (LE_day + H_day) ./ (Rn_day - Gp_day);

fprintf('\n===== Daily EBC =====\n');
for i = 1:length(tv_d)
    fprintf('  %s:  EBC=%.3f\n', string(tv_d(i)), EBC_day(i));
end
fprintf('Daily mean=%.3f\n', mean(EBC_day,'omitnan'));

%% ===== Mauder Daily C Correction (2013) =====
valid_mauder = idx_period ...
    & ~isnan(LE) & ~isnan(H) & ~isnan(Rnet) & ~isnan(G_plate) ...
    & abs(LE) < 1500 & abs(H) < 1000 ...
    & ~logical(bitand(diag_int, 256));

tv_m   = tv(valid_mauder);
LE_m   = LE(valid_mauder);
H_m    = H(valid_mauder);
Rn_m   = Rnet(valid_mauder);
G_m    = G_plate(valid_mauder);

tv_day_m = dateshift(tv_m, 'start', 'day');
[grp_m, days_m] = findgroups(tv_day_m);
n_days = length(days_m);
C_daily = NaN(n_days, 1);

for i = 1:n_days
    mask = grp_m == i & Rn_m > 20;
    if sum(mask) >= 4
        sum_TF = sum(LE_m(mask) + H_m(mask));
        sum_AE = sum(Rn_m(mask) - G_m(mask));
        if abs(sum_AE) > 10
            C_daily(i) = sum_TF / sum_AE;
        end
    end
end

fprintf('\n===== Mauder Daily C =====\n');
for i = 1:n_days
    fprintf('  %s:  C=%.3f\n', string(days_m(i)), C_daily(i));
end
fprintf('Mean C=%.3f\n', mean(C_daily, 'omitnan'));

% Apply C to all data
LE_corr_m = NaN(size(LE_m));
H_corr_m  = NaN(size(H_m));
for i = 1:n_days
    if ~isnan(C_daily(i)) && C_daily(i) > 0.1
        mask = grp_m == i;
        LE_corr_m(mask) = LE_m(mask) / C_daily(i);
        H_corr_m(mask)  = H_m(mask)  / C_daily(i);
    end
end

fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
bar(days_m, C_daily, 'FaceColor', [0.3 0.5 0.7]);
yline(1, 'r--', 'LineWidth', 1.5);
ylabel('Daily C'); grid on;
title(sprintf('Mauder Daily Correction Factor (mean=%.3f)', mean(C_daily,'omitnan')));

subplot(2,1,2)
plot(tv_m, LE_m, 'b-', 'LineWidth', 0.8); hold on;
plot(tv_m, LE_corr_m, 'r-', 'LineWidth', 0.8);
ylabel('W m^{-2}'); xlabel('Time'); grid on;
legend('LE (raw)', 'LE (Mauder corrected)');
title('LE: Raw vs Mauder Corrected');
sgtitle('Mauder et al. (2013) Energy Balance Correction');

% Verify closure
TF_corr = LE_corr_m + H_corr_m;
AE_m    = Rn_m - G_m;
ok_corr = ~isnan(TF_corr) & Rn_m > 50;
fprintf('After Mauder correction (daytime):\n');
fprintf('  Mean EBC: %.3f (before: %.3f)\n', ...
    mean(TF_corr(ok_corr) ./ AE_m(ok_corr), 'omitnan'), ...
    mean((LE_m(ok_corr)+H_m(ok_corr)) ./ AE_m(ok_corr), 'omitnan'));

%% ===== BR Corrected Fluxes with Interpolation =====
valid_corr = make_valid_allday(idx_period);

tv_c  = tv(valid_corr);
le_c  = LE(valid_corr);
h_c   = H(valid_corr);
rn_c  = Rnet(valid_corr);
gp_c  = G_plate(valid_corr);

AE_c = rn_c - gp_c;
B_c  = h_c ./ le_c;

LE_corr_c = AE_c ./ (1 + B_c);
H_corr_c  = AE_c ./ (1 + 1./B_c);

bad = abs(B_c + 1) < 0.5 ...
    | LE_corr_c > 1000 | LE_corr_c < -100 ...
    | H_corr_c  > 1000 | H_corr_c  < -100;
LE_corr_c(bad) = NaN;
H_corr_c(bad)  = NaN;

fprintf('\n===== BR Correction with Interpolation =====\n');
fprintf('Total: %d,  bad (interpolated): %d (%.1f%%)\n', ...
    length(bad), sum(bad), sum(bad)/length(bad)*100);

LE_corr_c = fillmissing(LE_corr_c, 'linear');
H_corr_c  = fillmissing(H_corr_c,  'linear');

% Break at time gaps > 2 hours
dt_gap = [hours(0); diff(tv_c)];
break_idx = dt_gap > hours(2);
le_c(break_idx) = NaN;  h_c(break_idx) = NaN;
rn_c(break_idx) = NaN;  gp_c(break_idx) = NaN;
LE_corr_c(break_idx) = NaN;
H_corr_c(break_idx)  = NaN;

fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
plot(tv_c, le_c, 'b-', 'LineWidth', 0.8); hold on;
plot(tv_c, LE_corr_c, 'r-', 'LineWidth', 1.0);
ylabel('W m^{-2}'); grid on;
legend('LE (raw)', 'LE (BR corrected + interp)');
title('Latent Heat Flux');

subplot(2,1,2)
plot(tv_c, h_c, 'b-', 'LineWidth', 0.8); hold on;
plot(tv_c, H_corr_c, 'r-', 'LineWidth', 1.0);
ylabel('W m^{-2}'); grid on;
legend('H (raw)', 'H (BR corrected + interp)');
title('Sensible Heat Flux');
xlabel('Time');
sgtitle('Bowen Ratio Corrected Fluxes');

%% ===== Energy Balance: Raw vs Corrected =====
fig_num = fig_num + 1; figure(fig_num)
subplot(1,2,1)
plot(tv_c, rn_c, 'k-', 'LineWidth', 1.5); hold on;
plot(tv_c, le_c, 'b-');
plot(tv_c, h_c,  'r-');
plot(tv_c, gp_c, 'g-');
plot(tv_c, le_c + h_c + gp_c, 'm--', 'LineWidth', 1.2);
ylabel('W m^{-2}'); xlabel('Time'); grid on;
legend('Rn', 'LE', 'H', 'G', 'LE+H+G', 'Location', 'best');
title('Raw EC');

subplot(1,2,2)
plot(tv_c, rn_c, 'k-', 'LineWidth', 1.5); hold on;
plot(tv_c, LE_corr_c, 'b-');
plot(tv_c, H_corr_c,  'r-');
plot(tv_c, gp_c, 'g-');
plot(tv_c, LE_corr_c + H_corr_c + gp_c, 'm--', 'LineWidth', 1.2);
ylabel('W m^{-2}'); xlabel('Time'); grid on;
legend('Rn', 'LE_{corr}', 'H_{corr}', 'G', 'LE+H+G', 'Location', 'best');
title('BR Corrected');
sgtitle('Energy Balance: Before vs After Correction');

%% ===== Energy Balance Residual % (Raw vs BR Corrected) =====
% Uses the all-day BR-corrected data from the section above (tv_c, etc.)
sum_raw_c  = le_c + h_c + gp_c;
sum_corr_c = LE_corr_c + H_corr_c + gp_c;

residual_raw_pct  = (sum_raw_c  - rn_c) ./ rn_c * 100;
residual_corr_pct = (sum_corr_c - rn_c) ./ rn_c * 100;

is_day_c   = rn_c > 50;
is_night_c = rn_c <= 0;   % strict nighttime (Rn ≤ 0)

% --- Print every 30-min value ---
fprintf('\n===== Energy Balance Residual %% (30-min) =====\n');
fprintf('%-20s %8s %8s %10s %10s\n', 'Timestamp', 'Rn', 'LE+H+G', '%Raw', '%Corr');
fprintf('%s\n', repmat('-', 1, 62));
for i = 1:length(tv_c)
    if ~isnan(rn_c(i)) && ~isnan(sum_raw_c(i))
        fprintf('%-20s %8.1f %8.1f %9.1f%% %9.1f%%\n', ...
            datestr(tv_c(i)), rn_c(i), sum_raw_c(i), ...
            residual_raw_pct(i), residual_corr_pct(i));
    end
end

% --- Summary using Σ ratio (avoids small-Rn division issues) ---
EBR_raw_day  = sum(sum_raw_c(is_day_c),  'omitnan') / sum(rn_c(is_day_c),  'omitnan');
EBR_corr_day = sum(sum_corr_c(is_day_c), 'omitnan') / sum(rn_c(is_day_c), 'omitnan');
EBR_raw_all  = sum(sum_raw_c,  'omitnan') / sum(rn_c,  'omitnan');
EBR_corr_all = sum(sum_corr_c, 'omitnan') / sum(rn_c, 'omitnan');

fprintf('\n===== EBR Summary (Σ method) =====\n');
fprintf('%-12s %12s %12s %12s %12s\n', ...
    'Period', 'Σ(Rn)', 'Σ(LE+H+G)raw', 'EBR_raw', 'EBR_corr');
fprintf('%-12s %12.1f %12.1f %11.1f%% %11.1f%%\n', 'Daytime', ...
    sum(rn_c(is_day_c),'omitnan'), sum(sum_raw_c(is_day_c),'omitnan'), ...
    (EBR_raw_day-1)*100, (EBR_corr_day-1)*100);
fprintf('%-12s %12.1f %12.1f %11.1f%% %11.1f%%\n', 'All-day', ...
    sum(rn_c,'omitnan'), sum(sum_raw_c,'omitnan'), ...
    (EBR_raw_all-1)*100, (EBR_corr_all-1)*100);
fprintf('(Nighttime EBR omitted — Rn ≈ 0, ratio meaningless)\n');

% --- Figure: 30-min time series + summary bar ---
fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
plot(tv_c(is_day_c), residual_raw_pct(is_day_c), '.', ...
    'MarkerSize', 8, 'Color', [0.2 0.4 0.8]); hold on;
plot(tv_c(is_day_c), residual_corr_pct(is_day_c), '.', ...
    'MarkerSize', 8, 'Color', [0.8 0.2 0.2]);
yline(0, 'k--', 'LineWidth', 1);
ylabel('(LE+H+G − Rn) / Rn  (%)');
legend('Raw', 'BR Corrected', 'Location', 'best');
title('30-min EBR Deviation (daytime, Rn > 50)');
grid on;

subplot(2,1,2)
bar_data = [(EBR_raw_day-1)*100,  (EBR_corr_day-1)*100;
            (EBR_raw_all-1)*100,  (EBR_corr_all-1)*100];
b = bar(categorical({'Daytime','All-day'}), bar_data);
b(1).FaceColor = [0.2 0.4 0.8];
b(2).FaceColor = [0.8 0.2 0.2];
yline(0, 'k--', 'LineWidth', 1);
ylabel('EBR Deviation (%)');
legend('Raw', 'BR Corrected', 'Location', 'best');
title('Energy Balance Ratio — Σ(LE+H+G) / Σ(Rn) − 1');
grid on;
% Add value labels on bars
for k = 1:2
    xtips = b(k).XEndPoints;
    ytips = b(k).YEndPoints;
    labels = arrayfun(@(y) sprintf('%.1f%%', y), ytips, 'UniformOutput', false);
    text(xtips, ytips, labels, 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'bottom', 'FontSize', 10, 'FontWeight', 'bold');
end
sgtitle('Energy Balance Residual Analysis');

%% ===== Diurnal Composite =====
hod = hour(tv_sel) + minute(tv_sel)/60;
hod_edges = 0:0.5:24;
hod_ctr   = 0.25:0.5:23.75;

LE_diurn = NaN(size(hod_ctr));  H_diurn = NaN(size(hod_ctr));
Rn_diurn = NaN(size(hod_ctr));  Gp_diurn = NaN(size(hod_ctr));

for i = 1:length(hod_ctr)
    mask = hod >= hod_edges(i) & hod < hod_edges(i+1);
    LE_diurn(i) = mean(LE_sel(mask), 'omitnan');
    H_diurn(i)  = mean(H_sel(mask),  'omitnan');
    Rn_diurn(i) = mean(Rn_sel(mask), 'omitnan');
    Gp_diurn(i) = mean(Gp_sel(mask), 'omitnan');
end

fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
plot(hod_ctr, Rn_diurn, 'k-', 'LineWidth', 2); hold on;
plot(hod_ctr, LE_diurn, 'b-', 'LineWidth', 1.2);
plot(hod_ctr, H_diurn,  'r-', 'LineWidth', 1.2);
plot(hod_ctr, Gp_diurn, 'g-', 'LineWidth', 1.2);
plot(hod_ctr, LE_diurn+H_diurn+Gp_diurn, 'm--', 'LineWidth', 1.2);
ylabel('W m^{-2}'); xlabel('Hour of Day (LST)');
legend('Rn', 'LE', 'H', 'G', 'LE+H+G', 'Location', 'best');
title('Mean Diurnal Cycle');
xlim([0 24]); xticks(0:3:24); grid on;

subplot(2,1,2)
Res_diurn = Rn_diurn - Gp_diurn - LE_diurn - H_diurn;
bar(hod_ctr, Res_diurn, 1, 'FaceColor', [0.6 0.2 0.2], 'FaceAlpha', 0.7);
yline(0, 'k--');
ylabel('Residual (W m^{-2})'); xlabel('Hour of Day (LST)');
title('Mean Diurnal Residual');
xlim([0 24]); xticks(0:3:24); grid on;
sgtitle('Diurnal Composite — Energy Balance');

%% ===== Residual & Cumulative =====
Residual = Rn_sel - Gp_sel - LE_sel - H_sel;

fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
plot(tv_sel, Residual, '.', 'MarkerSize', 4, 'Color', [0.5 0.2 0.6]);
yline(0, 'k--', 'LineWidth', 1);
ylabel('Rn−G−LE−H (W m^{-2})');
title(sprintf('30-min Residual (mean=%.1f W/m²)', mean(Residual,'omitnan')));
grid on;

subplot(2,1,2)
Res_cum = cumsum(Residual * dt_sec / 1e6, 'omitnan');
plot(tv_sel, Res_cum, '-', 'LineWidth', 1.2, 'Color', [0.5 0.2 0.6]);
ylabel('Cumulative (MJ m^{-2})');
xlabel('Time');
title('Cumulative Energy Imbalance');
grid on;
sgtitle('Energy Balance Residual');

%% ===== EBC vs Rn Binned =====
EBC_v  = TF ./ AE;
ok_ebc = EBC_v > 0 & EBC_v < 3 & ~isnan(EBC_v);

Rn_bins  = 50:100:750;
EBC_mean = NaN(size(Rn_bins));
EBC_std  = NaN(size(Rn_bins));
EBC_n    = zeros(size(Rn_bins));

for i = 1:length(Rn_bins)
    mask = ok_ebc & rn_v >= Rn_bins(i)-50 & rn_v < Rn_bins(i)+50;
    if sum(mask) >= 3
        EBC_mean(i) = mean(EBC_v(mask), 'omitnan');
        EBC_std(i)  = std(EBC_v(mask),  'omitnan');
        EBC_n(i)    = sum(mask);
    end
end

fig_num = fig_num + 1; figure(fig_num)
errorbar(Rn_bins, EBC_mean, EBC_std, 'o-', 'LineWidth', 1.5, ...
    'MarkerSize', 8, 'MarkerFaceColor', [0.2 0.5 0.8]);
yline(1, 'r--', 'LineWidth', 1.2);
xlabel('Rn bin center (W m^{-2})'); ylabel('EBC ratio');
title('EBC Ratio vs Net Radiation (binned)');
grid on;
for i = 1:length(Rn_bins)
    if EBC_n(i) > 0
        text(Rn_bins(i), EBC_mean(i)+EBC_std(i)+0.05, ...
            sprintf('n=%d', EBC_n(i)), 'HorizontalAlignment', 'center', 'FontSize', 8);
    end
end

%% ===== Bowen Ratio: Flux vs Sigma =====
valid_br = idx_period ...
    & ~isnan(LE) & ~isnan(H) ...
    & ~isnan(dataOut.LI710E2) & ~isnan(dataOut.LI710E3) ...
    & abs(LE) < 1500 & abs(H) < 1000 ...
    & ~logical(bitand(diag_int, 256)) ...
    & w_sigma > 0.1 ...
    & data_qc < 30 ...
    & dataOut.LI710E3 > 0.1;
tv_br  = tv(valid_br);
le_br  = LE(valid_br);
h_br   = H(valid_br);
rn_br  = Rnet(valid_br);
Tsig   = dataOut.LI710E2(valid_br);
H2Osig = dataOut.LI710E3(valid_br);
is_day_br   = rn_br > 50;
is_night_br = ~is_day_br;

B_full = h_br ./ le_br;
B_full(abs(B_full + 1) < 0.5) = NaN;
B_full(abs(B_full) > 10) = NaN;

gamma_scale = (1005 * 1000) / (2.45e6 * 0.622);
Ta_K  = dataOut.ta_l(valid_br) + 273.15;
sigma_q_kgkg = H2Osig .* 1e-3 .* 0.622;

% --- Method 1: Raw (no correction) ---
B_sigma_raw = gamma_scale .* Tsig ./ H2Osig;
B_sigma_raw = B_sigma_raw .* sign(h_br);
B_sigma_raw(abs(B_sigma_raw) > 10) = NaN;

% --- Method 2: sqrt formula WITHOUT cov (wrong, for comparison) ---
Tsig_nocov = sqrt( Tsig.^2 + (0.51 .* Ta_K).^2 .* sigma_q_kgkg.^2 );
B_sigma_nocov = gamma_scale .* Tsig_nocov ./ H2Osig;
B_sigma_nocov = B_sigma_nocov .* sign(h_br);
B_sigma_nocov(abs(B_sigma_nocov) > 10) = NaN;

% --- Method 3: Full Schotanus correction (with denominator) ---
% Compute mean specific humidity q̄ (kg/kg) from T and RH
Ta_C_br = dataOut.ta_l(valid_br);
RH_br   = dataOut.rh_l(valid_br);
e_sat   = 611.2 .* exp(17.67 .* Ta_C_br ./ (Ta_C_br + 243.5));   % Pa
e_act   = RH_br ./ 100 .* e_sat;                                   % Pa
P_atm   = 101325;                                                   % Pa (adjust if you have pressure data)
q_bar   = 0.622 .* e_act ./ (P_atm - 0.378 .* e_act);             % kg/kg

Tsig_corrected = (Tsig - 0.51 .* Ta_K .* sigma_q_kgkg) ./ (1 + 0.51 .* q_bar);
B_sigma = gamma_scale .* Tsig_corrected ./ H2Osig;
B_sigma = B_sigma .* sign(h_br);
B_sigma(abs(B_sigma) > 10) = NaN;
% --- Valid masks ---
ok_raw   = ~isnan(B_full) & ~isnan(B_sigma_raw)   & is_day_br;
ok_nocov = ~isnan(B_full) & ~isnan(B_sigma_nocov)  & is_day_br;
ok_corr  = ~isnan(B_full) & ~isnan(B_sigma)        & is_day_br;

lims_br = [-2 5];

% --- Aliases for downstream code ---
day_ok_raw   = ok_raw;
night_ok_raw = ~isnan(B_full) & ~isnan(B_sigma_raw) & is_night_br;
day_ok       = ok_corr;
night_ok     = ~isnan(B_full) & ~isnan(B_sigma) & is_night_br;
both_ok_raw  = ~isnan(B_full) & ~isnan(B_sigma_raw);
both_ok      = ~isnan(B_full) & ~isnan(B_sigma);

%% ---------- Three-panel scatter comparison (daytime) ----------
fig_num = fig_num + 1; figure(fig_num);
set(gcf, 'Position', [100 100 1500 450]);

% Panel 1: Raw (no correction)
subplot(1,3,1)
if sum(ok_raw) > 5
    scatter(B_sigma_raw(ok_raw), B_full(ok_raw), 12, 'filled', ...
        'MarkerFaceColor', [0.7 0.7 0.7], 'MarkerFaceAlpha', 0.5);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p = polyfit(B_sigma_raw(ok_raw), B_full(ok_raw), 1);
    R2 = corr(B_sigma_raw(ok_raw), B_full(ok_raw))^2;
    plot(lims_br, polyval(p, lims_br), 'b-', 'LineWidth', 1.2);
    xlabel('B_{\sigma,raw}'); ylabel('B_{flux}');
    title(sprintf('No correction\ny=%.2fx%+.2f, R^2=%.3f', p(1), p(2), R2));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
end

% Panel 2: sqrt without cov (wrong)
subplot(1,3,2)
if sum(ok_nocov) > 5
    scatter(B_sigma_nocov(ok_nocov), B_full(ok_nocov), 12, 'filled', ...
        'MarkerFaceColor', [0.8 0.4 0.4], 'MarkerFaceAlpha', 0.5);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p = polyfit(B_sigma_nocov(ok_nocov), B_full(ok_nocov), 1);
    R2 = corr(B_sigma_nocov(ok_nocov), B_full(ok_nocov))^2;
    plot(lims_br, polyval(p, lims_br), 'r-', 'LineWidth', 1.2);
    xlabel('B_{\sigma,nocov}'); ylabel('B_{flux}');
    title(sprintf('\\surdform (no cov, wrong)\ny=%.2fx%+.2f, R^2=%.3f', p(1), p(2), R2));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
end

% Panel 3: Linear correction with cov (correct)
subplot(1,3,3)
if sum(ok_corr) > 5
    scatter(B_sigma(ok_corr), B_full(ok_corr), 12, 'filled', ...
        'MarkerFaceColor', [0.9 0.6 0.1], 'MarkerFaceAlpha', 0.5);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p = polyfit(B_sigma(ok_corr), B_full(ok_corr), 1);
    R2 = corr(B_sigma(ok_corr), B_full(ok_corr))^2;
    plot(lims_br, polyval(p, lims_br), 'r-', 'LineWidth', 1.2);
    xlabel('B_{\sigma,corr}'); ylabel('B_{flux}');
    title(sprintf('Linear (with cov, correct)\ny=%.2fx%+.2f, R^2=%.3f', p(1), p(2), R2));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
end

sgtitle('Daytime: B_{flux} vs B_{\sigma} — Three Correction Methods');
%% ---------- Direct comparison: two correction methods ----------
ok_both_methods = ok_nocov & ok_corr;

fig_num = fig_num + 1; figure(fig_num);
set(gcf, 'Position', [100 100 600 550]);

if sum(ok_both_methods) > 5
    scatter(B_sigma(ok_both_methods), B_sigma_nocov(ok_both_methods), 12, 'filled', ...
        'MarkerFaceColor', [0.2 0.5 0.7], 'MarkerFaceAlpha', 0.5);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p = polyfit(B_sigma(ok_both_methods), B_sigma_nocov(ok_both_methods), 1);
    R2 = corr(B_sigma(ok_both_methods), B_sigma_nocov(ok_both_methods))^2;
    plot(lims_br, polyval(p, lims_br), 'r-', 'LineWidth', 1.2);
    xlabel('B_{\sigma,corr} (with cov, correct)');
    ylabel('B_{\sigma,nocov} (no cov, wrong)');
    title(sprintf('Two formulas compared\ny=%.2fx%+.2f, R^2=%.3f', p(1), p(2), R2));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
    legend('Data', '1:1', 'Fit', 'Location', 'northwest');
end

sgtitle('\sigma_T correction: with cov vs without cov');
%% ---------- Three methods on one time series (daytime only) ----------
fig_num = fig_num + 1; figure(fig_num);
set(gcf, 'Position', [100 100 1200 500]);

plot(tv_br(ok_raw), B_full(ok_raw), '.', 'MarkerSize', 8, ...
    'Color', [0.9 0.6 0.1], 'DisplayName', 'B_{flux}');
hold on;
plot(tv_br(ok_raw), B_sigma_raw(ok_raw), 'o', 'MarkerSize', 4, ...
    'Color', [0.2 0.2 0.8], 'LineWidth', 0.8, 'DisplayName', 'B_{\sigma,raw} (no correction)');
plot(tv_br(ok_nocov), B_sigma_nocov(ok_nocov), 's', 'MarkerSize', 4, ...
    'Color', [0.8 0.2 0.2], 'LineWidth', 0.8, 'DisplayName', 'B_{\sigma,nocov} (no cov, wrong)');
plot(tv_br(ok_corr), B_sigma(ok_corr), '^', 'MarkerSize', 4, ...
    'Color', [0.1 0.5 0.1], 'LineWidth', 0.8, 'DisplayName', 'B_{\sigma,corr} (with cov, correct)');
yline(0, 'k--', 'HandleVisibility', 'off');
hold off;
ylabel('Bowen Ratio'); xlabel('Time');
ylim(lims_br); grid on;
legend('Location', 'best');
title('Daytime (Rn > 50): B_{flux} vs Three \sigma_T Methods');
%% ---------- Figure SET 1: UNCORRECTED (before Schotanus) ----------
% Time series
fig_num = fig_num + 1; figure(fig_num);
subplot(2,1,1)
plot(tv_br(day_ok_raw), B_full(day_ok_raw), '.', 'MarkerSize', 6, 'Color', [0.9 0.6 0.1]); hold on;
plot(tv_br(day_ok_raw), B_sigma_raw(day_ok_raw), 'o', 'MarkerSize', 4, 'Color', [0.8 0.2 0.1], 'LineWidth', 0.8);
yline(0, 'k--'); ylabel('Bowen Ratio'); ylim(lims_br); grid on;
legend('B_{flux}', 'B_{\sigma,raw}', 'Location', 'best');
title('Daytime (Rn > 50)');
subplot(2,1,2)
if any(night_ok_raw)
    plot(tv_br(night_ok_raw), B_full(night_ok_raw), '.', 'MarkerSize', 6, 'Color', [0.2 0.2 0.7]); hold on;
    plot(tv_br(night_ok_raw), B_sigma_raw(night_ok_raw), 'o', 'MarkerSize', 4, 'Color', [0.1 0.5 0.7], 'LineWidth', 0.8);
    yline(0, 'k--'); ylabel('Bowen Ratio'); ylim(lims_br); grid on;
    legend('B_{flux}', 'B_{\sigma,raw}', 'Location', 'best');
end
title('Nighttime (Rn \leq 50)');
xlabel('Time');
sgtitle('UNCORRECTED: B_{flux} vs B_{\sigma,raw}');

% Scatter
fig_num = fig_num + 1; figure(fig_num);
subplot(1,2,1)
if sum(day_ok_raw) > 5
    scatter(B_sigma_raw(day_ok_raw), B_full(day_ok_raw), 12, 'filled', ...
        'MarkerFaceColor', [0.9 0.6 0.1], 'MarkerFaceAlpha', 0.6);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p = polyfit(B_sigma_raw(day_ok_raw), B_full(day_ok_raw), 1);
    plot(lims_br, polyval(p, lims_br), 'r-', 'LineWidth', 1.2);
    R2 = corr(B_sigma_raw(day_ok_raw), B_full(day_ok_raw))^2;
    xlabel('B_{\sigma,raw}'); ylabel('B_{flux}');
    title(sprintf('Daytime\ny=%.2fx%+.2f, R^2=%.3f (n=%d)', p(1), p(2), R2, sum(day_ok_raw)));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
    legend('Data', '1:1', 'Fit', 'Location', 'northwest');
else
    title('Daytime — insufficient data');
end
subplot(1,2,2)
if sum(night_ok_raw) > 5
    scatter(B_sigma_raw(night_ok_raw), B_full(night_ok_raw), 12, 'filled', ...
        'MarkerFaceColor', [0.2 0.2 0.7], 'MarkerFaceAlpha', 0.6);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p = polyfit(B_sigma_raw(night_ok_raw), B_full(night_ok_raw), 1);
    plot(lims_br, polyval(p, lims_br), 'r-', 'LineWidth', 1.2);
    R2 = corr(B_sigma_raw(night_ok_raw), B_full(night_ok_raw))^2;
    xlabel('B_{\sigma,raw}'); ylabel('B_{flux}');
    title(sprintf('Nighttime\ny=%.2fx%+.2f, R^2=%.3f (n=%d)', p(1), p(2), R2, sum(night_ok_raw)));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
    legend('Data', '1:1', 'Fit', 'Location', 'northwest');
else
    title('Nighttime — insufficient data');
end
sgtitle('UNCORRECTED: B_{flux} vs B_{\sigma,raw} Scatter');

%% ---------- Figure SET 2: CORRECTED (after Schotanus) ----------
% Time series
fig_num = fig_num + 1; figure(fig_num);
subplot(2,1,1)
plot(tv_br(day_ok), B_full(day_ok), '.', 'MarkerSize', 6, 'Color', [0.9 0.6 0.1]); hold on;
plot(tv_br(day_ok), B_sigma(day_ok), 'o', 'MarkerSize', 4, 'Color', [0.8 0.2 0.1], 'LineWidth', 0.8);
yline(0, 'k--'); ylabel('Bowen Ratio'); ylim(lims_br); grid on;
legend('B_{flux}', 'B_{\sigma,corr}', 'Location', 'best');
title('Daytime (Rn > 50)');
subplot(2,1,2)
if any(night_ok)
    plot(tv_br(night_ok), B_full(night_ok), '.', 'MarkerSize', 6, 'Color', [0.2 0.2 0.7]); hold on;
    plot(tv_br(night_ok), B_sigma(night_ok), 'o', 'MarkerSize', 4, 'Color', [0.1 0.5 0.7], 'LineWidth', 0.8);
    yline(0, 'k--'); ylabel('Bowen Ratio'); ylim(lims_br); grid on;
    legend('B_{flux}', 'B_{\sigma,corr}', 'Location', 'best');
end
title('Nighttime (Rn \leq 50)');
xlabel('Time');
sgtitle('CORRECTED: B_{flux} vs B_{\sigma,corr}');

% Scatter
fig_num = fig_num + 1; figure(fig_num);
subplot(1,2,1)
if sum(day_ok) > 5
    scatter(B_sigma(day_ok), B_full(day_ok), 12, 'filled', ...
        'MarkerFaceColor', [0.9 0.6 0.1], 'MarkerFaceAlpha', 0.6);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p_day_br = polyfit(B_sigma(day_ok), B_full(day_ok), 1);
    plot(lims_br, polyval(p_day_br, lims_br), 'r-', 'LineWidth', 1.2);
    R2_day_br = corr(B_sigma(day_ok), B_full(day_ok))^2;
    xlabel('B_{\sigma,corr}'); ylabel('B_{flux}');
    title(sprintf('Daytime\ny=%.2fx%+.2f, R^2=%.3f (n=%d)', ...
        p_day_br(1), p_day_br(2), R2_day_br, sum(day_ok)));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
    legend('Data', '1:1', 'Fit', 'Location', 'northwest');
else
    title('Daytime — insufficient data');
    R2_day_br = NaN; p_day_br = [NaN NaN];
end
subplot(1,2,2)
if sum(night_ok) > 5
    scatter(B_sigma(night_ok), B_full(night_ok), 12, 'filled', ...
        'MarkerFaceColor', [0.2 0.2 0.7], 'MarkerFaceAlpha', 0.6);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p_ngt_br = polyfit(B_sigma(night_ok), B_full(night_ok), 1);
    plot(lims_br, polyval(p_ngt_br, lims_br), 'r-', 'LineWidth', 1.2);
    R2_ngt_br = corr(B_sigma(night_ok), B_full(night_ok))^2;
    xlabel('B_{\sigma,corr}'); ylabel('B_{flux}');
    title(sprintf('Nighttime\ny=%.2fx%+.2f, R^2=%.3f (n=%d)', ...
        p_ngt_br(1), p_ngt_br(2), R2_ngt_br, sum(night_ok)));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
    legend('Data', '1:1', 'Fit', 'Location', 'northwest');
else
    title('Nighttime — insufficient data');
    R2_ngt_br = NaN; p_ngt_br = [NaN NaN];
end
sgtitle('CORRECTED: B_{flux} vs B_{\sigma,corr} Scatter');

%% ---------- Figure SET 3: COMPARISON (raw vs corrected) ----------
% Daytime scatter comparison side-by-side
fig_num = fig_num + 1; figure(fig_num);
set(gcf, 'Position', [100 100 1200 500]);
day_both = day_ok_raw & day_ok;

subplot(1,2,1)
if sum(day_both) > 5
    scatter(B_sigma_raw(day_both), B_full(day_both), 12, 'filled', ...
        'MarkerFaceColor', [0.7 0.7 0.7], 'MarkerFaceAlpha', 0.5);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p = polyfit(B_sigma_raw(day_both), B_full(day_both), 1);
    R2 = corr(B_sigma_raw(day_both), B_full(day_both))^2;
    plot(lims_br, polyval(p, lims_br), 'b-', 'LineWidth', 1.2);
    xlabel('B_{\sigma,raw}'); ylabel('B_{flux}');
    title(sprintf('BEFORE correction\ny=%.2fx%+.2f, R^2=%.3f', p(1), p(2), R2));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
end

subplot(1,2,2)
if sum(day_both) > 5
    scatter(B_sigma(day_both), B_full(day_both), 12, 'filled', ...
        'MarkerFaceColor', [0.9 0.6 0.1], 'MarkerFaceAlpha', 0.5);
    hold on;
    plot(lims_br, lims_br, 'k--', 'LineWidth', 1.5);
    p = polyfit(B_sigma(day_both), B_full(day_both), 1);
    R2 = corr(B_sigma(day_both), B_full(day_both))^2;
    plot(lims_br, polyval(p, lims_br), 'r-', 'LineWidth', 1.2);
    xlabel('B_{\sigma,corr}'); ylabel('B_{flux}');
    title(sprintf('AFTER correction\ny=%.2fx%+.2f, R^2=%.3f', p(1), p(2), R2));
    axis equal; xlim(lims_br); ylim(lims_br); grid on;
end
sgtitle('Daytime Comparison: Effect of Schotanus SOS Correction');
%% ===== σ_w and DATA_QC Distribution =====
fig_num = fig_num + 1; figure(fig_num)
subplot(2,1,1)
histogram(w_sigma(idx_period), 50, 'FaceColor', [0.2 0.5 0.7]);
xline(0.1, 'r--', 'LineWidth', 1.5);
xlabel('\sigma_w (m/s)'); ylabel('Count');
title('\sigma_w Distribution (threshold = 0.1 m/s)');
grid on;

subplot(2,1,2)
histogram(data_qc(idx_period), 50, 'FaceColor', [0.7 0.4 0.2]);
xline(30, 'r--', 'LineWidth', 1.5);
xlabel('DATA\_QC (%)'); ylabel('Count');
title('DATA\_QC Distribution (threshold = 30%)');
grid on;
sgtitle('LI-710 Quality Indicators');

%% ===== Rain & Wind =====
% --- Daily rainfall totals ---
rain_p = dataOut.Rain_mm_Tot(idx_period);
tv_rain_day = dateshift(tv_p2, 'start', 'day');
[grp_rain, days_rain] = findgroups(tv_rain_day);
rain_daily = splitapply(@(x) sum(x,'omitnan'), rain_p, grp_rain);
fprintf('\n===== Daily Rainfall =====\n');
for i = 1:length(days_rain)
    fprintf('  %s:  %.1f mm\n', datestr(days_rain(i), 'yyyy-mm-dd'), rain_daily(i));
end
fprintf('  Total:        %.1f mm\n', sum(rain_daily, 'omitnan'));

% --- Figure: 30-min rainfall ---
fig_num = fig_num + 1; figure(fig_num);
stem(tv_p2, dS_p * dt_sec / 1e3, 'filled', 'MarkerSize', 3, 'Color', [0.3 0.6 0.4]);
ylabel('mm / 30min'); title('Rainfall (30-min)'); grid on;

% --- Figure: Daily rainfall (standalone) ---
fig_num = fig_num + 1; figure(fig_num);
bar(days_rain, rain_daily, 'FaceColor', [0.2 0.5 0.7]);
ylabel('mm / day');
title(sprintf('Daily Rainfall (Total = %.1f mm)', sum(rain_daily,'omitnan')));
grid on;
ylim([0 max(rain_daily)*1.3]);   % 留出空间给数字标签
for i = 1:length(days_rain)
    text(days_rain(i), rain_daily(i), sprintf('%.1f', rain_daily(i)), ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
        'FontSize', 11, 'FontWeight', 'bold');
end

% --- Figure: Wind speed ---
fig_num = fig_num + 1; figure(fig_num);
scatter(tv(idx_period), dataOut.WS_ms_Avg(idx_period), 4, ...
    dataOut.WS_ms_WVc2(idx_period), 'filled');
colorbar; caxis([0 360]);
ylabel('WS (m/s)'); title('Wind Speed (color = direction)');
xlabel('Time'); grid on;

%% ===== Summary =====
fprintf('\n\n============ SUMMARY ============\n');
fprintf('%-30s  %10s\n', 'Metric', 'Value');
fprintf('-------------------------------------------\n');
fprintf('%-30s  %10.3f\n', 'EBC 30-min mean',      ebc30_mean);
fprintf('%-30s  %10.3f\n', 'EBC hourly mean',       mean(EBC_hr,'omitnan'));
fprintf('%-30s  %10.3f\n', 'EBC daily mean',        mean(EBC_day,'omitnan'));
fprintf('%-30s  %10.3f\n', 'Mauder C mean',         mean(C_daily,'omitnan'));
fprintf('%-30s  %10.3f\n', 'Scatter slope (day)',    p_day(1));
fprintf('%-30s  %10.3f\n', 'Scatter R² (day)',       R2_day);
fprintf('%-30s  %10.2f mm\n', 'Total Rainfall', ...
    sum(dataOut.Rain_mm_Tot(idx_period), 'omitnan'));
if ~isnan(R2_ngt)
    fprintf('%-30s  %10.3f\n', 'Scatter slope (night)', p_ngt(1));
    fprintf('%-30s  %10.3f\n', 'Scatter R² (night)',     R2_ngt);
end
if exist('R2_day_br','var') && ~isnan(R2_day_br)
    fprintf('%-30s  %10.3f\n', 'B vs Bσ R² (day)',  R2_day_br);
end
fprintf('===========================================\n');
%% ===== 验证 r_wT / r_wq =====
% 因为 B_flux = B_sigma * (r_wT / r_wq)
% 所以 r_wT / r_wq = B_flux / B_sigma

ratio_r = B_full(day_ok) ./ B_sigma(day_ok);
ratio_r(abs(ratio_r) > 5) = NaN;  % 去极端值

fprintf('=== r_wT / r_wq (daytime) ===\n');
fprintf('  median = %.3f\n', nanmedian(ratio_r));
fprintf('  mean   = %.3f\n', nanmean(ratio_r));
fprintf('  std    = %.3f\n', nanstd(ratio_r));
fprintf('  n      = %d\n', sum(~isnan(ratio_r)));

fig_num = fig_num + 1; figure(fig_num);
histogram(ratio_r, 30);
xline(nanmedian(ratio_r), 'r--', sprintf('median=%.2f', nanmedian(ratio_r)), 'LineWidth', 2);
xline(1, 'k--', '1:1', 'LineWidth', 1.5);
xlabel('r_{wT} / r_{wq}'); ylabel('Count');
title('Transport Similarity Ratio (Daytime)');
grid on;
%%
rho = 1.2;          % kg/m³, 大致值
Cp  = 1005;
lv  = 2.45e6;
eps = 0.622;

% r_wT 应该在 0.3~0.5 之间（对流条件下）
r_wT = h_br ./ (rho .* Cp .* w_sigma(valid_br) .* Tsig);

% r_wq
H2Oq = H2Osig .* 1e-3 .* eps;   % mmol/mol → kg/kg
r_wq = le_br ./ (rho .* lv .* w_sigma(valid_br) .* H2Oq);

fprintf('median r_wT = %.3f\n', nanmedian(r_wT(is_day_br)));
fprintf('median r_wq = %.3f\n', nanmedian(r_wq(is_day_br)));
%%
fig_num = fig_num + 1; figure(fig_num);
plot(tv_p, dataOut.VWC_Avg(idx_period), '-', 'Color', [0.2 0.5 0.3], 'LineWidth', 1);
ylabel('VWC (m^3/m^3)');
xlabel('Date');
title('Soil Moisture at 5 cm Depth (5TM)');
grid on;
%% =====================================================================
%  FAO-56 Penman-Monteith Reference ET (ETo) — 30-min Data
%  Purpose:
%    Calculate FAO-56 reference evapotranspiration (ETo) using Eq. 53
%    adjusted for 30-min data, then compare with LI-710 measured ET.
%
%  Output:
%    ETo_30min        [mm / 30 min]
%    ET_LI710_30min   [mm / 30 min]
%    Daily ETo and LI-710 ET comparison
% =====================================================================

fprintf('\n===== FAO-56 Penman-Monteith ETo: 30-min Calculation =====\n');

%% ----- User settings -----
dt_sec = 1800;                 % each record = 30 minutes
dt_hr  = dt_sec / 3600;        % 0.5 hour

z_m = 100;                     % station elevation [m], change if needed
wind_height_m = 2.0;           % RM Young wind measurement height [m], change if needed

use_storage_corrected_G = true; 
% true  = use G_surface if it already exists
% false = use average of 3 SHF plates only

%% ----- Make sure basic variables exist -----
if ~exist('tv', 'var')
    tv = datetime(dataOut.TimeVector, 'convertfrom', 'datenum');
end

if ~exist('idx_period', 'var')
    idx_period = true(size(tv));
end

if ~exist('fig_num', 'var')
    fig_num = 0;
end

tv = tv(:);
idx_period = idx_period(:);

%% ----- Extract required input variables -----

% Air temperature from LI-710 auxiliary output [deg C]
T_fao = dataOut.ta_l(:);

% Relative humidity from LI-710 auxiliary output [%]
RH_fao = dataOut.rh_l(:);
RH_fao(RH_fao < 0)   = NaN;
RH_fao(RH_fao > 100) = NaN;

% Wind speed from RM Young 05103 [m/s]
uz = dataOut.WS_ms_Avg(:);

% Convert wind speed to 2 m height if sensor is not exactly at 2 m
% FAO-56 wind profile equation:
% u2 = uz * 4.87 / ln(67.8*z - 5.42)
u2 = uz .* 4.87 ./ log(67.8 .* wind_height_m - 5.42);

% Net radiation [W/m2]
% Prefer logger-calculated Rn_Avg if available.
% Otherwise calculate from radiation components.
if isfield(dataOut, 'Rn_Avg')
    Rn_fao_Wm2 = dataOut.Rn_Avg(:);
else
    Rn_fao_Wm2 = (dataOut.SWin_Avg(:) - dataOut.SWout_Avg(:)) + ...
                 (dataOut.LWin_Avg(:) - dataOut.LWout_Avg(:));
end

% Soil heat flux [W/m2]
G_plate_fao = (dataOut.SHF_ch2_Avg(:) + ...
               dataOut.SHF_ch3_Avg(:) + ...
               dataOut.SHF_ch4_Avg(:)) ./ 3;

if use_storage_corrected_G && exist('G_surface', 'var')
    G_fao_Wm2 = G_surface(:);
    G_used_label = 'G_{surface}';
else
    G_fao_Wm2 = G_plate_fao;
    G_used_label = 'G_{plate avg}';
end

%% ----- LI-710 measured ET cleaning -----
% LI-710 measured ET [mm / 30 min]
% Important:
%   dataOut.et_l may contain missing/sentinel values such as 9999999.
%   These must be removed before totals or daily sums.

ET_LI710_raw = dataOut.et_l(:);

bad_ET = ET_LI710_raw < -0.2 | ET_LI710_raw > 5;

ET_LI710_30min = ET_LI710_raw;
ET_LI710_30min(bad_ET) = NaN;

% For water-loss totals, small negative ET values are set to zero.
% This is used only for total/daily sums.
% The scatter and time series still use ET_LI710_30min with small negatives kept.
ET_LI710_for_total = ET_LI710_30min;
ET_LI710_for_total(ET_LI710_for_total < 0) = 0;

fprintf('Removed bad LI-710 ET points: %d\n', sum(bad_ET & idx_period));

%% ----- Optional rain flag filtering -----
% If diag_int exists from your main script, remove LI-710 rain-flagged points.
% If not, this section has no effect.

if exist('diag_int', 'var')
    rain_flag_fao = logical(bitand(diag_int(:), 256));
else
    rain_flag_fao = false(size(tv));
end

%% ----- FAO-56 meteorological calculations -----

% Saturation vapour pressure e0(T) [kPa]
es_fao = 0.6108 .* exp((17.27 .* T_fao) ./ (T_fao + 237.3));

% Actual vapour pressure ea [kPa]
ea_fao = es_fao .* RH_fao ./ 100;

% Vapour pressure deficit [kPa]
VPD_fao = es_fao - ea_fao;
VPD_fao(VPD_fao < 0) = 0;

% Slope of saturation vapour pressure curve Delta [kPa/deg C]
Delta_fao = 4098 .* es_fao ./ (T_fao + 237.3).^2;

% Atmospheric pressure from elevation [kPa]
P_fao = 101.3 .* ((293 - 0.0065 .* z_m) ./ 293).^5.26;

% Psychrometric constant gamma [kPa/deg C]
gamma_fao = 0.000665 .* P_fao;

%% ----- Convert W/m2 radiation/heat flux to hourly MJ/m2/hour -----
% FAO Eq. 53 is an hourly equation.
% Rn and G must be in MJ m-2 hour-1.
% Since W/m2 = J s-1 m-2:
% MJ m-2 hour-1 = W/m2 * 3600 / 1e6

Rn_fao_MJ_h = Rn_fao_Wm2 .* 3600 ./ 1e6;
G_fao_MJ_h  = G_fao_Wm2  .* 3600 ./ 1e6;

%% ----- FAO-56 Eq. 53 hourly ETo -----
% ETo_hourly_raw is calculated as mm/hour.
% Then multiply by 0.5 to obtain mm/30min.

den_fao = Delta_fao + gamma_fao .* (1 + 0.34 .* u2);

ETo_hourly_raw = ...
    (0.408 .* Delta_fao .* (Rn_fao_MJ_h - G_fao_MJ_h) + ...
     gamma_fao .* (37 ./ (T_fao + 273)) .* u2 .* VPD_fao) ./ den_fao;

% Convert hourly rate to 30-min amount
ETo_30min_raw = ETo_hourly_raw .* dt_hr;

% For reference ET, negative values are usually set to zero.
ETo_30min = ETo_30min_raw;
ETo_30min(ETo_30min < 0) = 0;

%% ----- Basic filtering -----

valid_ETo = idx_period ...
    & ~isnan(ETo_30min) ...
    & ~isnan(ET_LI710_30min) ...
    & ~isnan(T_fao) ...
    & ~isnan(RH_fao) ...
    & ~isnan(u2) ...
    & ~isnan(Rn_fao_Wm2) ...
    & ~isnan(G_fao_Wm2) ...
    & T_fao > -30 & T_fao < 60 ...
    & u2 >= 0 & u2 < 50 ...
    & abs(ET_LI710_30min) < 5 ...
    & ~rain_flag_fao;

is_day_fao = valid_ETo & Rn_fao_Wm2 > 50;
is_all_fao = valid_ETo;

%% ----- Print summary -----

fprintf('Using G term: %s\n', G_used_label);
fprintf('Elevation used: %.1f m\n', z_m);
fprintf('Wind measurement height used: %.2f m\n', wind_height_m);
fprintf('Valid 30-min records: %d\n', sum(valid_ETo));
fprintf('Daytime records, Rn > 50 W/m2: %d\n', sum(is_day_fao));

fprintf('\n--- Total over selected period, cleaned ---\n');
fprintf('FAO-56 ETo total:     %.3f mm\n', sum(ETo_30min(is_all_fao), 'omitnan'));
fprintf('LI-710 ET total:      %.3f mm\n', sum(ET_LI710_for_total(is_all_fao), 'omitnan'));

fprintf('\n--- Daytime only, Rn > 50 W/m2, cleaned ---\n');
fprintf('FAO-56 ETo total:     %.3f mm\n', sum(ETo_30min(is_day_fao), 'omitnan'));
fprintf('LI-710 ET total:      %.3f mm\n', sum(ET_LI710_for_total(is_day_fao), 'omitnan'));

ratio_ET_ETo = ET_LI710_30min(is_day_fao) ./ ETo_30min(is_day_fao);
ratio_ET_ETo(ETo_30min(is_day_fao) <= 0.001) = NaN;
ratio_ET_ETo(abs(ratio_ET_ETo) > 10) = NaN;

fprintf('Median LI-710 ET / FAO ETo: %.3f\n', median(ratio_ET_ETo, 'omitnan'));
fprintf('Mean   LI-710 ET / FAO ETo: %.3f\n', mean(ratio_ET_ETo, 'omitnan'));

%% ----- Scatter regression: LI-710 ET vs FAO ETo -----

x = ETo_30min(is_day_fao);
y = ET_LI710_30min(is_day_fao);

ok_scatter = ~isnan(x) & ~isnan(y) & x >= 0 & y > -1 & y < 5;

if sum(ok_scatter) > 5
    p_ETo = polyfit(x(ok_scatter), y(ok_scatter), 1);
    R_ETo = corr(x(ok_scatter), y(ok_scatter), 'rows', 'complete');
    R2_ETo = R_ETo.^2;

    fprintf('\n--- Daytime regression: LI-710 ET vs FAO ETo ---\n');
    fprintf('ET_LI710 = %.3f * ETo + %.3f\n', p_ETo(1), p_ETo(2));
    fprintf('R^2 = %.3f\n', R2_ETo);
else
    p_ETo = [NaN NaN];
    R2_ETo = NaN;
    fprintf('\nNot enough valid points for ET vs ETo regression.\n');
end

%% ----- Figure 1: 30-min time series -----

fig_num = fig_num + 1; figure(fig_num);
plot(tv(is_all_fao), ETo_30min(is_all_fao), 'b-', 'LineWidth', 1.0); hold on;
plot(tv(is_all_fao), ET_LI710_30min(is_all_fao), 'r-', 'LineWidth', 0.8);
yline(0, 'k--');
ylabel('ET / ETo (mm 30min^{-1})');
xlabel('Time');
legend('FAO-56 ETo', 'LI-710 ET', 'Location', 'best');
title('30-min ET Comparison: FAO-56 ETo vs LI-710 ET, cleaned');
grid on;

%% ----- Figure 2: Daytime scatter -----

fig_num = fig_num + 1; figure(fig_num);
scatter(x(ok_scatter), y(ok_scatter), 14, 'filled', ...
    'MarkerFaceAlpha', 0.5);
hold on;

if any(ok_scatter)
    max_xy = max([x(ok_scatter); y(ok_scatter)], [], 'omitnan');
else
    max_xy = 1;
end

if isempty(max_xy) || isnan(max_xy) || max_xy <= 0
    max_xy = 1;
end

plot([0 max_xy], [0 max_xy], 'k--', 'LineWidth', 1.2);

if sum(ok_scatter) > 5
    xx = linspace(0, max_xy, 100);
    plot(xx, polyval(p_ETo, xx), 'r-', 'LineWidth', 1.5);
    title(sprintf('Daytime ET: LI-710 vs FAO-56 ETo, R^2 = %.3f', R2_ETo));
    legend('Data', '1:1', 'Fit', 'Location', 'northwest');
else
    title('Daytime ET: LI-710 vs FAO-56 ETo');
    legend('Data', '1:1', 'Location', 'northwest');
end

if any(ok_scatter)
    y_min_plot = min(-0.2, min(y(ok_scatter), [], 'omitnan'));
else
    y_min_plot = -0.2;
end

xlabel('FAO-56 ETo (mm 30min^{-1})');
ylabel('LI-710 ET (mm 30min^{-1})');
axis equal;
xlim([0 max_xy]);
ylim([y_min_plot max_xy]);
grid on;

%% ----- Figure 3: ET / ETo ratio time series -----

ratio_full = ET_LI710_30min ./ ETo_30min;
ratio_full(ETo_30min <= 0.001) = NaN;
ratio_full(abs(ratio_full) > 10) = NaN;

fig_num = fig_num + 1; figure(fig_num);
plot(tv(is_day_fao), ratio_full(is_day_fao), '.', 'MarkerSize', 8);
yline(1, 'k--', 'LineWidth', 1.2);
ylabel('LI-710 ET / FAO-56 ETo');
xlabel('Time');
title('30-min Ratio: LI-710 ET / FAO-56 ETo, Daytime Only');
grid on;

%% ----- Daily totals, cleaned and paired -----
% Use only records where both FAO ETo and LI-710 ET are valid.
% This avoids comparing full-day ETo against incomplete/bad LI-710 ET.

daily_mask = is_all_fao ...
    & ~isnan(ETo_30min) ...
    & ~isnan(ET_LI710_for_total);

tv_day_fao = dateshift(tv(daily_mask), 'start', 'day');
[grp_fao, days_fao] = findgroups(tv_day_fao);

ETo_daily = splitapply(@(x) sum(x, 'omitnan'), ...
    ETo_30min(daily_mask), grp_fao);

ET_daily = splitapply(@(x) sum(x, 'omitnan'), ...
    ET_LI710_for_total(daily_mask), grp_fao);

daily_ratio = ET_daily ./ ETo_daily;
daily_ratio(ETo_daily <= 0.001) = NaN;

fprintf('\n--- Daily totals, cleaned and paired ---\n');
fprintf('%-12s %12s %12s %12s\n', 'Date', 'ETo_FAO', 'ET_LI710', 'ET/ETo');
fprintf('%s\n', repmat('-', 1, 54));
for i = 1:length(days_fao)
    fprintf('%-12s %12.3f %12.3f %12.3f\n', ...
        datestr(days_fao(i), 'yyyy-mm-dd'), ...
        ETo_daily(i), ET_daily(i), daily_ratio(i));
end

fig_num = fig_num + 1; figure(fig_num);
bar(days_fao, [ETo_daily, ET_daily]);
ylabel('Daily total (mm/day)');
xlabel('Date');
legend('FAO-56 ETo', 'LI-710 ET', 'Location', 'best');
title('Daily ET Comparison: FAO-56 ETo vs LI-710 ET, cleaned and paired');
grid on;

%% ----- Optional: show removed bad ET values -----

bad_ET_period = bad_ET & idx_period;

if any(bad_ET_period)
    fprintf('\n--- Removed bad LI-710 ET values ---\n');
    bad_table = table(tv(bad_ET_period), ET_LI710_raw(bad_ET_period), ...
        'VariableNames', {'Time', 'ET_LI710_raw'});
    disp(bad_table);
end

%% ----- Save variables into workspace -----
% Main variables generated by this section:
%   ETo_30min
%   ETo_30min_raw
%   ETo_hourly_raw
%   ET_LI710_30min
%   ET_LI710_for_total
%   ratio_full
%   ETo_daily
%   ET_daily
%   daily_ratio

fprintf('\n===== FAO-56 ETo section complete =====\n');
%% Inverted PM: back-calculate rs
cp_rs = 1013;              % J/(kg·K)
Rd_rs = 287.058;           % J/(kg·K)
Ta_K_rs = Ta + 273.15;     % K   (Ta = dataOut.ta_l, Section 2)

% Air density — use LI-710 measured pressure
PA_rs = dataOut.pa_l(:);                          % kPa
rho_a_rs = (PA_rs .* 1000) ./ (Rd_rs .* Ta_K_rs);  % kg/m³

% Saturation VP and slope
es_rs = 0.6108 .* exp(17.27 .* Ta ./ (Ta + 237.3));
Delta_rs = 4098 .* es_rs ./ (Ta + 237.3).^2;     % kPa/°C
gamma_rs = 0.000665 .* PA_rs;                     % kPa/°C

% VPD from LI-710
VPD_rs = dataOut.vpd_l(:);                        % kPa

% Aerodynamic resistance
ra_rs = 208 ./ u2;                                % s/m  (u2 from FAO section)

% Inverted PM
rs = ra_rs .* ( (Delta_rs .* (Rnet - G_surface) + rho_a_rs .* cp_rs .* VPD_rs ./ ra_rs) ...
    ./ (gamma_rs .* LE) - Delta_rs ./ gamma_rs - 1 );

% Filter: daytime, positive LE, physical range
valid_rs = Rnet > 50 & LE > 20;
rs(~valid_rs) = NaN;
rs(rs < 0 | rs > 2000) = NaN;
%% rs time series
fig_num = fig_num + 1; figure(fig_num);
plot(tv(idx_period), rs(idx_period), '.', 'MarkerSize', 6, 'Color', [0.2 0.5 0.3]);
yline(70, 'r--', 'FAO r_s = 70 s/m', 'LineWidth', 1.5);
ylabel('r_s (s/m)'); xlabel('Time');
title('Back-calculated Surface Resistance (Inverted PM, daytime)');
ylim([0 500]); grid on;

%% rs diurnal composite
hod_rs = hour(tv) + minute(tv)/60;
hod_edges_rs = 0:0.5:24;
hod_ctr_rs   = 0.25:0.5:23.75;

rs_med = NaN(size(hod_ctr_rs));
rs_q25 = NaN(size(hod_ctr_rs));
rs_q75 = NaN(size(hod_ctr_rs));

for i = 1:length(hod_ctr_rs)
    mask = idx_period & hod_rs >= hod_edges_rs(i) & hod_rs < hod_edges_rs(i+1) & ~isnan(rs);
    if sum(mask) >= 3
        vals = rs(mask);
        rs_med(i) = median(vals, 'omitnan');
        rs_q25(i) = prctile(vals, 25);
        rs_q75(i) = prctile(vals, 75);
    end
end

fig_num = fig_num + 1; figure(fig_num);
fill([hod_ctr_rs, fliplr(hod_ctr_rs)], ...
     [rs_q25, fliplr(rs_q75)], ...
     [0.7 0.9 0.7], 'EdgeColor', 'none', 'FaceAlpha', 0.5); hold on;
plot(hod_ctr_rs, rs_med, 'k-', 'LineWidth', 2);
yline(70, 'r--', 'FAO r_s = 70 s/m', 'LineWidth', 1.5);
ylabel('r_s (s/m)'); xlabel('Hour of Day (LST)');
title('Diurnal Composite: Surface Resistance');
xlim([6 20]); ylim([0 500]);
xticks(6:2:20); grid on;
legend('IQR (25–75%)', 'Median', 'FAO = 70', 'Location', 'north');
%% =====================================================================
%  Inverted Penman-Monteith: Back-calculate Surface Resistance (rs)
%  Three methods: Raw LE, BR-corrected LE, Mauder C-factor LE
% =====================================================================

%% ----- 1. Common Parameters -----
cp_rs  = 1013;                                       % J/(kg·K)
Rd_rs  = 287.058;                                    % J/(kg·K)
Ta_K_rs = Ta + 273.15;                               % K
PA_rs  = dataOut.pa_l(:);                            % kPa
rho_a_rs = (PA_rs .* 1000) ./ (Rd_rs .* Ta_K_rs);   % kg/m³

es_rs    = 0.6108 .* exp(17.27 .* Ta ./ (Ta + 237.3));
Delta_rs = 4098 .* es_rs ./ (Ta + 237.3).^2;        % kPa/°C
gamma_rs = 0.000665 .* PA_rs;                        % kPa/°C
VPD_rs   = dataOut.vpd_l(:);                         % kPa
ra_rs    = 208 ./ u2;                                % s/m
AE_rs    = Rnet - G_surface;                         % W/m²
hod_all  = hour(tv) + minute(tv)/60;

% Inverted PM formula (common to all methods)
calc_rs = @(LE_in) ra_rs .* ( ...
    (Delta_rs .* AE_rs + rho_a_rs .* cp_rs .* VPD_rs ./ ra_rs) ...
    ./ (gamma_rs .* LE_in) - Delta_rs ./ gamma_rs - 1 );

%% ----- 2. Three Methods -----

% Method 1: Raw EC LE
rs_raw = calc_rs(LE);
rs_raw(~(idx_period & Rnet > 50 & LE > 20) | rs_raw < 0 | rs_raw > 2000) = NaN;

% Method 2: BR-corrected LE
B_rs   = H ./ LE;
LE_br  = AE_rs ./ (1 + B_rs);
bad_br = abs(B_rs + 1) < 0.5 | LE_br > 1000 | LE_br < 0;
LE_br(bad_br) = NaN;
rs_br = calc_rs(LE_br);
rs_br(~(idx_period & Rnet > 50 & LE_br > 20) | rs_br < 0 | rs_br > 2000) = NaN;

% Method 3: Mauder C-factor corrected LE
tv_day_m_rs = dateshift(tv, 'start', 'day');
LE_mauder = NaN(size(LE));
for i = 1:length(days_m)
    if ~isnan(C_daily(i)) && C_daily(i) > 0.1
        LE_mauder(tv_day_m_rs == days_m(i)) = LE(tv_day_m_rs == days_m(i)) ./ C_daily(i);
    end
end
rs_mauder = calc_rs(LE_mauder);
rs_mauder(~(idx_period & Rnet > 50 & LE_mauder > 20) | rs_mauder < 0 | rs_mauder > 2000) = NaN;

% EBC ratio (for filtering)
EBC_30min = (LE + H) ./ AE_rs;

%% ----- 3. Figure: Time Series (3 methods) -----
fig_num = fig_num + 1; figure(fig_num);
plot(tv(idx_period), rs_raw(idx_period),    '.', 'MarkerSize', 6, 'Color', [0.7 0.2 0.2]); hold on;
plot(tv(idx_period), rs_br(idx_period),     '.', 'MarkerSize', 6, 'Color', [0.2 0.6 0.2]);
plot(tv(idx_period), rs_mauder(idx_period), '.', 'MarkerSize', 6, 'Color', [0.2 0.2 0.7]);
yline(70, 'r--', 'FAO = 70', 'LineWidth', 1.5);
yline(50, 'b--', 'ASCE = 50', 'LineWidth', 1.5);
ylabel('r_s (s/m)'); xlabel('Time');
title('Surface Resistance: Three Correction Methods');
ylim([0 500]); grid on;
legend('Raw LE', 'BR-corrected', 'Mauder C-factor', 'FAO = 70', 'ASCE = 50', 'Location', 'best');

%% ----- 4. Figure: Diurnal Composite (3 methods, median + IQR) -----
hod_edges = 0:0.5:24;
hod_ctr   = 0.25:0.5:23.75;
n_bins    = length(hod_ctr);

rs_all = {rs_raw, rs_br, rs_mauder};
rs_med = NaN(3, n_bins);
rs_q25 = NaN(3, n_bins);
rs_q75 = NaN(3, n_bins);

for i = 1:n_bins
    mask_t = idx_period & hod_all >= hod_edges(i) & hod_all < hod_edges(i+1);
    for m = 1:3
        v = rs_all{m}(mask_t);
        v = v(~isnan(v));
        if length(v) >= 3
            rs_med(m,i) = median(v);
            rs_q25(m,i) = prctile(v, 25);
            rs_q75(m,i) = prctile(v, 75);
        end
    end
end

colors_3 = [0.7 0.2 0.2; 0.2 0.6 0.2; 0.2 0.2 0.7];
labels_3 = {'Raw LE', 'BR-corrected', 'Mauder C-factor'};

fig_num = fig_num + 1; figure(fig_num);
hold on;
for m = 1:3
    fill([hod_ctr, fliplr(hod_ctr)], [rs_q25(m,:), fliplr(rs_q75(m,:))], ...
        colors_3(m,:), 'EdgeColor', 'none', 'FaceAlpha', 0.15);
    plot(hod_ctr, rs_med(m,:), '-', 'Color', colors_3(m,:), 'LineWidth', 2, ...
        'DisplayName', labels_3{m});
end
yline(70, 'r--', 'FAO = 70', 'LineWidth', 1.5);
yline(50, 'b--', 'ASCE = 50', 'LineWidth', 1.5);
ylabel('r_s (s/m)'); xlabel('Hour of Day (LST)');
title('Diurnal Composite: Surface Resistance');
xlim([6 20]); ylim([0 400]); xticks(6:2:20); grid on;
legend('Location', 'north');

%% ----- 5. Figure: Single-Day Diagnostic -----
target_day = datetime(2026, 7, 8);

mask_day = idx_period & dateshift(tv, 'start', 'day') == target_day ...
    & Rnet > 50 & (~isnan(rs_raw) | ~isnan(rs_br));
hod_d    = hod_all(mask_day);
idx_day  = find(mask_day);

% Print table
fprintf('\n===== rs Diagnostic: %s =====\n', datestr(target_day));
fprintf('%-6s %6s %6s %7s %7s %6s %6s %5s %7s %7s\n', ...
    'Hour', 'Rn', 'G', 'LE_raw', 'LE_br', 'H', 'VPD', 'EBC', 'rs_raw', 'rs_br');
fprintf('%s\n', repmat('-', 1, 75));
for i = 1:length(idx_day)
    k = idx_day(i);
    fprintf('%5.1f %6.0f %6.0f %7.1f %7.1f %6.1f %6.2f %5.2f %7.1f %7.1f\n', ...
        hod_all(k), Rnet(k), G_surface(k), LE(k), LE_br(k), H(k), ...
        VPD_rs(k), EBC_30min(k), rs_raw(k), rs_br(k));
end

fig_num = fig_num + 1; figure(fig_num);
subplot(2,1,1)
plot(hod_d, LE(mask_day),  'b.-', 'LineWidth', 1.2, 'MarkerSize', 12); hold on;
plot(hod_d, LE_br(mask_day), 'r.-', 'LineWidth', 1.2, 'MarkerSize', 12);
plot(hod_d, AE_rs(mask_day), 'k--', 'LineWidth', 1);
ylabel('W/m²'); grid on;
legend('LE_{raw}', 'LE_{BR}', 'Rn−G', 'Location', 'best');
title(sprintf('Energy Terms on %s', datestr(target_day)));

subplot(2,1,2)
plot(hod_d, rs_raw(mask_day),    'r.-', 'LineWidth', 1.5, 'MarkerSize', 12); hold on;
plot(hod_d, rs_br(mask_day),     'g.-', 'LineWidth', 1.5, 'MarkerSize', 12);
plot(hod_d, rs_mauder(mask_day), 'b.-', 'LineWidth', 1.5, 'MarkerSize', 12);
yline(70, 'r--', 'FAO = 70', 'LineWidth', 1.5);
yline(50, 'b--', 'ASCE = 50', 'LineWidth', 1.5);
ylabel('r_s (s/m)'); xlabel('Hour of Day');
title('Surface Resistance'); ylim([0 400]); grid on;
legend('Raw LE', 'BR-corrected', 'Mauder C-factor', 'FAO = 70', 'ASCE = 50', 'Location', 'best');
sgtitle(sprintf('Single-Day Diagnostic: %s', datestr(target_day)));

%% ----- 6. Midday + EBC-filtered Summary -----
midday_ebc = idx_period & hod_all >= 11 & hod_all <= 14 ...
    & EBC_30min > 0.7 & EBC_30min < 1.3;

fprintf('\n===== Midday (11-14h) + EBC > 0.7 Summary =====\n');
fprintf('Total valid points: %d\n', sum(midday_ebc & ~isnan(rs_raw)));
fprintf('\n%-18s %8s %8s %8s\n', 'Method', 'Mean', 'Median', 'Std');
fprintf('%s\n', repmat('-', 1, 46));
for m = 1:3
    rs_m = rs_all{m}(midday_ebc);
    rs_m = rs_m(~isnan(rs_m));
    fprintf('%-18s %8.1f %8.1f %8.1f   (n=%d)\n', ...
        labels_3{m}, mean(rs_m), median(rs_m), std(rs_m), length(rs_m));
end
fprintf('FAO-56 daily ref:     70 s/m\n');
fprintf('ASCE hourly daytime:  50 s/m\n');
%% Midday EBC-filtered rs distribution
fig_num = fig_num + 1; figure(fig_num);
rs_midday = rs_raw(midday_ebc);
rs_midday = rs_midday(~isnan(rs_midday));
histogram(rs_midday, 20, 'FaceColor', [0.2 0.5 0.7]);
xline(median(rs_midday), 'r-', sprintf('Median = %.1f', median(rs_midday)), 'LineWidth', 2);
xline(70, 'r--', 'FAO = 70', 'LineWidth', 1.5);
xline(50, 'b--', 'ASCE = 50', 'LineWidth', 1.5);
xlabel('r_s (s/m)'); ylabel('Count');
title(sprintf('Midday r_s Distribution (EBC > 0.7, n = %d)', length(rs_midday)));
grid on;
%% =====================================================================
%  Energy Balance Residual Method: LE_res = Rn - G - H
%  Following Andy's suggestion: use reliable H measurement as anchor,
%  force energy balance closure, assign all residual to LE.
% =====================================================================

fprintf('\n===== Energy Balance Residual LE =====\n');

%% ----- 1. Calculate LE_residual -----
LE_res = Rnet - G_surface - H;

% Filter: same criteria as raw LE
LE_res_clean = LE_res;
LE_res_clean(~idx_period) = NaN;
LE_res_clean(abs(H) > 1000 | abs(Rnet) > 1500) = NaN;
LE_res_clean(logical(bitand(diag_int, 256))) = NaN;   % rain

% Raw LE for comparison (same filtering)
LE_raw_clean = LE;
LE_raw_clean(~idx_period) = NaN;
LE_raw_clean(abs(LE) > 1500 | abs(H) > 1000) = NaN;
LE_raw_clean(logical(bitand(diag_int, 256))) = NaN;

% Convert to ET [mm/30min]
ET_res = LE_res_clean .* dt_sec ./ lambda_T;
ET_res(ET_res < -0.5 | ET_res > 5) = NaN;

%% ----- 2. Summary Statistics -----
day_mask_res = idx_period & Rnet > 50 & ~isnan(LE_res_clean) & ~isnan(LE_raw_clean);

fprintf('Daytime (Rn > 50) valid points: %d\n', sum(day_mask_res));
fprintf('Mean LE_raw:      %.1f W/m²\n', mean(LE_raw_clean(day_mask_res), 'omitnan'));
fprintf('Mean LE_residual: %.1f W/m²\n', mean(LE_res_clean(day_mask_res), 'omitnan'));
fprintf('Mean difference:  %.1f W/m²  (residual - raw)\n', ...
    mean(LE_res_clean(day_mask_res) - LE_raw_clean(day_mask_res), 'omitnan'));

%% ----- 3. Figure: Time Series Comparison -----
fig_num = fig_num + 1; figure(fig_num);
subplot(2,1,1)
plot(tv(idx_period), LE_raw_clean(idx_period), 'b-', 'LineWidth', 0.8); hold on;
plot(tv(idx_period), LE_res_clean(idx_period), 'r-', 'LineWidth', 0.8);
yline(0, 'k--');
ylabel('W m^{-2}'); grid on;
legend('LE_{EC} (raw)', 'LE_{residual} = Rn−G−H', 'Location', 'best');
title('LE: Raw EC vs Energy Balance Residual');

subplot(2,1,2)
plot(tv(idx_period), LE_res_clean(idx_period) - LE_raw_clean(idx_period), ...
    '.-', 'MarkerSize', 4, 'Color', [0.5 0.2 0.6]);
yline(0, 'k--');
ylabel('\DeltaLE (W m^{-2})'); xlabel('Time'); grid on;
title('LE_{residual} − LE_{EC}');
sgtitle('Energy Balance Residual Method');

%% ----- 4. Figure: Daytime Scatter -----
fig_num = fig_num + 1; figure(fig_num);
x_res = LE_raw_clean(day_mask_res);
y_res = LE_res_clean(day_mask_res);
ok_res = ~isnan(x_res) & ~isnan(y_res);

scatter(x_res(ok_res), y_res(ok_res), 10, 'filled', 'MarkerFaceAlpha', 0.4);
hold on;
lims_res = [min([x_res(ok_res); y_res(ok_res)]), max([x_res(ok_res); y_res(ok_res)])];
plot(lims_res, lims_res, 'k--', 'LineWidth', 1.2);

if sum(ok_res) > 5
    p_res = polyfit(x_res(ok_res), y_res(ok_res), 1);
    R2_res = corr(x_res(ok_res), y_res(ok_res))^2;
    plot(lims_res, polyval(p_res, lims_res), 'r-', 'LineWidth', 1.5);
    title(sprintf('Daytime: LE_{residual} vs LE_{EC}\ny=%.3fx%+.1f, R^2=%.3f (n=%d)', ...
        p_res(1), p_res(2), R2_res, sum(ok_res)));
    legend('Data', '1:1', 'Fit', 'Location', 'northwest');
else
    title('Daytime: LE_{residual} vs LE_{EC}');
end
xlabel('LE_{EC} (W m^{-2})'); ylabel('LE_{residual} (W m^{-2})');
axis equal; grid on;

%% ----- 5. Figure: Diurnal Composite (3 LE methods) -----
fig_num = fig_num + 1; figure(fig_num);

LE_res_diurn = NaN(size(hod_ctr));
LE_raw_diurn = NaN(size(hod_ctr));
LE_br_diurn  = NaN(size(hod_ctr));

for i = 1:length(hod_ctr)
    mask = idx_period & hod_all >= hod_edges(i) & hod_all < hod_edges(i+1) & Rnet > 50;
    LE_raw_diurn(i) = mean(LE_raw_clean(mask), 'omitnan');
    LE_res_diurn(i) = mean(LE_res_clean(mask), 'omitnan');
    % BR-corrected LE (recompute here to match same mask)
    B_tmp = H(mask) ./ LE(mask);
    LE_br_tmp = (Rnet(mask) - G_surface(mask)) ./ (1 + B_tmp);
    LE_br_tmp(abs(B_tmp + 1) < 0.5 | LE_br_tmp > 1000 | LE_br_tmp < 0) = NaN;
    LE_br_diurn(i) = mean(LE_br_tmp, 'omitnan');
end

plot(hod_ctr, LE_raw_diurn, 'b-', 'LineWidth', 2, 'DisplayName', 'LE_{EC} (raw)'); hold on;
plot(hod_ctr, LE_res_diurn, 'r-', 'LineWidth', 2, 'DisplayName', 'LE_{residual} = Rn−G−H');
plot(hod_ctr, LE_br_diurn,  'g-', 'LineWidth', 2, 'DisplayName', 'LE_{BR corrected}');
yline(0, 'k--', 'HandleVisibility', 'off');
ylabel('LE (W m^{-2})'); xlabel('Hour of Day (LST)');
title('Diurnal Composite: Three LE Estimates (Daytime, Rn > 50)');
xlim([6 20]); xticks(6:2:20); grid on;
legend('Location', 'best');

%% ----- 6. Figure: Diurnal ΔLE -----
fig_num = fig_num + 1; figure(fig_num);
plot(hod_ctr, LE_res_diurn - LE_raw_diurn, 'r.-', 'LineWidth', 1.5, 'MarkerSize', 12, ...
    'DisplayName', 'Residual − Raw'); hold on;
plot(hod_ctr, LE_br_diurn - LE_raw_diurn, 'g.-', 'LineWidth', 1.5, 'MarkerSize', 12, ...
    'DisplayName', 'BR corr − Raw');
yline(0, 'k--', 'HandleVisibility', 'off');
ylabel('\DeltaLE (W m^{-2})'); xlabel('Hour of Day (LST)');
title('Diurnal: LE Correction Magnitude');
xlim([6 20]); xticks(6:2:20); grid on;
legend('Location', 'best');

%% ----- 7. Daily ET Comparison -----
ET_res_for_daily = ET_res;
ET_res_for_daily(ET_res_for_daily < 0) = 0;

daily_res_mask = idx_period & ~isnan(ET_res_for_daily) & ~isnan(ET_LI710_for_total) & ~isnan(ETo_30min);
tv_day_res = dateshift(tv(daily_res_mask), 'start', 'day');
[grp_res, days_res] = findgroups(tv_day_res);

ET_res_daily  = splitapply(@(x) sum(x,'omitnan'), ET_res_for_daily(daily_res_mask), grp_res);
ET_raw_daily  = splitapply(@(x) sum(x,'omitnan'), ET_LI710_for_total(daily_res_mask), grp_res);
ETo_res_daily = splitapply(@(x) sum(x,'omitnan'), ETo_30min(daily_res_mask), grp_res);

fprintf('\n--- Daily ET: Raw vs Residual vs FAO ETo ---\n');
fprintf('%-12s %10s %10s %10s %10s %10s\n', ...
    'Date', 'ET_raw', 'ET_res', 'ETo_FAO', 'raw/ETo', 'res/ETo');
fprintf('%s\n', repmat('-', 1, 66));
for i = 1:length(days_res)
    fprintf('%-12s %10.2f %10.2f %10.2f %10.3f %10.3f\n', ...
        datestr(days_res(i), 'yyyy-mm-dd'), ...
        ET_raw_daily(i), ET_res_daily(i), ETo_res_daily(i), ...
        ET_raw_daily(i) / ETo_res_daily(i), ...
        ET_res_daily(i) / ETo_res_daily(i));
end

fig_num = fig_num + 1; figure(fig_num);
bar(days_res, [ET_raw_daily, ET_res_daily, ETo_res_daily]);
ylabel('Daily ET (mm/day)'); xlabel('Date');
legend('ET_{EC} (raw)', 'ET_{residual}', 'ETo_{FAO}', 'Location', 'best');
title('Daily ET: Three Estimates');
grid on;

%% ----- 8. rs from Residual LE -----
rs_res = calc_rs(LE_res_clean);
rs_res(~(idx_period & Rnet > 50 & LE_res_clean > 20) | rs_res < 0 | rs_res > 2000) = NaN;

fig_num = fig_num + 1; figure(fig_num);
plot(tv(idx_period), rs_raw(idx_period),   '.', 'MarkerSize', 6, 'Color', [0.7 0.2 0.2]); hold on;
plot(tv(idx_period), rs_res(idx_period),   '.', 'MarkerSize', 6, 'Color', [0.2 0.2 0.7]);
yline(70, 'r--', 'FAO = 70', 'LineWidth', 1.5);
yline(50, 'b--', 'ASCE = 50', 'LineWidth', 1.5);
ylabel('r_s (s/m)'); xlabel('Time');
title('Surface Resistance: Raw LE vs Residual LE');
ylim([0 500]); grid on;
legend('r_s (raw LE)', 'r_s (residual LE)', 'FAO = 70', 'ASCE = 50', 'Location', 'best');

% Midday + EBC filter
midday_res = idx_period & hod_all >= 11 & hod_all <= 14 ...
    & EBC_30min > 0.7 & EBC_30min < 1.3;
rs_res_mid = rs_res(midday_res);
rs_res_mid = rs_res_mid(~isnan(rs_res_mid));

fprintf('\n===== Midday rs from Residual LE =====\n');
fprintf('  Mean:   %.1f s/m\n', mean(rs_res_mid));
fprintf('  Median: %.1f s/m\n', median(rs_res_mid));
fprintf('  Std:    %.1f s/m   (n=%d)\n', std(rs_res_mid), length(rs_res_mid));

fprintf('\n===== Energy Balance Residual Section Complete =====\n');
path_cerf1 = '\\annex001.landfood.ubc.ca\Database\2026\CERF1\Met';
tv_cerf1 = read_bor(fullfile(path_cerf1, 'TimeVector'), 8);
batt_cerf1 = read_bor(fullfile(path_cerf1, 'BattV_Avg'));

t_cerf1 = datetime(tv_cerf1, 'ConvertFrom', 'datenum');
mask_batt = t_cerf1 >= datetime(2026,6,23) & t_cerf1 <= datetime(2026,7,30);

figure;
plot(t_cerf1(mask_batt), batt_cerf1(mask_batt), 'b-', 'LineWidth', 0.8);
ylabel('Battery Voltage (V)');
title('CERF1 Battery Voltage');
yline(12, 'r--', '12V threshold');
grid on;
