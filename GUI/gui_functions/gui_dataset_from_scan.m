function DS = gui_dataset_from_scan(result, cal, pol, name, meta)
%GUI_DATASET_FROM_SCAN  Turn a sphere-scan result into a calibrated dataset.
%   DS = gui_dataset_from_scan(result, cal, pol, name, meta)
%
%   result  output of ursa_scan_sphere (or a struct with the same fields):
%           .S (theta_idx, phi_idx, freq_idx) complex S21, .f (Hz),
%           .theta_vals, .phi_vals (deg), optional .outfile
%   cal     calibration struct (see gui_calibration_factor). [] = none.
%   pol     "Theta", "Phi" or "Unknown"
%   name    name for the Results list
%   meta    struct of extra information (optional)

if nargin < 5 || isempty(meta), meta = struct(); end
if ~isfield(result, 'S') || isempty(result.S)
    error('gui:noData', 'The scan result has no S21 data.');
end

S = result.S;
f = double(result.f(:));
[K, info] = gui_calibration_factor(f, cal);
E = S .* reshape(K, 1, 1, []);

file = "";
if isfield(result, 'outfile'), file = string(result.outfile); end

meta.cal_text     = info.text;
meta.cal_warnings = info.warnings;

DS = gui_make_dataset(name, pol, "GUI scan", f, result.theta_vals, result.phi_vals, E, ...
    'S21', S, 'cal', cal, 'calibrated', info.calibrated, 'has_phase', true, ...
    'meta', meta, 'file', file);
end
