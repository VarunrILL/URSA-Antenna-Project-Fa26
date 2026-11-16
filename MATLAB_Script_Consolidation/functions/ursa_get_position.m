function deg = ursa_get_position(pos, axis_letter)
%URSA_GET_POSITION  Read one stage axis, in degrees.
%   deg = ursa_get_position(pos, "A")
%   The stage replies with text like "72.0 DEGREES". The number is taken out of
%   it. NaN is returned if the reply holds no number.
reply = writeread(pos, "1" + string(axis_letter) + "CP?");
deg = str2double(regexp(reply, '[-+]?\d*\.?\d+', 'match', 'once'));
end
