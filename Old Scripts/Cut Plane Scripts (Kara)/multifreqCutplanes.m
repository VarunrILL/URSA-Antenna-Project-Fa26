% Kara Maurer and Luke Hartmann
% Bernhard Group
% Multiple frequency measurement cut planes

close all; clear all

%user inputs 
UserPhi = 90; % desired Phi plane cut
UserTheta = 74; % Desired Theta Cut
freq=2.76*10^9;    %Desired frequency. Will round to nearest measured frequency point.

% This shows the zero degree cut by default


%frequency and cutplane request, and set interpolation resolution
phiCut = UserTheta;  % in degrees
thetaCut = UserPhi; % in degrees
phiresolution = 1; % resolution desired for interpolation in phi
thetaresolution = 1; %resolution desired for interpolation in theta
radial_lim = [-40 20];
c1 = "#13294B";
c2 = "#FF5F05";

% file info
%dir = '\\bernhardgroup.ece.illinois.edu\Measurements\Kara\ShieldedLoop_12March25\';
%dir = '\\bernhardgroup.ece.illinois.edu\Measurements\Kara\ShieldedLoop_26Feb25\';
%dir = '\\bernhardgroup.ece.illinois.edu\Measurements\Kara\ShieldedLoop_21Apr25\';
%dir = '\\bernhardgroup.ece.illinois.edu\Measurements\Kara\30Apr25\';
dir = '\\bernhardgroup.ece.illinois.edu\Measurements\Imane\PVC_25Aug25\';

%file = 'GapPosition_180deg_ThetaPol_2025.03.12.17.16.28TableData.csv'; %12 March
%file = 'GapPosition_300_ThetaPol_2025.02.26.13.28.48TableData.csv'; %26Feb
%file = 'GapPosition_180_ThetaPol_2025.02.26.15.38.01TableData.csv'; 
%file = 'GapPosition_60deg_ThetaPol_2025.03.12.16.31.48TableData.csv'; %12 March
%file = 'GapPosition_94deg_ThetaPol_2025.03.12.16.57.50TableData.csv';
%file = 'GapPosition_180deg_ThetaPol_2025.03.12.17.16.28TableData.csv';
%file = 'GapPosition_60_thetaPolbeadedloop_2025.04.21.12.17.44TableData.csv';
%file = 'GapPosition_60_thetaPol_2025.04.21.12.43.17TableData.csv';
%file = 'GapPosition_300_thetaPol_2025.04.30.13.36.35TableData.csv';
file = 'PlanarPVC_ThetaPol_2025.08.25.12.28.38TableData.csv';

%[file, dir] = uigetfile('*.csv');

path = append(dir,file);

%hfss comparison file

% get data & set up interpolation files 
fulldata = readmatrix(path);

fulldata=fulldata(:,2:end);
rows=length(fulldata(:,1));

freqs=[fulldata(3,1)];
    freqlocs=[3];
    for i=4:1:rows
        if ~isnan(fulldata(i,1))
            freqstemp=freqs;
            freqs=zeros(length(freqs)+1,1);
            freqs(1:length(freqstemp))=freqstemp;
            freqs(length(freqs))=fulldata(i,1);
    
            freqlocstemp=freqlocs;
            freqlocs=zeros(length(freqlocs)+1,1);
            freqlocs(1:length(freqlocstemp))=freqlocstemp;
            freqlocs(length(freqlocs))=i;
    
        end
    end

    numrows=freqlocs(2)-freqlocs(1);
    
    freqMHz=freq/10^6; %convert input frequency to MHz
    freqplot=freqs(1);
    freqidx=1;
    
    %find closest frequency with measurements to the one requested by the user
    for i=1:1:length(freqs)
        if abs(freqMHz-freqs(i))<abs(freqMHz-freqplot)
            freqplot=freqs(i);
            freqidx=i;
        end
    end
    
    data=fulldata(freqlocs(freqidx)-1:freqlocs(freqidx)+numrows-1,:);
    data(2,1)=nan;


dim = size(data);
tempind = 0;
%%
phiintp = zeros(360/phiresolution,1);
thetaintp = zeros(360/thetaresolution,1);
for n = 1:(360/phiresolution)
    phiintp(n) = (n-1)*(phiresolution);
end
for n = 1:(360/thetaresolution)
    thetaintp(n) = (n-1)*phiresolution;
end
cutIdx = 1;
colind = 0;
peakGain = 0;
for i = 1:dim(2) 
    if(~isnan(data(2,i)))
        colind = colind+1;
        tempind = tempind+1;
        theta(tempind) = data(2,i);
        if(data(2,i) == phiCut)
            cutIdx = colind;
        end
        newind = 0;
        for m = 4:(dim(1)-1)
            if((data(m+1,i-1) ~= data(m,i-1))&&(~isnan(data(m,i))) && (data(m+1,i-1) > data(m,i-1)) && (data(m,i-1)>data(m-1, i-1)))
                newind = newind+1;
                responsedata(newind, colind) = data(m,i);
                phidata(newind, colind) = data(m,i-1);
                if(data(m,i) > peakGain)
                    peakGain = data(m,i);
                    PhiPeak = data(m,i-1);
                    thetaPeak = data(2,i);
                end
            end
        end
        endrowInd(colind) = newind;
    end
end

%responsedata = smoothdata(responsedata, 'gaussian',20);

dataSave = zeros(360/phiresolution,360/thetaresolution);
for i = 1:(colind-1)
    halfTheta(i) = theta(i+1) + 180;
end

thetaFlip = [theta halfTheta];
for i = 1:(colind)
    vq = interp1(phidata(1:endrowInd(i),i),responsedata(1:endrowInd(i),i),phiintp, "spline"); 
    dataInt(:,i) = vq;
end
phi181360 = dataInt((180/phiresolution + 1):end, 1:(colind-1));
phi1180 = dataInt(1:180/phiresolution, 1:(colind-1));
phiShift = flip([phi181360; phi1180], 2); 
dataInt = [dataInt(:,1:colind) phiShift];

dim2 = size(dataInt);
thetaintp = thetaintp';
for i = 1:(360/phiresolution)
    vq = interp1(thetaFlip, dataInt(i, 1:dim2(2)), thetaintp, 'spline'); 
    dataSave(i,:) = vq;
end

thetaintp = [thetaintp 360];
phiintp = [phiintp; 360];
dataSave = [dataSave dataSave(:,1)];
dataSave = [dataSave; dataSave(1,:)];
phiintp = (phiintp+90)*pi/180;
thetaintp= (thetaintp)*pi/180;



figure();
hps = polaraxes;
polarplot(phiintp, dataSave(:,phiCut),'LineWidth',3, 'Color',c2); hold on
%polarplot(phiintp, dataSave(:,1),'LineWidth',3, 'Color',c1); hold on


rlim(radial_lim)
title( 'Theta Cuts');
legend(strcat('Theta = ', num2str(UserTheta)), 'Theta = 0', 'Location','southeastoutside')
hps.ThetaZeroLocation = 'left';
hps.ThetaDir = 'clockwise';
%ax = gca; ax.FontSize = fsize;
%set(gcf,'Position',[100 100 width height])
%dataInt(1,:)
figure(); 

hps = polaraxes;
polarplot(thetaintp, dataSave(thetaCut,:),'LineWidth',3, 'Color',c1); hold on
%polarplot(thetaintp, dataSave(1,:),'LineWidth',3, 'Color',c2); hold on
rlim(radial_lim)
title('Phi Cuts')
legend(strcat('Phi = ', num2str(UserPhi)),'Phi = 0', 'Location','southeastoutside')
hps.ThetaZeroLocation = 'top';
hps.ThetaDir = 'clockwise';

figure();
patternCustom(dataSave, rad2deg(thetaintp), rad2deg(phiintp));
peakGain
thetaPeak
PhiPeak
