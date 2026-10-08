filepath = 'C:\Users\gabri\Desktop\Cable_Characterization_11July23\';
cable_type = 'Good_red_cable';
cable_numbers = {'I','II','III','IV'};
cable_lengths = [0.6096 0.6096 0.6096 0.6096];

for n = 1:length(cable_numbers)
    SPARAMS = sparameters(strcat(filepath,'SNPs\',cable_type,'_', ...
        cell2mat(cable_numbers(n)),'.s2p'));
    freq(:,n) = SPARAMS.Frequencies;
    S11(:,n) = rfparam(SPARAMS,1,1);
    S12(:,n) = rfparam(SPARAMS,1,2);
    S21(:,n) = rfparam(SPARAMS,2,1);
    S22(:,n) = rfparam(SPARAMS,2,2);
    Gamma(:,n) = S11(:,n)./(S11(:,n).^2 - S21(:,n).^2 + 1);
    X(:,n) = (S11(:,n) + S21(:,n) - Gamma(:,n))./...
        (1 - (S11(:,n) + S21(:,n)).*Gamma(:,n));
    alpha(:,n) = -1.*(real(log(X(:,n)))).*8.6860000037./cable_lengths(n); % 8.68 is to convert from Nepers to decibels.
    beta(:,n) = -1.*unwrap(angle(X(:,n)))./cable_lengths(n);
    Zc(:,n) = 50.*(1 + Gamma(:,n))./(1 - Gamma(:,n));
    R(:,n) = 2.*alpha(:,n).*Zc(:,n);
    vp(:,n) = (2.*pi.*freq(:,n))./(beta(:,n));
end

%% Figures
Gamma_fig = figure('Name','Gamma');
plot(freq./1e9,smoothdata(smoothdata(20.*log10(abs(Gamma)),'movmean'),'movmean'));
legend(cable_numbers,'Location','eastoutside')
xlabel('Frequency [GHz]');
ylabel('\Gamma [dB]');
title('Reflection Coefficient')
grid on; grid minor;
ylim([-50 0]);
set(gcf,'Position',[-1228 282 882 420]);

X_fig = figure('Name','X');
plot(freq./1e9,smoothdata(abs(X),'gaussian'));
legend(cable_numbers,'Location','eastoutside')
xlabel('Frequency [GHz]');
ylabel('|X|');
title('Phase Coefficient')
grid on; grid minor;
set(gcf,'Position',[-1228 282 882 420]);

alpha_fig = figure('Name','Alpha');
plot(freq./1e9,smoothdata(alpha,'gaussian'));
legend(cable_numbers,'Location','eastoutside')
xlabel('Frequency [GHz]');
ylabel('\alpha [dB/m]');
title('Attenuation Constant')
grid on; grid minor;
set(gcf,'Position',[-1228 282 882 420]);

beta_fig = figure('Name','Beta');
plot(freq./1e9,beta);
legend(cable_numbers,'Location','eastoutside')
xlabel('Frequency [GHz]');
ylabel('\beta [rad/m]');
title('\beta')
grid on; grid minor;
set(gcf,'Position',[-1228 282 882 420]);

Zc_fig = figure('Name','Zc');
plot(freq./1e9,smoothdata(real(Zc),'movmean'));
legend(cable_numbers,'Location','eastoutside')
xlabel('Frequency [GHz]');
ylabel('Z_c [\Omega]');
title('Characteristic Impedance');
grid on; grid minor;
set(gcf,'Position',[-1228 282 882 420]);

R_fig = figure('Name','R');
plot(freq./1e9,smoothdata(real(R),'gaussian'));
legend(cable_numbers,'Location','eastoutside')
xlabel('Frequency [GHz]');
ylabel('Resistance [\Omega]');
title('Characteristic Resistance');
grid on; grid minor;
set(gcf,'Position',[-1228 282 882 420]);

vp_fig = figure('Name','vp');
plot(freq./1e9,smoothdata(vp,'gaussian'));
legend(cable_numbers,'Location','eastoutside')
xlabel('Frequency [GHz]');
ylabel('Velocity [m/s]');
title('Propagation Velocity');
grid on; grid minor;
set(gcf,'Position',[-1228 282 882 420]);

%% Save Figs
saveas(Gamma_fig,strcat(filepath,cable_type,'_Gamma.fig'));
saveas(X_fig,strcat(filepath,cable_type,'_X.fig'));
saveas(alpha_fig,strcat(filepath,cable_type,'_alpha.fig'));
saveas(beta_fig,strcat(filepath,cable_type,'_beta.fig'));
saveas(Zc_fig,strcat(filepath,cable_type,'_Zc.fig'));
saveas(R_fig,strcat(filepath,cable_type,'_R.fig'));
saveas(vp_fig,strcat(filepath,cable_type,'_vp.fig'));