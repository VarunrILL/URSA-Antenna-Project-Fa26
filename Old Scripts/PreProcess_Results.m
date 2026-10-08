%% Theta
% Read measurement results from EMQuest
DATA = readmatrix("OAM_Horn_ThetaPol.csv");
freq = unique(DATA(:,2)); freq = freq(~isnan(freq));
[indx,indy] = find(~isnan(DATA(:,2))); % identify frequencies
phi = DATA(indx(1)+2:indx(2)-1,3); % read phi values
theta = DATA(indx(1),4:end); % read theta values

% loop through frequencies
for f = 1:length(freq)
    MAGNITUDE = DATA(indx(f)+2:indx(f)+1+length(phi),4:end)'; % read radiation pattern magnitude values
    MAGNITUDE = 10.^(MAGNITUDE./20); % convert magnitude from log to linear scale
    PHASE = deg2rad(DATA(indx(f+length(freq))+2:indx(f+length(freq))+...
        1+length(phi),4:end))'; % read phase data and convert to radians
    E_theta(:,:,f) = MAGNITUDE.*exp(1i.*(PHASE)); % convert magnitude and phase to complex number
end

%% Phi
clearvars -except E_theta
DATA = readmatrix("OAM_Horn_PhiPol.csv");
freq = unique(DATA(:,2)); freq = freq(~isnan(freq));
[indx,indy] = find(~isnan(DATA(:,2)));
phi = DATA(indx(1)+2:indx(2)-1,3);
theta = DATA(indx(1),4:end);

for f = 1:length(freq)
    MAGNITUDE = DATA(indx(f)+2:indx(f)+1+length(phi),4:end)';
    MAGNITUDE = 10.^(MAGNITUDE./20);
    PHASE = deg2rad(DATA(indx(f+length(freq))+2:indx(f+length(freq))+...
        1+length(phi),4:end))';
    E_phi(:,:,f) = MAGNITUDE.*exp(1i.*(PHASE));
end

%% Convert to Rectangular (Ludwig3 transform)
for f = 1:length(freq)
    for p = 1:length(phi)
        for t = 1:length(theta)
            E_x(t,p,f) = E_theta(t,p,f)*cosd(phi(p))...
                - E_phi(t,p,f)*sind(phi(p)); % Calculate E_x component from spherical
            E_y(t,p,f) = E_theta(t,p,f)*sind(phi(p))...
                + E_phi(t,p,f)*cosd(phi(p)); % Calculate E_y component from spherical
        end
    end
end

%% Export Data (as MAT files)
save("ProbeFed_Horn_Measurements_Spherical.mat","freq","theta",...
    "phi","E_theta","E_phi"); % Export fields in spherical coordinates
save("ProbeFed_Horn_Measurements_Rectangular.mat","freq","theta",...
    "phi","E_x","E_y"); % Export fields in Cartesian coordinates