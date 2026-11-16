function created = ursa_ensure_trace(vna, name, param)
%URSA_ENSURE_TRACE  Make sure a VNA trace exists, and clear the VNA error queue.
%   created = ursa_ensure_trace(vna, "CHAN1_S21", "S21") creates the trace if it
%   is missing. It returns true if it had to create it. Any errors waiting in the
%   VNA queue are printed and cleared (a failed command otherwise shows up later
%   as a timeout).
catalog = writeread(vna, "CALC:PAR:CAT?");
created = ~contains(catalog, string(name));
if created
    fprintf("Trace %s not found (catalog: %s). Creating it.\n", name, strtrim(catalog));
    writeline(vna, sprintf("CALC1:PAR:EXT '%s','%s'", name, param));
end
err = writeread(vna, "SYST:ERR?");
while ~startsWith(strtrim(err), "+0,")
    disp(err);
    err = writeread(vna, "SYST:ERR?");
end
end
