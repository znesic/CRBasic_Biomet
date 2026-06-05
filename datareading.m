[~,~,~,dataOut] = fr_read_TOA5_file("C:\Campbellsci\PC400\CR1000XSeries_Table_30m.dat")
%% Check Data Quality
tv = datetime(dataOut.TimeVector, 'convertfrom', 'datenum');

% -- Radiation Components --
figure(1)
subplot(2,1,1)
plot(tv, dataOut.SWin_Avg, 'r-'); hold on;
plot(tv, dataOut.SWout_Avg, 'b-');
ylabel('W/m^2'); legend('SW_{in}', 'SW_{out}');
title('Shortwave Radiation'); grid on;
ylim([-50 1000]);
subplot(2,1,2)
plot(tv, dataOut.LWin_Avg, 'r-'); hold on;
plot(tv, dataOut.LWout_Avg, 'b-');
ylabel('W/m^2'); legend('LW_{in}', 'LW_{out}')
ylim([-50 1000]);
% -- Net Radiation --
title('Longwave Radiation'); grid on;
figure(2)
Rnet = (dataOut.SWin_Avg - dataOut.SWout_Avg) + (dataOut.LWin_Avg - dataOut.LWout_Avg);
plot(tv, Rnet, 'k-', 'LineWidth', 1.2);
ylabel('W/m^2');
title('Net Radiation');
grid on;

% % -- Soil Heat Flux Plates Comparison -- 3hfp
% figure(2)
% plot(tv, dataOut.SHF_A_Avg, '-'); hold on;
% plot(tv, dataOut.SHF_B_Avg, '-');
% plot(tv, dataOut.SHF_C_Avg, '-');
% plot(tv, dataOut.SHF_Ref_Avg, '-');
% plot(tv, dataOut.SHF_Avg_Avg, 'k--', 'LineWidth', 2);
% ylabel('W/m^2'); title('Soil Heat Flux Plates');
% legend('SHF\_A', 'SHF\_B', 'SHF\_C', 'SHF\_Ref', 'Average');
% grid on;

% % -- Soil Heat Flux Plates Comparison --
% figure(2)
% plot(tv, dataOut.SHF_Ref_Avg, 'k-', 'LineWidth', 1.5); hold on;
% plot(tv, dataOut.SHF_ch2_Avg, '-');
% plot(tv, dataOut.SHF_ch3_Avg, '-');
% plot(tv, dataOut.SHF_ch4_Avg, '-');
% plot(tv, dataOut.SHF_ch5_Avg, '-');
% plot(tv, dataOut.SHF_ch6_Avg, '-');
% plot(tv, dataOut.SHF_ch7_Avg, '-');
% plot(tv, dataOut.SHF_Avg_Avg, 'k--', 'LineWidth', 2);
% ylabel('W/m^2'); title('Soil Heat Flux Plates');
% legend('SHF\_Ref (HFP01)', 'SHF\_ch2', 'SHF\_ch3', 'SHF\_ch4', ...
%        'SHF\_ch5', 'SHF\_ch6', 'SHF\_ch7', 'Average');
% grid on;
% -- Soil Heat Flux Plates Comparison --
figure(3)

% Flip ch3 and ch5 (plates installed upside down)
SHF_ch3_corr = -dataOut.SHF_ch3_Avg;
SHF_ch5_corr = -dataOut.SHF_ch5_Avg;

% Recalculate average with corrected signs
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
ylabel('W/m^2'); title('Soil Heat Flux Plates');
legend('SHF\_Ref (HFP01)', 'SHF\_ch2', 'SHF\_ch3', 'SHF\_ch4', ...
       'SHF\_ch5', 'SHF\_ch6', 'SHF\_ch7', 'Average');
grid on;
% -- ET --
figure(4)
plot(tv, dataOut.et_l, 'm-');
ylabel('ET [mm]'); title('Evapotranspiration');
grid on;

% -- Meteorological --
figure(5)
subplot(3,1,1)
plot(tv, dataOut.ta_l, 'r-');
ylabel('°C'); title('Air Temperature'); grid on;
subplot(3,1,2)
plot(tv, dataOut.rh_l, 'b-');
ylabel('%'); title('Relative Humidity'); grid on;
subplot(3,1,3)
plot(tv, dataOut.vpd_l, 'm-');
ylabel('kPa'); title('VPD'); grid on;
%% ===== Calibration Regression (Yao's method) =====
% 只取 Jun 04 17:00 之后的数据
t_start = datetime(2026, 6, 4, 17, 0, 0);
idx = tv >= t_start;

ref = dataOut.SHF_Ref_Avg(idx);   % W/m², 已标定

channels = {'ch2','ch3','ch4','ch5','ch6','ch7'};
flip_sign = [1, 1, 1, 1, 1, 1];   
current_mult = 7.0;

figure(6)
sgtitle('SHF Calibration Regression');

for i = 1:6
    chName = ['SHF_' channels{i} '_Avg'];
    raw_mV = flip_sign(i) * dataOut.(chName)(idx) / current_mult;

    % 去 NaN
    valid = ~isnan(ref) & ~isnan(raw_mV);
    x = ref(valid);
    y = raw_mV(valid);

    % 强制过原点: y = k*x
    k = x \ y;
    new_mult = 1 / k;
    y_pred = k * x;
    SS_res = sum((y - y_pred).^2);
    SS_tot = sum((y - mean(y)).^2);
    R2 = 1 - SS_res / SS_tot;

    % 不强制过原点（检查截距）
    p = polyfit(x, y, 1);

    subplot(2,3,i);
    scatter(x, y, 8, '.');
    hold on;
    xx = linspace(min(x), max(x), 100);
    plot(xx, k*xx, 'r-', 'LineWidth', 1.5);
    title(sprintf('%s: mult=%.3f, R^2=%.4f', channels{i}, new_mult, R2));
    xlabel('SHF\_Ref (W/m^2)');
    ylabel('raw mV');
    grid on;

    fprintf('%s: mult = %.4f W/(m2·mV), R2 = %.4f, intercept = %.4f mV\n', ...
        channels{i}, new_mult, R2, p(2));
end
%% ===== Flux Ratio Time Series (Andy's request) =====
t_start = datetime(2026, 6, 4, 17, 0, 0);
idx = tv >= t_start;
ref = dataOut.SHF_Ref_Avg(idx);
tv_cal = tv(idx);
channels = {'ch2','ch3','ch4','ch5','ch6','ch7'};
flip_ch = [1, -1, 1, -1, 1, 1];

figure(7)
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
title('Ratio of Peltier Cooler Fluxes to Hukseflux Plate');
legend('Location', 'best');
grid on;