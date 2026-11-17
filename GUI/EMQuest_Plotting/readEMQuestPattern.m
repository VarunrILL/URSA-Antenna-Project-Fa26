function S = readEMQuestPattern(file, phiRes)
% READEMQUESTPATTERN  Read an EMQuest pattern export ("...TableData.csv")
% URSA Antenna GUI Project - Bernhard Group
%
%   S = readEMQuestPattern(file)          % resample phi on a 1 deg grid
%   S = readEMQuestPattern(file, phiRes)  % resample phi on a phiRes grid
%
% EMQuest "Vector Two-Axis Single-Polarization Pattern Measurement" exports
% contain three sections:
%   "<Pol> Log Magnitude" - one block per frequency, gain in dBi
%   "<Pol> Phase"         - one block per frequency, phase in deg
%   "<Pol> Attributes"    - EMQuest summary values per frequency
%                           (TRP, efficiency, peak gain, beamwidth, ...)
% Each block has one column PAIR (Phi angle, value) per theta angle.
% Phi is sampled on-the-fly while the turntable spins, so every theta
% column has its own (non-uniform) set of phi points. This function
% resamples every theta column onto one uniform phi grid so the two
% polarizations can be plotted and combined directly.
%
% Output struct S:
%   S.file, S.pol ('Theta' or 'Phi'), S.info (text from the file header)
%   S.freq       [Nf x 1]       frequencies (MHz)
%   S.theta      [1 x Nt]       theta angles (deg), as measured
%   S.phi        [1 x Np]       uniform phi grid (deg), 0:phiRes:360-phiRes
%   S.gain_dB    [Nt x Np x Nf] gain (dBi), resampled
%   S.phase_deg  [Nt x Np x Nf] phase (deg), resampled
%   S.E          [Nt x Np x Nf] complex field 10^(G/20)*exp(1j*phase)
%   S.raw        raw samples [Nr x Nt x Nf] (NaN padded):
%                .phi  .gain_dB  .phi_phase  .phase_deg
%   S.attributes table of EMQuest summary values (one row per frequency).
%                Original names are in S.attributes.Properties.VariableDescriptions

if nargin < 2 || isempty(phiRes)
    phiRes = 1;
end

%% Read file as text
txt   = fileread(file);
lines = splitlines(string(txt));

%% Header information
S.file = file;
S.info.FileName   = headerField(lines, "File Name:");
S.info.TestMethod = headerField(lines, "Test Method:");
S.info.StartTime  = headerField(lines, "Test Start Time:");
S.info.EndTime    = headerField(lines, "Test End Time:");
iC = find(startsWith(lines, "Comments:"), 1);
iP = find(startsWith(lines, "Post-Processing"), 1);
if ~isempty(iC) && ~isempty(iP)
    com = strtrim(lines(iC+1:iP-1));
    S.info.Comments = strjoin(com(com ~= ""), " ");
else
    S.info.Comments = "";
end

%% Locate sections and frequency blocks
% Section title lines do not start with a comma, e.g. "Theta Phase,Frequency  (MHz),..."
secIdx  = find(~startsWith(lines, ",") & contains(lines, "Frequency"));
secName = extractBefore(lines(secIdx), ",");
magSec  = secIdx(contains(secName, "Log Magnitude"));
phSec   = secIdx(contains(secName, "Phase"));
attSec  = secIdx(contains(secName, "Attributes"));
if isempty(magSec)
    error('readEMQuestPattern:format', 'No "Log Magnitude" section found in %s', file);
end
S.pol = char(strtrim(extractBefore(secName(secIdx == magSec(1)), "Log Magnitude")));
if isempty(phSec),  phSec  = numel(lines) + 1; end
if isempty(attSec), attSec = numel(lines) + 1; end

% Block header lines look like ",2000,Theta Angle  (deg),0,,2,,4,..."
hdrIdx = find(startsWith(lines, ",") & contains(lines, "Theta Angle"));
nField = count(lines(hdrIdx(1)), ",") + 1;

magBlk = hdrIdx(hdrIdx > magSec(1) & hdrIdx < phSec(1));
phBlk  = hdrIdx(hdrIdx > phSec(1)  & hdrIdx < attSec(1));

%% Parse every block
[S.freq, S.theta, rawPhiM, rawGain] = parseBlocks(lines, magBlk, hdrIdx, secIdx, nField);
if ~isempty(phBlk)
    [fP, ~, rawPhiP, rawPhase] = parseBlocks(lines, phBlk, hdrIdx, secIdx, nField);
    if ~isequal(fP, S.freq)
        error('readEMQuestPattern:format', 'Magnitude and phase frequencies do not match.');
    end
else
    rawPhiP  = rawPhiM;
    rawPhase = zeros(size(rawGain));
end

S.raw.phi       = rawPhiM;
S.raw.gain_dB   = rawGain;
S.raw.phi_phase = rawPhiP;
S.raw.phase_deg = rawPhase;

%% Resample onto a uniform phi grid
S.phi = 0:phiRes:(360 - phiRes);
Nf = numel(S.freq); Nt = numel(S.theta); Np = numel(S.phi);
S.gain_dB   = zeros(Nt, Np, Nf);
S.phase_deg = zeros(Nt, Np, Nf);
for f = 1:Nf
    for t = 1:Nt
        % Magnitude: interpolate the dB values (shape-preserving, no overshoot)
        S.gain_dB(t,:,f) = periodicInterp(rawPhiM(:,t,f), rawGain(:,t,f), S.phi);
        % Phase: interpolate the unit phasor so the +/-180 deg wrap is handled
        u  = exp(1i*deg2rad(rawPhase(:,t,f)));
        ur = periodicInterp(rawPhiP(:,t,f), real(u), S.phi);
        ui = periodicInterp(rawPhiP(:,t,f), imag(u), S.phi);
        S.phase_deg(t,:,f) = rad2deg(angle(ur + 1i*ui));
    end
end
S.E = 10.^(S.gain_dB./20) .* exp(1i*deg2rad(S.phase_deg));

%% Attributes (EMQuest summary values)
S.attributes = table();
if attSec(1) <= numel(lines)
    S.attributes = parseAttributes(lines, attSec(1));
end

end

%% ------------------------------------------------------------------------
function val = headerField(lines, key)
% Return the text after "key" on the first header line that contains it
i = find(contains(lines, key), 1);
if isempty(i)
    val = "";
else
    val = strtrim(extractAfter(lines(i), key));
end
end

%% ------------------------------------------------------------------------
function [freq, theta, rawPhi, rawVal] = parseBlocks(lines, blk, hdrIdx, secIdx, nField)
% Parse a list of frequency blocks into NaN-padded 3D arrays [Nr x Nt x Nf]
nB    = numel(blk);
freq  = zeros(nB, 1);
cellP = cell(nB, 1);
cellV = cell(nB, 1);
for k = 1:nB
    h = blk(k);
    H = split(lines(h), ",", 2);
    freq(k) = str2double(H(2));
    th = str2double(H(4:2:end));
    th = th(~isnan(th));
    if k == 1
        theta = th;
    end
    nT = numel(th);

    % data rows run until the next block header or section title
    stop = min([hdrIdx(hdrIdx > h); secIdx(secIdx > h); numel(lines) + 1]);
    rows = lines(h+2:stop-1);
    rows = rows(startsWith(rows, ",") & count(rows, ",") == nField - 1);
    D = str2double(split(rows, ",", 2));
    D = D(any(~isnan(D), 2), :);          % drop empty rows

    cellP{k} = D(:, 3:2:(2*nT + 1));     % phi angle columns
    cellV{k} = D(:, 4:2:(2*nT + 2));     % value columns (gain or phase)
end

% pack into padded arrays
Nr = max(cellfun(@(x) size(x, 1), cellP));
Nt = numel(theta);
rawPhi = nan(Nr, Nt, nB);
rawVal = nan(Nr, Nt, nB);
for k = 1:nB
    n = size(cellP{k}, 1);
    rawPhi(1:n, :, k) = cellP{k};
    rawVal(1:n, :, k) = cellV{k};
end
end

%% ------------------------------------------------------------------------
function vq = periodicInterp(p, v, pq)
% Interpolate v(p) (p in degrees, any order, may contain repeats and
% values slightly past 360) onto pq, treating phi as periodic.
ok = ~isnan(p) & ~isnan(v);
% wrap into [0,360) and round to 1e-4 deg so that e.g. 360.1 and 0.1 are
% recognised as the same angle (the positioner resolution is 0.05 deg)
p  = round(mod(p(ok), 360)*1e4)/1e4;
p(p >= 360) = p(p >= 360) - 360;
v  = v(ok);
if isempty(p)
    vq = nan(size(pq));
    return
end
[p, ~, g] = unique(p(:));            % sort and merge repeated angles
v = accumarray(g, v(:), [], @mean);
if isscalar(p)
    vq = repmat(v, size(pq));
    return
end
pp = [p - 360; p; p + 360];          % wrap so 359 -> 0 interpolates correctly
vv = [v; v; v];
vq = interp1(pp, vv, pq, 'pchip');
end

%% ------------------------------------------------------------------------
function T = parseAttributes(lines, a)
% Parse the "<Pol> Attributes" section into a table (one row per frequency)
H    = split(lines(a), ",", 2);
fA   = str2double(H(3:end));
keep = ~isnan(fA);
T    = table(fA(keep).', 'VariableNames', {'Frequency_MHz'});
desc = {'Frequency (MHz)'};

rows = lines(a+1:end);
rows = rows(startsWith(rows, ","));
for r = 1:numel(rows)
    F    = split(rows(r), ",", 2);
    name = strtrim(F(2));
    if numel(F) < numel(H) || name == ""
        continue
    end
    vals = str2double(F(3:numel(H)));
    vals = vals(keep);
    if all(isnan(vals))
        continue                          % e.g. "Point Values" label row
    end
    vn = matlab.lang.makeValidName(char(name));
    vn = matlab.lang.makeUniqueStrings(vn, T.Properties.VariableNames);
    T.(vn) = vals.';
    desc{end+1} = char(name); %#ok<AGROW>
end
T.Properties.VariableDescriptions = desc;
end
