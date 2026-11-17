function DS = gui_make_dataset(name, pol, source, f, theta, phi, E, varargin)
%GUI_MAKE_DATASET  Build the pattern "dataset" struct used everywhere in the GUI.
%   DS = gui_make_dataset(name, pol, source, f, theta, phi, E)
%   DS = gui_make_dataset(..., 'S21', S, 'cal', cal, 'calibrated', true, ...
%                              'has_phase', true, 'meta', meta, 'file', file)
%
%   name     text shown in the Results list
%   pol      "Theta", "Phi", "Total" or "Unknown"
%   source   "GUI scan", "EMQuest", ...
%   f        frequencies in Hz          -> DS.f      [Nf x 1]
%   theta    theta angles in degrees    -> DS.theta  [1 x Nt]
%   phi      phi angles in degrees      -> DS.phi    [1 x Np]
%   E        complex field, E(theta_idx, phi_idx, freq_idx). When the data is
%            calibrated, 20*log10(abs(E)) is the gain in dBi. When it is not,
%            it is |S21| in dB.
%
%   Optional:
%   S21        raw complex S21, same size as E (kept so the data can be
%              re-calibrated later). Empty for EMQuest data.
%   cal        calibration struct that was applied (see gui_calibration_factor)
%   calibrated true if E is in gain units (dBi)
%   has_phase  false if the phase of E has no meaning (e.g. total gain)
%   meta       struct with anything else (AUT name, operator, times, settings)
%   file       file the data came from

p = inputParser;
addParameter(p, 'S21', []);
addParameter(p, 'cal', []);
addParameter(p, 'calibrated', true);
addParameter(p, 'has_phase', true);
addParameter(p, 'meta', struct());
addParameter(p, 'file', "");
parse(p, varargin{:});
r = p.Results;

theta = double(theta(:)).';
phi   = double(phi(:)).';
f     = double(f(:));
if size(E,1) ~= numel(theta) || size(E,2) ~= numel(phi) || size(E,3) ~= numel(f)
    error('gui:datasetSize', ...
        'E is %dx%dx%d but theta/phi/f have %d/%d/%d points.', ...
        size(E,1), size(E,2), size(E,3), numel(theta), numel(phi), numel(f));
end

DS.name       = string(name);
DS.pol        = string(pol);
DS.source     = string(source);
DS.file       = string(r.file);
DS.f          = f;
DS.theta      = theta;
DS.phi        = phi;
DS.E          = E;
DS.has_phase  = logical(r.has_phase);
DS.calibrated = logical(r.calibrated);
if DS.calibrated
    DS.units = "dBi";
else
    DS.units = "dB (|S21|)";
end
DS.S21  = r.S21;
DS.cal  = r.cal;
DS.meta = r.meta;
end
