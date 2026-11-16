function cfg = ursa_config()
%URSA_CONFIG  Default settings for the URSA antenna sphere scan.
%   cfg = ursa_config() returns a struct holding every setting. Change fields
%   after calling it, for example:
%       cfg = ursa_config();
%       cfg.theta_stop = 90;
%       cfg.theta_step = 5;
%
%   Angles are in degrees. Negative angles work if the stage allows them.
%   A start above the stop scans downward. Start equal to stop gives one angle.

% Instruments
cfg.vna_addr   = "TCPIP0::169.254.179.218::hislip0::INSTR";
cfg.pos_addr   = "TCPIP0::169.254.58.14::inst0::INSTR";

% Stage
cfg.pos_theta  = "B";            % axis letter for theta (1BSK)
cfg.pos_phi    = "A";            % axis letter for phi   (1ASK)
cfg.term       = "LF";           % stage terminator, "CR/LF" if there is no reply

% VNA traces (single quotes on purpose: a char saves in the .mat in a form Python can read)
cfg.meas        = 'CHAN1_S21';   % trace to measure
cfg.meas_param  = "S21";         % parameter used if the trace has to be created
cfg.meas2       = 'CHAN1_S12';   % second trace, only used when do_s12 is true
cfg.meas2_param = "S12";

% Scan range (degrees)
cfg.theta_start = 0;   cfg.theta_stop = 90;    cfg.theta_step = 10;
cfg.phi_start   = 0;   cfg.phi_stop   = 180;   cfg.phi_step   = 10;
% Points = (theta steps) x (phi steps). Examples for theta 0-90 and phi 0-180:
% 10 deg = 190 points (about 3 min), 5 deg = 703, 1 deg = 16471 (about 90 min).

% Options
cfg.do_vna  = true;              % false = move only, no VNA sweeps
cfg.do_s12  = false;             % true = also measure S12 (needs a calibration that covers S12)
cfg.use_pos = true;              % false = VNA only, the stage is never touched

% Waiting for each move
cfg.wait_mode      = "poll";     % "poll" = read the position until it arrives, "delay" = timed pause
cfg.tol_deg        = 0.5;        % poll: how close counts as arrived (deg)
cfg.poll_s         = 0.005;      % poll: seconds between position reads
cfg.move_timeout_s = 30;         % poll: error if a move takes longer than this
cfg.speed_deg_s    = 5;          % delay: stage speed in deg/s (measure it and keep it conservative)
cfg.settle_s       = 0.05;       % delay: extra pause after each move

% Output and reporting
cfg.out_dir          = "";       % folder for the .mat file ("" = current folder)
cfg.checkpoint_every = 250;      % save a checkpoint every this many points
cfg.progress_every   = 25;       % report progress every this many points
cfg.verbose          = true;     % print messages
end
