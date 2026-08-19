%% ===== 3. Soil Heat Storage Correction =====
% Purpose: Correct soil heat flux plate measurements for heat storage
%          in the soil layer above the plate (calorimetric method).
%
% Formula: G_surface = G_plate + delta_S
%          delta_S = Cv * dz * (dTs/dt)
%          Cv = rho_b * c_min + theta * rho_w * c_w
%
% Reference: Liebethal et al. (2005), Ochsner et al. (2007)
% =====================================================================

% --- Inputs from datalogger ---
% MODIFY: Change variable names to match your CRBasic program output
Ts    = dataOut.SoilTemp_5TM_Avg;   % [deg C] soil temperature at plate depth
theta = dataOut.VWC_Avg;             % [m3/m3] volumetric water content

% --- Site-specific parameters ---
% MODIFY: Adjust these values for your field site
rho_b = 1300;       % [kg/m3] bulk soil density (typical range: 1100-1600)
                     %         Determine by oven-drying a known-volume soil core
c_min = 840;        % [J/(kg K)] specific heat of dry mineral soil
                     %             Generally constant ~840, no change needed
dz    = 0.04;       % [m] soil heat flux plate burial depth
                     %     Common values: 0.04, 0.05, 0.08

% --- Physical constants (do NOT change) ---
rho_w = 1000;       % [kg/m3] density of water
c_w   = 4186;       % [J/(kg K)] specific heat of water

% --- Measurement interval ---
% MODIFY: Change if your logging interval is not 30 minutes
dt_sec = 1800;      % [s] logging interval (e.g., 3600 for 60-min, 900 for 15-min)

% --- Calculation ---
% Volumetric heat capacity [J/(m3 K)]
Cv = rho_b * c_min + theta * rho_w * c_w;

% Temperature rate of change [deg C / s] using central difference
dTs_dt = [NaN; (Ts(3:end) - Ts(1:end-2)) / (2*dt_sec); NaN];

% Heat storage change in 0-to-dz layer [W/m2]
delta_S = Cv .* dz .* dTs_dt;

% Corrected surface soil heat flux [W/m2]
% MODIFY: Replace G_plate with your heat flux plate variable name.
%         If using multiple plates, average them first, then add delta_S.
G_surface = G_plate + delta_S;

% --- Summary output ---
fprintf('\n===== Soil Heat Storage Correction =====\n');
fprintf('Mean |delta_S|: %.1f W/m2\n', mean(abs(delta_S(idx_period)), 'omitnan'));
fprintf('Mean G_plate: %.1f W/m2   Mean G_surface: %.1f W/m2\n', ...
    mean(G_plate(idx_period),'omitnan'), mean(G_surface(idx_period),'omitnan'));

fig_num = fig_num + 1; figure(fig_num)
plot(tv(idx_period), dTs_dt(idx_period), '.-', 'MarkerSize', 6);
yline(0, 'k--');
ylabel('dT_s/dt (deg C / s)');
xlabel('Time');
title('Soil Temperature Rate of Change (central difference)');
grid on;
%% ===== Daytime vs Nighttime rs Verification (Allen et al. 2006) =====
% Allen et al. (2006) recommend: daytime rs = 50 s/m, nighttime rs = 200 s/m

% Recalculate rs without the Rn > 50 filter so nighttime is included
rs_all_hours = calc_rs(LE);
rs_all_hours(~idx_period | LE < 5 | rs_all_hours < 0 | rs_all_hours > 2000) = NaN;

% Define daytime / nighttime
is_day_rs   = Rnet > 50;
is_night_rs = Rnet <= 0;

% Separate
rs_day   = rs_all_hours;  rs_day(~is_day_rs)   = NaN;
rs_night = rs_all_hours;  rs_night(~is_night_rs) = NaN;

%% ----- Figure 1: Time series, day vs night -----
fig_num = fig_num + 1; figure(fig_num);
plot(tv(idx_period), rs_day(idx_period),   '.', 'MarkerSize', 8, 'Color', [0.9 0.6 0.1]); hold on;
plot(tv(idx_period), rs_night(idx_period), '.', 'MarkerSize', 8, 'Color', [0.2 0.2 0.7]);
yline(50,  'r--', 'ASCE daytime = 50',  'LineWidth', 1.5);
yline(200, 'b--', 'ASCE nighttime = 200', 'LineWidth', 1.5);
ylabel('r_s (s/m)'); xlabel('Time');
title('Surface Resistance: Daytime vs Nighttime (Raw LE)');
ylim([0 1000]); grid on;
legend('Daytime (Rn > 50)', 'Nighttime (Rn \leq 0)', ...
    'ASCE day = 50', 'ASCE night = 200', 'Location', 'best');

%% ----- Figure 2: Diurnal composite, day vs night -----
hod_edges_dn = 0:0.5:24;
hod_ctr_dn   = 0.25:0.5:23.75;
n_bins_dn    = length(hod_ctr_dn);

rs_day_med   = NaN(1, n_bins_dn);
rs_night_med = NaN(1, n_bins_dn);
rs_day_q25   = NaN(1, n_bins_dn);  rs_day_q75   = NaN(1, n_bins_dn);
rs_night_q25 = NaN(1, n_bins_dn);  rs_night_q75 = NaN(1, n_bins_dn);

for i = 1:n_bins_dn
    mask_t = idx_period & hod_all >= hod_edges_dn(i) & hod_all < hod_edges_dn(i+1);

    vd = rs_day(mask_t);   vd = vd(~isnan(vd));
    vn = rs_night(mask_t); vn = vn(~isnan(vn));

    if length(vd) >= 3
        rs_day_med(i)  = median(vd);
        rs_day_q25(i)  = prctile(vd, 25);
        rs_day_q75(i)  = prctile(vd, 75);
    end
    if length(vn) >= 3
        rs_night_med(i)  = median(vn);
        rs_night_q25(i)  = prctile(vn, 25);
        rs_night_q75(i)  = prctile(vn, 75);
    end
end

fig_num = fig_num + 1; figure(fig_num);
% Daytime shading + median
fill([hod_ctr_dn, fliplr(hod_ctr_dn)], [rs_day_q25, fliplr(rs_day_q75)], ...
    [1 0.9 0.6], 'EdgeColor', 'none', 'FaceAlpha', 0.4); hold on;
plot(hod_ctr_dn, rs_day_med, '-', 'Color', [0.9 0.6 0.1], 'LineWidth', 2, ...
    'DisplayName', 'Daytime median');
% Nighttime shading + median
fill([hod_ctr_dn, fliplr(hod_ctr_dn)], [rs_night_q25, fliplr(rs_night_q75)], ...
    [0.6 0.6 1], 'EdgeColor', 'none', 'FaceAlpha', 0.4);
plot(hod_ctr_dn, rs_night_med, '-', 'Color', [0.2 0.2 0.7], 'LineWidth', 2, ...
    'DisplayName', 'Nighttime median');
yline(50,  'r--', 'ASCE day = 50',    'LineWidth', 1.5);
yline(200, 'b--', 'ASCE night = 200', 'LineWidth', 1.5);
ylabel('r_s (s/m)'); xlabel('Hour of Day (LST)');
title('Diurnal r_s: Daytime vs Nighttime');
xlim([0 24]); ylim([0 1000]); xticks(0:3:24); grid on;
legend('Location', 'north');

%% ----- Figure 3: Histograms side by side -----
rs_day_vals   = rs_day(idx_period);    rs_day_vals   = rs_day_vals(~isnan(rs_day_vals));
rs_night_vals = rs_night(idx_period);  rs_night_vals = rs_night_vals(~isnan(rs_night_vals));

fig_num = fig_num + 1; figure(fig_num);
subplot(1,2,1)
histogram(rs_day_vals, 30, 'FaceColor', [0.9 0.6 0.1]);
xline(50,  'r-',  sprintf('ASCE = 50'),  'LineWidth', 2);
xline(median(rs_day_vals), 'k--', sprintf('Median = %.0f', median(rs_day_vals)), 'LineWidth', 2);
xlabel('r_s (s/m)'); ylabel('Count');
title(sprintf('Daytime (n = %d)', length(rs_day_vals)));
xlim([0 500]); grid on;

subplot(1,2,2)
histogram(rs_night_vals, 30, 'FaceColor', [0.2 0.2 0.7]);
xline(200, 'r-',  sprintf('ASCE = 200'), 'LineWidth', 2);
xline(median(rs_night_vals), 'k--', sprintf('Median = %.0f', median(rs_night_vals)), 'LineWidth', 2);
xlabel('r_s (s/m)'); ylabel('Count');
title(sprintf('Nighttime (n = %d)', length(rs_night_vals)));
xlim([0 1500]); grid on;
sgtitle('r_s Distribution: Allen et al. (2006) Verification');

%% ----- Summary Statistics -----
fprintf('\n===== Daytime vs Nighttime rs (Allen et al. 2006 Verification) =====\n');
fprintf('%-12s %8s %8s %8s %8s %8s\n', 'Period', 'Mean', 'Median', 'Std', 'n', 'ASCE ref');
fprintf('%s\n', repmat('-', 1, 58));
fprintf('%-12s %8.1f %8.1f %8.1f %8d %8d\n', 'Daytime',  ...
    mean(rs_day_vals), median(rs_day_vals), std(rs_day_vals), length(rs_day_vals), 50);
fprintf('%-12s %8.1f %8.1f %8.1f %8d %8d\n', 'Nighttime', ...
    mean(rs_night_vals), median(rs_night_vals), std(rs_night_vals), length(rs_night_vals), 200);
fprintf('\nAllen et al. (2006) recommendation:\n');
fprintf('  Daytime (hourly):  rs = 50 s/m\n');
fprintf('  Nighttime (hourly): rs = 200 s/m\n');
fprintf('  Daily (24-h):      rs = 70 s/m\n');
