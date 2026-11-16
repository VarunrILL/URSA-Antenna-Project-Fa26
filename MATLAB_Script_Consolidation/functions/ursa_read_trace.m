function s = ursa_read_trace(vna, trace)
%URSA_READ_TRACE  Read the complex data of a VNA trace from the last sweep.
%   s = ursa_read_trace(vna, "CHAN1_S12") selects that trace and reads it.
%   s = ursa_read_trace(vna, [])          reads the trace that is already selected.
%   s is a column vector, one complex value per frequency point.
if ~isempty(trace)
    writeline(vna, "CALC:PAR:SEL '" + string(trace) + "'");
end
raw = str2double(split(writeread(vna, "CALC:DATA? SDATA"), ","));
s = raw(1:2:end) + 1i*raw(2:2:end);
end
