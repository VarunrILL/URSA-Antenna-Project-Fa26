function [K, info] = gui_calibration_factor(f, cal)
%GUI_CALIBRATION_FACTOR  Gain-substitution correction for every frequency.
%   [K, info] = gui_calibration_factor(f, cal)
%
%   The calibrated field is  E = S21_AUT .* K, with
%       K(f) = 10^(G_ref(f)/20) / S21_ref(f)
%   so that  20*log10|E| = |S21_AUT| (dB) - |S21_ref| (dB) + G_ref (dBi).
%   This is the gain-substitution (gain-transfer) method, the same idea as
%   the OAM script:  PATTERN = 10^((SGH_Gain - Cal_Gain)/20) * S21,
%   but done per frequency.
%
%   f    frequencies in Hz (vector)
%   cal  struct with fields
%        .ref_mode      "none"     - no calibration, E = S21
%                       "constant" - S21_ref is one number, cal.ref_const_dB
%                       "sweep"    - S21_ref(f) from cal.ref_f / cal.ref_S21
%        .ref_const_dB  reference |S21| in dB (constant mode)
%        .ref_f         reference frequencies in Hz (sweep mode)
%        .ref_S21       reference complex S21 (sweep mode)
%        .ref_has_phase false if only the magnitude is known (EMQuest .rsp)
%        .horn_mode     "constant" or "table"
%        .horn_gain_dBi gain of the reference horn (constant mode)
%        .horn_f, .horn_G   frequency (Hz) and gain (dBi) table (table mode)
%
%   K     [Nf x 1] complex factor
%   info  .calibrated (logical), .text (description), .warnings (string array)

f = double(f(:));
info.calibrated = false;
info.text       = "No calibration: values are |S21| in dB.";
info.warnings   = strings(0, 1);
K = ones(size(f));

if isempty(cal) || ~isfield(cal, 'ref_mode') || string(cal.ref_mode) == "none"
    return
end

% ---- reference horn gain G_ref(f) in dBi
[Gh, wh] = hornGain(f, cal);
info.warnings = [info.warnings; wh];

switch string(cal.ref_mode)
    case "constant"
        K = 10.^((Gh - cal.ref_const_dB)/20);
        info.text = sprintf("Gain substitution: reference |S21| = %.3f dB (constant), %s", ...
            cal.ref_const_dB, hornText(cal));

    case "sweep"
        if ~isfield(cal, 'ref_f') || isempty(cal.ref_f)
            error('gui:noReference', 'Calibration mode is "sweep" but no reference sweep is loaded.');
        end
        fr = double(cal.ref_f(:));
        sr = cal.ref_S21(:);
        hasPh = ~isfield(cal, 'ref_has_phase') || cal.ref_has_phase;
        if numel(fr) == 1
            magdB = repmat(20*log10(abs(sr)), size(f));
            ph    = repmat(angle(sr), size(f));
        else
            magdB = interp1(fr, 20*log10(abs(sr)), f, 'linear');
            ph    = interp1(fr, unwrap(angle(sr)), f, 'linear');
            out   = isnan(magdB);
            if any(out)
                info.warnings(end+1, 1) = sprintf( ...
                    "%d measurement frequencies are outside the reference sweep (%.3f-%.3f GHz); the nearest reference value was used.", ...
                    nnz(out), fr(1)/1e9, fr(end)/1e9);
                magdB(out) = interp1(fr, 20*log10(abs(sr)), f(out), 'nearest', 'extrap');
                ph(out)    = interp1(fr, unwrap(angle(sr)), f(out), 'nearest', 'extrap');
            end
        end
        if ~hasPh
            ph = zeros(size(f));        % magnitude-only reference: keep the AUT phase as measured
        end
        ref = 10.^(magdB/20) .* exp(1i*ph);
        K = 10.^(Gh/20) ./ ref;
        src = "";
        if isfield(cal, 'ref_source'), src = string(cal.ref_source); end
        info.text = sprintf("Gain substitution: reference sweep %s, %s", src, hornText(cal));

    otherwise
        error('gui:badRefMode', 'Unknown calibration mode "%s".', string(cal.ref_mode));
end
info.calibrated = true;
end

% -------------------------------------------------------------------------
function [Gh, w] = hornGain(f, cal)
w = strings(0, 1);
mode = "constant";
if isfield(cal, 'horn_mode'), mode = string(cal.horn_mode); end
if mode == "table"
    if ~isfield(cal, 'horn_f') || isempty(cal.horn_f)
        error('gui:noHornTable', 'Reference horn gain mode is "table" but no table is loaded.');
    end
    hf = double(cal.horn_f(:));
    hg = double(cal.horn_G(:));
    if numel(hf) == 1
        Gh = repmat(hg, size(f));
        return
    end
    Gh  = interp1(hf, hg, f, 'linear');
    out = isnan(Gh);
    if any(out)
        w(end+1, 1) = sprintf( ...
            "%d frequencies are outside the horn gain table (%.3f-%.3f GHz); the nearest table value was used.", ...
            nnz(out), hf(1)/1e9, hf(end)/1e9);
        Gh(out) = interp1(hf, hg, f(out), 'nearest', 'extrap');
    end
else
    Gh = repmat(double(cal.horn_gain_dBi), size(f));
end
end

function t = hornText(cal)
if isfield(cal, 'horn_mode') && string(cal.horn_mode) == "table"
    src = "";
    if isfield(cal, 'horn_source'), src = string(cal.horn_source); end
    t = "reference horn gain from table " + src;
else
    t = sprintf("reference horn gain %.3f dBi", cal.horn_gain_dBi);
end
end
