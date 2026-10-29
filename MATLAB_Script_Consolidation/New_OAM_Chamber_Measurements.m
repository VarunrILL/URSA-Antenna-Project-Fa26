%% Instrument Connection
%Connect to the positioner via the Instrument Control Toolbox and export
%Instrument object

%% Connect to VNA
% VNA_IP = '169.254.179.218';
% VNA_obj = instrfind('Type','visa-tcpip','RsrcName',...
%     strcat('TCPIP0::',VNA_IP,'::inst0::INSTR'),'Tag','');
% if isempty(VNA_obj)
%     VNA_obj = visa('KEYSIGHT', strcat('TCPIP0::', VNA_IP, '::inst0::INSTR'));
% else
%     fclose(VNA_obj);
%     VNA_obj = VNA_obj(1);
% end
% 
% set(VNA_obj,'InputBufferSize',600000);
% set(VNA_obj,'OutputBufferSize',600000);
% 
% fopen(VNA_obj);
% 

%% Test Parameters
% File Setup
AUT = 'OAM_Horn';
RX_POL = 'Theta';

% Calibration Files
SGH_Gain = 7.151; %SGH gain in dB
Cal_Gain = -61.5772; %S21 from calibration measurement in dB

% Positioner Setup
phi_start = 0;
phi_stop = 359;
phi_step = 5;
PHI = phi_start:phi_step:phi_stop;

theta_start = 0;
theta_stop = 90;
theta_step = 2;
THETA = theta_start:theta_step:theta_stop;

% VNA Setup
freq_c = 2.5;   % Frequency of interest in GHz

% Open Plot
figure('Name','Preliminary Data');


%% Run Experiment
PATTERN = zeros(length(THETA),length(PHI));

% Set Single VNA Frequency
fwrite(VNA_obj,strcat("SENS:FREQ:STAR ",num2str(freq_c*1e9)))
fwrite(VNA_obj,strcat("SENS:FREQ:STOP ",num2str(freq_c*1e9)))

for t = 1:length(THETA)
    % Set theta position
    query(POS_obj,strcat("1BSK ",num2str(THETA(t)),"\n")); pause(0.1)
    for p = 1:length(PHI)
        % Set phi
        query(POS_obj,strcat("1ASK ",num2str(PHI(p)),"\n")); pause(0.1)
        disp(strcat("Theta: ",num2str(THETA(t))," deg, Phi: ",num2str(PHI(p))," deg"));
        SDATA = split(string(query(VNA_obj,'CALC:MEAS:DATA:SDATA?')),',');
        S21 = str2num(SDATA(1)) + 1i*str2num(SDATA(2));
    end

    PATTERN(t,p) = 10^((SGH_Gain-Cal_Gain)/20)*S21;

    % Plot Magnitude
    subplot(1,3,1,'replace');
    polarPcolor(THETA,PHI,20.*log10(abs(PATTERN)));
    title({'Magnitude',''});
    colorbar off; colormap jet;

    % Plot Phase
    subplot(1,3,2,'replace');
    polarPcolor(THETA, PHI,angle(PATTERN));
    title({'Phase',''});
    colorbar off; colormap jet;

    % Calculate Spectrum
    LENGTH = max(size(PATTERN));
    for test = 1:length(THETA(1:t))
        AMP_test(test,:) = fft((PATTERN(test,:)),LENGTH) ./ (LENGTH); % Compute Fourier transform
        AMP_test(test,:) = fftshift(AMP_test(test,:));
    end
    AMP = mean(AMP_test(:,:),1);
    MODES = (-LENGTH/2:LENGTH/2-1); clear LENGTH test AMP_test

    % Plot Spectrum
    subplot(1,3,3,'replace');
    bar(MODES,abs(AMP)./abs(max(AMP)),'red');
    xlabel('OAM Index'); ylabel('Contribution'); title('OAM Spectrum');
    grid on; grid minor
    xlim([-10 10]); clear MODES AMP; drawnow
    
end

RESULTS = array2table(PATTERN);