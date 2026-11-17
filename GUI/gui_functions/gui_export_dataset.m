function gui_export_dataset(DS, file, fmt, freqIdx)
%GUI_EXPORT_DATASET  Save a dataset as .mat or .csv.
%   gui_export_dataset(DS, 'name.mat', 'mat')
%   gui_export_dataset(DS, 'name.csv', 'csv')            % all frequencies
%   gui_export_dataset(DS, 'name.csv', 'csv', freqIdx)   % only these frequency indices
%
%   MAT: the variable DS (load it back with load(file,'DS') or the GUI).
%   CSV: one row per (theta, phi, frequency):
%        theta_deg, phi_deg, freq_Hz, gain_dB, phase_deg [, S21_dB, S21_phase_deg]
%        A small "<name>_info.txt" next to it lists the measurement details.

switch lower(string(fmt))
    case "mat"
        info = whos('DS');
        if info.bytes > 1.9e9
            save(file, 'DS', '-v7.3');
        else
            save(file, 'DS');
        end

    case "csv"
        Nf = numel(DS.f);
        if nargin < 4 || isempty(freqIdx), freqIdx = 1:Nf; end
        [TT, PP] = ndgrid(DS.theta, DS.phi);
        hasRaw = ~isempty(DS.S21);

        fid = fopen(file, 'w');
        if fid < 0, error('gui:export', 'Cannot write %s', file); end
        closer = onCleanup(@() fclose(fid));
        if hasRaw
            fprintf(fid, 'theta_deg,phi_deg,freq_Hz,gain_dB,phase_deg,S21_dB,S21_phase_deg\n');
            fmtLine = '%g,%g,%.6f,%.4f,%.3f,%.4f,%.3f\n';
        else
            fprintf(fid, 'theta_deg,phi_deg,freq_Hz,gain_dB,phase_deg\n');
            fmtLine = '%g,%g,%.6f,%.4f,%.3f\n';
        end
        for fi = freqIdx(:).'
            E = DS.E(:,:,fi);
            ph = rad2deg(angle(E));
            if ~DS.has_phase, ph(:) = NaN; end
            M = [TT(:), PP(:), repmat(DS.f(fi), numel(TT), 1), 20*log10(abs(E(:))), ph(:)];
            if hasRaw
                S = DS.S21(:,:,fi);
                M = [M, 20*log10(abs(S(:))), rad2deg(angle(S(:)))]; %#ok<AGROW>
            end
            fprintf(fid, fmtLine, M.');
        end
        clear closer

        % measurement details next to the CSV
        [p, n] = fileparts(file);
        fid2 = fopen(fullfile(p, n + "_info.txt"), 'w');
        if fid2 > 0
            fprintf(fid2, 'Dataset: %s\nPolarization: %s\nSource: %s\nUnits of gain_dB: %s\n', ...
                DS.name, DS.pol, DS.source, DS.units);
            fprintf(fid2, 'Theta: %g to %g deg (%d points)\nPhi: %g to %g deg (%d points)\n', ...
                DS.theta(1), DS.theta(end), numel(DS.theta), DS.phi(1), DS.phi(end), numel(DS.phi));
            fprintf(fid2, 'Frequency: %.6f to %.6f GHz (%d points, %d exported)\n', ...
                DS.f(1)/1e9, DS.f(end)/1e9, Nf, numel(freqIdx));
            if isfield(DS.meta, 'cal_text'), fprintf(fid2, 'Calibration: %s\n', DS.meta.cal_text); end
            fn = {'AUT', 'operator', 'comments', 'start_time', 'end_time', 'vna_idn', 'correction_on'};
            for k = 1:numel(fn)
                if isfield(DS.meta, fn{k})
                    fprintf(fid2, '%s: %s\n', fn{k}, string(DS.meta.(fn{k})));
                end
            end
            fclose(fid2);
        end

    otherwise
        error('gui:export', 'Unknown export format "%s".', fmt);
end
end
