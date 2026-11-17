function DS = gui_dataset_from_emquest(file, phiRes)
%GUI_DATASET_FROM_EMQUEST  Load an EMQuest "TableData.csv" export as a dataset.
%   DS = gui_dataset_from_emquest(file)
%   DS = gui_dataset_from_emquest(file, phiRes)   % phi resampling step, deg (default 1)
%
%   Uses readEMQuestPattern (GUI\EMQuest_Plotting). EMQuest data is already
%   calibrated gain in dBi.

if nargin < 2 || isempty(phiRes), phiRes = 1; end
S = readEMQuestPattern(file, phiRes);

[~, base] = fileparts(file);
base = erase(string(base), "TableData");

meta.info       = S.info;
meta.attributes = S.attributes;

DS = gui_make_dataset(base, S.pol, "EMQuest", S.freq*1e6, S.theta, S.phi, S.E, ...
    'calibrated', true, 'has_phase', true, 'meta', meta, 'file', file);
end
