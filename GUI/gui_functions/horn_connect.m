function [horn, angle_deg] = horn_connect(hcfg)
%HORN_CONNECT  Open the old sensing-horn (polarization) positioner controller.
%   [horn, angle_deg] = horn_connect(hcfg)
%
%   hcfg fields (the GUI fills these in from the Instruments tab):
%     .addr       VISA address. The lab's Python scripts used the GPIB gateway
%                 "TCPIP0::169.254.58.10::gpib0,17::INSTR" (rangemeasure.py).
%     .axis       controller axis that rotates the sensing horn ("B")
%     .term       read terminator ("LF")
%     .window_deg position window (deg) used to decide "already there"
%
%   The command set (WINDOW, DISPLAY, MOVE, PRIMARY, SCALE, VELOCITY) comes
%   from rangemeasure.py / positionerutils.py.
%   STATUS: UNVERIFIED in MATLAB. Test it with Gabriel before relying on it.

horn = visadev(hcfg.addr);
horn.Timeout = 10;
configureTerminator(horn, hcfg.term);
flush(horn);
writeline(horn, sprintf("WINDOW,%s,%06.2f;", hcfg.axis, hcfg.window_deg));
angle_deg = horn_get_angle(horn, hcfg);
end
