function [vna, pos, info] = ursa_connect(cfg)
%URSA_CONNECT  Open the VNA and the stage, and check them.
%   [vna, pos, info] = ursa_connect(cfg)
%   The VNA is opened only if cfg.do_vna is true, and the stage only if
%   cfg.use_pos is true. An unused connection is returned as [].
%   info has the instrument IDs, the VNA calibration state (info.correction_on,
%   "1" means calibrated) and the stage position at connection time.
%
%   Release the connections with: [vna, pos] = ursa_disconnect(vna, pos);
vna = [];
pos = [];
info = struct("vna_idn", "", "correction_on", "", "pos_idn", "", ...
              "theta_deg", NaN, "phi_deg", NaN);

if cfg.do_vna
    vna = visadev(cfg.vna_addr);
    vna.Timeout = 20;
    flush(vna)
    info.vna_idn = strtrim(writeread(vna, "*IDN?"));
    writeline(vna, "FORM:DATA ASCII,0");                % ASCII data so the replies parse
    ursa_ensure_trace(vna, cfg.meas, cfg.meas_param);
    writeline(vna, "CALC:PAR:SEL '" + string(cfg.meas) + "'");
    info.correction_on = strtrim(writeread(vna, "SENS:CORR:STAT?"));
    if cfg.verbose
        fprintf("VNA: %s, correction on = %s\n", info.vna_idn, info.correction_on);
    end
end

if cfg.use_pos
    pos = visadev(cfg.pos_addr);
    pos.Timeout = 5;
    configureTerminator(pos, cfg.term);
    flush(pos)
    info.pos_idn   = strtrim(writeread(pos, "*IDN?"));
    info.theta_deg = ursa_get_position(pos, cfg.pos_theta);
    info.phi_deg   = ursa_get_position(pos, cfg.pos_phi);
    if cfg.verbose
        fprintf("Stage: %s, theta = %g deg, phi = %g deg\n", info.pos_idn, info.theta_deg, info.phi_deg);
    end
end
end
