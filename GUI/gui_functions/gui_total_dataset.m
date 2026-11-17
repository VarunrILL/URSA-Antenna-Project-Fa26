function T = gui_total_dataset(A, B)
%GUI_TOTAL_DATASET  Combine two orthogonal polarizations into total gain.
%   T = gui_total_dataset(DS_theta, DS_phi)
%   |E_total|^2 = |E_theta|^2 + |E_phi|^2  (power adds for orthogonal
%   polarizations). Both datasets must be on the same theta, phi and
%   frequency points. The phase of the total has no meaning (has_phase = false).

if A.pol == B.pol
    warning('gui:samePol', 'Both datasets are "%s"-pol; the total is only meaningful for two orthogonal polarizations.', A.pol);
end
if ~sameGrid(A.theta, B.theta) || ~sameGrid(A.phi, B.phi) || ~sameGrid(A.f, B.f)
    error('gui:gridMismatch', ...
        ['"%s" and "%s" are not on the same theta/phi/frequency points, so they ' ...
         'cannot be added. Measure both polarizations with the same settings.'], A.name, B.name);
end

Et = sqrt(abs(A.E).^2 + abs(B.E).^2);
meta.parts = [A.name, B.name];
T = gui_make_dataset("Total (" + A.name + " + " + B.name + ")", "Total", A.source, ...
    A.f, A.theta, A.phi, Et, 'calibrated', A.calibrated && B.calibrated, ...
    'has_phase', false, 'meta', meta);
end

function tf = sameGrid(a, b)
tf = numel(a) == numel(b) && all(abs(a(:) - b(:)) <= 1e-6*max(1, max(abs(a(:)))));
end
