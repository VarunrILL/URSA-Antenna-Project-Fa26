function ursa_check_result(result, options)
%URSA_CHECK_RESULT  Quick checks on a finished scan.
%   ursa_check_result(result)
%   ursa_check_result(result, Plot=false)
%   Prints the number of missing points (should be 0) and a peak-|S21| map over
%   theta and phi. If S12 was measured, it also prints how far S12 is from S21
%   (for a passive antenna the two should match).
arguments
    result (1,1) struct
    options.Plot (1,1) logical = true
end

if isempty(result.S)
    disp("No VNA data in this result.");
    return
end
S = result.S;
fprintf("NaN entries in S: %d (should be 0)\n", nnz(isnan(S)));
if options.Plot
    pk = max(20*log10(abs(S)), [], 3);                   % peak magnitude over frequency, in dB
    figure;
    imagesc(result.phi_vals, result.theta_vals, pk);
    axis xy; colorbar;
    xlabel("phi (deg)"); ylabel("theta (deg)"); title("Peak |S21| (dB)");
end

if isfield(result, "S12")
    ratio = result.S12 ./ S;
    d_db  = 20*log10(abs(ratio));                        % magnitude difference, dB
    d_deg = angle(ratio)*180/pi;                         % phase difference, degrees
    fprintf("S12 vs S21 over all angles and frequencies:\n");
    fprintf("  magnitude difference: max %.3f dB, rms %.3f dB\n", max(abs(d_db(:))), sqrt(mean(d_db(:).^2)));
    fprintf("  phase difference:     max %.2f deg, rms %.2f deg\n", max(abs(d_deg(:))), sqrt(mean(d_deg(:).^2)));
    fprintf("  NaN entries in S12: %d (should be 0)\n", nnz(isnan(result.S12)));
end
end
