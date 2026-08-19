%% totem_rs_FG_vs_iPM.m
% Compare 4 methods for calculating bulk surface resistance (rs):
%   1. FG        — Flux-Gradient (Wehr & Saleska, 2021)
%   2. iPM raw   — inverted PM with G_plate, raw LE
%   3. iPM Scorr — inverted PM with G_surface, raw LE
%   4. iPM full  — inverted PM with G_surface, BR-corrected LE
%
% Shelly Bao | UBC CERF Irrigation Project | 2026

clear; close all; clc;
fig_num = 0;

%% ==================== MODIFY: File path ====================
dataFile = 'C:\Campbellsci\PC400\CR1000XSeries_Table_30m.dat';  % MODIFY

%% ==================== MODIFY: Site parameters ====================
z_m     = 2.0;
h_veg   = 0.12;
lat_deg = 49.26;

%% ==================== Physical constants ====================
k_von     = 0.41;
cp_dry    = 1004.67;
lambda_v  = 2.45e6;
Mw        = 0.018015;
Ma        = 0.028964;
eps_ratio = Mw / Ma;

%% ==================== Aerodynamic resistance ====================
d_veg  = (2/3) * h_veg;
z_om   = 0.123 * h_veg;
z_oh   = 0.0123 * h_veg;
ln_m   = log((z_m - d_veg) / z_om);
ln_h   = log((z_m - d_veg) / z_oh);
ra_coeff = (ln_m * ln_h) / k_von^2;
fprintf('ra = %.1f / u2 [s/m]\n', ra_coeff);

%% ==================== Read data ====================
fprintf('Reading: %s\n', dataFile);
dataOut = fr_read_TOA5_file(dataFile);

fid = fopen(dataFile);
fgetl(fid);
headerLine = fgetl(fid);
fclose(fid);
varNames = strsplit(headerLine, ',');
varNames = strrep(varNames, '"', '');
varNames = varNames(2:end);

fid = fopen(dataFile);
for k = 1:4, fgetl(fid); end
ts_raw = textscan(fid, '%q %*[^\n]', 'Delimiter', ',');
fclose(fid);
tv = datetime(ts_raw{1}, 'InputFormat', 'yyyy-MM-dd HH:mm:ss');

findCol = @(name) find(strcmp(varNames, name));
fprintf('Rows: %d, Columns: %d\n', size(dataOut,1), size(dataOut,2));

%% ==================== Extract variables ====================
Rn      = dataOut(:, findCol('Rn_Avg'));
G_plate = dataOut(:, findCol('SHF_Avg_Avg'));
LE      = dataOut(:, findCol('le_l'));
H       = dataOut(:, findCol('h_l'));
VPD_kPa = dataOut(:, findCol('vpd_l'));
Pa_kPa  = dataOut(:, findCol('pa_l'));
Ta_C    = dataOut(:, findCol('ta_l'));
RH_pct  = dataOut(:, findCol('rh_l'));
Ts      = dataOut(:, findCol('SoilTemp_5TM_Avg'));
theta   = dataOut(:, findCol('VWC_Avg'));
WS      = dataOut(:, findCol('WS_ms_Avg'));
Rain    = dataOut(:, findCol('Rain_mm_Tot'));

%% ==================== Soil heat storage correction ====================
rho_b  = 1300;
c_min  = 840;
dz     = 0.04;
rho_w  = 1000;
c_w    = 4186;
dt_sec = 1800;

Cv       = rho_b * c_min + theta * rho_w * c_w;
dTs_dt   = [NaN; (Ts(3:end) - Ts(1:end-2)) / (2*dt_sec); NaN];
delta_S  = Cv .* dz .* dTs_dt;
G_surface = G_plate + delta_S;

fprintf('Mean |delta_S|: %.1f W/m2\n', mean(abs(delta_S), 'omitnan'));

%% ==================== Remove sentinel values ====================
sentinel = LE > 9000 | LE < -9000 | H > 9000 | H < -9000 | ...
           Ta_C > 80 | Ta_C < -50 | Pa_kPa < 80 | Pa_kPa > 110;
LE(sentinel) = NaN;  H(sentinel) = NaN;
Ta_C(sentinel) = NaN;  Pa_kPa(sentinel) = NaN;
VPD_kPa(sentinel) = NaN;  RH_pct(sentinel) = NaN;
fprintf('Sentinels removed: %d\n', sum(sentinel));

%% ==================== Unit conversions ====================
Ta_K   = Ta_C + 273.15;
Pa_Pa  = Pa_kPa * 1000;
VPD_Pa = VPD_kPa * 1000;

%% ==================== Derived variables ====================
es_Ta = 610.8 * exp(17.27 * Ta_C ./ (Ta_C + 237.3));
ea    = es_Ta - VPD_Pa;
Delta = 4098 * es_Ta ./ (Ta_C + 237.3).^2;
gamma = cp_dry * Pa_Pa ./ (eps_ratio * lambda_v);
rho_a = Pa_Pa ./ (287.058 * Ta_K .* (1 + 0.378*ea./Pa_Pa));
q_spec = eps_ratio * ea ./ (Pa_Pa - (1-eps_ratio)*ea);
cp    = cp_dry * (1 + 0.84 * q_spec);

WS_min = max(WS, 0.5);
ra = ra_coeff ./ WS_min;

%% ==================== Bowen ratio corrected fluxes ====================
A_corr = Rn - G_surface;
B_ratio = H ./ LE;

% Guard against bad Bowen ratios
B_ratio(B_ratio < -0.5 | B_ratio > 10 | LE <= 0) = NaN;

LE_BR = A_corr ./ (1 + B_ratio);
H_BR  = B_ratio .* LE_BR;

% Only use BR correction when it gives physical results
bad_BR = LE_BR <= 0 | isnan(LE_BR);
LE_BR(bad_BR) = NaN;
H_BR(bad_BR)  = NaN;

fprintf('BR correction valid: %d of %d\n', sum(~bad_BR & ~isnan(LE)), sum(~isnan(LE)));

%% ==================== Method 1: FG (raw H, raw LE) ====================
TL_K  = Ta_K + H .* ra ./ (rho_a .* cp);
TL_C  = TL_K - 273.15;
es_TL = 610.8 * exp(17.27 * TL_C ./ (TL_C + 237.3));
rs_FG = rho_a .* cp .* (es_TL - ea) ./ (gamma .* LE) - ra;

%% ==================== Method 2: iPM raw (G_plate, raw LE) ====================
A_uncorr   = Rn - G_plate;
rs_iPM_raw = ra .* (Delta .* A_uncorr + rho_a .* cp .* VPD_Pa ./ ra ...
             - LE .* (Delta + gamma)) ./ (gamma .* LE);

%% ==================== Method 3: iPM Scorr (G_surface, raw LE) ====================
rs_iPM_Scorr = ra .* (Delta .* A_corr + rho_a .* cp .* VPD_Pa ./ ra ...
               - LE .* (Delta + gamma)) ./ (gamma .* LE);

%% ==================== Method 4: iPM full (G_surface, BR-corrected LE) ====================
rs_iPM_full = ra .* (Delta .* A_corr + rho_a .* cp .* VPD_Pa ./ ra ...
              - LE_BR .* (Delta + gamma)) ./ (gamma .* LE_BR);

%% ==================== Data quality filters ====================
N = length(tv);
valid = true(N, 1);
valid = valid & ~isnan(LE) & ~isnan(H) & ~isnan(Ta_C) & ~isnan(Rn);
valid = valid & ~isnan(WS) & WS > 0 & ~isnan(delta_S);
valid = valid & Rn > 50 & LE > 10;
valid = valid & rs_FG > 0 & rs_FG < 2000;
valid = valid & rs_iPM_raw > 0 & rs_iPM_raw < 2000;
valid = valid & rs_iPM_Scorr > 0 & rs_iPM_Scorr < 2000;

% valid_full includes Method 4 (fewer points due to BR filter)
valid_full = valid & rs_iPM_full > 0 & rs_iPM_full < 2000 & ~isnan(rs_iPM_full);

fprintf('\nValid (methods 1-3): %d,  Valid (all 4): %d,  Total: %d\n', ...
    sum(valid), sum(valid_full), N);

%% ==================== EBC and hour ====================
EBC_raw  = (H + LE) ./ A_uncorr;   EBC_raw(A_uncorr < 50) = NaN;
EBC_corr = (H + LE) ./ A_corr;     EBC_corr(A_corr < 50)  = NaN;

hour_dec = hours(tv - dateshift(tv, 'start', 'day'));

%% ==================== Hourly composites ====================
hours_bin = (0.5:1:23.5)';
nhr = 24;

rs_FG_hr = NaN(nhr,1);  rs_FG_q25 = NaN(nhr,1);  rs_FG_q75 = NaN(nhr,1);
rs_R_hr  = NaN(nhr,1);  rs_R_q25  = NaN(nhr,1);  rs_R_q75  = NaN(nhr,1);
rs_S_hr  = NaN(nhr,1);  rs_S_q25  = NaN(nhr,1);  rs_S_q75  = NaN(nhr,1);
rs_F_hr  = NaN(nhr,1);  rs_F_q25  = NaN(nhr,1);  rs_F_q75  = NaN(nhr,1);
EBC_raw_hr  = NaN(nhr,1);  EBC_corr_hr = NaN(nhr,1);
gap_raw_hr  = NaN(nhr,1);  gap_corr_hr = NaN(nhr,1);
dT_hr       = NaN(nhr,1);  dS_hr       = NaN(nhr,1);

dT_leaf = TL_C - Ta_C;

for ih = 1:nhr
    idx  = valid & hour_dec >= (ih-1) & hour_dec < ih;
    idxf = valid_full & hour_dec >= (ih-1) & hour_dec < ih;
    if sum(idx) >= 3
        rs_FG_hr(ih)   = nanmedian(rs_FG(idx));
        rs_FG_q25(ih)  = prctile(rs_FG(idx), 25);
        rs_FG_q75(ih)  = prctile(rs_FG(idx), 75);

        rs_R_hr(ih)    = nanmedian(rs_iPM_raw(idx));
        rs_R_q25(ih)   = prctile(rs_iPM_raw(idx), 25);
        rs_R_q75(ih)   = prctile(rs_iPM_raw(idx), 75);

        rs_S_hr(ih)    = nanmedian(rs_iPM_Scorr(idx));
        rs_S_q25(ih)   = prctile(rs_iPM_Scorr(idx), 25);
        rs_S_q75(ih)   = prctile(rs_iPM_Scorr(idx), 75);

        EBC_raw_hr(ih)  = nanmedian(EBC_raw(idx));
        EBC_corr_hr(ih) = nanmedian(EBC_corr(idx));
        gap_raw_hr(ih)  = nanmedian(A_uncorr(idx) - H(idx) - LE(idx));
        gap_corr_hr(ih) = nanmedian(A_corr(idx) - H(idx) - LE(idx));
        dT_hr(ih)       = nanmedian(dT_leaf(idx));
        dS_hr(ih)       = nanmedian(delta_S(idx));
    end
    if sum(idxf) >= 3
        rs_F_hr(ih)    = nanmedian(rs_iPM_full(idxf));
        rs_F_q25(ih)   = prctile(rs_iPM_full(idxf), 25);
        rs_F_q75(ih)   = prctile(rs_iPM_full(idxf), 75);
    end
end

%% ==================== PLOT 1: Diurnal rs — 4 methods ====================
fig_num = fig_num + 1; figure(fig_num); clf;

hold on;
plot(hours_bin, rs_FG_hr, 'k-o', 'LineWidth',2, 'MarkerSize',4, ...
     'MarkerFaceColor','k', 'DisplayName','FG (Wehr)');
plot(hours_bin, rs_R_hr, 'r-s', 'LineWidth',2, 'MarkerSize',4, ...
     'MarkerFaceColor','r', 'DisplayName','iPM (G_{plate}, raw LE)');
plot(hours_bin, rs_S_hr, 'b-^', 'LineWidth',2, 'MarkerSize',4, ...
     'MarkerFaceColor','b', 'DisplayName','iPM (G_{surf}, raw LE)');
plot(hours_bin, rs_F_hr, 'm-d', 'LineWidth',2, 'MarkerSize',5, ...
     'MarkerFaceColor','m', 'DisplayName','iPM (G_{surf}, BR-corr LE)');
yline(70, '--', 'Color',[0.4 0.4 0.4], 'LineWidth',1.5, 'DisplayName','FAO 70');
yline(50, ':', 'Color',[0.2 0.7 0.2], 'LineWidth',1, 'DisplayName','Allen day 50');
hold off;
xlabel('Hour of Day (PST)'); ylabel('r_s [s/m]');
title('Diurnal r_s: Four Methods Compared');
legend('Location','northeast');
xlim([5 20]); ylim([0 500]);
grid on; set(gca, 'FontSize', 12);

%% ==================== PLOT 2: rs + EBC + storage ====================
fig_num = fig_num + 1; figure(fig_num); clf;

subplot(3,1,1);
hold on;
plot(hours_bin, rs_FG_hr, 'k-o', 'LineWidth',2, 'MarkerSize',4, ...
     'MarkerFaceColor','k', 'DisplayName','FG');
plot(hours_bin, rs_R_hr, 'r-s', 'LineWidth',2, 'MarkerSize',4, ...
     'MarkerFaceColor','r', 'DisplayName','iPM (raw)');
plot(hours_bin, rs_S_hr, 'b-^', 'LineWidth',2, 'MarkerSize',4, ...
     'MarkerFaceColor','b', 'DisplayName','iPM (S-corr)');
plot(hours_bin, rs_F_hr, 'm-d', 'LineWidth',2, 'MarkerSize',5, ...
     'MarkerFaceColor','m', 'DisplayName','iPM (full-corr)');
yline(70, '--', 'Color',[0.4 0.4 0.4], 'LineWidth',1.5);
hold off;
ylabel('r_s [s/m]'); xlim([5 20]); ylim([0 500]);
title('r_s, EBC, and Heat Storage by Hour');
legend('Location','northeast'); grid on; set(gca,'FontSize',11);

subplot(3,1,2);
hold on;
bar(hours_bin, EBC_raw_hr, 0.4, 'FaceColor',[0.9 0.6 0.6], 'FaceAlpha',0.5, ...
    'DisplayName','EBC (G_{plate})');
bar(hours_bin+0.4, EBC_corr_hr, 0.4, 'FaceColor',[0.6 0.6 0.9], 'FaceAlpha',0.5, ...
    'DisplayName','EBC (G_{surface})');
yline(1.0, 'k--');
hold off;
ylabel('EBC'); xlim([5 20]); ylim([0 1.5]);
legend('Location','southeast'); grid on; set(gca,'FontSize',11);

subplot(3,1,3);
hold on;
plot(hours_bin, dS_hr, 'm-^', 'LineWidth',1.5, 'MarkerSize',4, ...
     'MarkerFaceColor','m', 'DisplayName','\DeltaS');
plot(hours_bin, gap_raw_hr, 'r--', 'LineWidth',1, 'DisplayName','Gap (G_{plate})');
plot(hours_bin, gap_corr_hr, 'b--', 'LineWidth',1, 'DisplayName','Gap (G_{surface})');
yline(0, 'k--');
hold off;
ylabel('[W/m^2]'); xlabel('Hour of Day (PST)');
xlim([5 20]);
legend('Location','northeast'); grid on; set(gca,'FontSize',11);

%% ==================== PLOT 3: Scatter FG vs iPM ====================
fig_num = fig_num + 1; figure(fig_num); clf;

subplot(1,3,1);
scatter(rs_iPM_raw(valid), rs_FG(valid), 15, EBC_raw(valid), 'filled', ...
        'MarkerFaceAlpha',0.5);
hold on; plot([0 500],[0 500],'k--'); hold off;
colormap(jet); caxis([0.3 1.2]);
xlabel('iPM raw'); ylabel('FG');
title('vs iPM (G_{plate}, raw LE)');
axis equal; xlim([0 500]); ylim([0 500]);
grid on; set(gca,'FontSize',10);

subplot(1,3,2);
scatter(rs_iPM_Scorr(valid), rs_FG(valid), 15, EBC_corr(valid), 'filled', ...
        'MarkerFaceAlpha',0.5);
hold on; plot([0 500],[0 500],'k--'); hold off;
colormap(jet); caxis([0.3 1.2]);
xlabel('iPM S-corr'); ylabel('FG');
title('vs iPM (G_{surf}, raw LE)');
axis equal; xlim([0 500]); ylim([0 500]);
grid on; set(gca,'FontSize',10);

subplot(1,3,3);
scatter(rs_iPM_full(valid_full), rs_FG(valid_full), 15, EBC_corr(valid_full), ...
        'filled', 'MarkerFaceAlpha',0.5);
hold on; plot([0 500],[0 500],'k--'); hold off;
colormap(jet); cb = colorbar; ylabel(cb,'EBC'); caxis([0.3 1.2]);
xlabel('iPM full-corr'); ylabel('FG');
title('vs iPM (G_{surf}, BR LE)');
axis equal; xlim([0 500]); ylim([0 500]);
grid on; set(gca,'FontSize',10);

%% ==================== PLOT 4: Median rs by EBC threshold ====================
fig_num = fig_num + 1; figure(fig_num); clf;

ebc_thresholds = [0, 0.5, 0.7, 0.8, 0.9];
fprintf('\n%-12s %8s %8s %8s %8s %6s\n', ...
    'EBC_filter', 'FG', 'iPM_raw', 'iPM_Sc', 'iPM_full', 'N');
fprintf('%s\n', repmat('-',1,58));

rs_tab = NaN(length(ebc_thresholds), 4);
n_tab  = NaN(length(ebc_thresholds), 1);
for it = 1:length(ebc_thresholds)
    idx  = valid & EBC_corr >= ebc_thresholds(it) & EBC_corr <= 1.3;
    idxf = valid_full & EBC_corr >= ebc_thresholds(it) & EBC_corr <= 1.3;
    n_pts = sum(idx);
    if n_pts >= 3
        rs_tab(it,1) = nanmedian(rs_FG(idx));
        rs_tab(it,2) = nanmedian(rs_iPM_raw(idx));
        rs_tab(it,3) = nanmedian(rs_iPM_Scorr(idx));
        if sum(idxf) >= 3
            rs_tab(it,4) = nanmedian(rs_iPM_full(idxf));
        end
        n_tab(it) = n_pts;
        fprintf('EBC >= %.1f  %7.1f  %7.1f  %7.1f  %7.1f  %6d\n', ...
                ebc_thresholds(it), rs_tab(it,:), n_pts);
    end
end

bar_labels = arrayfun(@(x) sprintf('EBC>=%.1f',x), ebc_thresholds, 'UniformOutput',false);
bar_x = categorical(bar_labels);
bar_x = reordercats(bar_x, bar_labels);
b = bar(bar_x, rs_tab, 'grouped');
b(1).FaceColor = [0.2 0.2 0.2];   % FG
b(2).FaceColor = [0.9 0.3 0.3];   % iPM raw
b(3).FaceColor = [0.3 0.3 0.9];   % iPM S-corr
b(4).FaceColor = [0.8 0.2 0.8];   % iPM full
hold on;
yline(70, '--', 'Color',[0.4 0.4 0.4], 'LineWidth',1.5);
yline(50, ':', 'Color',[0.2 0.7 0.2], 'LineWidth',1);
hold off;
ylabel('Median r_s [s/m]');
title('Median r_s by EBC Threshold');
legend({'FG', 'iPM (raw)', 'iPM (S-corr)', 'iPM (full-corr)', 'FAO 70', 'Allen 50'}, ...
       'Location','northwest');
grid on; set(gca,'FontSize',12);

%% ==================== PLOT 5: TL - Ta ====================
fig_num = fig_num + 1; figure(fig_num); clf;

plot(hours_bin, dT_hr, 'k-o', 'LineWidth',2, 'MarkerSize',5, 'MarkerFaceColor','k');
hold on; yline(0, 'k--'); hold off;
xlabel('Hour of Day (PST)');
ylabel('T_{leaf} - T_{air} [°C]');
title('FG-derived Leaf-Air Temperature Difference');
grid on; set(gca,'FontSize',12);

%% ==================== Summary ====================
fprintf('\n========== Summary ==========\n');

idx_good  = valid & EBC_corr >= 0.7 & EBC_corr <= 1.3;
idxf_good = valid_full & EBC_corr >= 0.7 & EBC_corr <= 1.3;

fprintf('\nDaytime, EBC(corr) 0.7-1.3:\n');
fprintf('  FG:              median = %.1f s/m  (N=%d)\n', ...
    nanmedian(rs_FG(idx_good)), sum(idx_good));
fprintf('  iPM (G_plate):   median = %.1f s/m\n', nanmedian(rs_iPM_raw(idx_good)));
fprintf('  iPM (G_surf):    median = %.1f s/m\n', nanmedian(rs_iPM_Scorr(idx_good)));
fprintf('  iPM (full-corr): median = %.1f s/m  (N=%d)\n', ...
    nanmedian(rs_iPM_full(idxf_good)), sum(idxf_good));
fprintf('  Median TL-Ta = %.2f C\n', nanmedian(dT_leaf(idx_good)));

fprintf('\nAll valid daytime (N=%d / N_full=%d):\n', sum(valid), sum(valid_full));
fprintf('  FG:              median = %.1f s/m\n', nanmedian(rs_FG(valid)));
fprintf('  iPM (G_plate):   median = %.1f s/m\n', nanmedian(rs_iPM_raw(valid)));
fprintf('  iPM (G_surf):    median = %.1f s/m\n', nanmedian(rs_iPM_Scorr(valid)));
fprintf('  iPM (full-corr): median = %.1f s/m\n', nanmedian(rs_iPM_full(valid_full)));

fprintf('\nRef: FAO-56 daily=70, Allen day=50, night=200 s/m\n');
fprintf('==================================\n');
