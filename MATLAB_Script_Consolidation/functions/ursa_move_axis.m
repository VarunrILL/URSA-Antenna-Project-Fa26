function ursa_move_axis(pos, cfg, axis_letter, target, from)
%URSA_MOVE_AXIS  Move one stage axis and wait until it has arrived.
%   ursa_move_axis(pos, cfg, "A", 90, 0)
%   target is the angle in degrees. from is the angle before the move (NaN if
%   unknown), used only by cfg.wait_mode = "delay".
%
%   The stage answers "OK" as soon as it receives a command, not when the move
%   ends. In "poll" mode the position is therefore read until it is within
%   cfg.tol_deg of the target. An error is raised after cfg.move_timeout_s.
writeread(pos, sprintf("1%sSK %g", axis_letter, target));    % also consumes the "OK"
switch cfg.wait_mode
    case "poll"
        t0 = tic;
        % "~(... <= tol)" keeps waiting if the position reads as NaN
        while ~(abs(ursa_get_position(pos, axis_letter) - target) <= cfg.tol_deg)
            if toc(t0) > cfg.move_timeout_s
                error("ursa:moveTimeout", "Axis %s did not reach %g deg within %d s.", ...
                    axis_letter, target, cfg.move_timeout_s);
            end
            pause(cfg.poll_s);
        end
    case "delay"
        d = abs(target - from);
        if isnan(d), d = 180; end                            % unknown start: assume the longest move
        pause(d/cfg.speed_deg_s + cfg.settle_s);
    otherwise
        error("ursa:badWaitMode", "cfg.wait_mode must be ""poll"" or ""delay"".");
end
end
