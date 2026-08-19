%% compare_710_7200_ebc.m
%  LI-710 (CERF2) vs LI-7200 (AB1) — extended with:
%    Part A: Bowen ratio comparison
%    Part B: EBC correction (BR method) — raw vs corrected
%    Part C: Daily EBC diagnostic plots (like single-day energy balance)
%
%  Requires: Biomet.net library on MATLAB path
%  Rn and G come from AB1/Met (shared site)

clear; clc; close all;

%% ===== Path setup =====
path_710  = '\\annex001.landfood.ubc.ca\Database\2026\CERF2\Met';
path_7200 = '\\annex001.landfood.ubc.ca\Database\2026\AB1\Met';
path_flux = '\\annex001.landfood.ubc.ca\Database\2026\AB1\Flux';

%% ===== Time range =====
t_start = datetime(2026, 7, 22);
t_end   = datetime(2026, 8, 17);

%% ===== Read time vectors =====
tv_710  = read_bor(fullfile(path_710,  'TimeVector'), 8);
tv_7200 = read_bor(fullfile(path_7200, 'TimeVector'), 8);
tv_flux = read_bor(fullfile(path_flux, 'TimeVector'), 8);

t_710  = datetime(tv_710,  'ConvertFrom', 'datenum');
t_7200 = datetime(tv_7200, 'ConvertFrom', 'datenum');
t_flux = datetime(tv_flux, 'ConvertFrom', 'datenum');

%% ===== Read LI-710 data (CERF2/Met) =====
ta_710  = read_bor(fullfile(path_710, 'ta_l'));
rh_710  = read_bor(fullfile(path_710, 'rh_l'));
pa_710  = read_bor(fullfile(path_710, 'pa_l'));
vpd_710 = read_bor(fullfile(path_710, 'vpd_l'));
le_710  = read_bor(fullfile(path_710, 'le_l'));
h_710   = read_bor(fullfile(path_710, 'h_l'));
et_710  = read_bor(fullfile(path_710, 'et_l'));

%% ===== Read LI-7200 data (AB1/Met + AB1/Flux) =====
ta_7200  = read_bor(fullfile(path_7200, 'T_air'));
rh_7200  = read_bor(fullfile(path_7200, 'RH_air'));
le_7200  = read_bor(fullfile(path_flux, 'LE'));
h_7200   = read_bor(fullfile(path_flux, 'H'));
et_7200  = read_bor(fullfile(path_flux, 'ET'));

%% ===== Read Rn and G from AB1/Met (shared site) =====
rn_ab1  = read_bor(fullfile(path_7200, 'Rn'));
shf1    = read_bor(fullfile(path_7200, 'SHF_1'));
shf2    = read_bor(fullfile(path_7200, 'SHF_2'));
shf3    = read_bor(fullfile(path_7200, 'SHF_3'));
shf4    = read_bor(fullfile(path_7200, 'SHF_4'));
shf5    = read_bor(fullfile(path_7200, 'SHF_5'));
g_ab1   = nanmean([shf1, shf2, shf3, shf4, shf5], 2);

%% ===== Round timestamps to nearest 30 min =====
tv_710_round  = round(tv_710  * 48) / 48;
tv_7200_round = round(tv_7200 * 48) / 48;
tv_flux_round = round(tv_flux * 48) / 48;

%% ===== Three-way alignment (710 ∩ 7200 ∩ flux) =====
% This ensures Rn, G, H, LE from all sources share the same timestamps
tv_common = intersect(intersect(tv_710_round, tv_7200_round), tv_flux_round);
[~, idx_c710]  = ismember(tv_common, tv_710_round);
[~, idx_c7200] = ismember(tv_common, tv_7200_round);
[~, idx_cflux] = ismember(tv_common, tv_flux_round);

t_common = datetime(tv_common, 'ConvertFrom', 'datenum');

% Extract aligned data
h_710_a   = h_710(idx_c710);     le_710_a  = le_710(idx_c710);
et_710_a  = et_710(idx_c710);    ta_710_a  = ta_710(idx_c710);
rh_710_a  = rh_710(idx_c710);

h_7200_a  = h_7200(idx_cflux);   le_7200_a = le_7200(idx_cflux);
et_7200_a = et_7200(idx_cflux);  ta_7200_a = ta_7200(idx_c7200);
rh_7200_a = rh_7200(idx_c7200);

rn_a = rn_ab1(idx_c7200);
g_a  = g_ab1(idx_c7200);

fprintf('Three-way overlap: %s — %s (%d points)\n', ...
    string(t_common(1)), string(t_common(end)), length(t_common));

%% ===== Filter to time range =====
mask = t_common >= t_start & t_common <= t_end;
t_c = t_common(mask);

h_710_c   = h_710_a(mask);    le_710_c  = le_710_a(mask);   et_710_c = et_710_a(mask);
h_7200_c  = h_7200_a(mask);   le_7200_c = le_7200_a(mask);  et_7200_c = et_7200_a(mask);
ta_710_c  = ta_710_a(mask);   rh_710_c  = rh_710_a(mask);
ta_7200_c = ta_7200_a(mask);  rh_7200_c = rh_7200_a(mask);
rn_c = rn_a(mask);             g_c = g_a(mask);

fprintf('After date filter: %s — %s (%d points)\n', ...
    string(t_c(1)), string(t_c(end)), length(t_c));

%% ===== QC =====
% LI-710 warmup sentinels
le_710_c(abs(le_710_c) > 99990) = NaN;
h_710_c(abs(h_710_c) > 99990)   = NaN;
et_710_c(abs(et_710_c) > 99990) = NaN;
ta_710_c(ta_710_c > 99990) = NaN;
rh_710_c(rh_710_c > 99990) = NaN;
ta_7200_c(ta_7200_c > 99990) = NaN;
rh_7200_c(rh_7200_c > 99990) = NaN;

% Physical range
ta_710_c(ta_710_c < -50 | ta_710_c > 60) = NaN;
ta_7200_c(ta_7200_c < -50 | ta_7200_c > 60) = NaN;
rh_710_c(rh_710_c < 0 | rh_710_c > 110) = NaN;
rh_7200_c(rh_7200_c < 0 | rh_7200_c > 110) = NaN;
le_710_c(abs(le_710_c) > 1000) = NaN;
le_7200_c(abs(le_7200_c) > 1000) = NaN;
h_710_c(abs(h_710_c) > 1000) = NaN;
h_7200_c(abs(h_7200_c) > 1000) = NaN;
rn_c(abs(rn_c) > 1500) = NaN;
g_c(abs(g_c) > 500) = NaN;

% Available energy
A_c = rn_c - g_c;

%% ========================================================
%%  PART A: Bowen Ratio Comparison
%% ========================================================

br_710  = h_710_c  ./ le_710_c;
br_7200 = h_7200_c ./ le_7200_c;

% Filter: exclude |BR| > 5 and small LE (denominator noise)
bad_br = abs(br_710) > 5 | abs(br_7200) > 5 | ...
         abs(le_710_c) < 10 | abs(le_7200_c) < 10;
br_710(bad_br)  = NaN;
br_7200(bad_br) = NaN;

% --- Fig 1: BR time series ---
figure('Position', [50 50 1400 500], 'Name', 'Bowen Ratio Comparison');
plot(t_c, br_710, 'b.', 'LineWidth', 0.8); hold on;
plot(t_c, br_7200, 'r.', 'LineWidth', 0.8);
yline(0, 'k--');
ylabel('Bowen Ratio (H/LE)');
legend('LI-710', 'LI-7200', 'Location', 'best');
title('Bowen Ratio: LI-710 vs LI-7200');
ylim([-1 3]);
grid on;

% --- Fig 2: BR scatter ---
figure('Position', [50 50 600 550], 'Name', 'Bowen Ratio 1:1');
valid = ~isnan(br_710) & ~isnan(br_7200);
scatter(br_7200(valid), br_710(valid), 10, 'b', 'filled', 'MarkerFaceAlpha', 0.3);
hold on;
lims = [min([br_7200(valid); br_710(valid)]), max([br_7200(valid); br_710(valid)])];
plot(lims, lims, 'r-', 'LineWidth', 1.5);
p = polyfit(br_7200(valid), br_710(valid), 1);
r2 = 1 - sum((br_710(valid) - polyval(p, br_7200(valid))).^2) / ...
         sum((br_710(valid) - nanmean(br_710(valid))).^2);
plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
xlabel('LI-7200 BR'); ylabel('LI-710 BR');
title(sprintf('BR: y=%.3fx%+.3f, R^2=%.4f', p(1), p(2), r2));
axis equal; grid on;
legend('Data', '1:1', 'Fit', 'Location', 'northwest');

fprintf('\n===== Bowen Ratio stats =====\n');
fprintf('BR (710):  mean=%.3f, median=%.3f\n', nanmean(br_710), nanmedian(br_710));
fprintf('BR (7200): mean=%.3f, median=%.3f\n', nanmean(br_7200), nanmedian(br_7200));
diff_br = br_710 - br_7200;
fprintf('BR diff:   mean=%.4f, std=%.4f\n', nanmean(diff_br(valid)), nanstd(diff_br(valid)));

%% ========================================================
%%  PART B: EBC Correction (Bowen Ratio method)
%%  C = (Rn - G) / (H + LE), preserve BR
%% ========================================================

sum_710  = h_710_c  + le_710_c;
sum_7200 = h_7200_c + le_7200_c;

c_710  = A_c ./ sum_710;
c_7200 = A_c ./ sum_7200;

% Filter: only correct when sum > 20 W/m² and 0 < C < 5
c_710(sum_710 < 20 | c_710 < 0 | c_710 > 5)   = NaN;
c_7200(sum_7200 < 20 | c_7200 < 0 | c_7200 > 5) = NaN;

% Corrected fluxes
h_710_cor  = c_710  .* h_710_c;
le_710_cor = c_710  .* le_710_c;
h_7200_cor = c_7200 .* h_7200_c;
le_7200_cor = c_7200 .* le_7200_c;

% --- Fig 3: H raw vs corrected (710 & 7200) ---
figure('Position', [50 50 1400 800], 'Name', 'H: Raw vs BR-Corrected');

subplot(2,1,1);
plot(t_c, h_710_c, 'b-', 'LineWidth', 0.8); hold on;
plot(t_c, h_710_cor, 'r-', 'LineWidth', 0.8);
plot(t_c, h_7200_c, 'b--', 'LineWidth', 0.8);
plot(t_c, h_7200_cor, 'r--', 'LineWidth', 0.8);
ylabel('H (W/m^2)');
legend('710 raw', '710 corrected', '7200 raw', '7200 corrected', 'Location', 'best');
title('Sensible Heat Flux: Raw vs BR-Corrected');
grid on;

subplot(2,1,2);
plot(t_c, le_710_c, 'b-', 'LineWidth', 0.8); hold on;
plot(t_c, le_710_cor, 'r-', 'LineWidth', 0.8);
plot(t_c, le_7200_c, 'b--', 'LineWidth', 0.8);
plot(t_c, le_7200_cor, 'r--', 'LineWidth', 0.8);
ylabel('LE (W/m^2)');
legend('710 raw', '710 corrected', '7200 raw', '7200 corrected', 'Location', 'best');
title('Latent Heat Flux: Raw vs BR-Corrected');
grid on;

% --- Fig 4: Corrected 1:1 scatter ---
figure('Position', [50 50 1100 500], 'Name', '1:1 Scatter: Corrected H & LE');

subplot(1,2,1);
valid = ~isnan(h_710_cor) & ~isnan(h_7200_cor);
scatter(h_7200_cor(valid), h_710_cor(valid), 8, 'b', 'filled', 'MarkerFaceAlpha', 0.3);
hold on;
lims = [min([h_7200_cor(valid); h_710_cor(valid)]), ...
        max([h_7200_cor(valid); h_710_cor(valid)])];
plot(lims, lims, 'r-', 'LineWidth', 1.5);
p = polyfit(h_7200_cor(valid), h_710_cor(valid), 1);
r2 = 1 - sum((h_710_cor(valid) - polyval(p, h_7200_cor(valid))).^2) / ...
         sum((h_710_cor(valid) - nanmean(h_710_cor(valid))).^2);
plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
xlabel('LI-7200 H_{cor} (W/m^2)'); ylabel('LI-710 H_{cor} (W/m^2)');
title(sprintf('H_{cor}: y=%.3fx%+.2f, R^2=%.4f', p(1), p(2), r2));
axis equal; grid on;
legend('Data', '1:1', 'Fit', 'Location', 'northwest');

subplot(1,2,2);
valid = ~isnan(le_710_cor) & ~isnan(le_7200_cor);
scatter(le_7200_cor(valid), le_710_cor(valid), 8, 'b', 'filled', 'MarkerFaceAlpha', 0.3);
hold on;
lims = [min([le_7200_cor(valid); le_710_cor(valid)]), ...
        max([le_7200_cor(valid); le_710_cor(valid)])];
plot(lims, lims, 'r-', 'LineWidth', 1.5);
p = polyfit(le_7200_cor(valid), le_710_cor(valid), 1);
r2 = 1 - sum((le_710_cor(valid) - polyval(p, le_7200_cor(valid))).^2) / ...
         sum((le_710_cor(valid) - nanmean(le_710_cor(valid))).^2);
plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
xlabel('LI-7200 LE_{cor} (W/m^2)'); ylabel('LI-710 LE_{cor} (W/m^2)');
title(sprintf('LE_{cor}: y=%.3fx%+.2f, R^2=%.4f', p(1), p(2), r2));
axis equal; grid on;
legend('Data', '1:1', 'Fit', 'Location', 'northwest');

fprintf('\n===== Corrected flux comparison =====\n');
diff_h_cor  = h_710_cor  - h_7200_cor;
diff_le_cor = le_710_cor - le_7200_cor;
fprintf('H_cor  diff: mean=%.2f, std=%.2f, RMSE=%.2f W/m^2\n', ...
    nanmean(diff_h_cor), nanstd(diff_h_cor), sqrt(nanmean(diff_h_cor.^2)));
fprintf('LE_cor diff: mean=%.2f, std=%.2f, RMSE=%.2f W/m^2\n', ...
    nanmean(diff_le_cor), nanstd(diff_le_cor), sqrt(nanmean(diff_le_cor.^2)));
fprintf('C_710:  mean=%.3f, median=%.3f\n', nanmean(c_710), nanmedian(c_710));
fprintf('C_7200: mean=%.3f, median=%.3f\n', nanmean(c_7200), nanmedian(c_7200));

%% ========================================================
%%  PART C: Daily EBC Diagnostic Plots
%%  Like Image 1: LE_raw, LE_BR, Rn-G for each day
%%  Side-by-side: left = LI-710, right = LI-7200
%% ========================================================

days = unique(dateshift(t_c, 'start', 'day'));

for d = 1:length(days)
    day_mask = t_c >= days(d) & t_c < days(d) + caldays(1);
    if sum(day_mask) < 5; continue; end   % skip if too few points

    t_day = t_c(day_mask);
    hr    = hour(t_day) + minute(t_day)/60;   % fractional hour for x-axis

    le_710_d   = le_710_c(day_mask);
    le_710_br  = le_710_cor(day_mask);
    h_710_d    = h_710_c(day_mask);
    h_710_br   = h_710_cor(day_mask);
    le_7200_d  = le_7200_c(day_mask);
    le_7200_br = le_7200_cor(day_mask);
    h_7200_d   = h_7200_c(day_mask);
    h_7200_br  = h_7200_cor(day_mask);
    A_day      = A_c(day_mask);

    % EBC ratio for this day
    ebc_710_day  = nansum(h_710_d + le_710_d) / nansum(A_day(~isnan(h_710_d + le_710_d)));
    ebc_7200_day = nansum(h_7200_d + le_7200_d) / nansum(A_day(~isnan(h_7200_d + le_7200_d)));

    figure('Position', [50 50 1400 700], ...
           'Name', sprintf('EBC Diagnostic: %s', datestr(days(d), 'dd-mmm-yyyy')));
    sgtitle(sprintf('Single-Day EBC Diagnostic: %s', datestr(days(d), 'dd-mmm-yyyy')), ...
            'FontSize', 14, 'FontWeight', 'bold');

    % --- Left: LI-710 ---
    subplot(2,2,1);
    plot(hr, le_710_d,  'b-o', 'MarkerSize', 3, 'LineWidth', 1); hold on;
    plot(hr, le_710_br, 'r-o', 'MarkerSize', 3, 'LineWidth', 1);
    plot(hr, A_day,     'k--', 'LineWidth', 1.5);
    ylabel('W/m^2');
    legend('LE_{raw}', 'LE_{BR}', 'Rn-G', 'Location', 'best');
    title(sprintf('LI-710 Energy Terms (EBC=%.2f)', ebc_710_day));
    xlim([0 24]); grid on;
    xlabel('Hour (PST)');

    subplot(2,2,3);
    plot(hr, h_710_d,  'b-o', 'MarkerSize', 3, 'LineWidth', 1); hold on;
    plot(hr, h_710_br, 'r-o', 'MarkerSize', 3, 'LineWidth', 1);
    ylabel('W/m^2');
    legend('H_{raw}', 'H_{BR}', 'Location', 'best');
    title('LI-710 Sensible Heat');
    xlim([0 24]); grid on;
    xlabel('Hour (PST)');

    % --- Right: LI-7200 ---
    subplot(2,2,2);
    plot(hr, le_7200_d,  'b-o', 'MarkerSize', 3, 'LineWidth', 1); hold on;
    plot(hr, le_7200_br, 'r-o', 'MarkerSize', 3, 'LineWidth', 1);
    plot(hr, A_day,      'k--', 'LineWidth', 1.5);
    ylabel('W/m^2');
    legend('LE_{raw}', 'LE_{BR}', 'Rn-G', 'Location', 'best');
    title(sprintf('LI-7200 Energy Terms (EBC=%.2f)', ebc_7200_day));
    xlim([0 24]); grid on;
    xlabel('Hour (PST)');

    subplot(2,2,4);
    plot(hr, h_7200_d,  'b-o', 'MarkerSize', 3, 'LineWidth', 1); hold on;
    plot(hr, h_7200_br, 'r-o', 'MarkerSize', 3, 'LineWidth', 1);
    ylabel('W/m^2');
    legend('H_{raw}', 'H_{BR}', 'Location', 'best');
    title('LI-7200 Sensible Heat');
    xlim([0 24]); grid on;
    xlabel('Hour (PST)');
end

%% ========================================================
%%  PART C bonus: EBC ratio time series
%% ========================================================
ebc_710  = (h_710_c + le_710_c) ./ A_c;
ebc_7200 = (h_7200_c + le_7200_c) ./ A_c;

% Filter: only meaningful when A > 50 W/m² (daytime)
ebc_710(A_c < 50)  = NaN;
ebc_7200(A_c < 50) = NaN;
ebc_710(abs(ebc_710) > 3)   = NaN;
ebc_7200(abs(ebc_7200) > 3) = NaN;

figure('Position', [50 50 1400 500], 'Name', 'EBC Ratio Time Series');
plot(t_c, ebc_710, 'b-', 'LineWidth', 0.8); hold on;
plot(t_c, ebc_7200, 'r-', 'LineWidth', 0.8);
yline(1, 'k--', 'LineWidth', 1.5);
ylabel('EBC = (H+LE) / (Rn-G)');
legend('LI-710', 'LI-7200', 'Location', 'best');
title('Energy Balance Closure Ratio: LI-710 vs LI-7200');
ylim([0 2]);
grid on;

fprintf('\n===== EBC stats (daytime, A > 50 W/m^2) =====\n');
fprintf('EBC_710:  mean=%.3f, median=%.3f\n', nanmean(ebc_710), nanmedian(ebc_710));
fprintf('EBC_7200: mean=%.3f, median=%.3f\n', nanmean(ebc_7200), nanmedian(ebc_7200));
%% ========================================================
%%  PART C2: Daily Average EBC (daytime only, A > 50 W/m²)
%% ========================================================

days = unique(dateshift(t_c, 'start', 'day'));
ebc_daily_710  = NaN(length(days), 1);
ebc_daily_7200 = NaN(length(days), 1);

for d = 1:length(days)
    day_mask = t_c >= days(d) & t_c < days(d) + caldays(1) & A_c > 50;
    if sum(day_mask) < 5; continue; end

    ebc_daily_710(d)  = nansum(h_710_c(day_mask) + le_710_c(day_mask)) / ...
                        nansum(A_c(day_mask));
    ebc_daily_7200(d) = nansum(h_7200_c(day_mask) + le_7200_c(day_mask)) / ...
                        nansum(A_c(day_mask));
end

% Filter outliers
ebc_daily_710(abs(ebc_daily_710) > 3)  = NaN;
ebc_daily_7200(abs(ebc_daily_7200) > 3) = NaN;

figure('Position', [50 50 1200 500], 'Name', 'Daily EBC Average');
bar(days, [ebc_daily_710, ebc_daily_7200], 'grouped');
hold on;
yline(1, 'k--', 'LineWidth', 1.5);
ylabel('Daily EBC = \Sigma(H+LE) / \Sigma(Rn-G)');
legend('LI-710', 'LI-7200', 'Location', 'best');
title('Daily Energy Balance Closure (daytime, A > 50 W/m^2)');
grid on;

fprintf('\n===== Daily EBC summary =====\n');
fprintf('EBC_710:  mean=%.3f, median=%.3f\n', nanmean(ebc_daily_710), nanmedian(ebc_daily_710));
fprintf('EBC_7200: mean=%.3f, median=%.3f\n', nanmean(ebc_daily_7200), nanmedian(ebc_daily_7200));
for d = 1:length(days)
    fprintf('%s  710=%.3f  7200=%.3f\n', datestr(days(d), 'dd-mmm'), ...
            ebc_daily_710(d), ebc_daily_7200(d));
end
%% ========================================================
%%  PART C2: Overall EBC Average (daytime, A > 50 W/m²)
%% ========================================================

day_ok = A_c > 50;

ebc_avg_710  = nansum(h_710_c(day_ok) + le_710_c(day_ok)) / nansum(A_c(day_ok));
ebc_avg_7200 = nansum(h_7200_c(day_ok) + le_7200_c(day_ok)) / nansum(A_c(day_ok));

fprintf('\n===== Overall EBC (daytime, A > 50 W/m^2) =====\n');
fprintf('Period: %s — %s\n', string(t_c(1)), string(t_c(end)));
fprintf('EBC_710:  %.3f\n', ebc_avg_710);
fprintf('EBC_7200: %.3f\n', ebc_avg_7200);

%% ========================================================
%%  PART D: Andy's 4-point σ and BR comparison
%%  1. σ_q:  LI-710 vs LI-7200
%%  2. σ_T:  LI-710 vs LI-7200
%%  3. B_σ (variance-based BR): LI-710 vs LI-7200
%%  4. B_σ vs B_flux (H/LE)
%% ========================================================

%% ===== Read sigma variables =====
% LI-710 Group 4 (M4!→LI710E): E1=W_SIGMA, E2=T_SIGMA, E3=H2O_SIGMA
Tsig_710_raw   = read_bor(fullfile(path_710, 'LI710E_2'));   % σ_Ts [°C] (sonic)
H2Osig_710_raw = read_bor(fullfile(path_710, 'LI710E_3'));   % σ_H2O [mmol/mol]

% AB1/Flux (EddyPro output): variances → sqrt to get σ
ts_var_7200    = read_bor(fullfile(path_flux, 'ts_var'));     % σ_Ts² [°C²]
h2o_var_7200   = read_bor(fullfile(path_flux, 'h2o_var'));    % σ_H2O² [(mmol/mol)²]

%% ===== Align to common timestamps (reuse idx from Part A–C) =====
Tsig_710_a   = Tsig_710_raw(idx_c710);
H2Osig_710_a = H2Osig_710_raw(idx_c710);
ts_var_7200_a  = ts_var_7200(idx_cflux);
h2o_var_7200_a = h2o_var_7200(idx_cflux);

% Apply same time mask
Tsig_710_s   = Tsig_710_a(mask);
H2Osig_710_s = H2Osig_710_a(mask);
ts_var_7200_s  = ts_var_7200_a(mask);
h2o_var_7200_s = h2o_var_7200_a(mask);

%% ===== QC =====
% LI-710 warmup sentinels
Tsig_710_s(Tsig_710_s > 99990)     = NaN;
H2Osig_710_s(H2Osig_710_s > 99990) = NaN;

% Convert AB1 variance → std dev (negative variance = bad data)
ts_var_7200_s(ts_var_7200_s < 0)     = NaN;
h2o_var_7200_s(h2o_var_7200_s < 0)   = NaN;
Tsig_7200_s   = sqrt(ts_var_7200_s);
H2Osig_7200_s = sqrt(h2o_var_7200_s);

% Physical range filter
Tsig_710_s(Tsig_710_s < 0 | Tsig_710_s > 5)       = NaN;
H2Osig_710_s(H2Osig_710_s < 0 | H2Osig_710_s > 5) = NaN;
Tsig_7200_s(Tsig_7200_s > 5)     = NaN;
H2Osig_7200_s(H2Osig_7200_s > 5) = NaN;

%% ===== Schotanus correction: σ_Ts → σ_T =====
% σ_T = σ_Ts − 0.51 × T̄[K] × σ_q[kg/kg]
% σ_q[kg/kg] = σ_H2O[mmol/mol] × 1e-3 × 0.622

% LI-710
Ta_K_710 = ta_710_c + 273.15;
sig_q_kgkg_710 = H2Osig_710_s .* 1e-3 .* 0.622;
Tsig_710_cor = Tsig_710_s - 0.51 .* Ta_K_710 .* sig_q_kgkg_710;
Tsig_710_cor(Tsig_710_cor < 0) = NaN;

% LI-7200 (EddyPro ts_var is also sonic temperature variance)
Ta_K_7200 = ta_7200_c + 273.15;
sig_q_kgkg_7200 = H2Osig_7200_s .* 1e-3 .* 0.622;
Tsig_7200_cor = Tsig_7200_s - 0.51 .* Ta_K_7200 .* sig_q_kgkg_7200;
Tsig_7200_cor(Tsig_7200_cor < 0) = NaN;

%% ===== Variance-based Bowen Ratio =====
% B_σ = γ_scale × σ_T / σ_H2O × sign(H)
% γ_scale = (cp × 1000) / (λ × ε) ≈ 0.6596
gamma_scale = (1005 * 1000) / (2.45e6 * 0.622);

BR_sig_710  = gamma_scale .* Tsig_710_cor  ./ H2Osig_710_s  .* sign(h_710_c);
BR_sig_7200 = gamma_scale .* Tsig_7200_cor ./ H2Osig_7200_s .* sign(h_7200_c);

%% ===== Flux-based Bowen Ratio =====
BR_flx_710  = h_710_c  ./ le_710_c;
BR_flx_7200 = h_7200_c ./ le_7200_c;

% Filter: exclude small LE and extreme BR
small_le = abs(le_710_c) < 10 | abs(le_7200_c) < 10;
BR_flx_710(small_le)  = NaN;   BR_flx_7200(small_le)  = NaN;
BR_sig_710(small_le)  = NaN;   BR_sig_7200(small_le)  = NaN;

BR_flx_710(abs(BR_flx_710) > 5)   = NaN;
BR_flx_7200(abs(BR_flx_7200) > 5) = NaN;
BR_sig_710(abs(BR_sig_710) > 5)    = NaN;
BR_sig_7200(abs(BR_sig_7200) > 5)  = NaN;

%% ========================================================
%%  Fig D1:  #1 — σ_q (LI-710 vs LI-7200)
%% ========================================================
figure('Position', [50 50 1200 500], 'Name', ' #1: sigma_q');

subplot(1,2,1);
plot(t_c, H2Osig_710_s, 'b.', 'MarkerSize', 4); hold on;
plot(t_c, H2Osig_7200_s, 'r.', 'MarkerSize', 4);
ylabel('\sigma_{H_2O} (mmol/mol)');
legend('LI-710', 'LI-7200', 'Location', 'best');
title('\sigma_q: LI-710 vs LI-7200');
grid on;

subplot(1,2,2);
valid = ~isnan(H2Osig_710_s) & ~isnan(H2Osig_7200_s);
scatter(H2Osig_7200_s(valid), H2Osig_710_s(valid), 10, 'b', 'filled', 'MarkerFaceAlpha', 0.3);
hold on;
lims = [0 max([H2Osig_710_s(valid); H2Osig_7200_s(valid)])];
plot(lims, lims, 'r-', 'LineWidth', 1.5);
p = polyfit(H2Osig_7200_s(valid), H2Osig_710_s(valid), 1);
r2 = 1 - sum((H2Osig_710_s(valid) - polyval(p, H2Osig_7200_s(valid))).^2) / ...
         sum((H2Osig_710_s(valid) - nanmean(H2Osig_710_s(valid))).^2);
plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
xlabel('LI-7200 \sigma_{H_2O}'); ylabel('LI-710 \sigma_{H_2O}');
title(sprintf('\\sigma_q: y=%.3fx%+.3f, R^2=%.4f', p(1), p(2), r2));
axis equal; grid on;

%% ========================================================
%%  Fig D2:  #2 — σ_T (Schotanus-corrected)
%% ========================================================
figure('Position', [50 50 1200 500], 'Name', ' #2: sigma_T');

subplot(1,2,1);
plot(t_c, Tsig_710_cor, 'b.', 'MarkerSize', 4); hold on;
plot(t_c, Tsig_7200_cor, 'r.', 'MarkerSize', 4);
ylabel('\sigma_T (°C)');
legend('LI-710', 'LI-7200', 'Location', 'best');
title('\sigma_T (Schotanus-corrected): LI-710 vs LI-7200');
grid on;

subplot(1,2,2);
valid = ~isnan(Tsig_710_cor) & ~isnan(Tsig_7200_cor);
scatter(Tsig_7200_cor(valid), Tsig_710_cor(valid), 10, 'b', 'filled', 'MarkerFaceAlpha', 0.3);
hold on;
lims = [0 max([Tsig_710_cor(valid); Tsig_7200_cor(valid)])];
plot(lims, lims, 'r-', 'LineWidth', 1.5);
p = polyfit(Tsig_7200_cor(valid), Tsig_710_cor(valid), 1);
r2 = 1 - sum((Tsig_710_cor(valid) - polyval(p, Tsig_7200_cor(valid))).^2) / ...
         sum((Tsig_710_cor(valid) - nanmean(Tsig_710_cor(valid))).^2);
plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
xlabel('LI-7200 \sigma_T'); ylabel('LI-710 \sigma_T');
title(sprintf('\\sigma_T: y=%.3fx%+.3f, R^2=%.4f', p(1), p(2), r2));
axis equal; grid on;

%% ========================================================
%%  Fig D3:  #3 — Variance-based BR (LI-710 vs LI-7200)
%% ========================================================
figure('Position', [50 50 1200 500], 'Name', '#3: BR_sigma');

subplot(1,2,1);
plot(t_c, BR_sig_710, 'b.', 'MarkerSize', 4); hold on;
plot(t_c, BR_sig_7200, 'r.', 'MarkerSize', 4);
yline(0, 'k--');
ylabel('B_\sigma');
legend('LI-710', 'LI-7200', 'Location', 'best');
title('Variance-based BR: LI-710 vs LI-7200');
ylim([-2 3]); grid on;

subplot(1,2,2);
valid = ~isnan(BR_sig_710) & ~isnan(BR_sig_7200);
scatter(BR_sig_7200(valid), BR_sig_710(valid), 10, 'b', 'filled', 'MarkerFaceAlpha', 0.3);
hold on;
lims = [min([BR_sig_7200(valid); BR_sig_710(valid)]), ...
        max([BR_sig_7200(valid); BR_sig_710(valid)])];
plot(lims, lims, 'r-', 'LineWidth', 1.5);
p = polyfit(BR_sig_7200(valid), BR_sig_710(valid), 1);
r2 = 1 - sum((BR_sig_710(valid) - polyval(p, BR_sig_7200(valid))).^2) / ...
         sum((BR_sig_710(valid) - nanmean(BR_sig_710(valid))).^2);
plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
xlabel('LI-7200 B_\sigma'); ylabel('LI-710 B_\sigma');
title(sprintf('B_\\sigma: y=%.3fx%+.3f, R^2=%.4f', p(1), p(2), r2));
axis equal; grid on;

%% ========================================================
%%  Fig D4: Andy #4 — B_σ vs B_flux for each system
%% ========================================================
figure('Position', [50 50 1200 1000], 'Name', 'Andy #4: BR_sigma vs BR_flux');

% --- LI-710: B_σ vs B_flux scatter ---
subplot(2,2,1);
valid = ~isnan(BR_sig_710) & ~isnan(BR_flx_710);
scatter(BR_flx_710(valid), BR_sig_710(valid), 10, 'b', 'filled', 'MarkerFaceAlpha', 0.3);
hold on;
lims = [min([BR_flx_710(valid); BR_sig_710(valid)]), ...
        max([BR_flx_710(valid); BR_sig_710(valid)])];
plot(lims, lims, 'r-', 'LineWidth', 1.5);
p = polyfit(BR_flx_710(valid), BR_sig_710(valid), 1);
r2 = 1 - sum((BR_sig_710(valid) - polyval(p, BR_flx_710(valid))).^2) / ...
         sum((BR_sig_710(valid) - nanmean(BR_sig_710(valid))).^2);
plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
xlabel('B_{flux} (H/LE)'); ylabel('B_\sigma (\gamma \sigma_T/\sigma_q)');
title(sprintf('LI-710: y=%.3fx%+.3f, R^2=%.4f', p(1), p(2), r2));
axis equal; grid on;

% --- LI-7200: B_σ vs B_flux scatter ---
subplot(2,2,2);
valid = ~isnan(BR_sig_7200) & ~isnan(BR_flx_7200);
scatter(BR_flx_7200(valid), BR_sig_7200(valid), 10, 'r', 'filled', 'MarkerFaceAlpha', 0.3);
hold on;
lims = [min([BR_flx_7200(valid); BR_sig_7200(valid)]), ...
        max([BR_flx_7200(valid); BR_sig_7200(valid)])];
plot(lims, lims, 'r-', 'LineWidth', 1.5);
p = polyfit(BR_flx_7200(valid), BR_sig_7200(valid), 1);
r2 = 1 - sum((BR_sig_7200(valid) - polyval(p, BR_flx_7200(valid))).^2) / ...
         sum((BR_sig_7200(valid) - nanmean(BR_sig_7200(valid))).^2);
plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
xlabel('B_{flux} (H/LE)'); ylabel('B_\sigma (\gamma \sigma_T/\sigma_q)');
title(sprintf('LI-7200: y=%.3fx%+.3f, R^2=%.4f', p(1), p(2), r2));
axis equal; grid on;

% --- LI-710: time series overlay ---
subplot(2,2,3);
plot(t_c, BR_flx_710, 'b.', 'MarkerSize', 4); hold on;
plot(t_c, BR_sig_710, 'r.', 'MarkerSize', 4);
yline(0, 'k--');
ylabel('Bowen Ratio');
legend('B_{flux}', 'B_\sigma', 'Location', 'best');
title('LI-710: Flux vs Variance BR');
ylim([-2 3]); grid on;

% --- LI-7200: time series overlay ---
subplot(2,2,4);
plot(t_c, BR_flx_7200, 'b.', 'MarkerSize', 4); hold on;
plot(t_c, BR_sig_7200, 'r.', 'MarkerSize', 4);
yline(0, 'k--');
ylabel('Bowen Ratio');
legend('B_{flux}', 'B_\sigma', 'Location', 'best');
title('LI-7200: Flux vs Variance BR');
ylim([-2 3]); grid on;

%% ===== Print summary =====
fprintf('\n===== Andy comparison summary =====\n');
fprintf('σ_H2O (710):  mean=%.4f mmol/mol\n', nanmean(H2Osig_710_s));
fprintf('σ_H2O (7200): mean=%.4f mmol/mol\n', nanmean(H2Osig_7200_s));
fprintf('σ_T   (710):  mean=%.4f °C (Schotanus-corrected)\n', nanmean(Tsig_710_cor));
fprintf('σ_T   (7200): mean=%.4f °C (Schotanus-corrected)\n', nanmean(Tsig_7200_cor));
fprintf('\n');
fprintf('B_σ    (710):  mean=%.4f, median=%.4f\n', nanmean(BR_sig_710), nanmedian(BR_sig_710));
fprintf('B_σ    (7200): mean=%.4f, median=%.4f\n', nanmean(BR_sig_7200), nanmedian(BR_sig_7200));
fprintf('B_flux (710):  mean=%.4f, median=%.4f\n', nanmean(BR_flx_710), nanmedian(BR_flx_710));
fprintf('B_flux (7200): mean=%.4f, median=%.4f\n', nanmean(BR_flx_7200), nanmedian(BR_flx_7200));
%% ===== PART E: B_σ vs B_flux — stricter QC =====
% Test different |LE| thresholds to show effect on slope

thresholds = [10, 30, 50, 100];

figure('Position', [50 50 1200 900], 'Name', 'B_sigma vs B_flux: QC sensitivity');

for k = 1:length(thresholds)
    thr = thresholds(k);

    % Re-filter with this threshold
    ok_710  = abs(le_710_c) >= thr & ~isnan(BR_sig_710) & ~isnan(BR_flx_710) & ...
              abs(BR_flx_710) < 5 & abs(BR_sig_710) < 5;
    ok_7200 = abs(le_7200_c) >= thr & ~isnan(BR_sig_7200) & ~isnan(BR_flx_7200) & ...
              abs(BR_flx_7200) < 5 & abs(BR_sig_7200) < 5;

    % --- LI-710 ---
    subplot(2, length(thresholds), k);
    scatter(BR_flx_710(ok_710), BR_sig_710(ok_710), 10, 'b', 'filled', 'MarkerFaceAlpha', 0.3);
    hold on;
    lims = [-3 3];
    plot(lims, lims, 'r-', 'LineWidth', 1.5);
    if sum(ok_710) > 5
        p = polyfit(BR_flx_710(ok_710), BR_sig_710(ok_710), 1);
        r2 = 1 - sum((BR_sig_710(ok_710) - polyval(p, BR_flx_710(ok_710))).^2) / ...
                 sum((BR_sig_710(ok_710) - nanmean(BR_sig_710(ok_710))).^2);
        plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
        title(sprintf('710 |LE|>%d\ny=%.2fx%+.2f R^2=%.2f\nn=%d', ...
              thr, p(1), p(2), r2, sum(ok_710)));
    end
    xlim(lims); ylim(lims); axis equal; grid on;
    xlabel('B_{flux}'); ylabel('B_\sigma');

    % --- LI-7200 ---
    subplot(2, length(thresholds), k + length(thresholds));
    scatter(BR_flx_7200(ok_7200), BR_sig_7200(ok_7200), 10, 'r', 'filled', 'MarkerFaceAlpha', 0.3);
    hold on;
    plot(lims, lims, 'r-', 'LineWidth', 1.5);
    if sum(ok_7200) > 5
        p = polyfit(BR_flx_7200(ok_7200), BR_sig_7200(ok_7200), 1);
        r2 = 1 - sum((BR_sig_7200(ok_7200) - polyval(p, BR_flx_7200(ok_7200))).^2) / ...
                 sum((BR_sig_7200(ok_7200) - nanmean(BR_sig_7200(ok_7200))).^2);
        plot(lims, polyval(p, lims), 'k--', 'LineWidth', 1);
        title(sprintf('7200 |LE|>%d\ny=%.2fx%+.2f R^2=%.2f\nn=%d', ...
              thr, p(1), p(2), r2, sum(ok_7200)));
    end
    xlim(lims); ylim(lims); axis equal; grid on;
    xlabel('B_{flux}'); ylabel('B_\sigma');
end

sgtitle('B_\sigma vs B_{flux}: Effect of |LE| Threshold on Slope', 'FontSize', 14);
%% ===== CERF1 Battery Voltage =====
path_cerf1 = '\\annex001.landfood.ubc.ca\Database\2026\CERF1\Met';
tv_cerf1 = read_bor(fullfile(path_cerf1, 'TimeVector'), 8);
batt_cerf1 = read_bor(fullfile(path_cerf1, 'BattV_Avg'));

t_cerf1 = datetime(tv_cerf1, 'ConvertFrom', 'datenum');
mask_batt = t_cerf1 >= datetime(2026,6,25) & t_cerf1 <= datetime(2026,8,18);

figure;
plot(t_cerf1(mask_batt), batt_cerf1(mask_batt), 'b-', 'LineWidth', 0.8);
ylabel('Battery Voltage (V)');
title('CERF1 Battery Voltage');
yline(12, 'r--', '12V threshold');
grid on;
