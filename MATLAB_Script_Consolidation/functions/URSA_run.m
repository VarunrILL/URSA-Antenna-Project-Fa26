%% URSA_run.m
% Lab script for the sphere scan. Run the sections one at a time with Ctrl+Enter,
% in order. Do NOT use the green Run button: it would start the scan.
%
% Before you start: calibrate the VNA by hand, on the sweep you will measure with.
% Settings live in ursa_config.m. Override any of them in section 0 below.

%% 0. Settings
cfg = ursa_config();
% Examples (uncomment and edit):
% cfg.theta_start = 0;  cfg.theta_stop = 90;   cfg.theta_step = 10;
% cfg.phi_start   = 0;  cfg.phi_stop   = 180;  cfg.phi_step   = 10;
% cfg.do_s12 = true;     % also measure S12 (needs a calibration that covers S12)
% cfg.use_pos = false;   % VNA only, the stage is not touched

%% 1. Connect (check that the VNA prints "correction on = 1" and the stage prints its position)
clear vna pos
[vna, pos, info] = ursa_connect(cfg);

%% 2. Scan (stage moves: chamber clear and someone watching)
result = ursa_scan_sphere(cfg, vna, pos);

%% 3. Check the result
ursa_check_result(result);

%% 4. Disconnect (puts the VNA back to continuous sweep and releases both connections)
[vna, pos] = ursa_disconnect(vna, pos);
