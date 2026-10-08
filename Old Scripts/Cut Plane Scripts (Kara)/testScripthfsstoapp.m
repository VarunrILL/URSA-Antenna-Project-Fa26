%testing function for hfss to app
clear all;
close all;

path = "C:\Users\karam\OneDrive\Desktop\SimulatedPatternsforSLloop\BothGapTheta_8_34GHz.csv";
cutAngle = 0;
pax = polaraxes();

rlimVec = [-40 10];
% get data & set up interpolation files 
data = readmatrix(path);
%data = data(1:end-47,:); %remove footer lines w/ additional (incorrect) values
dim = size(data);
tempind = 0;
phiData = data(:,1);
thetaData = data(:,2);
gainData = data(:,3);
phipreint = zeros(sqrt(dim(1)), 1);
thetapreint = zeros(sqrt(dim(1)), 1);

phiintp = zeros(361,1);
thetaintp = zeros(361,1);

for n = 1:(361)
    phiintp(n) = (n-1);
end
for n = 1:(361)
    thetaintp(n) = (n-1);
end
phirad = phiintp*pi/180;
thetarad = thetaintp*pi/180;
finalPat = zeros(sqrt(dim(1)), sqrt(dim(1)));

for i = 1:dim(1)
    if (phiData(i)<0)
        phiData(i) = phiData(i) + 362;
    end
    if(thetaData(i)<0)
        thetaData(i) = thetaData(i) + 362;
    end
end

for i = 1:dim(1)
    finalPat(phiData(i)/2+1,thetaData(i)/2+1) = gainData(i);
end
for i = 1:(sqrt(dim(1)))
    phipreint(i) = (i-1)*2;
    thetapreint(i) = (i-1)*2;
end

dataFinal = zeros(361, 361);
% interpolation
vq = interp2(phipreint,thetapreint.',finalPat,phiintp,thetaintp.'); 
dataFinal = vq;
simData = dataFinal;
simActive = 1;
polarplot(pax, thetarad, simData(:,cutAngle+1), 'LineWidth', 3, 'Color', 'red');
set(pax,'RLim', rlimVec);
title(pax, 'Theta Simulated');
legend(pax, strcat('Theta = ', num2str(cutAngle)), 'Location','eastoutside');
pax.ThetaZeroLocation = 'top';
pax.ThetaDir = 'clockwise';

figure(2)
patternCustom(simData, thetaintp, phiintp);
clim([-20 8])
