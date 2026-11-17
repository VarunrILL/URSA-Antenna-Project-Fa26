function R = readEMQuestResponse(file)
% READEMQUESTRESPONSE  Read frequency and response from an EMQuest .rsp file
% URSA Antenna GUI Project - Bernhard Group
%
%   R = readEMQuestResponse('V-V_Horn_Calibration.rsp')
%
%   R.freq    [N x 1] frequency (MHz)
%   R.resp_dB [N x 1] measured response (dB)
%
% NOTE: .rsp is a binary EMQuest format with no public documentation.
% The layout used here was worked out from our own calibration file:
% each numeric array is stored as the two bytes 0x25 0x67, a 32-bit
% little-endian count N, then N little-endian doubles. The first array is
% the frequency list (MHz) and the next array of the same length is the
% response (dB). Compare against the EMQuest display before relying on it.

fid = fopen(file, 'r', 'ieee-le');
if fid < 0
    error('readEMQuestResponse:open', 'Could not open %s', file);
end
b = fread(fid, inf, '*uint8');
fclose(fid);

% find every array marker
k = find(b(1:end-1) == 37 & b(2:end) == 103);   % 0x25 0x67

arrays = {};
for i = k(:).'
    if i + 5 > numel(b), continue; end
    n = double(typecast(b(i+2:i+5), 'int32'));
    if n < 3 || i + 5 + 8*n > numel(b), continue; end
    v = typecast(b(i+6:i+5+8*n), 'double');
    % keep only arrays of sensible, finite numbers
    if all(isfinite(v)) && all(abs(v) < 1e12) && all(v == 0 | abs(v) > 1e-200)
        arrays{end+1} = v(:); %#ok<AGROW>
    end
end

% frequency array = first strictly increasing array; response = next one of same length
iF = find(cellfun(@(v) all(diff(v) > 0), arrays), 1);
if isempty(iF)
    error('readEMQuestResponse:format', 'No frequency array found in %s', file);
end
iR = find(cellfun(@numel, arrays) == numel(arrays{iF}) & (1:numel(arrays)) > iF, 1);
if isempty(iR)
    error('readEMQuestResponse:format', 'No response array found in %s', file);
end

R.file    = file;
R.freq    = arrays{iF};
R.resp_dB = arrays{iR};
end
