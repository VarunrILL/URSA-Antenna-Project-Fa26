%% Connect to Spectrum Analyzer (TCPIP)
if ~exist('SA_obj')
    SA_obj = instrfind('Type','visa-tcpip','RsrcName', ...
        strcat('TCPIP0::169.254.58.9::inst0::INSTR'),'Tag','');
    if isempty(SA_obj)
        SA_obj = visa('AGILENT','TCPIP0::169.254.58.9::inst0::INSTR');
    else
        fclose(SA_obj);
        SA_obj = SA_obj(1);
    end

    set(SA_obj,'InputBufferSize',600000);
    set(SA_obj,'OutputBufferSize',600000);

    % Connect to Spectrum Analyzer
    fopen(SA_obj);
end

%% Connect to Signal Generator (TCPIP)
if ~exist('PSG_obj')
    PSG_obj = instrfind('Type','visa-tcpip','RsrcName', ...
        'TCPIP0::169.254.58.13::inst0::INSTR','Tag','');
    if isempty(PSG_obj)
        PSG_obj = visa('AGILENT','TCPIP0::169.254.58.13::inst0::INSTR');
    else
        fclose(PSG_obj);
        PSG_obj = PSG_obj(1);
    end

    % Connect to Signal Generator
    fopen(PSG_obj);
end

%% Test Setup
% File Setup
clear spect;
project = 'NAVY';           % NASA or NAVAIR
emitter = 'BlackSGH';            % Antenna to be used
excitation_freq = 'Broadband';   % Frequency of Excitation
direction = 'up';            % Enclosure Direction
polarization = 'H';         % Receiving SGH polarization
galileoBool = 'on_lightsensor_onscan';         % Power status for emitter
% receiver_direction = 'LoS';% Receiver direction 'LoR' or 'Perp'


mkdir(strcat(project,'/',date,'/',emitter));

if emitter == "Ambient"
    filename = strcat(emitter,95,date,'.csv');
elseif contains(emitter,"Galileo")
   % filename = strcat(emitter,95,'Dir',95,direction,95,'Pol',95,...
      %  polarization,95,'RxDir',direction,95,date,'.csv');
      filename = strcat(emitter,95,'Pol',95,...
        polarization,95,'powerStat',galileoBool,95,date,'.csv');
else
    % filename = strcat(emitter,95,excitation_freq,95,'Dir',direction,95, ...
    %     'Pol',polarization,95,'RxDir',receiver_direction,95,date,'.csv');
    filename = strcat(emitter,95,excitation_freq,95,'Dir',direction,95, ...
        'Pol',polarization,95,'RxDir',date,'.csv');
end

% Spectrum Analyzer Setup
freq_start = 3;     % Lower measurement frequency in GHz
freq_stop = 8;     % High measurement frequency in GHz (max. 26.5 GHz)
res_BW = 1;         % Resolution bandwidth in MHz
freq_step = 1;      % Frequency step size in MHz
dwell_time = 150;    % Measurement dwell time in ms

% Signal Generator Setup
if contains(emitter,"Ambi") || contains(emitter,"Galileo")
    SG_status = "off";  % Set to 'off' when measuring Ambient
else
    SG_status = "on";
end
freq_exc = 2.5;       % Excitation  frequency in GHz (max. 40 GHz)
amp_exc = 90;       % Excitation amplitude in dBuV (max. 93 dBuV)

%% Experiment Setup
% Spectrum Analyzer
fprintf(SA_obj,'TRACE:MODE WRIT');
fprintf(SA_obj,strcat('FREQ:START',32,num2str(freq_start),32,'GHz'));
fprintf(SA_obj,strcat('FREQ:STOP',32,num2str(freq_stop),32,'GHz'));
fprintf(SA_obj,strcat('FREQ:CENT:STEP',32,num2str(freq_step),32,'MHz'));
fprintf(SA_obj,strcat('SWE:POIN 8000'));
fprintf(SA_obj,strcat('BAND:RES',32,num2str(res_BW),32,'MHz'));
fprintf(SA_obj,'UNIT:POW DBUV');
points = str2num(query(SA_obj,'SWE:POIN?'));
fprintf(SA_obj,strcat('SWE:TIME',32,num2str(dwell_time*points),32,'ms'));
% fprintf(SA_obj,'SWE:TIME 142.5 s');

% Signal Generator
if SG_status == "on"
    fprintf(PSG_obj,'OUTP:STAT OFF');
    fprintf(PSG_obj,strcat('POW:AMPL',32,num2str(amp_exc),32,'dBm'));
    fprintf(PSG_obj,strcat('FREQ:CW',32,num2str(freq_exc),32,'GHz'));
end

%% Run Experiment
figure('Name',filename(1:end-16));
spect(:,1) = linspace(freq_start,freq_stop,points).*1e9;
if SG_status == "on"
    fprintf(PSG_obj,'OUTP:STAT ON'); % Turn on Signal Generator if needed
end
fprintf(SA_obj,'TRAC:MODE MAXH'); % Set trace mode to Max Hold
% Download spectrum from Spectrum Analyzer
pause(points*dwell_time/1e3)
% % pause(142.5)
meas_spectrum = query(SA_obj,'*WAI; TRAC:DATA? TRACE1');
meas_spectrum = meas_spectrum(1:end-1);
meas_spectrum = strsplit(meas_spectrum,',');
meas_spectrum = cell2mat(meas_spectrum(:));
spect(:,2) = str2num(meas_spectrum);
plot(spect(:,1)./1e9,spect(:,2),'-b'); grid on; grid minor;
xlabel('Frequency [GHz]'); ylabel('Amplitude [dBuV]'); drawnow
clear meas_spectrum

if SG_status == "on"
    fprintf(PSG_obj,'OUTP:STAT OFF');
end

%% Save Results
SPECTRUM = array2table(spect,'VariableNames', ...
    {'Frequency','Amplitude [dBuV]'});
writetable(SPECTRUM,strcat(project,'/',date,'/',emitter,'/',filename), ...
    'WriteRowNames',true);
% openvar('SPECTRUM');