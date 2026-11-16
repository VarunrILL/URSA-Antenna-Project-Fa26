%% URSA_hardware_check.m
% Checks of the instruments, separate from the measurement. Run the sections one
% at a time with Ctrl+Enter. Sections 3 and 4 are optional.

%% 0. Settings
cfg = ursa_config();

%% 1. Find the instruments (the VNA and the stage should both be listed)
visadevlist

%% 2. Connect, and read one finished sweep from the VNA
clear vna pos
[vna, pos, info] = ursa_connect(cfg);
writeline(vna, "SENS:SWE:MODE SINGLE");              % one sweep, then hold
writeread(vna, "*OPC?");                             % wait until the sweep is finished
f = str2double(split(writeread(vna, "SENS:X?"), ","));
s = ursa_read_trace(vna, []);
fprintf("%d points, %.3f to %.3f GHz\n", numel(f), f(1)/1e9, f(end)/1e9);
figure; subplot(2,1,1); plot(f/1e9, 20*log10(abs(s))); ylabel("dB");
subplot(2,1,2); plot(f/1e9, angle(s)*180/pi); ylabel("deg (wrapped)"); xlabel("GHz");

%% 3. Stage check (OPTIONAL, stage moves: chamber clear and someone watching)
% Moves phi to 90 and back. The position readings should climb toward 90.
flush(pos)
writeread(pos, "1" + cfg.pos_phi + "SK 90");
for i = 1:10
    fprintf("%.1f deg\n", ursa_get_position(pos, cfg.pos_phi));
    pause(0.5);
end
ursa_move_axis(pos, cfg, cfg.pos_phi, 0, 90);        % back to 0 and wait

%% 4. Change the VNA sweep (OPTIONAL: this turns the calibration off, recalibrate afterward)
f_start = 1.9e9;  f_stop = 2.1e9;  f_step = 10e6;    % Hz. The step sets the number of points.
disp("Sweep type: " + strtrim(writeread(vna, "SENS:SWE:TYPE?")))   % must be LIN for SENS:SWE:STEP
writeline(vna, sprintf("SENS:FREQ:STAR %g", f_start));
writeline(vna, sprintf("SENS:FREQ:STOP %g", f_stop));
writeline(vna, sprintf("SENS:SWE:STEP %g", f_step));
% Read back what the VNA actually set (it rounds if the step does not divide the span)
fprintf("Start %.4f GHz, stop %.4f GHz, step %.4f MHz, points %d\n", ...
    str2double(writeread(vna, "SENS:FREQ:STAR?"))/1e9, ...
    str2double(writeread(vna, "SENS:FREQ:STOP?"))/1e9, ...
    str2double(writeread(vna, "SENS:SWE:STEP?"))/1e6, ...
    str2double(writeread(vna, "SENS:SWE:POIN?")));
disp(writeread(vna, "SYST:ERR?"))                    % +0,"No error" means it was accepted

%% 5. Disconnect
[vna, pos] = ursa_disconnect(vna, pos);
