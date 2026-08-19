%% farm_summary_figures.m
%  Generates six figures for the farmer-facing weekly summary report.
%  Data source: Biomet.net network database via read_bor.
%
%  Figures produced:
%    1. Daily Rainfall
%    2. Daily Evapotranspiration
%    3. Soil Moisture (VWC)
%    4. Temperature & Vapour Pressure Deficit
%    5. Wind Speed
%    6. Daily Net Radiation
%
%  Output: PNG files saved to fig_output_dir for LaTeX embedding.
% =========================================================================

clear; close all; clc;

%% ===== MODIFY: Report period & paths ====================================
t_start = datetime(2026, 6, 23);
t_end   = datetime(2026, 8, 7);    % last day INCLUDED in the report

path_cerf1 = '\\annex001.landfood.ubc.ca\Database\2026\CERF1\Met';

fig_output_dir = './figs';
if ~exist(fig_output_dir, 'dir'), mkdir(fig_output_dir); end

%% ===== 0. Load Data =====================================================
tv_raw = read_bor(fullfile(path_cerf1, 'TimeVector'), 8);
tv = datetime(tv_raw, 'ConvertFrom', 'datenum');

idx_period = tv >= t_start & tv <= (t_end + days(1));

% LI-710 fluxes
et_l_raw = read_bor(fullfile(path_cerf1, 'et_l'));
vpd_l    = read_bor(fullfile(path_cerf1, 'vpd_l'));
ta_l     = read_bor(fullfile(path_cerf1, 'ta_l'));
rh_l     = read_bor(fullfile(path_cerf1, 'rh_l'));

% SN-500 Radiation
Rn_raw = read_bor(fullfile(path_cerf1, 'Rn_Avg'));

% Soil moisture (5TM)
VWC_raw = read_bor(fullfile(path_cerf1, 'VWC_Avg'));

% Wind (RM Young 05103)
WS_raw = read_bor(fullfile(path_cerf1, 'WS_ms_Avg'));

% Rain (TR-525USW)
Rain_raw = read_bor(fullfile(path_cerf1, 'Rain_mm_Tot'));

fprintf('Data loaded: %s to %s\n', string(tv(1)), string(tv(end)));

%% ===== 1. QC filtering & trimming ========================================
% --- Diagnostic filter: keep only diag_l == 0 (all bits clean) ---
diag_raw = read_bor(fullfile(path_cerf1, 'diag_l'));
diag_raw(isnan(diag_raw)) = 0;
diag_int = uint32(max(diag_raw, 0));
qc_good = (diag_int == 0);

% --- Apply QC to et_l ---
et_l_raw(~qc_good) = NaN;

% --- Range filter: et_l is in mm/30min, realistic max ~0.5 mm/30min ---
et_l_raw(et_l_raw < 0 | et_l_raw > 1) = NaN;

% --- No unit conversion needed: et_l from read_bor is already mm/30min ---
ET_mm_all = et_l_raw;

% --- Trim to report period ---
tv_trim = tv(idx_period);
ET_mm   = ET_mm_all(idx_period);
Rain    = Rain_raw(idx_period);
WS      = WS_raw(idx_period);
Rn      = Rn_raw(idx_period);
Ta      = ta_l(idx_period);
RH      = rh_l(idx_period);
VPD     = vpd_l(idx_period);
VWC     = VWC_raw(idx_period);

%% ===== 2. Daily aggregation =============================================
day_edges = t_start : days(1) : t_end + days(1);
nDays     = length(day_edges) - 1;
day_label = t_start : days(1) : t_end;

ET_daily   = NaN(nDays, 1);
Rain_daily = NaN(nDays, 1);
WS_daily   = NaN(nDays, 1);
Rn_daily   = NaN(nDays, 1);
Ta_mean    = NaN(nDays, 1);
Ta_max     = NaN(nDays, 1);
Ta_min     = NaN(nDays, 1);
VPD_mean   = NaN(nDays, 1);

for d = 1:nDays
    mask = tv_trim >= day_edges(d) & tv_trim < day_edges(d+1);

    ET_daily(d)   = nansum(ET_mm(mask));
    Rain_daily(d) = nansum(Rain(mask));
    WS_daily(d)   = nanmean(WS(mask));

    % Rn: W/m2 -> MJ/m2/day  (x 1800 s x 1e-6)
    Rn_daily(d) = nansum(Rn(mask) .* 1800) / 1e6;

    Ta_mean(d)  = nanmean(Ta(mask));
    Ta_max(d)   = nanmax(Ta(mask));
    Ta_min(d)   = nanmin(Ta(mask));
    VPD_mean(d) = nanmean(VPD(mask));
end

%% ===== 3. Colour palette & figure settings ==============================
cBlue  = [0.20 0.40 0.75];
cGreen = [0.18 0.49 0.20];
cAmber = [0.90 0.60 0.10];

figW = 14;   % figure width  (cm)
figH = 9;    % figure height (cm)
fntSz = 9;

fig_num = 0;

%% ===== FIGURE 1 : Daily Rainfall ========================================
fig_num = fig_num + 1;
figure('Units','centimeters','Position',[2 2 figW figH]);

bar(day_label, Rain_daily, 0.6, 'FaceColor', cBlue, 'EdgeColor', 'none')
hold on

% Value labels on top of each bar
for k = 1:nDays
    if Rain_daily(k) > 0
        text(day_label(k), Rain_daily(k), sprintf('%.1f', Rain_daily(k)), ...
            'HorizontalAlignment','center', 'VerticalAlignment','bottom', ...
            'FontSize', 8)
    else
        text(day_label(k), 0, '0.0', ...
            'HorizontalAlignment','center', 'VerticalAlignment','bottom', ...
            'FontSize', 8)
    end
end

title(sprintf('Daily Rainfall (Total = %.1f mm)', nansum(Rain_daily)), 'FontSize', 11)
ylabel('mm / day')
xlabel('Date')
xlim([t_start - hours(12), t_end + hours(12)])
set(gca, 'FontSize', fntSz, 'XTick', day_label)
box off; grid on
hold off

saveas(gcf, fullfile(fig_output_dir, 'fig_rainfall.png'));
fprintf('Figure %d saved: Daily Rainfall\n', fig_num);

%% ===== FIGURE 2 : Daily Evapotranspiration ===============================
fig_num = fig_num + 1;
figure('Units','centimeters','Position',[2 2 figW figH]);

bar(day_label, ET_daily, 0.6, 'FaceColor', cBlue, 'EdgeColor', 'none')
hold on

% Value labels on top of each bar
for k = 1:nDays
    text(day_label(k), ET_daily(k), sprintf('%.1f', ET_daily(k)), ...
        'HorizontalAlignment','center', 'VerticalAlignment','bottom', ...
        'FontSize', 8)
end

title(sprintf('Daily Evapotranspiration (Total = %.1f mm)', nansum(ET_daily)), 'FontSize', 11)
ylabel('ET (mm/day)')
xlabel('Date')
xlim([t_start - hours(12), t_end + hours(12)])
set(gca, 'FontSize', fntSz, 'XTick', day_label)
box off; grid on
hold off

saveas(gcf, fullfile(fig_output_dir, 'fig_et.png'));
fprintf('Figure %d saved: Daily ET\n', fig_num);

%% ===== FIGURE 3 : Soil Moisture (VWC) ===================================
fig_num = fig_num + 1;
figure('Units','centimeters','Position',[2 2 figW figH]);

plot(tv_trim, VWC, '-', 'Color', cBlue, 'LineWidth', 1.0)
title('Soil Moisture', 'FontSize', 11)
ylabel('VWC (m^3 m^{-3})')
xlim([t_start, t_end + days(1)])
set(gca, 'FontSize', fntSz)
box off; grid on

saveas(gcf, fullfile(fig_output_dir, 'fig_vwc.png'));
fprintf('Figure %d saved: Soil Moisture\n', fig_num);

%% ===== FIGURE 4 : Temperature & VPD =====================================
fig_num = fig_num + 1;
figure('Units','centimeters','Position',[2 2 figW figH]);

yyaxis left
% Shaded band: Tmin - Tmax
fill([day_label fliplr(day_label)], [Ta_max' fliplr(Ta_min')], ...
     cAmber, 'FaceAlpha', 0.25, 'EdgeColor', 'none');
hold on
plot(day_label, Ta_mean, '-o', 'Color', cAmber, 'LineWidth', 1.5, ...
     'MarkerSize', 5, 'MarkerFaceColor', cAmber)
ylabel('Air temperature (\circC)')
set(gca, 'YColor', 'k')

yyaxis right
bar(day_label, VPD_mean, 0.4, 'FaceColor', cGreen, 'EdgeColor', 'none', 'FaceAlpha', 0.6)
ylabel('VPD (kPa)')
set(gca, 'YColor', cGreen)

legend('T range', 'T mean', 'VPD', 'Location', 'northwest')
title('Temperature & Vapour Pressure Deficit', 'FontSize', 11)
xlim([t_start - hours(12), t_end + hours(12)])
set(gca, 'FontSize', fntSz, 'XTick', day_label)
box off; grid on
hold off

saveas(gcf, fullfile(fig_output_dir, 'fig_temp_vpd.png'));
fprintf('Figure %d saved: Temperature & VPD\n', fig_num);

%% ===== FIGURE 5 : Daily Wind Speed ======================================
fig_num = fig_num + 1;
figure('Units','centimeters','Position',[2 2 figW figH]);

bar(day_label, WS_daily, 0.6, 'FaceColor', cBlue, 'EdgeColor', 'none')
title('Wind Speed', 'FontSize', 11)
ylabel('Wind speed (m s^{-1})')
xlabel('Date')
xlim([t_start - hours(12), t_end + hours(12)])
set(gca, 'FontSize', fntSz, 'XTick', day_label)
box off; grid on

saveas(gcf, fullfile(fig_output_dir, 'fig_wind.png'));
fprintf('Figure %d saved: Wind Speed\n', fig_num);

%% ===== FIGURE 6 : Daily Net Radiation ===================================
fig_num = fig_num + 1;
figure('Units','centimeters','Position',[2 2 figW figH]);

bar(day_label, Rn_daily, 0.6, 'FaceColor', cAmber, 'EdgeColor', 'none')
title('Daily Net Radiation', 'FontSize', 11)
ylabel('Net radiation (MJ m^{-2} day^{-1})')
xlabel('Date')
xlim([t_start - hours(12), t_end + hours(12)])
set(gca, 'FontSize', fntSz, 'XTick', day_label)
box off; grid on

saveas(gcf, fullfile(fig_output_dir, 'fig_rn.png'));
fprintf('Figure %d saved: Net Radiation\n', fig_num);

%% ===== CONSOLE: Summary table ===========================================
fprintf('\n===== WEEKLY SUMMARY (%s to %s) =====\n', ...
    string(t_start), string(t_end));
fprintf('%-30s %8s %8s %8s\n', 'Variable', 'Mean', 'Min', 'Max');
fprintf('%s\n', repmat('-', 1, 58));
fprintf('%-30s %8.1f %8.1f %8.1f\n', 'ET (mm/day)',         nanmean(ET_daily),   nanmin(ET_daily),   nanmax(ET_daily));
fprintf('%-30s %8.1f %8.1f %8.1f\n', 'Rainfall (mm/day)',   nanmean(Rain_daily), nanmin(Rain_daily), nanmax(Rain_daily));
fprintf('%-30s %8.1f %8.1f %8.1f\n', 'Air temp (C)',        nanmean(Ta_mean),    nanmin(Ta_min),     nanmax(Ta_max));
fprintf('%-30s %8.2f %8.2f %8.2f\n', 'VPD (kPa)',           nanmean(VPD_mean),   nanmin(VPD_mean),   nanmax(VPD_mean));
fprintf('%-30s %8.3f %8.3f %8.3f\n', 'VWC (m3/m3)',         nanmean(VWC),        nanmin(VWC),        nanmax(VWC));
fprintf('%-30s %8.1f %8.1f %8.1f\n', 'Wind speed (m/s)',    nanmean(WS_daily),   nanmin(WS_daily),   nanmax(WS_daily));
fprintf('%-30s %8.1f %8.1f %8.1f\n', 'Rn (MJ/m2/d)',       nanmean(Rn_daily),   nanmin(Rn_daily),   nanmax(Rn_daily));

fprintf('\n--- Key Numbers ---\n');
fprintf('Total ET:        %.1f mm\n', nansum(ET_daily));
fprintf('Total Rainfall:  %.1f mm\n', nansum(Rain_daily));
fprintf('Water Deficit:   %.1f mm\n', nansum(Rain_daily) - nansum(ET_daily));
fprintf('Avg Temperature: %.1f C\n',  nanmean(Ta_mean));
fprintf('Avg VWC:         %.3f m3/m3\n', nanmean(VWC));
fprintf('\n');
