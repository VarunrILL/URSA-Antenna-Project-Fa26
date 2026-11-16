function [vna, pos] = ursa_disconnect(vna, pos)
%URSA_DISCONNECT  Put the VNA back to continuous sweep and release both connections.
%   [vna, pos] = ursa_disconnect(vna, pos)
%   Always assign the outputs back to the same names, so the old connection
%   objects are released:  [vna, pos] = ursa_disconnect(vna, pos);
if ~isempty(vna)
    try
        writeline(vna, "SENS:SWE:MODE CONT");
    catch
        % the VNA may already be disconnected
    end
end
vna = [];
pos = [];
end
