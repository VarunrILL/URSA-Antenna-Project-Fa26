function gui_export_fields(A, B, file)
%GUI_EXPORT_FIELDS  Save E_theta / E_phi (and Ludwig-3 E_x / E_y) to a .mat file.
%   gui_export_fields(DS_theta, DS_phi, 'fields.mat')
%   Same variables and layout as PreProcess_Results.m, so existing
%   post-processing (e.g. OAM analysis) can load it directly:
%       freq (Hz), freq_MHz, theta, phi (deg),
%       E_theta, E_phi, E_x, E_y   all (theta_idx, phi_idx, freq_idx)

if A.pol == "Phi" && B.pol == "Theta"
    [A, B] = deal(B, A);
end
if A.pol ~= "Theta" || B.pol ~= "Phi"
    error('gui:export', 'Select one Theta-pol and one Phi-pol dataset (got %s and %s).', A.pol, B.pol);
end
if ~A.has_phase || ~B.has_phase
    error('gui:export', 'Both datasets need phase data.');
end
if ~isequal(size(A.E), size(B.E)) || max(abs(A.theta - B.theta)) > 1e-6 || ...
        max(abs(A.phi - B.phi)) > 1e-6 || max(abs(A.f - B.f)) > 1e-3
    error('gui:export', 'The two datasets are not on the same theta/phi/frequency points.');
end

freq     = A.f;
freq_MHz = A.f/1e6;
theta    = A.theta;
phi      = A.phi;
E_theta  = A.E;
E_phi    = B.E;
PHI = reshape(phi, 1, []);              % broadcasts over theta and frequency
E_x = E_theta.*cosd(PHI) - E_phi.*sind(PHI);   % Ludwig-3 co/cross components
E_y = E_theta.*sind(PHI) + E_phi.*cosd(PHI);
calibrated = A.calibrated && B.calibrated;
save(file, 'freq', 'freq_MHz', 'theta', 'phi', 'E_theta', 'E_phi', 'E_x', 'E_y', 'calibrated');
end
