% Reads the Theta- and Phi-polarization "TableData.csv" exports from
% EMQuest, resamples them onto a common (theta, phi) grid, and plots:
%   Figure 1 - Elevation cuts (full theta circle) at the requested phi planes
%   Figure 2 - Azimuth / conical cut (phi sweep) at the requested theta
%   Figure 3 - 3D total-gain pattern
%   Figure 4 - Gain and phase maps vs (theta, phi), plus raw sample locations
%   Figure 5 - Peak gain and radiation efficiency vs frequency
%   Figure 6 - Range calibration (reference horn) response
%
% Needs readEMQuestPattern.m and readEMQuestResponse.m in the same folder
% (or on the MATLAB path).

close all; clear; clc

%% User Inputs
% Data files. Leave dataDir = '' if the files are in the current folder.
% Set USE_FILE_DIALOG = true to pick the two CSV files with a dialog box.
dataDir   = '22_September_EMQuest_Data';
thetaFile = 'Transient_Slot_Radiation_Pattern_ThetaPol_2026.09.22.16.34.29TableData.csv';
phiFile   = 'Transient_Slot_Radiation_Pattern_PhiPol_2026.09.22.16.15.45TableData.csv';
calFile   = 'V-V_Horn_Calibration.rsp';   % set to '' to skip Figure 6
USE_FILE_DIALOG = false;

freq      = 4.0*10^9;   % Desired frequency in Hz. Will round to nearest measured frequency point.
PHI_CUTS  = [0 90];     % phi planes for the elevation cuts (deg)
THETA_CUT = [];         % theta for the azimuth/conical cut (deg). [] = theta of peak gain
phiresolution = 1;      % phi resolution used to resample the data (deg)

radial_lim = [-30 10];  % dBi range of the polar plots
color_lim  = [-30 10];  % dBi range of the color maps
dyn_range  = 30;        % dB shown in the 3D pattern (below the peak)

SAVE_MAT = false;       % true = save the parsed data to a .mat file

c1 = "#13294B";   % Illinois blue   -> Theta-pol
c2 = "#FF5F05";   % Illinois orange -> Phi-pol
c3 = "#000000";   % black           -> Total

%% File selection
if USE_FILE_DIALOG
    [files, dataDir] = uigetfile('*TableData.csv', ...
        'Select the Theta-pol AND Phi-pol TableData.csv files', 'MultiSelect', 'on');
    if ~iscell(files) || numel(files) ~= 2
        error('Select exactly two files (Theta-pol and Phi-pol).');
    end
    thetaFile = files{1};
    phiFile   = files{2};
end

%% Read data
fprintf('Reading %s ...\n', thetaFile);
TH = readEMQuestPattern(fullfile(dataDir, thetaFile), phiresolution);
fprintf('Reading %s ...\n', phiFile);
PH = readEMQuestPattern(fullfile(dataDir, phiFile), phiresolution);

% make sure TH really is the Theta-pol file (swap if the files were mixed up)
if strcmpi(TH.pol, 'Phi') && strcmpi(PH.pol, 'Theta')
    [TH, PH] = deal(PH, TH);
    warning('Files were swapped: using %s as Theta-pol.', TH.file);
end
if ~isequal(TH.freq, PH.freq) || ~isequal(TH.theta, PH.theta)
    error('Theta-pol and Phi-pol files do not have the same frequency/theta points.');
end

theta = TH.theta;    % [1 x Nt] deg
phi   = TH.phi;      % [1 x Np] deg
freqs = TH.freq;     % [Nf x 1] MHz

% Total gain = sum of the two orthogonal polarizations (in linear power)
Gtot_all = 10*log10(10.^(TH.gain_dB/10) + 10.^(PH.gain_dB/10));

%% Select frequency
freqMHz = freq/10^6;
[~, freqidx] = min(abs(freqs - freqMHz));
freqplot = freqs(freqidx);
fprintf('Requested %.1f MHz -> plotting %.1f MHz\n', freqMHz, freqplot);

Gth  = TH.gain_dB(:,:,freqidx);    % [Nt x Np]
Gph  = PH.gain_dB(:,:,freqidx);
Gtot = Gtot_all(:,:,freqidx);
Pth  = TH.phase_deg(:,:,freqidx);
Pph  = PH.phase_deg(:,:,freqidx);

% Peak of the total gain
[peakGain, idx] = max(Gtot(:));
[tPk, pPk] = ind2sub(size(Gtot), idx);
thetaPeak = theta(tPk);
PhiPeak   = phi(pPk);
fprintf('Peak total gain: %.2f dBi at theta = %g deg, phi = %g deg\n', peakGain, thetaPeak, PhiPeak);

if isempty(THETA_CUT)
    THETA_CUT = thetaPeak;
end

%% Figure 1 - Elevation cuts
figure('Name', 'Elevation Cuts', 'Position', [50 400 500*numel(PHI_CUTS) 450]);
for k = 1:numel(PHI_CUTS)
    [ang, g1] = elevationCut(Gth,  theta, phi, PHI_CUTS(k));
    [~,   g2] = elevationCut(Gph,  theta, phi, PHI_CUTS(k));
    [~,   g3] = elevationCut(Gtot, theta, phi, PHI_CUTS(k));

    pax = subplot(1, numel(PHI_CUTS), k, polaraxes);
    polarplot(pax, deg2rad(ang), max(g1, radial_lim(1)), 'LineWidth', 2, 'Color', c1); hold on
    polarplot(pax, deg2rad(ang), max(g2, radial_lim(1)), 'LineWidth', 2, 'Color', c2);
    polarplot(pax, deg2rad(ang), max(g3, radial_lim(1)), '--', 'LineWidth', 1.5, 'Color', c3);
    rlim(pax, radial_lim)
    pax.ThetaZeroLocation = 'top';
    pax.ThetaDir = 'clockwise';
    title(pax, sprintf('\\phi = %g\\circ / %g\\circ plane', PHI_CUTS(k), mod(PHI_CUTS(k)+180, 360)));
    legend(pax, 'G_\theta', 'G_\phi', 'G_{total}', 'Location', 'southoutside', 'Orientation', 'horizontal');
end
sgtitle(sprintf('Elevation cuts at %.0f MHz (angle shown = \\theta, right half = \\phi_0, left half = \\phi_0+180\\circ)', freqplot));

%% Figure 2 - Azimuth / conical cut
[~, tCut] = min(abs(theta - THETA_CUT));     % nearest measured theta
thetaCutUsed = theta(tCut);
phiC = [phi 360];

figure('Name', 'Azimuth Cut', 'Position', [100 50 1000 450]);
pax = subplot(1, 2, 1, polaraxes);
polarplot(pax, deg2rad(phiC), max(closeLoop(Gth(tCut,:)),  radial_lim(1)), 'LineWidth', 2, 'Color', c1); hold on
polarplot(pax, deg2rad(phiC), max(closeLoop(Gph(tCut,:)),  radial_lim(1)), 'LineWidth', 2, 'Color', c2);
polarplot(pax, deg2rad(phiC), max(closeLoop(Gtot(tCut,:)), radial_lim(1)), '--', 'LineWidth', 1.5, 'Color', c3);
rlim(pax, radial_lim)
pax.ThetaZeroLocation = 'right';
pax.ThetaDir = 'counterclockwise';
title(pax, sprintf('\\theta = %g\\circ cut (angle shown = \\phi)', thetaCutUsed));
legend(pax, 'G_\theta', 'G_\phi', 'G_{total}', 'Location', 'southoutside', 'Orientation', 'horizontal');

% Rectangular version with the raw (measured) samples on top
subplot(1, 2, 2);
plot(phiC, closeLoop(Gth(tCut,:)), 'LineWidth', 2, 'Color', c1); hold on
plot(phiC, closeLoop(Gph(tCut,:)), 'LineWidth', 2, 'Color', c2);
plot(TH.raw.phi(:,tCut,freqidx), TH.raw.gain_dB(:,tCut,freqidx), 'o', 'Color', c1, 'MarkerSize', 4);
plot(PH.raw.phi(:,tCut,freqidx), PH.raw.gain_dB(:,tCut,freqidx), 'o', 'Color', c2, 'MarkerSize', 4);
grid on; xlim([0 360]); xticks(0:45:360); ylim(radial_lim);
xlabel('\phi (deg)'); ylabel('Gain (dBi)');
title('Resampled curve (lines) vs measured samples (o)');
legend('G_\theta', 'G_\phi', 'G_\theta samples', 'G_\phi samples', 'Location', 'best');
sgtitle(sprintf('Azimuth cut at %.0f MHz', freqplot));

%% Figure 3 - 3D total-gain pattern
figure('Name', '3D Pattern', 'Position', [600 50 600 550]);
plot3DPattern(Gtot, theta, phi, dyn_range);
title(sprintf('Total gain at %.0f MHz (peak %.2f dBi)', freqplot, peakGain));

%% Figure 4 - Gain / phase maps
figure('Name', 'Pattern Maps', 'Position', [50 50 1400 700]);
mapData   = {Gth, Gph, Gtot, Pth, Pph};
mapTitles = {'G_\theta (dBi)', 'G_\phi (dBi)', 'G_{total} (dBi)', ...
             'Phase of E_\theta (deg)', 'Phase of E_\phi (deg)'};
axs = gobjects(1, 6);
for k = 1:5
    axs(k) = subplot(2, 3, k);
    imagesc(axs(k), phi, theta, mapData{k}); axis(axs(k), 'xy');
    xlabel(axs(k), '\phi (deg)'); ylabel(axs(k), '\theta (deg)'); title(axs(k), mapTitles{k});
    colorbar(axs(k));
    if k <= 3
        clim(axs(k), color_lim); colormap(axs(k), jet);
    else
        clim(axs(k), [-180 180]); colormap(axs(k), hsv);
    end
end
hold(axs(3), 'on');
plot(axs(3), PhiPeak, thetaPeak, 'wp', 'MarkerSize', 14, 'MarkerFaceColor', 'w');

% Where the positioner actually took samples (phi is sampled on-the-fly)
ax = subplot(2, 3, 6);
TT = repmat(theta, size(TH.raw.phi, 1), 1);     % theta of every raw sample
plot(ax, TH.raw.phi(:,:,freqidx), TT, '.', 'Color', c1, 'MarkerSize', 4);
xlim(ax, [0 360]); ylim(ax, [0 180]); grid(ax, 'on');
xlabel(ax, '\phi (deg)'); ylabel(ax, '\theta (deg)');
title(ax, 'Measured sample locations (Theta-pol)');
sgtitle(sprintf('Pattern maps at %.0f MHz', freqplot));

%% Figure 5 - Gain and efficiency vs frequency
Nf = numel(freqs);
peakTh = zeros(Nf,1); peakPh = zeros(Nf,1); peakTot = zeros(Nf,1);
effTh  = zeros(Nf,1); effPh  = zeros(Nf,1);
for f = 1:Nf
    peakTh(f)  = max(TH.gain_dB(:,:,f), [], 'all');
    peakPh(f)  = max(PH.gain_dB(:,:,f), [], 'all');
    peakTot(f) = max(Gtot_all(:,:,f), [], 'all');
    effTh(f)   = integrateGain(TH.gain_dB(:,:,f), theta, phi);
    effPh(f)   = integrateGain(PH.gain_dB(:,:,f), theta, phi);
end
effTot = effTh + effPh;

% EMQuest's own summary values (for comparison)
emqGainTh = getAttribute(TH.attributes, 'Gain (dBi)');
emqGainPh = getAttribute(PH.attributes, 'Gain (dBi)');
emqEffTh  = getAttribute(TH.attributes, 'Efficiency (%)');
emqEffPh  = getAttribute(PH.attributes, 'Efficiency (%)');

figure('Name', 'Gain vs Frequency', 'Position', [700 400 800 650]);
subplot(2, 1, 1);
plot(freqs/1e3, peakTot, 'LineWidth', 2, 'Color', c3, 'DisplayName', 'Total'); hold on
plot(freqs/1e3, peakTh,  'LineWidth', 1.5, 'Color', c1, 'DisplayName', '\theta-pol');
plot(freqs/1e3, peakPh,  'LineWidth', 1.5, 'Color', c2, 'DisplayName', '\phi-pol');
if ~isempty(emqGainTh) && ~isempty(emqGainPh)
    plot(freqs/1e3, emqGainTh, 'x', 'Color', c1, 'DisplayName', '\theta-pol (EMQuest)');
    plot(freqs/1e3, emqGainPh, 'x', 'Color', c2, 'DisplayName', '\phi-pol (EMQuest)');
end
xline(freqplot/1e3, ':', 'Plotted freq', 'HandleVisibility', 'off');
grid on; xlabel('Frequency (GHz)'); ylabel('Peak gain (dBi)');
legend('Location', 'best');
title('Peak gain vs frequency');

subplot(2, 1, 2);
plot(freqs/1e3, 100*effTot, 'LineWidth', 2, 'Color', c3, 'DisplayName', 'Total'); hold on
plot(freqs/1e3, 100*effTh,  'LineWidth', 1.5, 'Color', c1, 'DisplayName', '\theta-pol');
plot(freqs/1e3, 100*effPh,  'LineWidth', 1.5, 'Color', c2, 'DisplayName', '\phi-pol');
if ~isempty(emqEffTh) && ~isempty(emqEffPh)
    plot(freqs/1e3, emqEffTh + emqEffPh, 'kx', 'DisplayName', 'Total (EMQuest)');
end
xline(freqplot/1e3, ':', 'HandleVisibility', 'off');
grid on; xlabel('Frequency (GHz)'); ylabel('Radiation efficiency (%)');
legend('Location', 'best');
title('Radiation efficiency vs frequency (integrated over the sphere)');

%% Figure 6 - Range calibration response
if ~isempty(calFile)
    try
        CAL = readEMQuestResponse(fullfile(dataDir, calFile));
        figure('Name', 'Calibration', 'Position', [750 100 700 400]);
        plot(CAL.freq/1e3, CAL.resp_dB, 'LineWidth', 2, 'Color', c1);
        grid on; xlabel('Frequency (GHz)'); ylabel('Response (dB)');
        title(sprintf('Range calibration: %s', calFile), 'Interpreter', 'none');
    catch err
        warning('Could not read calibration file: %s', err.message);
    end
end

%% Summary in the Command Window
fprintf('\n--- %s ---\n', TH.info.TestMethod);
fprintf('Theta-pol measured: %s  to  %s\n', TH.info.StartTime, TH.info.EndTime);
fprintf('Phi-pol   measured: %s  to  %s\n', PH.info.StartTime, PH.info.EndTime);
fprintf('Comments: %s\n', TH.info.Comments);
fprintf('%d frequencies (%.0f-%.0f MHz), %d theta points, phi resampled every %g deg\n', ...
    Nf, freqs(1), freqs(end), numel(theta), phiresolution);
fprintf('At %.0f MHz: peak total gain %.2f dBi (theta %g, phi %g), efficiency %.1f %%\n', ...
    freqplot, peakGain, thetaPeak, PhiPeak, 100*effTot(freqidx));

%% Export parsed data
if SAVE_MAT
    [~, base] = fileparts(thetaFile);
    outFile = strcat(erase(base, 'TableData'), '_Parsed.mat');
    save(outFile, 'TH', 'PH', 'freqs', 'theta', 'phi', 'Gtot_all');
    fprintf('Saved %s\n', outFile);
end


%% ========================= Local functions =============================
function [ang, g] = elevationCut(G, theta, phi, phi0)
% Full great-circle cut through the poles in the phi0 / phi0+180 plane.
% ang runs 0..360 deg: 0..180 is theta on the phi0 side, 180..360 is
% (360 - theta) on the phi0+180 side.
g1  = interpPhi(G, phi, phi0);
g2  = interpPhi(G, phi, phi0 + 180);
ang = [theta(:); 360 - flipud(theta(:))];
g   = [g1; flipud(g2)];
end

function g = interpPhi(G, phi, phi0)
% Value of every theta row of G at azimuth phi0 (periodic in phi)
pp = [phi(:); 360];
GG = [G, G(:,1)];
g  = interp1(pp, GG.', mod(phi0, 360)).';
end

function y = closeLoop(y)
% Repeat the first point at the end so polar curves close at 360 deg
y = [y(:); y(1)].';
end

function eff = integrateGain(G_dB, theta, phi)
% Radiation efficiency of one polarization: (1/4pi) * integral of G over the sphere
Glin  = 10.^(G_dB/10);
Gc    = [Glin, Glin(:,1)];
inner = trapz(deg2rad([phi 360]), Gc, 2);                  % integrate over phi
eff   = trapz(deg2rad(theta(:)), inner .* sind(theta(:))) / (4*pi);
end

function v = getAttribute(T, name)
% Look up an EMQuest attribute by its original name, e.g. 'Gain (dBi)'
v = [];
if isempty(T), return; end
i = find(strcmp(T.Properties.VariableDescriptions, name), 1);
if ~isempty(i)
    v = T{:, i};
end
end

function plot3DPattern(G, theta, phi, dyn_range)
% 3D radiation pattern: radius = gain in dB above (peak - dyn_range)
Gmax = max(G(:));
Gp   = max([G, G(:,1)], Gmax - dyn_range);   % close the surface at phi = 360
r    = Gp - (Gmax - dyn_range);
[PHI, THETA] = meshgrid(deg2rad([phi 360]), deg2rad(theta));
X = r .* sin(THETA) .* cos(PHI);
Y = r .* sin(THETA) .* sin(PHI);
Z = r .* cos(THETA);
surf(X, Y, Z, Gp, 'EdgeColor', 'none', 'FaceAlpha', 0.95);
axis equal; grid on; colormap(jet);
cb = colorbar; cb.Label.String = 'Gain (dBi)';
clim([Gmax - dyn_range, Gmax]);
L = 1.1*dyn_range; hold on
plot3([0 L], [0 0], [0 0], 'k', 'LineWidth', 1.5); text(L, 0, 0, ' x');
plot3([0 0], [0 L], [0 0], 'k', 'LineWidth', 1.5); text(0, L, 0, ' y');
plot3([0 0], [0 0], [0 L], 'k', 'LineWidth', 1.5); text(0, 0, L, ' z (\theta = 0)');
xlabel('x'); ylabel('y'); zlabel('z');
view(135, 25); camlight headlight; lighting gouraud
end
