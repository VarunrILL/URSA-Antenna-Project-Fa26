%% Setup Parameters
addpath('Functions')

% Excitation Parameters
f_min = 100e6;      % Minimum excitation frequency in Hz
f_max = 1e9;      % Maximum excitation frequency in Hz
amplitude = 5;      % Desired VSG output power in dBm (max 5 dBm)

% Modulation Parameters
mod_type = 'pulse'; % Options: sine, pulse, square, triangle, ramp, noise, none
mod_freq = 1e3;     % Modulation function frequency
mod_duty = 0.5;     % Modulation function duty cycle
dwell_time = 3;     % Dwell time in seconds

% Cable Setup
cable1 = 'Purple_1';    % Cable connecting amplifier to chamber bulkhead
cable2 = 'Green_2';     % Cable connecting chamber bulkhead to antenna


%% Connect to Equipment
if ~exist('VSG')
    VSG = connectToVSG(7);
end
if ~exist('AMP')
    AMP = connectToAMP('169.254.4.23','30');
end

%% Setup Frequency Sweep
flist = getFrequencyList(f_min,f_max);

%% Setup Amplitude Correction Table
attenuation = getAttenuation(cable1,flist) + getAttenuation(cable2,flist);
gain = getGain(flist,"antenna_gain"); % Parameter should be (1) antenna_factor or (2) antenna_gain

%% Setup Log File
% Create Log File
mkdir(strcat('Logs/',string(datetime('today'))));
filename = strcat('Logs/',string(datetime('today')),'/',replace(string(datetime),':','.'),'.txt');
logFile = fopen(filename, 'wt');

% Insert File Header
fprintf(logFile,strcat("DATE: ",string(datetime),'\n'));
fprintf(logFile,strcat("Cables Used: ",cable1," & ",cable2,'\n'));
fprintf(logFile,strcat("Frequency Range: ",num2str(f_min/1e6)," MHz to ",num2str(f_max/1e6)," MHz\n"));
fprintf(logFile,strcat("Modulation Type: ",mod_type,'\n'));
fprintf(logFile,strcat("Modulation Frequency: ",num2str(mod_freq),' Hz\n'));
fprintf(logFile,strcat("Dwell Time: ",num2str(dwell_time),' s\n--------------------\n'))
% fprintf(logFile, 'Frequency (MHz) \t AMP Pin (dBm) \t Cable Losses \t AMP ALC Level (dBm)\n--------------------\n');
fprintf(logFile, 'Frequency (MHz) \t AMP Pin (dBm) \t Cable Attenuation (dB) \t Forward Power (dBm) \t Reflected Power (dBm) \t VSWR\n--------------------\n');

%% Setup Amplitude Modulation
fwrite(VSG,'OUTP:MOD:STAT ON')
if ~ismember(mod_type,{'pulse','square'})
    fwrite(VSG,'AM1:SOUR INT')
    fwrite(VSG,'AM1:DEPT 100PCT')
    fwrite(VSG,'AM1:DEPT:TRAC ON');
    fwrite(VSG,strcat('AM1:INT:FREQ',32,mod_freq,'Hz'));
    fwrite(VSG,strcat('PULM:STAT OFF'))
else
    fwrite(VSG,strcat('AM1:STAT OFF'));
end

switch mod_type
    case 'sine'
        fwrite(VSG,'AM1:INT:FUNC:SHAP SINE')
        fwrite(VSG,'AM1:STAT ON')
    case 'pulse'
        fwrite(VSG,'PULM:SOUR INT');
        fwrite(VSG,'PULM:INT:FUNC:SHAP PULS');
        fwrite(VSG,strcat('PULM:INT:PER',32,num2str(1/mod_freq),'s'))
        fwrite(VSG,strcat('PULM:INT:PWID',32,num2str(mod_duty/mod_freq),'s'))
        fwrite(VSG,'PULM:STAT ON');
    case 'square'
        fwrite(VSG,'PULM:SOUR INT');
        fwrite(VSG,'PULM:INT:FUNC:SHAP SQU');
        fwrite(VSG,strcat('PULM:INT:FREQ',32,num2str(mod_freq),'Hz'));
        fwrite(VSG,'PULM:STAT ON');
    case 'triangle'
        fwrite(VSG,'AM1:INT:FUNC:SHAP TRI')
        fwrite(VSG,'AM1:STAT ON')
    case 'ramp'
        fwrite(VSG,'AM1:INT:FUNC:SHAP RAMP')
        fwrite(VSG,'AM1:STAT ON')
    case 'noise'
        fwrite(VSG,'AM1:INT:FUNC:SHAP NOIS')
        fwrite(VSG,'AM1:STAT ON')
    case 'none'
        fwrite(VSG,'OUTP:MOD:STAT OFF')
end

%% Run Test
progress = waitbar(0,'Initializing Test...','Name','Measurement Progress');
fwrite(VSG,strcat('FREQ',32,f_min,'Hz'));
fwrite(VSG,strcat('POW:AMPL',32,num2str(amplitude),'dBm'));
fwrite(VSG,'OUTP:STAT ON'); % Turn on power output
query(AMP,'ON 1');          % Turn on amplifier
for f = 1:length(flist)
    waitbar(f/length(flist),progress,{strcat("Frequency Step ",...
        num2str(f)," of ",num2str(length(flist)),"  (",...
        num2str(round(f/length(flist)*100)),"%)"),...
        strcat(num2str(round(flist(f)/1e6,2))," MHz")});
    if flist(f) >= 1e9
        band = '1';
    else
        band = '0';
    end
    fwrite(VSG,strcat('FREQ',32,num2str(flist(f)),'Hz'));
    query(AMP,strcat('FREQ',32,num2str(round(flist(f)./1e6,2))));
    fprintf(logFile,strcat(num2str(flist(f)/1e6),'\t',...
        num2str(query(AMP,'IN?')),'\t',num2str(attenuation(f)),'\t',...
        num2str(query(AMP,strcat('FOR?',32,band))),'\t',...
        num2str(query(AMP,strcat('REF?',32,band))),...
        '\t',num2str(query(AMP,strcat('VSWR?',32,band))),'\n'));
    pause(dwell_time);
end
fwrite(VSG,'OUTP:STAT OFF');
query(AMP,'ON 0');
fclose(logFile);    % Save log file
open(filename);     % Open log file at test conclusion
close(progress)