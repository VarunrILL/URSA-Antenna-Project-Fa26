function deg = horn_get_angle(horn, hcfg)
%HORN_GET_ANGLE  Read the sensing-horn rotation angle (deg).
%   deg = horn_get_angle(horn, hcfg)
%   Sends "DISPLAY,<axis>,POSITION;" and takes the number from the third
%   comma-separated field, like getpos() in positionerutils.py.
%   Returns NaN if the reply holds no number.
reply = strtrim(string(writeread(horn, sprintf("DISPLAY,%s,POSITION;", hcfg.axis))));
deg = parseThird(reply);
end

function v = parseThird(reply)
parts = split(reply, ",");
v = NaN;
if numel(parts) >= 3
    v = str2double(extractBefore(parts(3) + ";", ";"));
end
if isnan(v)                                   % fall back: last number in the reply
    m = regexp(reply, '[-+]?\d*\.?\d+', 'match');
    if ~isempty(m), v = str2double(m{end}); end
end
end
