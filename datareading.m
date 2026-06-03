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
subplot(2,1,2)
plot(tv, dataOut.LWin_Avg, 'r-'); hold on;
plot(tv, dataOut.LWout_Avg, 'b-');
ylabel('W/m^2'); legend('LW_{in}', 'LW_{out}');
title('Longwave Radiation'); grid on;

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

% -- Soil Heat Flux Plates Comparison --
figure(2)
plot(tv, dataOut.SHF_Ref_Avg, 'k-', 'LineWidth', 1.5); hold on;
plot(tv, dataOut.SHF_ch2_Avg, '-');
plot(tv, dataOut.SHF_ch3_Avg, '-');
plot(tv, dataOut.SHF_ch4_Avg, '-');
plot(tv, dataOut.SHF_ch5_Avg, '-');
plot(tv, dataOut.SHF_ch6_Avg, '-');
plot(tv, dataOut.SHF_ch7_Avg, '-');
plot(tv, dataOut.SHF_Avg_Avg, 'k--', 'LineWidth', 2);
ylabel('W/m^2'); title('Soil Heat Flux Plates');
legend('SHF\_Ref (HFP01)', 'SHF\_ch2', 'SHF\_ch3', 'SHF\_ch4', ...
       'SHF\_ch5', 'SHF\_ch6', 'SHF\_ch7', 'Average');
grid on;

% -- ET --
figure(3)
plot(tv, dataOut.et_l, 'm-');
ylabel('ET [mm]'); title('Evapotranspiration');
grid on;

% -- Meteorological --
figure(4)
subplot(3,1,1)
plot(tv, dataOut.ta_l, 'r-');
ylabel('°C'); title('Air Temperature'); grid on;
subplot(3,1,2)
plot(tv, dataOut.rh_l, 'b-');
ylabel('%'); title('Relative Humidity'); grid on;
subplot(3,1,3)
plot(tv, dataOut.vpd_l, 'm-');
ylabel('kPa'); title('VPD'); grid on;