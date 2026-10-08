%rewriting cutplane script
%getfile
clear all;
close all;

cutAngle = 0;
pax = polaraxes();

path = "\\bernhardgroup.ece.illinois.edu\measurements\Kara\2026\PlanarSL_June16\BothOpen_thetaPol_2026.06.16.19.44.51TableData.csv";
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



%get data
value = 8340;
freqMHz = 8340;
freqplot=freqs(1);
freqidx=1;
phiresolution = 1;
thetaresolution = 1;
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
        if(data(2,i) == cutAngle)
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
dataThetaSave = zeros(360/phiresolution,360/thetaresolution);
for i = 1:(colind-1)
    halfTheta(i) = theta(i+1) +180;
end

thetaFlip = [theta halfTheta];
for i = 1:(colind)
    vq = interp1(phidata(1:endrowInd(i),i),responsedata(1:endrowInd(i),i),phiintp, 'spline'); 
    dataInt(:,i) = vq;
end
phi1180 = dataInt(1:180/phiresolution, 2:(colind));
phizero = dataInt(1:360,1);

phi181360 = dataInt((180/phiresolution + 1):end, 1:(colind-1));

actualfirsthalfphi = [phi1180 flip(phi181360,2)];
secondhalfphi = [phi181360 flip(phi1180,2)];
combinedphi = [actualfirsthalfphi; secondhalfphi];

dataInt = [phizero combinedphi];

datashift90to360 = dataInt(91:360,:);
datashift0to90 = dataInt(1:90,:);
dataInt = [datashift90to360;datashift0to90];
dataInt = flip(dataInt,1);

dim2 = size(dataInt);
thetaintp = thetaintp';
for i = 1:(360/phiresolution)
    vq = interp1(thetaFlip, dataInt(i, 1:dim2(2)), thetaintp,'spline'); 
    dataSave(i,:) = vq;
end



thetaintp = [thetaintp 360];
phiintp = [phiintp; 360];
dataSave = [dataSave dataSave(:,1)];
dataSave = [dataSave; dataSave(1,:)];
peakGain = peakGain;
%app.peakPhi = PhiPeak;
%app.peakTheta = thetaPeak;
data = dataSave;
phi = phiintp;
theta = thetaintp;
thetaMeas = deg2rad(thetaintp) + deg2rad(90);
measActive = 1;

rlimVec = [-50 10];
phirad = phi*pi/180;
thetarad = theta*pi/180;
polarplot(pax, phirad, data(cutAngle+1,:), 'LineWidth', 3, 'Color', 'red');
set(pax,'RLim', rlimVec);
title(pax, 'Phi Measured');
legend(pax, strcat('cutAngle = ', num2str(cutAngle)), 'Location','eastoutside');
pax.ThetaZeroLocation = 'top';
pax.ThetaDir = 'clockwise';


figure(2)
patternCustom(data, thetaintp, phiintp);
clim([-20 8])

