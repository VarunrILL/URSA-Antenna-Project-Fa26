addpath functions
%% Test Setup
AUT = "Diode-Fed Slot";     % Name of antenna under test
RX_Pol = "theta";           % Sensing horn polarization
filepath = ('\\bernhardgroup.ece.illinois.edu\Measurements\Lilian\Transient_Slot_24_June\');

filename = strcat(replace(AUT," ","_"),"_",RX_Pol,"_pol_",date);
clear AUT RX_Pol

%% Positioner Setup
theta_min = 0;      % Theta start position (degrees)
theta_max = 180;    % Theta stop position (degrees)
theta_step = 10;     % Theta steps (degrees)

phi_min = 0;        % Phi start position (degrees)
phi_max = 360;      % Phi stop position (degrees)
phi_step = 10;       % Phi steps (degrees)

THETA = theta_min:theta_step:theta_max;
PHI = phi_min:phi_step:phi_max;
clear theta_min theta_max theta_step phi_min phi_max phi_step

%% Spectrum Analyzer Setup
% Frequency Range
freq_start = 0.5;   % Lowest measurement frequency in GHz
freq_stop = 2.5;    % Highest measurement frequency in GHz (max. 26.5)
freq_step = 10;     % Frequency step size in MHz

FREQ = freq_start:freq_step/1e3:freq_stop;

% Bandwidth
res_BW = 1;         % Resolution bandwidth in MHz
dwell_time = 2;     % Frequency dwell time in ms

%% Connect Antenna Positioner
if ~exist('POS_obj')
    d = dialog('Position',[300 300 250 150],'Name','Connect Positioner');

    txt = uicontrol('Parent',d,...
               'Style','text',...
               'Position',[20 80 210 40],...
               'String','Please, connect to the positioner via the Instrument Control Toolbox and export instrument object.');

    btn = uicontrol('Parent',d,...
               'Position',[85 20 70 25],...
               'String','Close',...
               'Callback','delete(gcf)');
    return;
end

%% Connect Spectrum Analyzer
if ~exist('SA_obj')
    SA_obj = connect_SA;
end

% Initialize Spectrum Analyzer
fprintf(SA_obj,'TRACE:MODE WRIT');
fprintf(SA_obj,strcat('FREQ:START',32,num2str(freq_start),32,'GHz'));
fprintf(SA_obj,strcat('FREQ:STOP',32,num2str(freq_stop),32,'GHz'));
fprintf(SA_obj,strcat('FREQ:CENT:STEP',32,num2str(freq_step),32,'MHz'));
if length(FREQ) > 8000
    length(FREQ) = 8000;
end
fprintf(SA_obj,strcat('BAND:RES',32,num2str(res_BW),32,'MHz'));
fprintf(SA_obj,'UNIT:POW DBM');
fprintf(SA_obj,strcat('SWE:TIME',32,num2str(dwell_time*length(FREQ)),32,'ms'));

%% Confirm Signal Generator Status
warn = uifigure;
selection = uiconfirm(warn,'Before continuing, please ensure signal generator output is active.','Warning');
switch selection
    case 'OK'
       clc;
       disp('Starting Measurements...');
    case 'Cancel'
        close(warn);
        return;
end
close(warn);

%% Run Experiment
PATTERN = nan(length(THETA),length(PHI),length(FREQ));
step = 0; total = length(THETA)*length(PHI);
wb = waitbar(step,'Starting Measurements...');
for t = 1:length(THETA)
    % Set theta position
    query(POS_obj,strcat("1BSK ",num2str(THETA(t)),"\n")); pause(0.1)
    for p = 1:length(PHI)
        % Set phi position
        step = step+1;
        query(POS_obj,strcat("1ASK ",num2str(PHI(p)),"\n")); pause(0.1)
        waitbar(step/total,wb,strcat("Theta: ",num2str(THETA(t)),...
            " deg, Phi: ",num2str(PHI(p))," deg"));
        
        % Measure Spectrum
        fprintf(SA_obj,'TRAC:MODE MAXH');   % Set trace mode to Max Hold
        pause(4*length(FREQ)*dwell_time/1e3);       % Measure desired cycles
        meas_spectrum = query(SA_obj,'*WAI; TRAC:DATA? TRACE1');
        meas_spectrum = meas_spectrum(1:end-1);
        meas_spectrum = strsplit(meas_spectrum,',');
        meas_spectrum = cell2mat(meas_spectrum(:));
        PATTERN(t,p,:) = str2num(meas_spectrum);
        fprintf(SA_obj,'TRACE:MODE WRIT'); clear meas_spectrum
    end
end
close(wb);
clearvars -except THETA PHI FREQ PATTERN filepath filename

%% Save Results
% As MATLAB Matrix Format
save(strcat(filepath,filename,".mat"),'THETA');
save(strcat(filepath,filename,".mat"),'PHI','-append');
save(strcat(filepath,filename,".mat"),'FREQ','-append');
save(strcat(filepath,filename,".mat"),'PATTERN','-append');

% As CSV
n = 1;
PATTERN_TABLE = nan(length(THETA)*length(PHI)*length(FREQ),4);
for f = 1:length(FREQ)
    for t = 1:length(THETA)
        for p = 1:length(PHI)
            PATTERN_TABLE(n,1) = FREQ(f);
            PATTERN_TABLE(n,2) = THETA(t);
            PATTERN_TABLE(n,3) = PHI(p);
            PATTERN_TABLE(n,4) = PATTERN(t,p,f);
            n = n+1;
        end
    end
end
PATTERN_TABLE = array2table(PATTERN_TABLE,'VariableNames',...
    {'Frequency (GHz)','Theta (deg)','Phi (deg)','Amplitude (dBm)'});
writetable(PATTERN_TABLE,strcat(filepath,filename,".csv"),...
    'WriteVariableNames',true);