function result = ursa_scan_sphere(cfg, vna, pos, options)
%URSA_SCAN_SPHERE  Measure a sphere: theta in the outer loop, phi in the inner loop.
%   result = ursa_scan_sphere(cfg, vna, pos)
%   result = ursa_scan_sphere(cfg, vna, pos, ProgressFcn=@myFcn, StopFcn=@myStop)
%
%   cfg   settings from ursa_config
%   vna   VNA connection from ursa_connect (or [] if cfg.do_vna is false)
%   pos   stage connection from ursa_connect (or [] if cfg.use_pos is false)
%
%   Optional, for use from a GUI:
%   ProgressFcn  called with a struct (k, n_points, theta, phi, elapsed_s,
%                remaining_s) every cfg.progress_every points. When it is not
%                given and cfg.verbose is true, a line is printed instead.
%   StopFcn      called before every point. Return true to stop the scan. The
%                data measured so far is kept and saved.
%   PointFcn     (added for the GUI live view) called after every measured
%                point with a struct: k, n_points, it, ip (angle indices),
%                theta, phi, theta_vals, phi_vals, f, s21 (column vector of
%                the S21 values just measured, [] when cfg.do_vna is false).
%
%   Phi runs back and forth (start -> stop, then stop -> start) so it never has
%   to reset. Data is stored by angle index, so the scan order does not matter.
%
%   result fields:
%     S, S12       complex data, (theta_idx, phi_idx, freq_idx). S12 only if cfg.do_s12.
%     f            frequency grid in Hz
%     theta_vals, phi_vals   angles in degrees
%     t_total      scan time in seconds
%     completed    false if the scan was stopped early
%     outfile      the saved .mat file ("" if nothing was saved)
%   The .mat file holds S, f, theta_vals, phi_vals, MEAS, THETA_STEP, PHI_STEP,
%   t_total (and S12, MEAS2 when S12 was measured).
arguments
    cfg (1,1) struct
    vna
    pos
    options.ProgressFcn = []
    options.StopFcn = []
    options.PointFcn = []
end

do_vna  = cfg.do_vna;
do_s12  = cfg.do_s12 && do_vna;          % S12 needs the VNA
use_pos = cfg.use_pos;
if do_vna && isempty(vna)
    error("ursa:noVna", "cfg.do_vna is true but no VNA connection was given.");
end
if use_pos && isempty(pos)
    error("ursa:noStage", "cfg.use_pos is true but no stage connection was given.");
end

% Angle lists and the scan path
theta_vals = angle_list(cfg.theta_start, cfg.theta_stop, cfg.theta_step);
phi_vals   = angle_list(cfg.phi_start,   cfg.phi_stop,   cfg.phi_step);
nT = numel(theta_vals);
nP = numel(phi_vals);
nPts = nT*nP;
scan_path = build_path(theta_vals, phi_vals);
if cfg.verbose
    fprintf("Theta %g to %g in %d steps, phi %g to %g in %d steps\n", ...
        theta_vals(1), theta_vals(end), nT, phi_vals(1), phi_vals(end), nP);
end

% Check the stage position query before anything moves
if use_pos
    flush(pos)
    if cfg.wait_mode == "poll" && isnan(ursa_get_position(pos, cfg.pos_phi))
        error("ursa:noPosition", ...
            "The position query does not return a number. Set cfg.wait_mode to ""delay"".");
    end
end

% VNA setup and result arrays
if do_vna
    flush(vna)
    writeline(vna, "CALC:PAR:SEL '" + string(cfg.meas) + "'");
    f = str2double(split(writeread(vna, "SENS:X?"), ","));
    S = complex(nan(nT, nP, numel(f)));                  % S(theta_idx, phi_idx, freq_idx)
    restore = onCleanup(@() restore_vna(vna));           % VNA back to continuous sweep, even after Ctrl+C or an error
    if cfg.verbose
        fprintf("Result array: %d x %d x %d (%.0f MB)\n", nT, nP, numel(f), nT*nP*numel(f)*16/1e6);
    end
else
    f = [];
end
if do_s12
    % With S21 and S12 both on the channel, one sweep measures both directions.
    ursa_ensure_trace(vna, cfg.meas2, cfg.meas2_param);
    writeline(vna, "CALC:PAR:SEL '" + string(cfg.meas) + "'");   % back to S21 for the sweep
    S12 = complex(nan(nT, nP, numel(f)));
end

% Names used in the saved file
MEAS       = char(cfg.meas);
MEAS2      = char(cfg.meas2);
THETA_STEP = cfg.theta_step;
PHI_STEP   = cfg.phi_step;
save_vars  = {"S", "f", "theta_vals", "phi_vals", "MEAS", "THETA_STEP", "PHI_STEP"};
if do_s12, save_vars = [save_vars, {"S12", "MEAS2"}]; end
outfile = "";
if do_vna
    stamp   = string(datetime("now", "Format", "yyyyMMdd_HHmmss"));
    outfile = string(fullfile(char(cfg.out_dir), char("sphere_scan_" + stamp + ".mat")));
end
if cfg.verbose
    fprintf("Sphere scan: %d theta x %d phi = %d points\n", nT, nP, nPts);
end

% Scan
ax      = [string(cfg.pos_theta), string(cfg.pos_phi)];
cur     = [NaN NaN];                                     % unknown start, so the first point moves both axes
stopped = false;
t_start = tic;
for k = 1:size(scan_path, 1)
    if ~isempty(options.StopFcn) && options.StopFcn()
        stopped = true;
        break
    end

    % Move each axis that has to change and wait until it arrives
    target = scan_path(k, 1:2);
    if use_pos
        for a = 1:2
            if target(a) == cur(a), continue, end
            ursa_move_axis(pos, cfg, ax(a), target(a), cur(a));
            cur(a) = target(a);
        end
    end

    % Measure (the last path row is only the return move)
    if scan_path(k, 3) > 0
        if do_vna
            writeline(vna, "SENS:SWE:MODE SINGLE");
            writeread(vna, "*OPC?");
            S(scan_path(k,3), scan_path(k,4), :) = ursa_read_trace(vna, []);
            if do_s12
                S12(scan_path(k,3), scan_path(k,4), :) = ursa_read_trace(vna, cfg.meas2);
                writeline(vna, "CALC:PAR:SEL '" + string(cfg.meas) + "'");   % back to S21
            end
        end
        if ~isempty(options.PointFcn)                    % live data for the GUI
            pinfo = struct("k", k, "n_points", nPts, "it", scan_path(k,3), "ip", scan_path(k,4), ...
                "theta", scan_path(k,1), "phi", scan_path(k,2), "theta_vals", theta_vals, ...
                "phi_vals", phi_vals, "f", f, "s21", []);
            if do_vna
                pinfo.s21 = reshape(S(scan_path(k,3), scan_path(k,4), :), [], 1);
            end
            options.PointFcn(pinfo);
        end
        if mod(k, cfg.progress_every) == 0 || k == nPts
            el = toc(t_start);
            info = struct("k", k, "n_points", nPts, "theta", scan_path(k,1), ...
                "phi", scan_path(k,2), "elapsed_s", el, "remaining_s", el/k*(nPts - k));
            if ~isempty(options.ProgressFcn)
                options.ProgressFcn(info);
            elseif cfg.verbose
                fprintf("theta = %5.1f, phi = %5.1f  (%d/%d)  elapsed %.0f s, about %.0f s left\n", ...
                    info.theta, info.phi, k, nPts, info.elapsed_s, info.remaining_s);
            end
        end
        if do_vna && mod(k, cfg.checkpoint_every) == 0     % checkpoint, so an aborted scan keeps its data
            save(outfile, save_vars{:});
        end
    end
end
t_total = toc(t_start);
if cfg.verbose
    if stopped
        fprintf("Scan stopped after %.1f s.\n", t_total);
    else
        fprintf("Scan finished in %.1f s (%.1f min)\n", t_total, t_total/60);
    end
end

% Save and return
if do_vna
    save(outfile, save_vars{:}, "t_total");
    if cfg.verbose, fprintf("Saved %s\n", outfile); end
end
result = struct("S", [], "f", f, "theta_vals", theta_vals, "phi_vals", phi_vals, ...
    "t_total", t_total, "completed", ~stopped, "outfile", outfile);
if do_vna, result.S = S; end
if do_s12, result.S12 = S12; end
end


function vals = angle_list(start, stop, step)
% Angles from start to stop. The sign of the step follows the direction of the
% range, and the stop angle is always included, even if the step does not divide
% the range evenly. Start equal to stop gives a single angle.
if step == 0 && stop ~= start
    error("ursa:badStep", "The step must not be 0 when the start and stop angles differ.");
end
vals = start:sign(stop - start)*abs(step):stop;
if isempty(vals), vals = start; end
if abs(vals(end) - stop) > 1e-9, vals(end+1) = stop; end
end


function scan_path = build_path(theta_vals, phi_vals)
% One row per point: theta, phi, theta index, phi index. Phi runs back and forth.
% The last row is a return to the first point (index 0 means no measurement).
nT = numel(theta_vals);
nP = numel(phi_vals);
scan_path = zeros(nT*nP, 4);
k = 0;
for it = 1:nT
    if mod(it, 2) == 1
        ip_list = 1:nP;                  % odd rows: phi start -> stop
    else
        ip_list = nP:-1:1;               % even rows: phi stop -> start
    end
    for ip = ip_list
        k = k + 1;
        scan_path(k, :) = [theta_vals(it), phi_vals(ip), it, ip];
    end
end
scan_path(end+1, :) = [theta_vals(1), phi_vals(1), 0, 0];
end


function restore_vna(vna)
% Used by onCleanup. Ignore errors, for example if the connection is already gone.
try
    writeline(vna, "SENS:SWE:MODE CONT");
catch
end
end
