function out = gui_plot_pattern(parent, DSlist, opts)
%GUI_PLOT_PATTERN  Draw one pattern plot into a GUI container or a figure.
%   out = gui_plot_pattern(parent, DSlist, opts)
%
%   parent  a uigridlayout / uipanel inside the GUI, or a normal figure
%   DSlist  cell array of datasets (gui_make_dataset). Cuts and the
%           frequency plot overlay all of them; maps, 3D and OAM use the first.
%   opts    struct (missing fields take the defaults below)
%     .type      'elev'  elevation cut through the poles in the phi = cutAngle plane
%                'azim'  azimuth / conical cut at theta = cutAngle
%                'map'   gain map, theta vs phi
%                'phase' phase map, theta vs phi
%                '3d'    3D pattern
%                'freq'  peak gain vs frequency
%                'oam'   OAM mode spectrum (FFT over phi), averaged over theta
%     .freqHz    frequency to plot (nearest measured point is used)
%     .cutAngle  phi (elev) or theta (azim) of the cut, deg
%     .polar     true = polar axes for the cuts
%     .normalize true = subtract the peak (0 dB at the maximum)
%     .rlim      [min max] dB range for cuts/maps (3D uses max-min as dynamic range)
%     .useUI     true when parent is inside a uifigure (uses uiaxes)
%
%   out.ax    the axes that were drawn
%   out.text  string array with a short summary (peak gain and direction)

def = struct('type', 'elev', 'freqHz', [], 'cutAngle', 0, 'polar', true, ...
             'normalize', false, 'rlim', [-40 10], 'useUI', false);
fn = fieldnames(def);
for k = 1:numel(fn)
    if ~isfield(opts, fn{k}) || isempty(opts.(fn{k})) && ~strcmp(fn{k}, 'freqHz')
        opts.(fn{k}) = def.(fn{k});
    end
end
if ~iscell(DSlist), DSlist = {DSlist}; end
rl = sort(double(opts.rlim));
if rl(1) == rl(2), rl(2) = rl(1) + 1; end

% clear the container
if isa(parent, 'matlab.ui.Figure')
    clf(parent);
else
    delete(parent.Children);
end

colors = {'#13294B', '#FF5F05', '#000000', '#1F77B4', '#2CA02C', '#9467BD', '#8C564B', '#E377C2'};
styles = {'-', '-', '--', '-.', ':', '-', '--', '-.'};
out.ax   = [];
out.text = strings(0, 1);

if isempty(DSlist)
    out.ax = message(parent, opts.useUI, 'No dataset selected.');
    return
end

switch opts.type
    %% ------------------------------------------------------------- cuts
    case {'elev', 'azim'}
        if opts.polar
            ax = newPolar(parent);
        else
            ax = newCart(parent, opts.useUI);
        end
        hold(ax, 'on');
        for k = 1:numel(DSlist)
            D = DSlist{k};
            [G, fUsed] = dsGain(D, opts.freqHz);
            if opts.normalize, G = G - max(G(:)); end
            if strcmp(opts.type, 'elev')
                [ang, g, used] = elevationCut(D.theta, D.phi, G, opts.cutAngle);
                lbl = sprintf('%s  (\x03C6 = %g\x00B0, %.3f GHz)', D.name, used, fUsed/1e9);
            else
                [ang, g, used] = azimuthCut(D.theta, D.phi, G, opts.cutAngle);
                lbl = sprintf('%s  (\x03B8 = %g\x00B0, %.3f GHz)', D.name, used, fUsed/1e9);
            end
            c  = colors{mod(k-1, numel(colors)) + 1};
            ls = styles{mod(k-1, numel(styles)) + 1};
            if opts.polar
                gp = g; gp(gp < rl(1)) = rl(1);          % clamp below the plot range (NaN stays a gap)
                polarplot(ax, deg2rad(ang), gp, 'LineStyle', ls, 'Color', c, ...
                    'LineWidth', 1.8, 'DisplayName', lbl);
            else
                plot(ax, ang, g, 'LineStyle', ls, 'Color', c, 'LineWidth', 1.8, 'DisplayName', lbl);
            end
            out.text(end+1, 1) = peakText(D, G, fUsed, opts.normalize);
        end
        unitsTxt = yUnits(DSlist{1}, opts.normalize);
        if opts.polar
            rlim(ax, rl);
            if strcmp(opts.type, 'elev')
                ax.ThetaZeroLocation = 'top';
                ax.ThetaDir = 'clockwise';
                title(ax, sprintf('Elevation cut (angle = \x03B8; right half \x03C6_0, left half \x03C6_0+180\x00B0)  [%s]', unitsTxt), 'Interpreter', 'none');
            else
                ax.ThetaZeroLocation = 'right';
                ax.ThetaDir = 'counterclockwise';
                title(ax, sprintf('Azimuth / conical cut (angle = \x03C6)  [%s]', unitsTxt), 'Interpreter', 'none');
            end
        else
            grid(ax, 'on');
            ylim(ax, rl);
            ylabel(ax, unitsTxt);
            if strcmp(opts.type, 'elev')
                xlabel(ax, sprintf('Angle (deg): 0-180 = \x03B8 on the \x03C6_0 side, 180-360 = 360-\x03B8 on the \x03C6_0+180\x00B0 side'), 'Interpreter', 'none');
                xlim(ax, [min(0, min(ang)) max(180, max(ang))]);
                title(ax, 'Elevation cut', 'Interpreter', 'none');
            else
                xlabel(ax, sprintf('\x03C6 (deg)'), 'Interpreter', 'none');
                title(ax, 'Azimuth / conical cut', 'Interpreter', 'none');
            end
        end
        legend(ax, 'Location', 'southoutside', 'Interpreter', 'none');

    %% ------------------------------------------------------------- maps
    case {'map', 'phase'}
        D = DSlist{1};
        [G, fUsed, fi] = dsGain(D, opts.freqHz);
        ax = newCart(parent, opts.useUI);
        if strcmp(opts.type, 'map')
            if opts.normalize, G = G - max(G(:)); end
            imagesc(ax, D.phi, D.theta, G);
            caxis(ax, rl); colormap(ax, jet(256));
            cb = colorbar(ax); cb.Label.String = yUnits(D, opts.normalize);
            [~, idx] = max(G(:)); [it, ip] = ind2sub(size(G), idx);
            hold(ax, 'on');
            plot(ax, D.phi(ip), D.theta(it), 'p', 'MarkerSize', 14, ...
                'MarkerFaceColor', 'w', 'MarkerEdgeColor', 'k');
            title(ax, sprintf('%s: gain at %.3f GHz (star = peak)', D.name, fUsed/1e9), 'Interpreter', 'none');
        else
            if ~D.has_phase
                delete(ax);
                out.ax = message(parent, opts.useUI, sprintf('"%s" has no phase data.', D.name));
                return
            end
            P = rad2deg(angle(D.E(:,:,fi)));
            imagesc(ax, D.phi, D.theta, P);
            caxis(ax, [-180 180]); colormap(ax, hsv(256));
            cb = colorbar(ax); cb.Label.String = 'Phase (deg)';
            title(ax, sprintf('%s: phase at %.3f GHz', D.name, fUsed/1e9), 'Interpreter', 'none');
        end
        axis(ax, 'xy'); axis(ax, 'tight');
        xlabel(ax, sprintf('\x03C6 (deg)'), 'Interpreter', 'none');
        ylabel(ax, sprintf('\x03B8 (deg)'), 'Interpreter', 'none');
        out.text(end+1, 1) = peakText(D, G, fUsed, opts.normalize);

    %% ------------------------------------------------------------- 3D
    case '3d'
        D = DSlist{1};
        [G, fUsed] = dsGain(D, opts.freqHz);
        if numel(D.theta) < 2 || numel(D.phi) < 2
            out.ax = message(parent, opts.useUI, '3D plot needs at least 2 theta and 2 phi points.');
            return
        end
        if opts.normalize, G = G - max(G(:)); end
        phi = D.phi;
        if isFullCircle(phi)                        % close the surface at 360 deg
            phi = [phi, phi(1) + 360];
            G   = [G, G(:,1)];
        end
        Gmax = max(G(:));
        dr   = rl(2) - rl(1);                       % dynamic range shown
        Gc   = max(G, Gmax - dr);
        r    = Gc - (Gmax - dr);
        [PH, TH] = meshgrid(deg2rad(phi), deg2rad(D.theta));
        X = r.*sin(TH).*cos(PH);
        Y = r.*sin(TH).*sin(PH);
        Z = r.*cos(TH);
        ax = newCart(parent, opts.useUI);
        surf(ax, X, Y, Z, Gc, 'EdgeColor', 'none');
        axis(ax, 'equal'); grid(ax, 'on');
        colormap(ax, jet(256)); caxis(ax, [Gmax - dr, Gmax]);
        cb = colorbar(ax); cb.Label.String = yUnits(D, opts.normalize);
        hold(ax, 'on');
        L = 1.15*dr;
        plot3(ax, [0 L], [0 0], [0 0], 'k', 'LineWidth', 1.5); text(ax, L, 0, 0, ' x');
        plot3(ax, [0 0], [0 L], [0 0], 'k', 'LineWidth', 1.5); text(ax, 0, L, 0, ' y');
        plot3(ax, [0 0], [0 0], [0 L], 'k', 'LineWidth', 1.5); text(ax, 0, 0, L, sprintf(' z (\x03B8 = 0)'));
        view(ax, 135, 25);
        xlabel(ax, 'x'); ylabel(ax, 'y'); zlabel(ax, 'z');
        title(ax, sprintf('%s at %.3f GHz (radius = dB above peak - %g dB)', D.name, fUsed/1e9, dr), 'Interpreter', 'none');
        out.text(end+1, 1) = peakText(D, dsGain(D, opts.freqHz), fUsed, false);

    %% ------------------------------------------------------------- vs frequency
    case 'freq'
        ax = newCart(parent, opts.useUI);
        hold(ax, 'on');
        for k = 1:numel(DSlist)
            D = DSlist{k};
            pk = squeeze(max(max(20*log10(abs(D.E)), [], 1), [], 2));
            c  = colors{mod(k-1, numel(colors)) + 1};
            ls = styles{mod(k-1, numel(styles)) + 1};
            plot(ax, D.f/1e9, pk, 'LineStyle', ls, 'Color', c, 'LineWidth', 1.8, 'DisplayName', char(D.name));
            [m, i] = max(pk);
            out.text(end+1, 1) = sprintf("%s: highest peak %.2f %s at %.3f GHz", D.name, m, D.units, D.f(i)/1e9);
        end
        if ~isempty(opts.freqHz)
            xline(ax, opts.freqHz/1e9, ':', 'HandleVisibility', 'off');
        end
        grid(ax, 'on');
        xlabel(ax, 'Frequency (GHz)');
        ylabel(ax, "Peak " + yUnits(DSlist{1}, false));
        title(ax, 'Peak over all measured angles vs frequency');
        legend(ax, 'Location', 'best', 'Interpreter', 'none');

    %% ------------------------------------------------------------- OAM
    case 'oam'
        D = DSlist{1};
        if ~D.has_phase
            out.ax = message(parent, opts.useUI, 'The OAM spectrum needs phase data (use a single-polarization dataset).');
            return
        end
        [~, fUsed, fi] = dsGain(D, opts.freqHz);
        E   = D.E(:,:,fi);
        phi = D.phi;
        if numel(phi) > 1 && abs(mod(phi(end) - phi(1) + 180, 360) - 180) < 1e-6
            phi(end) = [];  E(:, end) = [];          % 0 and 360 are the same angle
        end
        d = diff(phi);
        ok = numel(phi) >= 4 && all(abs(d - d(1)) < 1e-6) && abs(numel(phi)*d(1) - 360) < 1e-3;
        if ~ok
            out.ax = message(parent, opts.useUI, ...
                'The OAM spectrum needs phi sampled uniformly over a full 360 deg (e.g. phi 0 to 355 in 5 deg steps).');
            return
        end
        N = numel(phi);
        A = fftshift(fft(E, N, 2)/N, 2);             % one spectrum per theta row
        P = mean(abs(A).^2, 1, 'omitnan');           % power-averaged over theta
        modes = -floor(N/2):ceil(N/2) - 1;
        ax = newCart(parent, opts.useUI);
        bar(ax, modes, P./max(P), 'FaceColor', '#FF5F05');
        grid(ax, 'on');
        xlim(ax, [-min(10, floor(N/2)) - 0.5, min(10, ceil(N/2) - 1) + 0.5]);
        xlabel(ax, 'OAM index (mode number)'); ylabel(ax, 'Relative power');
        title(ax, sprintf('%s: OAM spectrum at %.3f GHz (FFT over \x03C6, averaged over \x03B8)', D.name, fUsed/1e9), 'Interpreter', 'none');
        [~, im] = max(P);
        out.text(end+1, 1) = sprintf("%s: strongest OAM mode %d at %.3f GHz", D.name, modes(im), fUsed/1e9);

    otherwise
        error('gui:plotType', 'Unknown plot type "%s".', opts.type);
end
out.ax = ax;
end

%% =========================================================================
function [G, fUsed, fi] = dsGain(D, fHz)
% Gain (dB) at the measured frequency nearest to fHz
if isempty(fHz)
    fi = 1;
else
    [~, fi] = min(abs(D.f - fHz));
end
G = 20*log10(abs(D.E(:,:,fi)));
fUsed = D.f(fi);
end

function [ang, g, phiUsed] = elevationCut(theta, phi, G, phi0)
% Great-circle cut through the poles: theta on the phi0 side, then
% (360 - theta) on the phi0+180 side when that half was measured.
i1 = nearestAngle(phi, phi0, Inf);
phiUsed = phi(i1);
i2 = nearestAngle(phi, phiUsed + 180, angleTol(phi));
th = theta(:);
if ~isempty(i2) && i2 ~= i1
    ang = [th; 360 - flipud(th)];
    g   = [G(:, i1); flipud(G(:, i2))];
else
    ang = th;
    g   = G(:, i1);
end
end

function [ang, g, thUsed] = azimuthCut(theta, phi, G, th0)
[~, it] = min(abs(theta - th0));
thUsed = theta(it);
ang = phi(:);
g   = G(it, :).';
if isFullCircle(phi)
    ang = [ang; ang(1) + 360];
    g   = [g; g(1)];
end
end

function i = nearestAngle(list, target, tol)
d = abs(mod(list - target + 180, 360) - 180);
[m, i] = min(d);
if m > tol, i = []; end
end

function tol = angleTol(list)
u = unique(mod(list, 360));
if numel(u) < 2
    tol = 1e-6;
else
    tol = 0.5*min(diff(u)) + 1e-6;
end
end

function tf = isFullCircle(phi)
% true if phi covers 360 deg with uniform steps and does not repeat 0/360
tf = false;
if numel(phi) < 3, return; end
d = diff(phi);
if any(abs(d - d(1)) > 1e-6), return; end
span = phi(end) - phi(1);
tf = abs(abs(span) + abs(d(1)) - 360) < 1e-3;
end

function t = peakText(D, G, fUsed, normalized)
[pk, idx] = max(G(:));
[it, ip] = ind2sub(size(G), idx);
if normalized
    t = sprintf("%s: peak direction theta = %g deg, phi = %g deg (%.3f GHz)", ...
        D.name, D.theta(it), D.phi(ip), fUsed/1e9);
else
    t = sprintf("%s: peak %.2f %s at theta = %g deg, phi = %g deg (%.3f GHz)", ...
        D.name, pk, D.units, D.theta(it), D.phi(ip), fUsed/1e9);
end
end

function u = yUnits(D, normalized)
if normalized
    u = 'Normalized (dB)';
elseif D.calibrated
    u = 'Gain (dBi)';
else
    u = '|S21| (dB)';
end
end

function ax = newCart(parent, useUI)
if useUI && ~isa(parent, 'matlab.ui.Figure')
    ax = uiaxes(parent);
else
    ax = axes(parent);
end
end

function ax = newPolar(parent)
if isa(parent, 'matlab.ui.Figure')
    ax = polaraxes(parent);
else
    p  = uipanel(parent, 'BorderType', 'none');   % polaraxes go in a panel inside the GUI
    ax = polaraxes(p);
end
end

function ax = message(parent, useUI, msg)
ax = newCart(parent, useUI);
text(ax, 0.5, 0.5, msg, 'Units', 'normalized', 'HorizontalAlignment', 'center', ...
    'FontSize', 12, 'Interpreter', 'none');
axis(ax, 'off');
end
