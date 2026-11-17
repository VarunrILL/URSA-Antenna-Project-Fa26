function deg = horn_set_polarization(horn, hcfg, pol)
%HORN_SET_POLARIZATION  Rotate the sensing horn to the Theta- or Phi-pol angle.
%   deg = horn_set_polarization(horn, hcfg, "Theta")
%   deg = horn_set_polarization(horn, hcfg, "Phi")
%
%   hcfg fields:
%     .axis        controller axis of the horn ("B")
%     .angle_theta horn angle for Theta-pol (deg)  } rangemeasure.py used
%     .angle_phi   horn angle for Phi-pol (deg)    } V = 270, H = 0
%     .velocity    rotation speed setting (rangemeasure.py used 7.5)
%     .window_deg  "already there" window (deg)
%     .timeout_s   give up if the move takes longer than this
%
%   Moves the shorter way round, waits until the controller reports zero
%   velocity ("DISPLAY,ACTIVE;"), then checks the final angle.
%   STATUS: UNVERIFIED in MATLAB. Check which horn angle gives Theta-pol
%   and Phi-pol for the way the AUT is mounted, and the direction of CW.

switch lower(string(pol))
    case "theta", target = hcfg.angle_theta;
    case "phi",   target = hcfg.angle_phi;
    otherwise, error('horn:badPol', 'Polarization must be "Theta" or "Phi".');
end
target = mod(target, 360);
ax = string(hcfg.axis);

cur = horn_get_angle(horn, hcfg);
if ~isnan(cur) && angDiff(cur, target) <= hcfg.window_deg
    deg = cur;
    return                                    % already there
end

writeline(horn, sprintf("PRIMARY,%s;", ax));
writeline(horn, sprintf("SCALE,%s,360;", ax));
writeline(horn, sprintf("VELOCITY,%s,%06.2f;", ax, hcfg.velocity));

% shortest way round (assumes CW = increasing angle; verify on the hardware)
if isnan(cur) || mod(target - cur, 360) <= 180
    dirCmd = "CWCHECK";
else
    dirCmd = "CCWCHECK";
end
writeline(horn, sprintf("MOVE,%s,%s,%06.2f;", ax, dirCmd, target));

pause(2);                                     % let the move start (as in rangemeasure.py)
t0 = tic;
while abs(activeVelocity(horn)) > 0
    if toc(t0) > hcfg.timeout_s
        error('horn:timeout', 'The sensing horn did not finish moving within %d s.', hcfg.timeout_s);
    end
    pause(0.5);
end

writeline(horn, "PRIMARY,A;");                % back to the default primary axis, as the Python script did
deg = horn_get_angle(horn, hcfg);
if isnan(deg) || angDiff(deg, target) > 2*hcfg.window_deg
    warning('horn:position', 'Sensing horn reads %.2f deg, target was %.2f deg.', deg, target);
end
end

function v = activeVelocity(horn)
reply = strtrim(string(writeread(horn, "DISPLAY,ACTIVE;")));
parts = split(reply, ",");
v = NaN;
if numel(parts) >= 3
    v = str2double(extractBefore(parts(3) + ";", ";"));
end
if isnan(v)
    v = 0;              % unreadable reply: stop waiting (the final angle check will warn)
end
end

function d = angDiff(a, b)
d = abs(mod(a - b + 180, 360) - 180);
end
