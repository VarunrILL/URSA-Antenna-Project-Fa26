classdef URSA_Measurement_GUI < handle
%URSA_MEASUREMENT_GUI  Antenna radiation pattern measurement GUI (EMQuest replacement).
%   URSA Antenna GUI Project - Bernhard Group
%
%   Start it from MATLAB with:
%       app = URSA_Measurement_GUI;
%   (or run Run_URSA_GUI.m)
%
%   Tabs:
%     1. Instruments          connect the VNA, AUT positioner and sensing-horn
%                             positioner, move axes by hand, read/set the VNA sweep
%     2. Measurement Setup    AUT info, theta/phi ranges, motion settings, polarizations
%     3. Calibration          gain-substitution reference (S21 of a standard gain
%                             horn) and the reference horn gain
%     4. Run & Monitor        start/stop, progress, live |S21| map and phi cut
%     5. Results & Export     load GUI / EMQuest data, plot cuts, maps, 3D, gain vs
%                             frequency, OAM spectrum; export .mat/.csv/images
%
%   Folder layout it expects (see README_GUI.md):
%     <project>\GUI\URSA_Measurement_GUI.m          (this file)
%     <project>\GUI\gui_functions\                  (GUI helper functions)
%     <project>\GUI\EMQuest_Plotting\               (readEMQuestPattern, readEMQuestResponse)
%     <project>\MATLAB_Script_Consolidation\functions\  (ursa_* instrument functions)

    properties (Constant)
        Version = "1.0"
    end

    % ---------------------------------------------------------------- UI
    properties
        UIFigure
        TabGroup
        RunTab
        ResultsTab
        LogArea

        % Instruments tab
        VnaAddrField
        PosAddrField
        ThetaAxisField
        PhiAxisField
        TermDrop
        UseVnaCheck
        UsePosCheck
        ListBtn
        ConnectBtn
        DisconnectBtn
        VnaLamp
        PosLamp
        VnaStatusLabel
        PosStatusLabel
        CorrLabel
        JogThetaField
        JogPhiField
        JogThetaBtn
        JogPhiBtn
        ReadPosBtn
        StopMotionBtn
        PosReadLabel
        HornAddrField
        HornAxisField
        HornThetaField
        HornPhiField
        HornVelField
        HornTimeoutField
        HornConnectBtn
        HornDisconnectBtn
        HornLamp
        HornStatusLabel
        HornThetaBtn
        HornPhiBtn
        HornReadBtn
        VnaStartField
        VnaStopField
        VnaPointsField
        VnaIfbwField
        VnaPowerField
        VnaReadBtn
        VnaApplyBtn
        TestSweepBtn
        SweepAxes

        % Measurement Setup tab
        AutField
        OperatorField
        CommentsArea
        OutDirField
        OutDirBtn
        ThStartField
        ThStopField
        ThStepField
        PhStartField
        PhStopField
        PhStepField
        EstimateLabel
        WaitModeDrop
        TolField
        TimeoutField
        SpeedField
        SettleField
        CheckpointField
        S12Check
        PolThetaCheck
        PolPhiCheck
        PolModeDrop
        SaveSetupBtn
        LoadSetupBtn

        % Calibration tab
        RefModeDrop
        RefConstField
        MeasureRefBtn
        LoadRefBtn
        SaveRefBtn
        HornGainModeDrop
        HornGainField
        LoadHornTableBtn
        CalAxes
        CalInfoArea

        % Run tab
        StartBtn
        StopBtn
        EStopBtn
        LiveFreqField
        Gauge
        RunStatusLabel
        PointLabel
        AngleLabel
        TimeLabel
        LiveMapAxes
        LiveCutAxes

        % Results tab
        DataList
        LoadMatBtn
        LoadEmqBtn
        RecalBtn
        RemoveBtn
        TotalCheck
        PlotTypeDrop
        FreqField
        FreqInfoLabel
        CutLabel
        CutField
        PolarCheck
        NormCheck
        RMinField
        RMaxField
        PlotBtn
        PopOutBtn
        SaveImgBtn
        ExpMatBtn
        ExpCsvBtn
        CsvCurrentCheck
        ExpFieldsBtn
        PlotGrid
        InfoArea
    end

    % ---------------------------------------------------------------- state
    properties
        VNA = []                 % visadev of the VNA
        POS = []                 % visadev of the EMCenter (AUT positioner)
        HORN = []                % visadev of the old sensing-horn controller
        VnaIdn = ""
        Cal                      % calibration struct (see gui_calibration_factor)
        Datasets = {}            % cell array of datasets (gui_make_dataset)
        StopRequested = false
        IsRunning = false
        SweepTime = NaN          % seconds per VNA sweep, from the last test sweep
        LiveS = []
        LiveF = []
        LiveTheta = []
        LivePhi = []
        LiveImg = []
        LiveLine = []
        LiveFi = 1
        PointFcnSupported = false
        CurrentAxes = []
        BaseDir = ""
    end

    % =====================================================================
    methods
        function app = URSA_Measurement_GUI()
            app.setupPaths();
            app.createComponents();
            app.initCalibration();
            app.updateEstimate();
            app.logMsg("URSA Measurement GUI " + app.Version + " ready. Start on the Instruments tab.");
            if isempty(which('ursa_connect'))
                msg = "The instrument functions (ursa_connect, ursa_scan_sphere, ...) were not found. " + ...
                    "Put them in ..\MATLAB_Script_Consolidation\functions next to the GUI folder (see README_GUI.md).";
                app.logMsg("WARNING: " + msg);
                uialert(app.UIFigure, msg, 'Missing functions');
            elseif ~app.PointFcnSupported
                app.logMsg("Note: ursa_scan_sphere has no PointFcn option, so the live map is off. " + ...
                    "Use the updated ursa_scan_sphere.m to turn it on (see README_GUI.md).");
            end
        end
    end

    % =====================================================================
    methods (Access = private)

        %% ------------------------------------------------------------ setup
        function setupPaths(app)
            app.BaseDir = string(fileparts(mfilename('fullpath')));
            addpath(char(fullfile(app.BaseDir, 'gui_functions')));
            emq = fullfile(app.BaseDir, 'EMQuest_Plotting');
            if isfolder(emq), addpath(char(emq)); end
            consol = fullfile(fileparts(app.BaseDir), 'MATLAB_Script_Consolidation', 'functions');
            if isfolder(consol), addpath(char(consol)); end
            w = which('ursa_scan_sphere');
            app.PointFcnSupported = ~isempty(w) && contains(fileread(w), 'PointFcn');
        end

        function cfg = defaultCfg(~)
            if exist('ursa_config', 'file')
                cfg = ursa_config();
            else
                cfg.vna_addr = "TCPIP0::169.254.179.218::hislip0::INSTR";
                cfg.pos_addr = "TCPIP0::169.254.58.14::inst0::INSTR";
                cfg.pos_theta = "B"; cfg.pos_phi = "A"; cfg.term = "LF";
                cfg.meas = 'CHAN1_S21'; cfg.meas_param = "S21";
                cfg.meas2 = 'CHAN1_S12'; cfg.meas2_param = "S12";
                cfg.theta_start = 0; cfg.theta_stop = 90; cfg.theta_step = 10;
                cfg.phi_start = 0; cfg.phi_stop = 180; cfg.phi_step = 10;
                cfg.do_vna = true; cfg.do_s12 = false; cfg.use_pos = true;
                cfg.wait_mode = "poll"; cfg.tol_deg = 0.5; cfg.poll_s = 0.005;
                cfg.move_timeout_s = 30; cfg.speed_deg_s = 5; cfg.settle_s = 0.05;
                cfg.out_dir = ""; cfg.checkpoint_every = 250; cfg.progress_every = 25;
                cfg.verbose = true;
            end
        end

        %% ------------------------------------------------------------ UI build
        function createComponents(app)
            app.UIFigure = uifigure('Name', 'URSA Antenna Measurement GUI', ...
                'Position', [40 40 1440 880]);
            app.UIFigure.CloseRequestFcn = @(~, ~) app.onClose();

            main = uigridlayout(app.UIFigure, [2 1]);
            main.RowHeight = {'1x', 110};
            main.Padding = [6 6 6 6];

            app.TabGroup = uitabgroup(main);
            app.TabGroup.Layout.Row = 1;
            app.LogArea = uitextarea(main, 'Editable', 'off', 'Value', {''}, 'FontName', 'Consolas');
            app.LogArea.Layout.Row = 2;

            app.buildInstrumentsTab(uitab(app.TabGroup, 'Title', '1. Instruments'));
            app.buildSetupTab(uitab(app.TabGroup, 'Title', '2. Measurement Setup'));
            app.buildCalibrationTab(uitab(app.TabGroup, 'Title', '3. Calibration'));
            app.RunTab = uitab(app.TabGroup, 'Title', '4. Run & Monitor');
            app.buildRunTab(app.RunTab);
            app.ResultsTab = uitab(app.TabGroup, 'Title', '5. Results & Export');
            app.buildResultsTab(app.ResultsTab);
        end

        function buildInstrumentsTab(app, tab)
            cfg = app.defaultCfg();
            g = uigridlayout(tab, [1 2]);
            g.ColumnWidth = {'1x', '1x'};

            % ---------------- left column: three panels
            left = uigridlayout(g, [3 1]);
            left.RowHeight = {325, 155, 255};
            left.Padding = [0 0 0 0];
            left.Scrollable = 'on';

            % VNA + positioner connection
            p = uipanel(left, 'Title', 'VNA and AUT positioner (EMCenter)');
            pg = uigridlayout(p, [8 4]);
            pg.ColumnWidth = {150, '1x', 120, '1x'};
            pg.RowHeight = repmat({24}, 1, 8);
            lab(pg, 'VNA VISA address', 1, 1);
            app.VnaAddrField = place(uieditfield(pg, 'text', 'Value', char(cfg.vna_addr)), 1, [2 4]);
            lab(pg, 'Positioner VISA address', 2, 1);
            app.PosAddrField = place(uieditfield(pg, 'text', 'Value', char(cfg.pos_addr)), 2, [2 4]);
            lab(pg, 'Theta axis letter', 3, 1);
            app.ThetaAxisField = place(uieditfield(pg, 'text', 'Value', char(cfg.pos_theta)), 3, 2);
            lab(pg, 'Phi axis letter', 3, 3);
            app.PhiAxisField = place(uieditfield(pg, 'text', 'Value', char(cfg.pos_phi)), 3, 4);
            lab(pg, 'Positioner terminator', 4, 1);
            app.TermDrop = place(uidropdown(pg, 'Items', {'LF', 'CR', 'CR/LF'}, 'Value', char(cfg.term)), 4, 2);
            app.UseVnaCheck = place(uicheckbox(pg, 'Text', 'Use VNA', 'Value', true), 4, 3);
            app.UsePosCheck = place(uicheckbox(pg, 'Text', 'Use positioner', 'Value', true), 4, 4);
            app.ListBtn = place(uibutton(pg, 'Text', 'List VISA instruments', ...
                'ButtonPushedFcn', @(~, ~) app.listInstruments()), 5, [1 2]);
            app.ConnectBtn = place(uibutton(pg, 'Text', 'Connect', 'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(~, ~) app.connectInstruments()), 5, 3);
            app.DisconnectBtn = place(uibutton(pg, 'Text', 'Disconnect', ...
                'ButtonPushedFcn', @(~, ~) app.disconnectInstruments()), 5, 4);
            app.VnaLamp = place(uilamp(pg, 'Color', [0.85 0.2 0.2]), 6, 1);
            app.VnaStatusLabel = place(uilabel(pg, 'Text', 'VNA: not connected'), 6, [2 4]);
            app.PosLamp = place(uilamp(pg, 'Color', [0.85 0.2 0.2]), 7, 1);
            app.PosStatusLabel = place(uilabel(pg, 'Text', 'Positioner: not connected'), 7, [2 4]);
            app.CorrLabel = place(uilabel(pg, 'Text', 'VNA calibration state: unknown', 'FontWeight', 'bold'), 8, [1 4]);

            % manual positioner control
            p = uipanel(left, 'Title', 'Move the AUT positioner by hand');
            pg = uigridlayout(p, [3 4]);
            pg.ColumnWidth = {150, '1x', '1x', '1x'};
            pg.RowHeight = repmat({24}, 1, 3);
            lab(pg, 'Theta target (deg)', 1, 1);
            app.JogThetaField = place(uieditfield(pg, 'numeric', 'Value', 0), 1, 2);
            app.JogThetaBtn = place(uibutton(pg, 'Text', 'Move theta', ...
                'ButtonPushedFcn', @(~, ~) app.jogAxis("theta")), 1, 3);
            app.StopMotionBtn = place(uibutton(pg, 'Text', 'STOP motion', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.9 0.3 0.3], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.stopMotion()), [1 2], 4);
            lab(pg, 'Phi target (deg)', 2, 1);
            app.JogPhiField = place(uieditfield(pg, 'numeric', 'Value', 0), 2, 2);
            app.JogPhiBtn = place(uibutton(pg, 'Text', 'Move phi', ...
                'ButtonPushedFcn', @(~, ~) app.jogAxis("phi")), 2, 3);
            app.ReadPosBtn = place(uibutton(pg, 'Text', 'Read position', ...
                'ButtonPushedFcn', @(~, ~) app.readPosition()), 3, 1);
            app.PosReadLabel = place(uilabel(pg, 'Text', ''), 3, [2 4]);

            % sensing horn
            p = uipanel(left, 'Title', 'Sensing-horn polarization positioner (old controller, UNVERIFIED)');
            pg = uigridlayout(p, [6 4]);
            pg.ColumnWidth = {150, '1x', 150, '1x'};
            pg.RowHeight = repmat({24}, 1, 6);
            lab(pg, 'Horn controller address', 1, 1);
            app.HornAddrField = place(uieditfield(pg, 'text', 'Value', 'TCPIP0::169.254.58.10::gpib0,17::INSTR'), 1, [2 4]);
            lab(pg, 'Horn axis', 2, 1);
            app.HornAxisField = place(uieditfield(pg, 'text', 'Value', 'B'), 2, 2);
            lab(pg, 'Velocity setting', 2, 3);
            app.HornVelField = place(uieditfield(pg, 'numeric', 'Value', 7.5, 'Limits', [0.1 99]), 2, 4);
            lab(pg, 'Angle for Theta-pol (deg)', 3, 1);
            app.HornThetaField = place(uieditfield(pg, 'numeric', 'Value', 270), 3, 2);
            lab(pg, 'Angle for Phi-pol (deg)', 3, 3);
            app.HornPhiField = place(uieditfield(pg, 'numeric', 'Value', 0), 3, 4);
            lab(pg, 'Move timeout (s)', 4, 1);
            app.HornTimeoutField = place(uieditfield(pg, 'numeric', 'Value', 120, 'Limits', [5 3600]), 4, 2);
            app.HornConnectBtn = place(uibutton(pg, 'Text', 'Connect horn', ...
                'ButtonPushedFcn', @(~, ~) app.connectHorn()), 4, 3);
            app.HornDisconnectBtn = place(uibutton(pg, 'Text', 'Disconnect horn', ...
                'ButtonPushedFcn', @(~, ~) app.disconnectHorn()), 4, 4);
            app.HornLamp = place(uilamp(pg, 'Color', [0.85 0.2 0.2]), 5, 1);
            app.HornStatusLabel = place(uilabel(pg, 'Text', 'Sensing horn: not connected (optional)'), 5, [2 4]);
            app.HornThetaBtn = place(uibutton(pg, 'Text', 'Go to Theta-pol', ...
                'ButtonPushedFcn', @(~, ~) app.hornGo("Theta")), 6, 2);
            app.HornPhiBtn = place(uibutton(pg, 'Text', 'Go to Phi-pol', ...
                'ButtonPushedFcn', @(~, ~) app.hornGo("Phi")), 6, 3);
            app.HornReadBtn = place(uibutton(pg, 'Text', 'Read horn angle', ...
                'ButtonPushedFcn', @(~, ~) app.hornRead()), 6, 4);

            % ---------------- right column: VNA sweep
            p = uipanel(g, 'Title', 'VNA sweep');
            pg = uigridlayout(p, [5 4]);
            pg.ColumnWidth = {130, '1x', 130, '1x'};
            pg.RowHeight = {24, 24, 24, 40, '1x'};
            lab(pg, 'Start (GHz)', 1, 1);
            app.VnaStartField = place(uieditfield(pg, 'numeric', 'Value', 2), 1, 2);
            lab(pg, 'Stop (GHz)', 1, 3);
            app.VnaStopField = place(uieditfield(pg, 'numeric', 'Value', 6), 1, 4);
            lab(pg, 'Points', 2, 1);
            app.VnaPointsField = place(uieditfield(pg, 'numeric', 'Value', 401, ...
                'Limits', [1 100001], 'RoundFractionalValues', 'on'), 2, 2);
            lab(pg, 'IF bandwidth (Hz)', 2, 3);
            app.VnaIfbwField = place(uieditfield(pg, 'numeric', 'Value', 1000, 'Limits', [1 Inf]), 2, 4);
            lab(pg, 'Power (dBm)', 3, 1);
            app.VnaPowerField = place(uieditfield(pg, 'numeric', 'Value', 0), 3, 2);
            app.VnaReadBtn = place(uibutton(pg, 'Text', 'Read from VNA', ...
                'ButtonPushedFcn', @(~, ~) app.readVnaSettings()), 3, 3);
            app.VnaApplyBtn = place(uibutton(pg, 'Text', 'Apply to VNA', ...
                'ButtonPushedFcn', @(~, ~) app.applyVnaSettings()), 3, 4);
            app.TestSweepBtn = place(uibutton(pg, 'Text', 'Test sweep (plot S21)', 'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(~, ~) app.testSweep()), 4, [1 2]);
            place(uilabel(pg, 'WordWrap', 'on', 'FontColor', [0.6 0 0], 'Text', ...
                'Calibrate the VNA by hand on the sweep you measure with. Changing the sweep here turns that calibration off.'), 4, [3 4]);
            app.SweepAxes = place(uiaxes(pg), 5, [1 4]);
            title(app.SweepAxes, 'Test sweep');
            xlabel(app.SweepAxes, 'Frequency (GHz)');
            ylabel(app.SweepAxes, '|S21| (dB)');
            grid(app.SweepAxes, 'on');
        end

        function buildSetupTab(app, tab)
            cfg = app.defaultCfg();
            g = uigridlayout(tab, [1 2]);
            g.ColumnWidth = {'1x', '1x'};

            left = uigridlayout(g, [3 1]);
            left.RowHeight = {200, 170, 285};
            left.Padding = [0 0 0 0];
            left.Scrollable = 'on';

            % test information
            p = uipanel(left, 'Title', 'Test information');
            pg = uigridlayout(p, [4 3]);
            pg.ColumnWidth = {150, '1x', 90};
            pg.RowHeight = {24, 24, '1x', 24};
            lab(pg, 'Antenna under test', 1, 1);
            app.AutField = place(uieditfield(pg, 'text', 'Value', 'AUT'), 1, [2 3]);
            lab(pg, 'Operator', 2, 1);
            app.OperatorField = place(uieditfield(pg, 'text', 'Value', ''), 2, [2 3]);
            lab(pg, 'Comments', 3, 1);
            app.CommentsArea = place(uitextarea(pg, 'Value', {''}), 3, [2 3]);
            lab(pg, 'Output folder', 4, 1);
            app.OutDirField = place(uieditfield(pg, 'text', 'Value', char(fullfile(app.BaseDir, 'Measurements'))), 4, 2);
            app.OutDirBtn = place(uibutton(pg, 'Text', 'Browse...', ...
                'ButtonPushedFcn', @(~, ~) app.browseOutDir()), 4, 3);

            % scan range
            p = uipanel(left, 'Title', 'Scan range (degrees)');
            pg = uigridlayout(p, [4 4]);
            pg.ColumnWidth = {80, '1x', '1x', '1x'};
            pg.RowHeight = {20, 24, 24, '1x'};
            place(uilabel(pg, 'Text', 'Start', 'FontWeight', 'bold'), 1, 2);
            place(uilabel(pg, 'Text', 'Stop', 'FontWeight', 'bold'), 1, 3);
            place(uilabel(pg, 'Text', 'Step', 'FontWeight', 'bold'), 1, 4);
            lab(pg, 'Theta', 2, 1);
            upd = @(~, ~) app.updateEstimate();
            app.ThStartField = place(uieditfield(pg, 'numeric', 'Value', cfg.theta_start, 'ValueChangedFcn', upd), 2, 2);
            app.ThStopField  = place(uieditfield(pg, 'numeric', 'Value', cfg.theta_stop,  'ValueChangedFcn', upd), 2, 3);
            app.ThStepField  = place(uieditfield(pg, 'numeric', 'Value', cfg.theta_step,  'ValueChangedFcn', upd), 2, 4);
            lab(pg, 'Phi', 3, 1);
            app.PhStartField = place(uieditfield(pg, 'numeric', 'Value', cfg.phi_start, 'ValueChangedFcn', upd), 3, 2);
            app.PhStopField  = place(uieditfield(pg, 'numeric', 'Value', cfg.phi_stop,  'ValueChangedFcn', upd), 3, 3);
            app.PhStepField  = place(uieditfield(pg, 'numeric', 'Value', cfg.phi_step,  'ValueChangedFcn', upd), 3, 4);
            app.EstimateLabel = place(uilabel(pg, 'Text', '', 'WordWrap', 'on', 'VerticalAlignment', 'top'), 4, [1 4]);

            % motion settings
            p = uipanel(left, 'Title', 'Motion and data settings');
            pg = uigridlayout(p, [7 2]);
            pg.ColumnWidth = {230, '1x'};
            pg.RowHeight = repmat({24}, 1, 7);
            lab(pg, 'Wait for each move', 1, 1);
            app.WaitModeDrop = place(uidropdown(pg, ...
                'Items', {'poll: read the position until it arrives', 'delay: timed pause'}, ...
                'ItemsData', {'poll', 'delay'}, 'Value', char(cfg.wait_mode), 'ValueChangedFcn', upd), 1, 2);
            lab(pg, 'Arrival tolerance (deg, poll)', 2, 1);
            app.TolField = place(uieditfield(pg, 'numeric', 'Value', cfg.tol_deg, 'Limits', [0.01 10]), 2, 2);
            lab(pg, 'Move timeout (s, poll)', 3, 1);
            app.TimeoutField = place(uieditfield(pg, 'numeric', 'Value', cfg.move_timeout_s, 'Limits', [1 3600]), 3, 2);
            lab(pg, 'Stage speed (deg/s, delay + estimate)', 4, 1);
            app.SpeedField = place(uieditfield(pg, 'numeric', 'Value', cfg.speed_deg_s, 'Limits', [0.1 100], 'ValueChangedFcn', upd), 4, 2);
            lab(pg, 'Settle time after a move (s, delay)', 5, 1);
            app.SettleField = place(uieditfield(pg, 'numeric', 'Value', cfg.settle_s, 'Limits', [0 60]), 5, 2);
            lab(pg, 'Save a checkpoint every (points)', 6, 1);
            app.CheckpointField = place(uieditfield(pg, 'numeric', 'Value', cfg.checkpoint_every, ...
                'Limits', [1 Inf], 'RoundFractionalValues', 'on'), 6, 2);
            app.S12Check = place(uicheckbox(pg, 'Text', 'Also measure S12 (needs a full 2-port VNA calibration)', ...
                'Value', cfg.do_s12), 7, [1 2]);

            % ---------------- right column
            right = uigridlayout(g, [3 1]);
            right.RowHeight = {170, 110, '1x'};
            right.Padding = [0 0 0 0];

            p = uipanel(right, 'Title', 'Polarization');
            pg = uigridlayout(p, [4 2]);
            pg.ColumnWidth = {200, '1x'};
            pg.RowHeight = {24, 24, 24, '1x'};
            app.PolThetaCheck = place(uicheckbox(pg, 'Text', 'Measure Theta-pol', 'Value', true, 'ValueChangedFcn', upd), 1, 1);
            app.PolPhiCheck = place(uicheckbox(pg, 'Text', 'Measure Phi-pol', 'Value', true, 'ValueChangedFcn', upd), 1, 2);
            lab(pg, 'Switch polarization', 2, 1);
            app.PolModeDrop = place(uidropdown(pg, ...
                'Items', {'Manual: prompt me to rotate the horn', 'Automatic: sensing-horn positioner', ...
                          'None: one polarization, as currently set'}, ...
                'ItemsData', {'manual', 'auto', 'none'}, 'Value', 'manual'), 2, 2);
            place(uilabel(pg, 'WordWrap', 'on', 'VerticalAlignment', 'top', 'Text', ...
                ['Each polarization is a full scan saved to its own file, like EMQuest. ' ...
                 'Measure both with the same scan range so the Results tab can combine them into total gain. ' ...
                 'Automatic switching uses the Sensing-horn panel on the Instruments tab.']), [3 4], [1 2]);

            p = uipanel(right, 'Title', 'Setup files (like an EMQuest .prm)');
            pg = uigridlayout(p, [2 2]);
            pg.RowHeight = {28, '1x'};
            app.SaveSetupBtn = place(uibutton(pg, 'Text', 'Save setup...', ...
                'ButtonPushedFcn', @(~, ~) app.saveSetup()), 1, 1);
            app.LoadSetupBtn = place(uibutton(pg, 'Text', 'Load setup...', ...
                'ButtonPushedFcn', @(~, ~) app.loadSetup()), 1, 2);
            place(uilabel(pg, 'WordWrap', 'on', 'VerticalAlignment', 'top', 'Text', ...
                'Saves every setting on tabs 1-3, including a loaded reference sweep. A copy is saved with every measurement automatically.'), 2, [1 2]);

            p = uipanel(right, 'Title', 'Measurement checklist');
            pg = uigridlayout(p, [1 1]);
            place(uilabel(pg, 'WordWrap', 'on', 'VerticalAlignment', 'top', 'FontSize', 13, 'Text', sprintf([ ...
                '1. Calibrate the VNA by hand on the sweep you will measure with.\n' ...
                '2. Instruments tab: Connect. Check that "VNA calibration: ON" is shown. Run a Test sweep.\n' ...
                '3. Calibration tab: mount the standard gain horn at the AUT position and press "Measure reference now" ' ...
                '(or load a saved reference / EMQuest .rsp). Enter the horn''s gain.\n' ...
                '4. Mount the AUT. This tab: name, ranges, polarizations.\n' ...
                '   Full sphere: theta 0 to 180 and phi 0 to 355 (phi = 360 repeats phi = 0).\n' ...
                '   The OAM spectrum needs phi uniformly over 360 deg.\n' ...
                '5. Run & Monitor tab: Start. Chamber clear and someone watching.\n' ...
                '6. Results & Export tab: plot, compare with EMQuest data, export.'])), 1, 1);
        end

        function buildCalibrationTab(app, tab)
            g = uigridlayout(tab, [1 2]);
            g.ColumnWidth = {430, '1x'};

            p = uipanel(g, 'Title', 'Gain calibration (gain substitution)');
            pg = uigridlayout(p, [10 2]);
            pg.ColumnWidth = {200, '1x'};
            pg.RowHeight = {24, 24, 30, 30, 30, 10, 24, 24, 30, '1x'};
            calUpd = @(~, ~) app.updateCalDisplay();
            lab(pg, 'Reference S21', 1, 1);
            app.RefModeDrop = place(uidropdown(pg, ...
                'Items', {'None (raw |S21| in dB)', 'Reference sweep (measured or loaded)', 'Constant reference |S21|'}, ...
                'ItemsData', {'none', 'sweep', 'constant'}, 'Value', 'none', 'ValueChangedFcn', calUpd), 1, 2);
            lab(pg, 'Constant reference |S21| (dB)', 2, 1);
            app.RefConstField = place(uieditfield(pg, 'numeric', 'Value', -61.5772, 'ValueChangedFcn', calUpd), 2, 2);
            app.MeasureRefBtn = place(uibutton(pg, 'Text', 'Measure reference now (standard gain horn mounted)', ...
                'FontWeight', 'bold', 'ButtonPushedFcn', @(~, ~) app.measureReference()), 3, [1 2]);
            app.LoadRefBtn = place(uibutton(pg, 'Text', 'Load reference (.mat or EMQuest .rsp)...', ...
                'ButtonPushedFcn', @(~, ~) app.loadReference()), 4, [1 2]);
            app.SaveRefBtn = place(uibutton(pg, 'Text', 'Save reference (.mat)...', ...
                'ButtonPushedFcn', @(~, ~) app.saveReference()), 5, [1 2]);
            lab(pg, 'Reference horn gain', 7, 1);
            app.HornGainModeDrop = place(uidropdown(pg, ...
                'Items', {'Constant', 'Table from file (freq, gain dBi)'}, ...
                'ItemsData', {'constant', 'table'}, 'Value', 'constant', 'ValueChangedFcn', calUpd), 7, 2);
            lab(pg, 'Constant horn gain (dBi)', 8, 1);
            app.HornGainField = place(uieditfield(pg, 'numeric', 'Value', 7.151, 'ValueChangedFcn', calUpd), 8, 2);
            app.LoadHornTableBtn = place(uibutton(pg, 'Text', 'Load horn gain table (.csv/.txt)...', ...
                'ButtonPushedFcn', @(~, ~) app.loadHornTable()), 9, [1 2]);
            place(uilabel(pg, 'WordWrap', 'on', 'VerticalAlignment', 'top', 'Text', sprintf([ ...
                'Gain (dBi) = |S21_AUT| (dB) - |S21_ref| (dB) + G_ref (dBi), at every frequency.\n\n' ...
                'S21_ref is measured with a standard gain horn of known gain in place of the AUT, ' ...
                'co-polarized with the sensing horn, with the same cables and VNA calibration.\n\n' ...
                'The constant values are the ones in OAM_Chamber_Measurements.m (SGH_Gain = 7.151 dBi, Cal_Gain = -61.5772 dB); ' ...
                'replace them with values for your setup.\n\n' ...
                'Horn gain table: two columns, frequency (GHz, MHz or Hz) and gain (dBi).\n\n' ...
                'A calibration can also be applied after the measurement (Results tab, "Re-apply calibration").'])), 10, [1 2]);

            r = uigridlayout(g, [2 1]);
            r.RowHeight = {'1x', 130};
            r.Padding = [0 0 0 0];
            app.CalAxes = place(uiaxes(r), 1, 1);
            app.CalInfoArea = place(uitextarea(r, 'Editable', 'off', 'Value', {''}), 2, 1);
        end

        function buildRunTab(app, tab)
            g = uigridlayout(tab, [3 1]);
            g.RowHeight = {40, 70, '1x'};

            top = uigridlayout(g, [1 6]);
            top.ColumnWidth = {170, 220, 170, '1x', 150, 100};
            top.Padding = [0 0 0 0];
            app.StartBtn = place(uibutton(top, 'Text', 'Start measurement', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.2 0.6 0.3], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.startRun()), 1, 1);
            app.StopBtn = place(uibutton(top, 'Text', 'Stop after current point', 'Enable', 'off', ...
                'ButtonPushedFcn', @(~, ~) app.requestStop()), 1, 2);
            app.EStopBtn = place(uibutton(top, 'Text', 'E-STOP motion', 'FontWeight', 'bold', ...
                'BackgroundColor', [0.85 0.15 0.15], 'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) app.emergencyStop()), 1, 3);
            lab(top, 'Live plot frequency (GHz)', 1, 5);
            app.LiveFreqField = place(uieditfield(top, 'numeric', 'Value', 2.4, ...
                'ValueChangedFcn', @(~, ~) app.setLiveFreqIndex()), 1, 6);

            mid = uigridlayout(g, [2 4]);
            mid.ColumnWidth = {'2x', '1x', '1x', '1x'};
            mid.RowHeight = {'1x', '1x'};
            mid.Padding = [0 0 0 0];
            app.Gauge = place(uigauge(mid, 'linear', 'Limits', [0 100], 'Value', 0), [1 2], 1);
            app.RunStatusLabel = place(uilabel(mid, 'Text', 'Idle', 'FontWeight', 'bold', 'FontSize', 14), 1, [2 4]);
            app.PointLabel = place(uilabel(mid, 'Text', ''), 2, 2);
            app.AngleLabel = place(uilabel(mid, 'Text', ''), 2, 3);
            app.TimeLabel = place(uilabel(mid, 'Text', ''), 2, 4);

            bot = uigridlayout(g, [1 2]);
            bot.Padding = [0 0 0 0];
            app.LiveMapAxes = place(uiaxes(bot), 1, 1);
            title(app.LiveMapAxes, 'Live |S21| map');
            xlabel(app.LiveMapAxes, sprintf('\x03C6 (deg)'));
            ylabel(app.LiveMapAxes, sprintf('\x03B8 (deg)'));
            app.LiveCutAxes = place(uiaxes(bot), 1, 2);
            title(app.LiveCutAxes, sprintf('Current \x03B8 row'));
            xlabel(app.LiveCutAxes, sprintf('\x03C6 (deg)'));
            ylabel(app.LiveCutAxes, '|S21| (dB)');
            grid(app.LiveCutAxes, 'on');
        end

        function buildResultsTab(app, tab)
            g = uigridlayout(tab, [1 2]);
            g.ColumnWidth = {360, '1x'};

            L = uigridlayout(g, [18 2]);
            L.ColumnWidth = {150, '1x'};
            L.RowHeight = [{20, 150, 28, 28, 24, 24, 24, 20, 24, 24, 24, 24, 28, 28, 20, 28, 24, 28}];
            L.Padding = [0 0 0 0];
            L.Scrollable = 'on';
            replot = @(~, ~) app.plotResults();

            place(uilabel(L, 'Text', 'Datasets (Ctrl/Shift-click to select several)', 'FontWeight', 'bold'), 1, [1 2]);
            app.DataList = place(uilistbox(L, 'Items', cell(1, 0), 'Multiselect', 'on', ...
                'ValueChangedFcn', replot), 2, [1 2]);
            app.LoadMatBtn = place(uibutton(L, 'Text', 'Load .mat (GUI / scan)', ...
                'ButtonPushedFcn', @(~, ~) app.loadMatFiles()), 3, 1);
            app.LoadEmqBtn = place(uibutton(L, 'Text', 'Load EMQuest CSV', ...
                'ButtonPushedFcn', @(~, ~) app.loadEmquestFiles()), 3, 2);
            app.RecalBtn = place(uibutton(L, 'Text', 'Re-apply calibration', ...
                'ButtonPushedFcn', @(~, ~) app.recalibrateDatasets()), 4, 1);
            app.RemoveBtn = place(uibutton(L, 'Text', 'Remove selected', ...
                'ButtonPushedFcn', @(~, ~) app.removeDatasets()), 4, 2);
            app.TotalCheck = place(uicheckbox(L, 'Text', sprintf('Add total gain (\x03B8 + \x03C6) of the first two selected'), ...
                'Value', false, 'ValueChangedFcn', replot), 5, [1 2]);
            lab(L, 'Plot', 6, 1);
            app.PlotTypeDrop = place(uidropdown(L, ...
                'Items', {'Elevation cut (phi plane)', 'Azimuth / conical cut (theta cone)', 'Gain map (theta vs phi)', ...
                          'Phase map (theta vs phi)', '3D pattern', 'Peak gain vs frequency', 'OAM mode spectrum'}, ...
                'ItemsData', {'elev', 'azim', 'map', 'phase', '3d', 'freq', 'oam'}, 'Value', 'elev', ...
                'ValueChangedFcn', @(~, ~) app.plotTypeChanged()), 6, 2);
            lab(L, 'Frequency (GHz)', 7, 1);
            app.FreqField = place(uieditfield(L, 'numeric', 'Value', 2.4, 'ValueChangedFcn', replot), 7, 2);
            app.FreqInfoLabel = place(uilabel(L, 'Text', '', 'FontColor', [0.3 0.3 0.3]), 8, [1 2]);
            app.CutLabel = lab(L, 'Cut plane phi (deg)', 9, 1);
            app.CutField = place(uieditfield(L, 'numeric', 'Value', 0, 'ValueChangedFcn', replot), 9, 2);
            app.PolarCheck = place(uicheckbox(L, 'Text', 'Polar axes', 'Value', true, 'ValueChangedFcn', replot), 10, 1);
            app.NormCheck = place(uicheckbox(L, 'Text', 'Normalize to peak', 'Value', false, 'ValueChangedFcn', replot), 10, 2);
            lab(L, 'Range min (dB)', 11, 1);
            app.RMinField = place(uieditfield(L, 'numeric', 'Value', -30, 'ValueChangedFcn', replot), 11, 2);
            lab(L, 'Range max (dB)', 12, 1);
            app.RMaxField = place(uieditfield(L, 'numeric', 'Value', 10, 'ValueChangedFcn', replot), 12, 2);
            app.PlotBtn = place(uibutton(L, 'Text', 'Plot', 'FontWeight', 'bold', 'ButtonPushedFcn', replot), 13, 1);
            app.PopOutBtn = place(uibutton(L, 'Text', 'Open in new figure', ...
                'ButtonPushedFcn', @(~, ~) app.popOut()), 13, 2);
            app.SaveImgBtn = place(uibutton(L, 'Text', 'Save plot image (.png/.pdf)...', ...
                'ButtonPushedFcn', @(~, ~) app.saveImage()), 14, [1 2]);
            place(uilabel(L, 'Text', 'Export selected datasets', 'FontWeight', 'bold'), 15, [1 2]);
            app.ExpMatBtn = place(uibutton(L, 'Text', 'Export .mat', ...
                'ButtonPushedFcn', @(~, ~) app.exportMat()), 16, 1);
            app.ExpCsvBtn = place(uibutton(L, 'Text', 'Export .csv', ...
                'ButtonPushedFcn', @(~, ~) app.exportCsv()), 16, 2);
            app.CsvCurrentCheck = place(uicheckbox(L, 'Text', 'CSV: only the plotted frequency', 'Value', true), 17, [1 2]);
            app.ExpFieldsBtn = place(uibutton(L, 'Text', sprintf('Export E\x03B8/E\x03C6 fields (PreProcess format)'), ...
                'ButtonPushedFcn', @(~, ~) app.exportFields()), 18, [1 2]);

            R = uigridlayout(g, [2 1]);
            R.RowHeight = {'1x', 90};
            R.Padding = [0 0 0 0];
            app.PlotGrid = place(uigridlayout(R, [1 1]), 1, 1);
            app.PlotGrid.Padding = [0 0 0 0];
            app.InfoArea = place(uitextarea(R, 'Editable', 'off', 'Value', {''}), 2, 1);
        end

        %% ------------------------------------------------------------ logging
        function logMsg(app, msg)
            line = string(datetime('now', 'Format', 'HH:mm:ss')) + "  " + string(msg);
            v = string(app.LogArea.Value);
            v = [v(:); line];
            v = v(v ~= "");
            if numel(v) > 500, v = v(end-499:end); end
            app.LogArea.Value = cellstr(v);
            try
                scroll(app.LogArea, 'bottom');
            catch
            end
            fprintf('%s\n', line);
        end

        function fail(app, ME, context)
            app.logMsg("ERROR (" + context + "): " + ME.message);
            uialert(app.UIFigure, ME.message, context);
        end

        function ok = need(app, obj, what)
            ok = ~isempty(obj);
            if ~ok
                uialert(app.UIFigure, "Connect the " + what + " first (Instruments tab).", 'Not connected');
            end
        end

        %% ------------------------------------------------------------ settings
        function cfg = buildCfg(app)
            cfg = app.defaultCfg();
            cfg.vna_addr  = string(strtrim(app.VnaAddrField.Value));
            cfg.pos_addr  = string(strtrim(app.PosAddrField.Value));
            cfg.pos_theta = string(strtrim(app.ThetaAxisField.Value));
            cfg.pos_phi   = string(strtrim(app.PhiAxisField.Value));
            cfg.term      = string(app.TermDrop.Value);
            cfg.theta_start = app.ThStartField.Value;
            cfg.theta_stop  = app.ThStopField.Value;
            cfg.theta_step  = app.ThStepField.Value;
            cfg.phi_start   = app.PhStartField.Value;
            cfg.phi_stop    = app.PhStopField.Value;
            cfg.phi_step    = app.PhStepField.Value;
            cfg.do_vna  = app.UseVnaCheck.Value;
            cfg.use_pos = app.UsePosCheck.Value;
            cfg.do_s12  = app.S12Check.Value;
            cfg.wait_mode      = string(app.WaitModeDrop.Value);
            cfg.tol_deg        = app.TolField.Value;
            cfg.move_timeout_s = app.TimeoutField.Value;
            cfg.speed_deg_s    = app.SpeedField.Value;
            cfg.settle_s       = app.SettleField.Value;
            cfg.checkpoint_every = app.CheckpointField.Value;
            cfg.progress_every = 1;            % the GUI updates its display every point
            cfg.verbose = false;               % the GUI shows progress itself
        end

        function h = hornCfg(app)
            h.addr        = string(strtrim(app.HornAddrField.Value));
            h.axis        = string(strtrim(app.HornAxisField.Value));
            h.term        = "LF";
            h.angle_theta = app.HornThetaField.Value;
            h.angle_phi   = app.HornPhiField.Value;
            h.velocity    = app.HornVelField.Value;
            h.window_deg  = 1;
            h.timeout_s   = app.HornTimeoutField.Value;
        end

        function names = setupFieldNames(~)
            names = {'VnaAddrField', 'PosAddrField', 'ThetaAxisField', 'PhiAxisField', 'TermDrop', ...
                'UseVnaCheck', 'UsePosCheck', 'HornAddrField', 'HornAxisField', 'HornThetaField', ...
                'HornPhiField', 'HornVelField', 'HornTimeoutField', 'VnaStartField', 'VnaStopField', ...
                'VnaPointsField', 'VnaIfbwField', 'VnaPowerField', 'AutField', 'OperatorField', ...
                'CommentsArea', 'OutDirField', 'ThStartField', 'ThStopField', 'ThStepField', ...
                'PhStartField', 'PhStopField', 'PhStepField', 'WaitModeDrop', 'TolField', ...
                'TimeoutField', 'SpeedField', 'SettleField', 'CheckpointField', 'S12Check', ...
                'PolThetaCheck', 'PolPhiCheck', 'PolModeDrop', 'RefModeDrop', 'RefConstField', ...
                'HornGainModeDrop', 'HornGainField', 'LiveFreqField'};
        end

        function saveSetupTo(app, file)
            app.syncCal();
            GUISETUP.version = app.Version;
            GUISETUP.saved = string(datetime('now'));
            names = app.setupFieldNames();
            for k = 1:numel(names)
                GUISETUP.values.(names{k}) = app.(names{k}).Value;
            end
            GUISETUP.Cal = app.Cal;
            save(file, 'GUISETUP');
        end

        function loadSetupFrom(app, file)
            S = load(file, 'GUISETUP');
            if ~isfield(S, 'GUISETUP')
                error('gui:setup', '%s is not a GUI setup file.', file);
            end
            vals = S.GUISETUP.values;
            names = fieldnames(vals);
            for k = 1:numel(names)
                if isprop(app, names{k})
                    try
                        app.(names{k}).Value = vals.(names{k});
                    catch
                        app.logMsg("Could not restore setting " + names{k});
                    end
                end
            end
            if isfield(S.GUISETUP, 'Cal')
                app.Cal = S.GUISETUP.Cal;
            end
            app.updateCalDisplay();
            app.updateEstimate();
        end

        function saveSetup(app)
            [f, p] = uiputfile('*.mat', 'Save setup', 'URSA_setup.mat');
            figure(app.UIFigure);
            if isequal(f, 0), return; end
            try
                app.saveSetupTo(fullfile(p, f));
                app.logMsg("Setup saved to " + fullfile(p, f));
            catch ME
                app.fail(ME, 'Save setup');
            end
        end

        function loadSetup(app)
            [f, p] = uigetfile('*.mat', 'Load setup');
            figure(app.UIFigure);
            if isequal(f, 0), return; end
            try
                app.loadSetupFrom(fullfile(p, f));
                app.logMsg("Setup loaded from " + fullfile(p, f));
            catch ME
                app.fail(ME, 'Load setup');
            end
        end

        function browseOutDir(app)
            start = app.OutDirField.Value;
            if ~isfolder(start), start = pwd; end
            d = uigetdir(start, 'Folder for measurement data');
            figure(app.UIFigure);
            if isequal(d, 0), return; end
            app.OutDirField.Value = d;
        end

        function updateEstimate(app)
            try
                th = angleList(app.ThStartField.Value, app.ThStopField.Value, app.ThStepField.Value);
                ph = angleList(app.PhStartField.Value, app.PhStopField.Value, app.PhStepField.Value);
            catch ME
                app.EstimateLabel.Text = "Invalid range: " + ME.message;
                return
            end
            nPts = numel(th)*numel(ph);
            nPol = max(1, app.PolThetaCheck.Value + app.PolPhiCheck.Value);
            st = app.SweepTime;
            if isnan(st), st = 0.5; end
            speed = max(app.SpeedField.Value, 0.1);
            perPt = st + 0.3 + abs(app.PhStepField.Value)/speed;
            tTot = nPol*(nPts*perPt + numel(th)*abs(app.ThStepField.Value)/speed);
            if isnan(app.SweepTime)
                src = "assumes 0.5 s per sweep; run a Test sweep to refine";
            else
                src = sprintf("%.2f s per sweep from the last Test sweep", app.SweepTime);
            end
            app.EstimateLabel.Text = sprintf( ...
                "%d theta x %d phi = %d points per polarization, %d polarization(s).\nRough time: %s (%s).", ...
                numel(th), numel(ph), nPts, nPol, fmtDur(tTot), src);
        end

        %% ------------------------------------------------------------ instruments
        function listInstruments(app)
            try
                T = visadevlist;
                f = uifigure('Name', 'VISA instruments', 'Position', [200 200 900 300]);
                gl = uigridlayout(f, [1 1]);
                uitable(gl, 'Data', T);
                app.logMsg(sprintf("Found %d VISA instrument(s).", height(T)));
            catch ME
                app.fail(ME, 'List instruments');
            end
        end

        function connectInstruments(app)
            if app.IsRunning, return; end
            cfg = app.buildCfg();
            app.disconnectInstruments(true);
            d = uiprogressdlg(app.UIFigure, 'Title', 'Connecting', ...
                'Message', 'Opening the VNA and the positioner...', 'Indeterminate', 'on');
            try
                [vna, pos, info] = ursa_connect(cfg);
                app.VNA = vna;
                app.POS = pos;
                close(d);
            catch ME
                close(d);
                app.updateLamps();
                app.fail(ME, 'Connect');
                return
            end
            if ~isempty(app.VNA)
                app.VnaIdn = string(info.vna_idn);
                app.VnaStatusLabel.Text = "VNA: " + app.VnaIdn;
                app.showCorrection(string(info.correction_on));
                app.logMsg("VNA connected: " + app.VnaIdn);
                try
                    app.readVnaSettings();
                catch ME
                    app.logMsg("Could not read the VNA sweep: " + ME.message);
                end
            end
            if ~isempty(app.POS)
                app.PosStatusLabel.Text = sprintf('Positioner: %s  (theta %g, phi %g deg)', ...
                    strtrim(string(info.pos_idn)), info.theta_deg, info.phi_deg);
                app.logMsg("Positioner connected.");
            end
            app.updateLamps();
        end

        function disconnectInstruments(app, quiet)
            if nargin < 2, quiet = false; end
            if app.IsRunning
                uialert(app.UIFigure, 'Stop the measurement first.', 'Busy');
                return
            end
            try
                [app.VNA, app.POS] = ursa_disconnect(app.VNA, app.POS);
            catch
                app.VNA = [];
                app.POS = [];
            end
            app.VnaStatusLabel.Text = 'VNA: not connected';
            app.PosStatusLabel.Text = 'Positioner: not connected';
            app.CorrLabel.Text = 'VNA calibration state: unknown';
            app.CorrLabel.FontColor = [0 0 0];
            app.updateLamps();
            if ~quiet, app.logMsg("VNA and positioner disconnected."); end
        end

        function updateLamps(app)
            on = [0.2 0.75 0.3]; off = [0.85 0.2 0.2];
            app.VnaLamp.Color = pick(~isempty(app.VNA), on, off);
            app.PosLamp.Color = pick(~isempty(app.POS), on, off);
            app.HornLamp.Color = pick(~isempty(app.HORN), on, off);
        end

        function showCorrection(app, corr)
            if strtrim(corr) == "1"
                app.CorrLabel.Text = 'VNA calibration (error correction): ON';
                app.CorrLabel.FontColor = [0 0.5 0];
            else
                app.CorrLabel.Text = 'VNA calibration (error correction): OFF - calibrate the VNA before measuring!';
                app.CorrLabel.FontColor = [0.8 0 0];
            end
        end

        function jogAxis(app, axisName)
            if ~app.need(app.POS, 'positioner'), return; end
            cfg = app.buildCfg();
            if axisName == "theta"
                ax = cfg.pos_theta; target = app.JogThetaField.Value;
            else
                ax = cfg.pos_phi;   target = app.JogPhiField.Value;
            end
            app.logMsg(sprintf("Moving %s (axis %s) to %g deg...", axisName, ax, target));
            try
                from = ursa_get_position(app.POS, ax);
                ursa_move_axis(app.POS, cfg, ax, target, from);
                app.readPosition();
            catch ME
                app.fail(ME, 'Move');
            end
        end

        function readPosition(app)
            if ~app.need(app.POS, 'positioner'), return; end
            cfg = app.buildCfg();
            try
                th = ursa_get_position(app.POS, cfg.pos_theta);
                ph = ursa_get_position(app.POS, cfg.pos_phi);
                app.PosReadLabel.Text = sprintf('\x03B8 = %.2f\x00B0,  \x03C6 = %.2f\x00B0', th, ph);
            catch ME
                app.fail(ME, 'Read position');
            end
        end

        function stopMotion(app)
            if isempty(app.POS), return; end
            cfg = app.buildCfg();
            for ax = [cfg.pos_theta, cfg.pos_phi]
                try
                    writeread(app.POS, "1" + ax + "ST");     % EMControl ST = stop motion (reads the "OK")
                catch
                end
            end
            app.logMsg("STOP sent to both positioner axes.");
        end

        function readVnaSettings(app)
            if ~app.need(app.VNA, 'VNA'), return; end
            q = @(c) str2double(strtrim(writeread(app.VNA, c)));
            setIfFinite(app.VnaStartField, q("SENS:FREQ:STAR?")/1e9);
            setIfFinite(app.VnaStopField, q("SENS:FREQ:STOP?")/1e9);
            setIfFinite(app.VnaPointsField, q("SENS:SWE:POIN?"));
            setIfFinite(app.VnaIfbwField, q("SENS:BWID?"));
            setIfFinite(app.VnaPowerField, q("SOUR:POW?"));
            app.showCorrection(strtrim(string(writeread(app.VNA, "SENS:CORR:STAT?"))));
            app.logMsg(sprintf("VNA sweep: %.4f-%.4f GHz, %d points, IFBW %g Hz, %g dBm.", ...
                app.VnaStartField.Value, app.VnaStopField.Value, app.VnaPointsField.Value, ...
                app.VnaIfbwField.Value, app.VnaPowerField.Value));
        end

        function applyVnaSettings(app)
            if ~app.need(app.VNA, 'VNA'), return; end
            sel = uiconfirm(app.UIFigure, ...
                'Changing the VNA sweep turns the VNA calibration off (or interpolates it). Recalibrate the VNA afterwards. Apply the new sweep?', ...
                'Change VNA sweep', 'Options', {'Apply', 'Cancel'}, 'DefaultOption', 2, 'CancelOption', 2, 'Icon', 'warning');
            if ~strcmp(sel, 'Apply'), return; end
            try
                writeline(app.VNA, sprintf("SENS:FREQ:STAR %.0f", app.VnaStartField.Value*1e9));
                writeline(app.VNA, sprintf("SENS:FREQ:STOP %.0f", app.VnaStopField.Value*1e9));
                writeline(app.VNA, sprintf("SENS:SWE:POIN %d", round(app.VnaPointsField.Value)));
                writeline(app.VNA, sprintf("SENS:BWID %g", app.VnaIfbwField.Value));
                writeline(app.VNA, sprintf("SOUR:POW %g", app.VnaPowerField.Value));
                for n = 1:20                                   % print and clear the VNA error queue
                    err = strtrim(string(writeread(app.VNA, "SYST:ERR?")));
                    if startsWith(err, "+0,") || startsWith(err, "0,"), break; end
                    app.logMsg("VNA: " + err);
                end
                app.readVnaSettings();
            catch ME
                app.fail(ME, 'Apply VNA sweep');
            end
        end

        function [f, s, t] = singleSweep(app)
            cfg = app.buildCfg();
            try
                writeline(app.VNA, "CALC:PAR:SEL '" + string(cfg.meas) + "'");
                writeline(app.VNA, "SENS:SWE:MODE SINGLE");
                t0 = tic;
                writeread(app.VNA, "*OPC?");
                t = toc(t0);
                f = str2double(split(writeread(app.VNA, "SENS:X?"), ","));
                s = ursa_read_trace(app.VNA, []);
                writeline(app.VNA, "SENS:SWE:MODE CONT");
            catch ME
                try writeline(app.VNA, "SENS:SWE:MODE CONT"); catch, end
                rethrow(ME);
            end
        end

        function testSweep(app)
            if ~app.need(app.VNA, 'VNA'), return; end
            try
                [f, s, t] = app.singleSweep();
                app.SweepTime = t;
                plot(app.SweepAxes, f/1e9, 20*log10(abs(s)), 'Color', '#13294B', 'LineWidth', 1.5);
                grid(app.SweepAxes, 'on');
                xlabel(app.SweepAxes, 'Frequency (GHz)');
                ylabel(app.SweepAxes, '|S21| (dB)');
                title(app.SweepAxes, sprintf('Test sweep: %d points, %.2f s', numel(f), t));
                app.logMsg(sprintf("Test sweep: %d points, %.3f-%.3f GHz, %.2f s.", numel(f), f(1)/1e9, f(end)/1e9, t));
                app.updateEstimate();
            catch ME
                app.fail(ME, 'Test sweep');
            end
        end

        function connectHorn(app)
            h = app.hornCfg();
            app.HORN = [];
            try
                [app.HORN, a] = horn_connect(h);
                app.HornStatusLabel.Text = sprintf('Sensing horn connected, angle %.2f deg', a);
                app.logMsg("Sensing-horn controller connected.");
            catch ME
                app.HORN = [];
                app.fail(ME, 'Connect sensing horn');
            end
            app.updateLamps();
        end

        function disconnectHorn(app)
            app.HORN = [];
            app.HornStatusLabel.Text = 'Sensing horn: not connected (optional)';
            app.updateLamps();
            app.logMsg("Sensing-horn controller disconnected.");
        end

        function hornGo(app, pol)
            if ~app.need(app.HORN, 'sensing-horn controller'), return; end
            d = uiprogressdlg(app.UIFigure, 'Title', 'Sensing horn', ...
                'Message', "Rotating the sensing horn to " + pol + "-pol...", 'Indeterminate', 'on');
            try
                a = horn_set_polarization(app.HORN, app.hornCfg(), pol);
                close(d);
                app.HornStatusLabel.Text = sprintf('Sensing horn at %.2f deg (%s-pol)', a, pol);
                app.logMsg(sprintf("Sensing horn set to %s-pol (%.2f deg).", pol, a));
            catch ME
                close(d);
                app.fail(ME, 'Sensing horn');
            end
        end

        function hornRead(app)
            if ~app.need(app.HORN, 'sensing-horn controller'), return; end
            try
                a = horn_get_angle(app.HORN, app.hornCfg());
                app.HornStatusLabel.Text = sprintf('Sensing horn angle %.2f deg', a);
            catch ME
                app.fail(ME, 'Read horn angle');
            end
        end

        %% ------------------------------------------------------------ calibration
        function initCalibration(app)
            app.Cal = struct('ref_mode', "none", 'ref_const_dB', -61.5772, ...
                'ref_f', [], 'ref_S21', [], 'ref_has_phase', true, 'ref_source', "", 'ref_time', "", ...
                'horn_mode', "constant", 'horn_gain_dBi', 7.151, 'horn_f', [], 'horn_G', [], 'horn_source', "");
            app.updateCalDisplay();
        end

        function syncCal(app)
            app.Cal.ref_mode      = string(app.RefModeDrop.Value);
            app.Cal.ref_const_dB  = app.RefConstField.Value;
            app.Cal.horn_mode     = string(app.HornGainModeDrop.Value);
            app.Cal.horn_gain_dBi = app.HornGainField.Value;
        end

        function updateCalDisplay(app)
            app.syncCal();
            c = app.Cal;
            ax = app.CalAxes;
            cla(ax, 'reset');
            yyaxis(ax, 'left');
            if ~isempty(c.ref_f)
                plot(ax, c.ref_f/1e9, 20*log10(abs(c.ref_S21)), 'LineWidth', 1.5);
            end
            if c.ref_mode == "constant"
                yline(ax, c.ref_const_dB, '--', 'constant reference');
            end
            ylabel(ax, 'Reference |S21| (dB)');
            yyaxis(ax, 'right');
            if c.horn_mode == "table" && ~isempty(c.horn_f)
                plot(ax, c.horn_f/1e9, c.horn_G, 'LineWidth', 1.5);
            else
                yline(ax, c.horn_gain_dBi, '--', 'horn gain');
            end
            ylabel(ax, 'Reference horn gain (dBi)');
            xlabel(ax, 'Frequency (GHz)');
            grid(ax, 'on');
            title(ax, 'Calibration reference');

            lines = "Mode: " + c.ref_mode;
            try
                if ~isempty(c.ref_f)
                    fGrid = c.ref_f;
                else
                    fGrid = linspace(app.VnaStartField.Value, app.VnaStopField.Value, 11).'*1e9;
                end
                [~, info] = gui_calibration_factor(fGrid, c);
                lines = [lines; info.text; info.warnings];
            catch ME
                lines = [lines; "Not ready: " + ME.message];
            end
            if ~isempty(c.ref_f)
                lines = [lines; sprintf("Reference sweep: %d points, %.3f-%.3f GHz, %s %s", numel(c.ref_f), ...
                    c.ref_f(1)/1e9, c.ref_f(end)/1e9, c.ref_source, pick(c.ref_has_phase, "", "(magnitude only)"))];
            end
            app.CalInfoArea.Value = cellstr(lines);
        end

        function REF = refStruct(app)
            c = app.Cal;
            REF = struct('ref_f', c.ref_f, 'ref_S21', c.ref_S21, 'ref_has_phase', c.ref_has_phase, ...
                'ref_source', c.ref_source, 'ref_time', c.ref_time, 'horn_gain_dBi', c.horn_gain_dBi);
        end

        function measureReference(app)
            if ~app.need(app.VNA, 'VNA'), return; end
            sel = uiconfirm(app.UIFigure, sprintf([ ...
                'Mount the reference (standard gain) horn at the AUT position, aligned and ' ...
                'co-polarized with the sensing horn, with the same cables.\n\nPress Measure when ready.']), ...
                'Reference measurement', 'Options', {'Measure', 'Cancel'}, 'DefaultOption', 1, 'CancelOption', 2);
            if ~strcmp(sel, 'Measure'), return; end
            try
                [f, s] = app.singleSweep();
            catch ME
                app.fail(ME, 'Reference measurement');
                return
            end
            stamp = string(datetime('now', 'Format', 'yyyy_MM_dd_HH_mm_ss'));
            app.Cal.ref_f = f;
            app.Cal.ref_S21 = s;
            app.Cal.ref_has_phase = true;
            app.Cal.ref_source = "measured " + stamp;
            app.Cal.ref_time = stamp;
            app.RefModeDrop.Value = 'sweep';
            app.logMsg(sprintf("Reference measured: %d points, mean |S21| %.2f dB.", numel(f), mean(20*log10(abs(s)))));
            % keep a copy in the output folder
            try
                outDir = string(app.OutDirField.Value);
                if ~isfolder(outDir), mkdir(outDir); end
                file = fullfile(outDir, "reference_" + stamp + ".mat");
                REF = app.refStruct(); %#ok<NASGU>
                save(file, 'REF');
                app.logMsg("Reference saved to " + file);
            catch ME
                app.logMsg("Could not save the reference automatically: " + ME.message);
            end
            app.updateCalDisplay();
        end

        function loadReference(app)
            [file, path] = uigetfile({'*.mat;*.rsp', 'Reference (*.mat, EMQuest *.rsp)'}, 'Load reference');
            figure(app.UIFigure);
            if isequal(file, 0), return; end
            full = fullfile(path, file);
            [~, ~, ext] = fileparts(full);
            try
                if strcmpi(ext, '.rsp')
                    R = readEMQuestResponse(full);
                    f = R.freq*1e6;
                    s = 10.^(R.resp_dB/20);
                    hasPh = false;
                else
                    S = load(full);
                    if isfield(S, 'REF')
                        f = S.REF.ref_f; s = S.REF.ref_S21; hasPh = S.REF.ref_has_phase;
                    elseif isfield(S, 'ref_f') && isfield(S, 'ref_S21')
                        f = S.ref_f; s = S.ref_S21; hasPh = true;
                    elseif isfield(S, 'f') && isfield(S, 'S') && numel(S.S) == numel(S.f)
                        f = S.f; s = S.S(:); hasPh = true;     % a one-point sphere_scan file
                    else
                        error('gui:ref', 'No reference data (REF, or ref_f/ref_S21) found in %s.', file);
                    end
                end
                app.Cal.ref_f = double(f(:));
                app.Cal.ref_S21 = s(:);
                app.Cal.ref_has_phase = logical(hasPh);
                app.Cal.ref_source = string(file);
                app.Cal.ref_time = "";
                app.RefModeDrop.Value = 'sweep';
                app.logMsg("Reference loaded from " + full);
                app.updateCalDisplay();
            catch ME
                app.fail(ME, 'Load reference');
            end
        end

        function saveReference(app)
            if isempty(app.Cal.ref_f)
                uialert(app.UIFigure, 'No reference sweep to save. Measure or load one first.', 'No reference');
                return
            end
            [f, p] = uiputfile('*.mat', 'Save reference', 'reference.mat');
            figure(app.UIFigure);
            if isequal(f, 0), return; end
            REF = app.refStruct(); %#ok<NASGU>
            save(fullfile(p, f), 'REF');
            app.logMsg("Reference saved to " + fullfile(p, f));
        end

        function loadHornTable(app)
            [file, path] = uigetfile({'*.csv;*.txt;*.dat', 'Gain table (frequency, gain dBi)'}, 'Load horn gain table');
            figure(app.UIFigure);
            if isequal(file, 0), return; end
            try
                M = readmatrix(fullfile(path, file));
                M = M(all(~isnan(M(:, 1:2)), 2), 1:2);
                if size(M, 1) < 1, error('gui:table', 'No numeric (frequency, gain) rows found.'); end
                fcol = M(:, 1);
                if max(fcol) < 1e3          % GHz
                    fcol = fcol*1e9;
                elseif max(fcol) < 1e6      % MHz
                    fcol = fcol*1e6;
                end
                [fcol, ia] = unique(fcol);
                app.Cal.horn_f = fcol;
                app.Cal.horn_G = M(ia, 2);
                app.Cal.horn_source = string(file);
                app.HornGainModeDrop.Value = 'table';
                app.logMsg(sprintf("Horn gain table loaded: %d points, %.3f-%.3f GHz.", numel(fcol), fcol(1)/1e9, fcol(end)/1e9));
                app.updateCalDisplay();
            catch ME
                app.fail(ME, 'Load horn gain table');
            end
        end

        %% ------------------------------------------------------------ run
        function setRunning(app, tf)
            app.IsRunning = tf;
            locked = {app.ConnectBtn, app.DisconnectBtn, app.JogThetaBtn, app.JogPhiBtn, app.ReadPosBtn, ...
                app.HornConnectBtn, app.HornDisconnectBtn, app.HornThetaBtn, app.HornPhiBtn, app.HornReadBtn, ...
                app.VnaReadBtn, app.VnaApplyBtn, app.TestSweepBtn, app.MeasureRefBtn, app.LoadSetupBtn, app.StartBtn};
            for k = 1:numel(locked)
                locked{k}.Enable = onoff(~tf);
            end
            app.StopBtn.Enable = onoff(tf);
            app.StopBtn.Text = 'Stop after current point';
        end

        function startRun(app)
            if app.IsRunning, return; end
            cfg = app.buildCfg();

            % ---- checks
            pols = strings(1, 0);
            if app.PolThetaCheck.Value, pols(end+1) = "Theta"; end
            if app.PolPhiCheck.Value,   pols(end+1) = "Phi";   end
            if isempty(pols)
                uialert(app.UIFigure, 'Select at least one polarization (Measurement Setup tab).', 'Nothing to measure');
                return
            end
            polMode = string(app.PolModeDrop.Value);
            if numel(pols) > 1 && polMode == "none"
                uialert(app.UIFigure, 'Two polarizations need "Manual" or "Automatic" polarization switching (Measurement Setup tab).', 'Polarization');
                return
            end
            if cfg.do_vna && isempty(app.VNA)
                uialert(app.UIFigure, 'Connect the VNA first (Instruments tab), or untick "Use VNA" for a motion-only test.', 'Not connected');
                return
            end
            if cfg.use_pos && isempty(app.POS)
                uialert(app.UIFigure, 'Connect the positioner first (Instruments tab), or untick "Use positioner" for a VNA-only test.', 'Not connected');
                return
            end
            if polMode == "auto" && isempty(app.HORN)
                uialert(app.UIFigure, 'Automatic polarization needs the sensing-horn controller (Instruments tab).', 'Not connected');
                return
            end
            try
                thv = angleList(cfg.theta_start, cfg.theta_stop, cfg.theta_step);
                phv = angleList(cfg.phi_start, cfg.phi_stop, cfg.phi_step);
            catch ME
                app.fail(ME, 'Scan range');
                return
            end
            app.syncCal();
            if cfg.do_vna
                try
                    gui_calibration_factor(1e9, app.Cal);
                catch ME
                    app.fail(ME, 'Calibration');
                    return
                end
                if app.Cal.ref_mode == "none"
                    sel = uiconfirm(app.UIFigure, ...
                        ['No gain calibration is selected, so the results will be |S21| in dB. ' ...
                         'You can apply a calibration later (Results tab, "Re-apply calibration"). Continue?'], ...
                        'No calibration', 'Options', {'Continue', 'Cancel'}, 'DefaultOption', 2, 'CancelOption', 2);
                    if ~strcmp(sel, 'Continue'), return; end
                end
            end

            % ---- output folder for this session
            outDir = strtrim(string(app.OutDirField.Value));
            if outDir == "", outDir = string(pwd); end
            aut = safeName(app.AutField.Value);
            stamp = string(datetime('now', 'Format', 'yyyy_MM_dd_HH_mm_ss'));
            sessionDir = fullfile(outDir, aut + "_" + stamp);
            try
                if ~isfolder(sessionDir), mkdir(sessionDir); end
            catch ME
                app.fail(ME, 'Output folder');
                return
            end
            cfg.out_dir = sessionDir;

            % ---- safety confirmation
            if cfg.use_pos
                sel = uiconfirm(app.UIFigure, sprintf([ ...
                    'The positioner will move through %d theta x %d phi points for %d polarization(s).\n\n' ...
                    'Is the chamber clear, and is someone watching?'], numel(thv), numel(phv), numel(pols)), ...
                    'Start measurement', 'Options', {'Start', 'Cancel'}, 'DefaultOption', 2, ...
                    'CancelOption', 2, 'Icon', 'warning');
                if ~strcmp(sel, 'Start'), return; end
            end

            try
                app.saveSetupTo(fullfile(sessionDir, "setup.mat"));
            catch ME
                app.logMsg("Could not save setup.mat: " + ME.message);
            end
            logFile = fullfile(sessionDir, "measurement_log.txt");
            appendText(logFile, sprintf("URSA Measurement GUI %s\nAUT: %s\nOperator: %s\nComments: %s\n", ...
                app.Version, app.AutField.Value, app.OperatorField.Value, strjoin(string(app.CommentsArea.Value), " ")));
            appendText(logFile, sprintf("Theta %g:%g:%g, phi %g:%g:%g, polarizations: %s (%s)\n", ...
                cfg.theta_start, cfg.theta_step, cfg.theta_stop, cfg.phi_start, cfg.phi_step, cfg.phi_stop, ...
                strjoin(pols, ", "), polMode));

            app.TabGroup.SelectedTab = app.RunTab;
            app.StopRequested = false;
            app.setRunning(true);
            app.logMsg("Measurement session started: " + sessionDir);
            newIdx = [];
            try
                for k = 1:numel(pols)
                    pol = pols(k);
                    if app.StopRequested, break; end
                    app.RunStatusLabel.Text = sprintf('Polarization %d of %d: %s-pol', k, numel(pols), pol);
                    if ~app.setPolarization(pol, polMode)
                        app.logMsg("Measurement cancelled before " + pol + "-pol.");
                        break
                    end
                    app.prepareLive(thv, phv);
                    meta = app.buildMeta(cfg, pol);
                    meta.start_time = string(datetime('now'));
                    args = {'ProgressFcn', @(i) app.onProgress(i), 'StopFcn', @() app.StopRequested};
                    if app.PointFcnSupported
                        args = [args, {'PointFcn', @(p) app.onPoint(p)}]; %#ok<AGROW>
                    end
                    app.logMsg(sprintf("Starting %s-pol scan (%d points).", pol, numel(thv)*numel(phv)));
                    appendText(logFile, sprintf("%s  start %s-pol\n", meta.start_time, pol));

                    scanErr = [];
                    result = [];
                    try
                        result = ursa_scan_sphere(cfg, app.VNA, app.POS, args{:});
                    catch scanErr
                        app.logMsg("ERROR during the scan: " + scanErr.message);
                        result = app.partialResult();
                    end
                    meta.end_time = string(datetime('now'));
                    appendText(logFile, sprintf("%s  end %s-pol\n", meta.end_time, pol));

                    if ~isempty(result) && isfield(result, 'S') && ~isempty(result.S)
                        meta.completed = isempty(scanErr) && isfield(result, 'completed') && result.completed;
                        name = aut + " " + pol + "-pol " + stamp;
                        DS = gui_dataset_from_scan(result, app.Cal, pol, name, meta);
                        file = fullfile(sessionDir, aut + "_" + pol + "Pol_" + stamp + ".mat");
                        DS.meta.gui_file = file;
                        gui_export_dataset(DS, file, 'mat');
                        newIdx(end+1) = app.addDataset(DS); %#ok<AGROW>
                        app.logMsg("Saved " + file);
                        if ~meta.completed
                            app.logMsg("Note: this " + pol + "-pol scan is incomplete (missing points are NaN).");
                        end
                    elseif ~cfg.do_vna
                        app.logMsg("Motion-only run finished (no VNA data).");
                    end

                    if ~isempty(scanErr)
                        uialert(app.UIFigure, scanErr.message, 'Scan error');
                        break
                    end
                    if isstruct(result) && isfield(result, 'completed') && ~result.completed
                        app.logMsg("Scan stopped by the user.");
                        break
                    end
                end
            catch ME
                app.fail(ME, 'Measurement');
            end
            app.setRunning(false);
            app.RunStatusLabel.Text = 'Idle';
            app.logMsg("Measurement session finished.");

            if ~isempty(newIdx)
                app.DataList.Value = app.DataList.Items(newIdx);
                app.TotalCheck.Value = numel(newIdx) >= 2;
                if ~isempty(app.LiveF)
                    app.FreqField.Value = app.LiveF(app.LiveFi)/1e9;
                end
                app.plotResults();
                app.logMsg("Results are on the Results & Export tab.");
            end
        end

        function ok = setPolarization(app, pol, mode)
            ok = true;
            switch mode
                case "auto"
                    d = uiprogressdlg(app.UIFigure, 'Title', 'Sensing horn', ...
                        'Message', "Rotating the sensing horn to " + pol + "-pol...", 'Indeterminate', 'on');
                    try
                        a = horn_set_polarization(app.HORN, app.hornCfg(), pol);
                        close(d);
                        app.logMsg(sprintf("Sensing horn set to %s-pol (%.2f deg).", pol, a));
                    catch ME
                        close(d);
                        app.fail(ME, 'Sensing horn');
                        ok = false;
                    end
                case "manual"
                    sel = uiconfirm(app.UIFigure, sprintf( ...
                        'Set the sensing horn to %s-polarization now.\n\nPress Continue when it is in place.', pol), ...
                        "Polarization: " + pol, 'Options', {'Continue', 'Cancel'}, 'DefaultOption', 1, 'CancelOption', 2);
                    ok = strcmp(sel, 'Continue');
                otherwise
                    % "none": measure as the horn is set now
            end
        end

        function meta = buildMeta(app, cfg, pol)
            meta.AUT = string(app.AutField.Value);
            meta.operator = string(app.OperatorField.Value);
            meta.comments = strjoin(string(app.CommentsArea.Value), " ");
            meta.pol = pol;
            meta.pol_mode = string(app.PolModeDrop.Value);
            meta.cfg = cfg;
            meta.vna_idn = app.VnaIdn;
            meta.correction_on = "";
            if ~isempty(app.VNA)
                try
                    meta.correction_on = strtrim(string(writeread(app.VNA, "SENS:CORR:STAT?")));
                catch
                end
            end
            meta.gui_version = app.Version;
        end

        function prepareLive(app, thv, phv)
            app.LiveS = [];
            app.LiveF = [];
            app.LiveTheta = thv;
            app.LivePhi = phv;
            C = nan(numel(thv), numel(phv));
            ax = app.LiveMapAxes;
            cla(ax);
            app.LiveImg = imagesc(ax, phv, thv, C, 'AlphaData', zeros(size(C)));
            axis(ax, 'xy'); axis(ax, 'tight');
            colormap(ax, jet(256));
            cb = colorbar(ax); cb.Label.String = '|S21| (dB)';
            xlabel(ax, sprintf('\x03C6 (deg)')); ylabel(ax, sprintf('\x03B8 (deg)'));
            if app.PointFcnSupported
                title(ax, 'Live |S21| map');
            else
                title(ax, 'Live map off (ursa_scan_sphere has no PointFcn)', 'Interpreter', 'none');
            end
            ax2 = app.LiveCutAxes;
            cla(ax2);
            app.LiveLine = plot(ax2, phv, nan(size(phv)), '-o', 'Color', '#13294B', 'MarkerSize', 4, 'LineWidth', 1.5);
            grid(ax2, 'on');
            xlabel(ax2, sprintf('\x03C6 (deg)')); ylabel(ax2, '|S21| (dB)');
            app.Gauge.Value = 0;
            app.PointLabel.Text = '';
            app.AngleLabel.Text = '';
            app.TimeLabel.Text = '';
            drawnow;
        end

        function onPoint(app, p)
            if isempty(app.LiveS) && ~isempty(p.f)
                app.LiveF = p.f(:);
                app.LiveTheta = p.theta_vals;
                app.LivePhi = p.phi_vals;
                app.LiveS = complex(nan(numel(p.theta_vals), numel(p.phi_vals), numel(p.f)));
                app.setLiveFreqIndex();
            end
            if isempty(p.s21), return; end
            app.LiveS(p.it, p.ip, :) = p.s21;
            C = 20*log10(abs(app.LiveS(:, :, app.LiveFi)));
            if ~isempty(app.LiveImg) && isvalid(app.LiveImg)
                set(app.LiveImg, 'CData', C, 'AlphaData', double(~isnan(C)));
            end
            if ~isempty(app.LiveLine) && isvalid(app.LiveLine)
                set(app.LiveLine, 'XData', app.LivePhi, 'YData', C(p.it, :));
                title(app.LiveCutAxes, sprintf('\x03B8 = %g\x00B0: |S21| vs \x03C6 at %.3f GHz', ...
                    p.theta, app.LiveF(app.LiveFi)/1e9));
            end
            drawnow limitrate;
        end

        function setLiveFreqIndex(app)
            if isempty(app.LiveF), return; end
            [~, app.LiveFi] = min(abs(app.LiveF - app.LiveFreqField.Value*1e9));
            if ~isempty(app.LiveS) && ~isempty(app.LiveImg) && isvalid(app.LiveImg)
                C = 20*log10(abs(app.LiveS(:, :, app.LiveFi)));
                set(app.LiveImg, 'CData', C, 'AlphaData', double(~isnan(C)));
                title(app.LiveMapAxes, sprintf('Live |S21| map at %.3f GHz', app.LiveF(app.LiveFi)/1e9));
            end
        end

        function onProgress(app, info)
            n = max(info.n_points, 1);
            app.Gauge.Value = 100*min(info.k, n)/n;
            app.PointLabel.Text = sprintf('Point %d of %d', min(info.k, n), n);
            app.AngleLabel.Text = sprintf('\x03B8 = %.1f\x00B0   \x03C6 = %.1f\x00B0', info.theta, info.phi);
            app.TimeLabel.Text = sprintf('Elapsed %s, about %s left', fmtDur(info.elapsed_s), fmtDur(info.remaining_s));
            drawnow limitrate;
        end

        function result = partialResult(app)
            % Data the GUI collected live, for when the scan stopped with an error
            result = [];
            if ~isempty(app.LiveS)
                result = struct('S', app.LiveS, 'f', app.LiveF, 'theta_vals', app.LiveTheta, ...
                    'phi_vals', app.LivePhi, 'completed', false, 'outfile', "");
                app.logMsg("Keeping the points measured before the error.");
            end
        end

        function requestStop(app)
            if ~app.IsRunning, return; end
            app.StopRequested = true;
            app.StopBtn.Text = 'Stopping...';
            app.logMsg("Stop requested: the scan stops after the current point and the data is saved.");
        end

        function emergencyStop(app)
            app.StopRequested = true;
            app.stopMotion();
            app.logMsg("E-STOP: motion stopped. If a move was in progress the scan ends with a move timeout; measured points are kept.");
        end

        %% ------------------------------------------------------------ results
        function idx = addDataset(app, DS)
            app.Datasets{end+1} = DS;
            idx = numel(app.Datasets);
            app.refreshDataList();
        end

        function refreshDataList(app, selectIdx)
            n = numel(app.Datasets);
            items = cell(1, n);
            for k = 1:n
                D = app.Datasets{k};
                items{k} = sprintf('%d. %s  [%s, %s]', k, D.name, D.pol, D.source);
            end
            app.DataList.Items = items;
            if nargin > 1 && ~isempty(selectIdx)
                selectIdx = selectIdx(selectIdx >= 1 & selectIdx <= n);
                app.DataList.Value = items(selectIdx);
            end
        end

        function idx = getSelected(app)
            v = app.DataList.Value;
            if ischar(v) || isstring(v), v = cellstr(v); end
            idx = find(ismember(app.DataList.Items, v));
            if isempty(idx) && ~isempty(app.Datasets)
                idx = 1;
            end
        end

        function DSlist = selectedForPlot(app)
            idx = app.getSelected();
            DSlist = app.Datasets(idx);
            if app.TotalCheck.Value && numel(DSlist) >= 2
                try
                    T = gui_total_dataset(DSlist{1}, DSlist{2});
                    DSlist = [{T}, DSlist];
                catch ME
                    app.logMsg("Total gain not added: " + ME.message);
                end
            end
        end

        function opts = plotOptions(app, useUI)
            opts.type = app.PlotTypeDrop.Value;
            opts.freqHz = app.FreqField.Value*1e9;
            opts.cutAngle = app.CutField.Value;
            opts.polar = app.PolarCheck.Value;
            opts.normalize = app.NormCheck.Value;
            opts.rlim = [app.RMinField.Value, app.RMaxField.Value];
            opts.useUI = useUI;
        end

        function plotTypeChanged(app)
            switch app.PlotTypeDrop.Value
                case 'elev', app.CutLabel.Text = 'Cut plane phi (deg)';
                case 'azim', app.CutLabel.Text = 'Cut cone theta (deg)';
                otherwise,   app.CutLabel.Text = 'Cut angle (not used)';
            end
            app.plotResults();
        end

        function plotResults(app)
            DSlist = app.selectedForPlot();
            try
                out = gui_plot_pattern(app.PlotGrid, DSlist, app.plotOptions(true));
                app.CurrentAxes = out.ax;
                if isempty(out.text)
                    app.InfoArea.Value = {''};
                else
                    app.InfoArea.Value = cellstr(out.text);
                end
            catch ME
                app.fail(ME, 'Plot');
            end
            app.updateFreqInfo(DSlist);
        end

        function updateFreqInfo(app, DSlist)
            if isempty(DSlist)
                app.FreqInfoLabel.Text = '';
                return
            end
            D = DSlist{1};
            [~, fi] = min(abs(D.f - app.FreqField.Value*1e9));
            app.FreqInfoLabel.Text = sprintf('Nearest: %.4f GHz  (data %.3f-%.3f GHz, %d pts)', ...
                D.f(fi)/1e9, D.f(1)/1e9, D.f(end)/1e9, numel(D.f));
        end

        function popOut(app)
            DSlist = app.selectedForPlot();
            fig = figure('Name', 'URSA pattern plot', 'Color', 'w');
            try
                gui_plot_pattern(fig, DSlist, app.plotOptions(false));
            catch ME
                app.fail(ME, 'Plot');
            end
        end

        function saveImage(app)
            if isempty(app.CurrentAxes) || ~isvalid(app.CurrentAxes)
                uialert(app.UIFigure, 'Make a plot first.', 'No plot');
                return
            end
            [f, p] = uiputfile({'*.png'; '*.pdf'; '*.jpg'}, 'Save plot image', 'pattern.png');
            figure(app.UIFigure);
            if isequal(f, 0), return; end
            try
                exportgraphics(app.CurrentAxes, fullfile(p, f), 'Resolution', 300);
                app.logMsg("Plot saved to " + fullfile(p, f));
            catch ME
                app.fail(ME, 'Save plot');
            end
        end

        function loadMatFiles(app)
            [files, path] = uigetfile('*.mat', 'Load GUI dataset or sphere_scan file', 'MultiSelect', 'on');
            figure(app.UIFigure);
            if isequal(files, 0), return; end
            files = cellstr(files);
            added = [];
            for k = 1:numel(files)
                full = fullfile(path, files{k});
                try
                    S = load(full);
                    if isfield(S, 'DS')
                        added(end+1) = app.addDataset(S.DS); %#ok<AGROW>
                    elseif all(isfield(S, {'S', 'f', 'theta_vals', 'phi_vals'}))
                        pol = uiconfirm(app.UIFigure, sprintf('Which polarization is "%s"?', files{k}), ...
                            'Polarization', 'Options', {'Theta', 'Phi', 'Unknown'}, 'DefaultOption', 1);
                        res = struct('S', S.S, 'f', S.f, 'theta_vals', S.theta_vals, ...
                            'phi_vals', S.phi_vals, 'outfile', string(full));
                        app.syncCal();
                        [~, base] = fileparts(files{k});
                        DS = gui_dataset_from_scan(res, app.Cal, pol, string(base), struct());
                        added(end+1) = app.addDataset(DS); %#ok<AGROW>
                    else
                        error('gui:load', 'No dataset (DS) or scan data (S, f, theta_vals, phi_vals) in this file.');
                    end
                    app.logMsg("Loaded " + full);
                catch ME
                    app.fail(ME, "Load " + files{k});
                end
            end
            if ~isempty(added)
                app.refreshDataList(added);
                app.plotResults();
            end
        end

        function loadEmquestFiles(app)
            [files, path] = uigetfile('*.csv', 'Load EMQuest TableData.csv file(s)', 'MultiSelect', 'on');
            figure(app.UIFigure);
            if isequal(files, 0), return; end
            files = cellstr(files);
            d = uiprogressdlg(app.UIFigure, 'Title', 'Loading EMQuest data', 'Message', '', 'Value', 0);
            added = [];
            for k = 1:numel(files)
                d.Message = sprintf('Reading %s (this takes several seconds)...', files{k});
                d.Value = (k - 1)/numel(files);
                try
                    DS = gui_dataset_from_emquest(fullfile(path, files{k}));
                    added(end+1) = app.addDataset(DS); %#ok<AGROW>
                    app.logMsg("Loaded EMQuest file " + files{k});
                catch ME
                    app.logMsg("ERROR loading " + files{k} + ": " + ME.message);
                end
            end
            close(d);
            if ~isempty(added)
                app.refreshDataList(added);
                app.TotalCheck.Value = numel(added) >= 2;
                if ~isempty(app.Datasets{added(1)}.f)
                    f = app.Datasets{added(1)}.f;
                    if app.FreqField.Value*1e9 < f(1) || app.FreqField.Value*1e9 > f(end)
                        app.FreqField.Value = f(1)/1e9;
                    end
                end
                app.plotResults();
            end
        end

        function removeDatasets(app)
            v = app.DataList.Value;
            if ischar(v) || isstring(v), v = cellstr(v); end
            idx = find(ismember(app.DataList.Items, v));
            if isempty(idx), return; end
            app.Datasets(idx) = [];
            app.refreshDataList();
            app.plotResults();
        end

        function recalibrateDatasets(app)
            idx = app.getSelected();
            app.syncCal();
            for k = idx
                D = app.Datasets{k};
                if isempty(D.S21)
                    app.logMsg("Skipped " + D.name + ": no raw S21 (EMQuest or total data is already calibrated).");
                    continue
                end
                try
                    res = struct('S', D.S21, 'f', D.f, 'theta_vals', D.theta, 'phi_vals', D.phi, 'outfile', D.file);
                    app.Datasets{k} = gui_dataset_from_scan(res, app.Cal, D.pol, D.name, D.meta);
                    app.logMsg(D.name + ": " + app.Datasets{k}.meta.cal_text);
                    w = app.Datasets{k}.meta.cal_warnings;
                    for j = 1:numel(w), app.logMsg("  " + w(j)); end
                catch ME
                    app.fail(ME, 'Re-apply calibration');
                end
            end
            app.refreshDataList(idx);
            app.plotResults();
        end

        function exportMat(app)
            idx = app.getSelected();
            for k = idx
                D = app.Datasets{k};
                [f, p] = uiputfile('*.mat', char("Export " + D.name), char(safeName(D.name) + ".mat"));
                figure(app.UIFigure);
                if isequal(f, 0), continue; end
                try
                    gui_export_dataset(D, fullfile(p, f), 'mat');
                    app.logMsg("Exported " + fullfile(p, f));
                catch ME
                    app.fail(ME, 'Export .mat');
                end
            end
        end

        function exportCsv(app)
            idx = app.getSelected();
            for k = idx
                D = app.Datasets{k};
                [f, p] = uiputfile('*.csv', char("Export " + D.name), char(safeName(D.name) + ".csv"));
                figure(app.UIFigure);
                if isequal(f, 0), continue; end
                if app.CsvCurrentCheck.Value
                    [~, fi] = min(abs(D.f - app.FreqField.Value*1e9));
                else
                    fi = 1:numel(D.f);
                end
                d = uiprogressdlg(app.UIFigure, 'Title', 'Export', 'Message', 'Writing CSV...', 'Indeterminate', 'on');
                try
                    gui_export_dataset(D, fullfile(p, f), 'csv', fi);
                    close(d);
                    app.logMsg(sprintf("Exported %s (%d rows).", fullfile(p, f), numel(D.theta)*numel(D.phi)*numel(fi)));
                catch ME
                    close(d);
                    app.fail(ME, 'Export .csv');
                end
            end
        end

        function exportFields(app)
            idx = app.getSelected();
            if numel(idx) < 2
                uialert(app.UIFigure, 'Select one Theta-pol and one Phi-pol dataset.', 'Export fields');
                return
            end
            [f, p] = uiputfile('*.mat', 'Export E-theta / E-phi fields', 'Measurements_Spherical.mat');
            figure(app.UIFigure);
            if isequal(f, 0), return; end
            try
                gui_export_fields(app.Datasets{idx(1)}, app.Datasets{idx(2)}, fullfile(p, f));
                app.logMsg("Exported fields to " + fullfile(p, f));
            catch ME
                app.fail(ME, 'Export fields');
            end
        end

        %% ------------------------------------------------------------ close
        function onClose(app)
            if app.IsRunning
                uialert(app.UIFigure, 'A measurement is running. Press "Stop after current point" first.', 'Busy');
                return
            end
            try
                [app.VNA, app.POS] = ursa_disconnect(app.VNA, app.POS);
            catch
            end
            app.HORN = [];
            delete(app.UIFigure);
        end
    end
end

%% ======================================================================
%  Local helper functions
%  ======================================================================
function c = place(c, row, col)
c.Layout.Row = row;
c.Layout.Column = col;
end

function l = lab(g, txt, row, col)
l = uilabel(g, 'Text', txt, 'HorizontalAlignment', 'right');
l.Layout.Row = row;
l.Layout.Column = col;
end

function s = onoff(tf)
if tf, s = 'on'; else, s = 'off'; end
end

function v = pick(tf, a, b)
if tf, v = a; else, v = b; end
end

function setIfFinite(field, v)
if isfinite(v), field.Value = v; end
end

function vals = angleList(start, stop, step)
% Same rule as ursa_scan_sphere: the stop angle is always included.
if step == 0 && stop ~= start
    error('gui:badStep', 'The step must not be 0 when the start and stop angles differ.');
end
vals = start:sign(stop - start)*abs(step):stop;
if isempty(vals), vals = start; end
if abs(vals(end) - stop) > 1e-9, vals(end+1) = stop; end
end

function s = fmtDur(sec)
if ~isfinite(sec) || sec < 0
    s = '?';
elseif sec < 90
    s = sprintf('%.0f s', sec);
elseif sec < 3600
    s = sprintf('%.0f min', sec/60);
else
    s = sprintf('%.1f h', sec/3600);
end
end

function s = safeName(txt)
s = string(regexprep(char(strtrim(string(txt))), '[^\w\-]', '_'));
if s == "", s = "AUT"; end
end

function appendText(file, txt)
fid = fopen(file, 'a');
if fid > 0
    fprintf(fid, '%s', txt);
    fclose(fid);
end
end
