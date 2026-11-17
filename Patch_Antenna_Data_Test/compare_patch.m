clear; clc; close all;

%% 1. Load the data
% Simulated: 1 header row. Column 1 = freq (GHz), column 2 = S11 (dB)
sim = readmatrix('Simulated_Patch.csv', 'NumHeaderLines', 1);
f_sim   = sim(:,1);          % already in GHz
s11_sim = sim(:,2);

% Measured: 7 header lines. Columns = freq (Hz), S11 (dB), S11 (deg)
meas = readmatrix('Measured_Patch.csv', 'NumHeaderLines', 7);
meas = meas(~isnan(meas(:,1)), :);   % drops the "END" line (shows up as NaN)
f_meas   = meas(:,1) / 1e9;          % convert Hz -> GHz
s11_meas = meas(:,2);

%% 2. Plot both on the same axes
figure('Color','w');
plot(f_sim,  s11_sim,  'b-', 'LineWidth', 2); hold on;
plot(f_meas, s11_meas, 'r--', 'LineWidth', 2);
grid on;
xlabel('Frequency (GHz)');
ylabel('|S_{11}| (dB)');
title('Patch Antenna S_{11}: Simulated vs. Measured');
legend('Simulated', 'Measured', 'Location', 'best');
set(gca, 'FontSize', 14);

%% 3. (Optional) Mark the -10 dB line
yline(-10, 'k:', '-10 dB', 'LineWidth', 1.5, 'HandleVisibility', 'off');

%% 4. (Optional) Find and print the resonant frequency of each
[min_sim,  i_sim]  = min(s11_sim);
[min_meas, i_meas] = min(s11_meas);
fprintf('Simulated: resonance at %.3f GHz (%.1f dB)\n', f_sim(i_sim),   min_sim);
fprintf('Measured:  resonance at %.3f GHz (%.1f dB)\n', f_meas(i_meas), min_meas);

%% 5. Save a high-res image for your slides
exportgraphics(gcf, 'S11_comparison.png', 'Resolution', 300);