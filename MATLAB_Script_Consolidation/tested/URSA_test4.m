%% URSA_test4.m
% Hardware test and sphere scan for the lab. Run section by section (Ctrl+Enter).
% Do NOT use the green Run button: it executes every section, including the scan.
% Order: 0, 1, 4, 5, then 6. Section 2 is optional (changes the VNA sweep).
%
% Status of each piece:
%   VNA connect and single sweep: worked on 2026-10-29. The trace must exist (section 1 creates it).
%   Positioner moves (1BSK theta, 1ASK phi): confirmed on 2026-11-10. The controller answers "OK" to every command.
%   Position query (CP?) and move-complete detection: UNVERIFIED. Test in section 5.
%   VNA calibration stays manual (do it on the VNA before the measurement).

%% 0. Settings (edit these)
VNA_ADDR   = "TCPIP0::169.254.179.218::hislip0::INSTR";
POS_ADDR   = "TCPIP0::169.254.58.14::inst0::INSTR";
POS_THETA  = "B";          % axis letter for theta (1BSK)
POS_PHI    = "A";          % axis letter for phi   (1ASK)
TERM       = "LF";         % positioner terminator, change to "CR/LF" if no reply
MEAS       = 'CHAN1_S21';  % VNA trace name (single quotes on purpose: a char saves in the .mat in a form Python can read)
MEAS_PARAM = "S21";        % parameter used if the trace has to be created

%% 1. VNA: connect, make sure the S21 trace exists, read one finished sweep
clear vna
vna = visadev(VNA_ADDR);
vna.Timeout = 20;
flush(vna)
disp(writeread(vna, "*IDN?"))
writeline(vna, "FORM:DATA ASCII,0");                % ASCII data so the reply parses

catalog = writeread(vna, "CALC:PAR:CAT?");
if ~contains(catalog, MEAS)
    fprintf("Trace %s not found (catalog: %s). Creating it.\n", MEAS, strtrim(catalog));
    writeline(vna, sprintf("CALC1:PAR:EXT '%s','%s'", MEAS, MEAS_PARAM));
end
% Print and clear the VNA error queue (a failed command here shows up as a later timeout)
err = writeread(vna, "SYST:ERR?");
while ~startsWith(strtrim(err), "+0,")
    disp(err); err = writeread(vna, "SYST:ERR?");
end

writeline(vna, "CALC:PAR:SEL '" + MEAS + "'");      % send only, no read
writeline(vna, "SENS:SWE:MODE SINGLE");             % one sweep, then hold
writeread(vna, "*OPC?");                            % wait until finished
f   = str2double(split(writeread(vna, "SENS:X?"), ","));
raw = str2double(split(writeread(vna, "CALC:DATA? SDATA"), ","));
s   = raw(1:2:end) + 1i*raw(2:2:end);
fprintf("%d points, %.3f to %.3f GHz, correction on = %s\n", numel(f), ...
    f(1)/1e9, f(end)/1e9, strtrim(writeread(vna, "SENS:CORR:STAT?")));
figure; subplot(2,1,1); plot(f/1e9, 20*log10(abs(s))); ylabel("dB");
subplot(2,1,2); plot(f/1e9, angle(s)*180/pi); ylabel("deg (wrapped)"); xlabel("GHz");   % wrapped, -180 to 180

%% 2. VNA: change the sweep from MATLAB (OPTIONAL, edit the values for the patch antenna)
f_start = 2e9;  f_stop = 6e9;  f_step = 10e6;    % Hz. The step sets the number of points.
disp("Sweep type: " + strtrim(writeread(vna, "SENS:SWE:TYPE?")))   % should be LIN for SENS:SWE:STEP
writeline(vna, sprintf("SENS:FREQ:STAR %g", f_start));
writeline(vna, sprintf("SENS:FREQ:STOP %g", f_stop));
writeline(vna, sprintf("SENS:SWE:STEP %g", f_step));
% Read back what the VNA actually set (it rounds if the step does not divide the span)
fprintf("Start %.4f GHz, stop %.4f GHz, step %.4f MHz, points %d\n", ...
    str2double(writeread(vna, "SENS:FREQ:STAR?"))/1e9, ...
    str2double(writeread(vna, "SENS:FREQ:STOP?"))/1e9, ...
    str2double(writeread(vna, "SENS:SWE:STEP?"))/1e6, ...
    str2double(writeread(vna, "SENS:SWE:POIN?")));
disp(writeread(vna, "SYST:ERR?"))                  % +0,"No error" means it was accepted
% Note: with a calibration loaded, changing these turns correction off or
% interpolates. Use the calibrated grid when measuring for real.

%% 3. Positioner: find it
visadevlist                    % the positioner is the TCPIP0::169.254.58.14 entry if it is listed
% serialportlist               % alternative if it is a plain serial port

%% 4. Positioner: connect and ask (read-only, nothing moves)
clear pos
pos = visadev(POS_ADDR);
pos.Timeout = 5;
configureTerminator(pos, TERM);
flush(pos)
% Note which ones answer with a number. "OK" means just an acknowledgement.
try, disp(writeread(pos, "*IDN?")), catch e, disp(e.message), end
try, disp(writeread(pos, "1" + POS_THETA + "CP?")), catch e, disp(e.message), end
try, disp(writeread(pos, "1" + POS_PHI   + "CP?")), catch e, disp(e.message), end

%% 5. Positioner: pacing test (ONLY with Gabriel watching, chamber clear)
% Goal: find out how to tell when a move is finished.
flush(pos)
% a) Which position queries return a number?
q = ["1" + POS_THETA + "CP?", "1" + POS_PHI + "CP?", ...
     "DISPLAY," + POS_THETA + ",POSITION;", "DISPLAY," + POS_PHI + ",POSITION;"];
for i = 1:numel(q)
    try
        fprintf("%-22s -> %s\n", q(i), strtrim(writeread(pos, q(i))));
    catch e
        fprintf("%-22s -> %s\n", q(i), e.message);
    end
end
% b) Does the reply to a move arrive when the move ends, or immediately?
tic; r = writeread(pos, "1" + POS_PHI + "SK 90");
fprintf("Reply '%s' after %.2f s\n", strtrim(r), toc);
% c) Does the position query follow the motion? (should climb toward 90)
for i = 1:10
    fprintf("%s\n", strtrim(writeread(pos, "1" + POS_PHI + "CP?")));
    pause(0.5);
end
writeread(pos, "1" + POS_PHI + "SK 0");
% Decide for section 6:
%   - Step (b) took about as long as the move: replies mark completion, WAIT_MODE = "reply".
%   - Step (c) printed numbers that climb:       WAIT_MODE = "poll".
%   - Neither works: WAIT_MODE = "delay" and measure the stage speed with a stopwatch.

%% 6. Sphere scan: theta (outer loop) x phi (inner loop)
% ONLY with Gabriel watching, chamber clear. Run sections 0, 1, 4 and 5 first.
% VNA-only test (port 1 cabled to port 2): set USE_POS = false below, run sections 0 and 1 only.
% Phi runs back and forth (start->stop, then stop->start) so it never has to reset.
% Scan range. Default is the full 0 to 180 for both axes. Edit for a partial scan.
% Negative angles are fine (e.g. -90 to 90) if the stage allows them. Start above stop scans downward.
THETA_START = 0;   THETA_STOP = 90;   THETA_STEP = 10;   % degrees
PHI_START   = 0;   PHI_STOP   = 180;   PHI_STEP   = 10;   % degrees
DO_VNA     = true;      % false = move only, no VNA sweeps
DO_CSV      = false;     % optional: also write a CSV file (one row per theta, phi, frequency), appended point by point
SAVE_MAT    = true;      % also save a .mat file (checkpoints and the final S array)
USE_POS     = true;      % false = VNA only, the positioner is never touched (no section 4 or 5 needed)
WAIT_MODE  = "poll";    % "poll" = read position until it arrives, "reply" = trust the move reply, "delay" = timed pause
TOL_DEG     = 0.5;       % poll mode: how close counts as arrived
POLL_S      = 0.005;     % poll mode: seconds between position reads
MOVE_TIMEOUT_S = 30;     % poll mode: give up if a move takes longer than this
SPEED_DEG_S = 5;         % delay mode: stage speed in deg/s (PLACEHOLDER, measure it and keep it conservative)
SETTLE_S    = 0.05;      % delay mode: extra pause after each move

% Build the angle lists. The sign of the step follows the direction of the range,
% and the stop angle is always included, even if the step does not divide the range evenly.
theta_vals = THETA_START:sign(THETA_STOP - THETA_START)*abs(THETA_STEP):THETA_STOP;
phi_vals   = PHI_START:sign(PHI_STOP - PHI_START)*abs(PHI_STEP):PHI_STOP;
if isempty(theta_vals), theta_vals = THETA_START; end   % start = stop gives a single angle
if isempty(phi_vals),   phi_vals   = PHI_START;   end
if abs(theta_vals(end) - THETA_STOP) > 1e-9, theta_vals(end+1) = THETA_STOP; end
if abs(phi_vals(end) - PHI_STOP) > 1e-9, phi_vals(end+1)   = PHI_STOP;   end
fprintf("Theta %g to %g in %d steps, phi %g to %g in %d steps\n", ...
    theta_vals(1), theta_vals(end), numel(theta_vals), phi_vals(1), phi_vals(end), numel(phi_vals));
nT = numel(theta_vals);
nP = numel(phi_vals);
nPts = nT*nP;

% Build the scan path first: serpentine in phi, plus a final return to the first point
scan_path = zeros(nPts, 4);          % columns: theta, phi, theta index, phi index
k = 0;
for it = 1:nT
    if mod(it, 2) == 1
        ip_list = 1:nP;         % odd rows: phi start -> stop
    else
        ip_list = nP:-1:1;      % even rows: phi stop -> start
    end
    for ip = ip_list
        k = k + 1;
        scan_path(k, :) = [theta_vals(it), phi_vals(ip), it, ip];
    end
end
scan_path(end+1, :) = [theta_vals(1), phi_vals(1), 0, 0];   % return to the start point, no measurement

ax = [POS_THETA, POS_PHI];
getpos = @(a) str2double(regexp(writeread(pos, "1" + a + "CP?"), '[-+]?\d*\.?\d+', 'match', 'once'));

if USE_POS, flush(pos), end
if USE_POS && WAIT_MODE == "poll" && isnan(getpos(POS_PHI))
    error("Position query does not return a number. Set WAIT_MODE to ""reply"" or ""delay"" and run again.");
end

if DO_VNA
    flush(vna)
    writeline(vna, "CALC:PAR:SEL '" + MEAS + "'");
    f = str2double(split(writeread(vna, "SENS:X?"), ","));
    S = complex(nan(nT, nP, numel(f)));   % S(theta_idx, phi_idx, freq_idx)
    fprintf("Result array: %d x %d x %d (%.0f MB)\n", nT, nP, numel(f), nT*nP*numel(f)*16/1e6);
end
fprintf("Sphere scan: %d theta x %d phi = %d points\n", nT, nP, nPts);

stamp = string(datetime("now", "Format", "yyyyMMdd_HHmmss"));
outfile = "sphere_scan_" + stamp + ".mat";
csvfile = "sphere_scan_" + stamp + ".csv";
metafile = "sphere_scan_" + stamp + "_meta.txt";
if DO_VNA && DO_CSV
    % CSV: one row per (theta, phi, frequency). Rows are in scan order (phi runs back and forth),
    % so use the theta_deg and phi_deg columns, not the row position, to place a value.
    fid = fopen(csvfile, "w");
    fprintf(fid, "theta_deg,phi_deg,freq_hz,%s_real,%s_imag\n", lower(MEAS_PARAM), lower(MEAS_PARAM));
    fclose(fid);
    % Settings go in a small text file next to the CSV
    fid = fopen(metafile, "w");
    fprintf(fid, "date: %s\n", string(datetime("now")));
    fprintf(fid, "vna: %s\n", strtrim(writeread(vna, "*IDN?")));
    fprintf(fid, "trace: %s (%s)\n", MEAS, MEAS_PARAM);
    fprintf(fid, "freq_start_hz: %.0f\nfreq_stop_hz: %.0f\nfreq_points: %d\n", f(1), f(end), numel(f));
    fprintf(fid, "vna_correction_on: %s\n", strtrim(writeread(vna, "SENS:CORR:STAT?")));
    fprintf(fid, "theta_deg: %g to %g, step %g\n", theta_vals(1), theta_vals(end), THETA_STEP);
    fprintf(fid, "phi_deg: %g to %g, step %g\n", phi_vals(1), phi_vals(end), PHI_STEP);
    fprintf(fid, "positioner_used: %d, wait_mode: %s\n", USE_POS, WAIT_MODE);
    fprintf(fid, "columns: theta_deg, phi_deg, freq_hz, %s_real, %s_imag\n", lower(MEAS_PARAM), lower(MEAS_PARAM));
    fclose(fid);
end
cur = [NaN NaN];               % unknown start, so the first point homes both axes
tic
for k = 1:size(scan_path, 1)
    target = scan_path(k, 1:2);
    for a = 1:2
        if ~USE_POS, break, end                          % VNA-only test: no positioner commands
        if target(a) == cur(a), continue, end            % this axis is already there
        writeread(pos, sprintf("1%sSK %g", ax(a), target(a)));   % reads the "OK" so replies do not pile up
        switch WAIT_MODE
            case "poll"
                t0 = tic;
                while abs(getpos(ax(a)) - target(a)) > TOL_DEG
                    if toc(t0) > MOVE_TIMEOUT_S
                        error("Axis %s did not reach %g deg within %d s.", ax(a), target(a), MOVE_TIMEOUT_S);
                    end
                    pause(POLL_S);
                end
            case "reply"
                % the reply above already marked the end of the move
            case "delay"
                d = abs(target(a) - cur(a));
                if isnan(d), d = 180; end
                pause(d/SPEED_DEG_S + SETTLE_S);
        end
        cur(a) = target(a);
    end

    if scan_path(k, 3) > 0                                    % not the final home move
        if DO_VNA
            writeline(vna, "SENS:SWE:MODE SINGLE");
            writeread(vna, "*OPC?");
            raw = str2double(split(writeread(vna, "CALC:DATA? SDATA"), ","));
            sv = raw(1:2:end) + 1i*raw(2:2:end);
            S(scan_path(k,3), scan_path(k,4), :) = sv;
            if DO_CSV
                rows = [repmat(scan_path(k,1), numel(f), 1), repmat(scan_path(k,2), numel(f), 1), ...
                        f, real(sv), imag(sv)];
                fid = fopen(csvfile, "a");               % append, so partial data survives an abort
                fprintf(fid, "%g,%g,%.0f,%.9g,%.9g\n", rows');
                fclose(fid);
            end
        end
        if mod(k, 25) == 0 || k == nPts
            el = toc;
            fprintf("theta = %5.1f, phi = %5.1f  (%d/%d)  elapsed %.0f s, about %.0f s left\n", ...
                scan_path(k,1), scan_path(k,2), k, nPts, el, el/k*(nPts - k));
        end
        if DO_VNA && SAVE_MAT && mod(k, 250) == 0        % checkpoint
            save(outfile, "S", "f", "theta_vals", "phi_vals", "MEAS", "THETA_STEP", "PHI_STEP");
        end
    end
end
t_total = toc;
fprintf("Scan finished in %.1f s (%.1f min)\n", t_total, t_total/60);

if DO_VNA
    writeline(vna, "SENS:SWE:MODE CONT");                % put the VNA back to continuous sweep
    if SAVE_MAT
        save(outfile, "S", "f", "theta_vals", "phi_vals", "MEAS", "THETA_STEP", "PHI_STEP", "t_total");
        fprintf("Saved %s\n", outfile);
    end
    if DO_CSV
        fprintf("Saved %s (and %s)\n", csvfile, metafile);
    end
end

%% 7. Quick look at the result (peak S21 over frequency, as a theta-phi map)
if exist("S", "var")
    pk = max(20*log10(abs(S)), [], 3);       % peak magnitude over frequency, in dB
    figure; imagesc(phi_vals, theta_vals, pk); axis xy; colorbar;
    xlabel("phi (deg)"); ylabel("theta (deg)"); title("Peak |S21| (dB)");
end

%% Cleanup
clear vna pos