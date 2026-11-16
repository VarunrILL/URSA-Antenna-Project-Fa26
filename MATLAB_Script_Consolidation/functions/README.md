# URSA antenna sphere scan (MATLAB)

Measures an antenna pattern on a sphere. A Keysight N5224B VNA and an ETS Lindgren
EMCenter positioner are used: theta is stepped in the outer loop, phi in the inner
loop, and S21 (optionally S12 as well) is recorded at every point.

## Files

| File | Purpose |
|---|---|
| `ursa_config.m` | Default settings, returned as a struct (`cfg`). |
| `ursa_connect.m` | Opens the VNA and the stage, checks the trace and the calibration state. |
| `ursa_scan_sphere.m` | Runs the scan, saves a `.mat` file, returns the results. |
| `ursa_check_result.m` | Quick checks and a peak-S21 map. |
| `ursa_disconnect.m` | Puts the VNA back to continuous sweep and releases both connections. |
| `ursa_move_axis.m`, `ursa_get_position.m`, `ursa_read_trace.m`, `ursa_ensure_trace.m` | Helpers. |
| `URSA_run.m` | Lab script: settings, connect, scan, check, disconnect. |
| `URSA_hardware_check.m` | Instrument checks, separate from the measurement. |

## Use

Calibrate the VNA by hand first, on the sweep you will measure with. Then:

```matlab
cfg = ursa_config();
cfg.theta_stop = 90;                       % example: change any setting
[vna, pos, info] = ursa_connect(cfg);      % check: correction on = 1
result = ursa_scan_sphere(cfg, vna, pos);
ursa_check_result(result);
[vna, pos] = ursa_disconnect(vna, pos);
```

In the lab, run `URSA_run.m` one section at a time with Ctrl+Enter. Do not use the
Run button, because it would start the scan.

## For a GUI

`ursa_scan_sphere` takes two optional callbacks:

```matlab
result = ursa_scan_sphere(cfg, vna, pos, ...
    ProgressFcn=@(info) disp(info), ...    % info: k, n_points, theta, phi, elapsed_s, remaining_s
    StopFcn=@() app.StopRequested);        % return true to stop. The data so far is kept and saved.
```

The VNA is returned to continuous sweep when the scan ends, even after an error or Ctrl+C.

## Output

`sphere_scan_<timestamp>.mat` in `cfg.out_dir` (the current folder by default):

- `S`: complex S21, `S(theta_idx, phi_idx, freq_idx)`
- `S12`: same layout, only when `cfg.do_s12` is true
- `f`: frequency grid in Hz
- `theta_vals`, `phi_vals`: angles in degrees
- `MEAS`, `THETA_STEP`, `PHI_STEP`, `t_total` (scan time in seconds)

Python: `scipy.io.loadmat` reads the file. The angle arrays are stored as `uint8`
when they hold whole numbers, so cast them with `.astype(float)` before math.

## Notes

- The stage answers `OK` as soon as it gets a command, not when the move ends. The scan
  therefore reads the position (`1ACP?`, `1BCP?`) until it is within `cfg.tol_deg` of the target.
- Changing the VNA sweep after calibration turns the calibration off or interpolates it.
- S12 is only calibrated if the calibration covers it (a full two-port calibration does).
- Phi runs back and forth (start to stop, then stop to start), so it never resets. Data is
  stored by angle index, so the scan order does not change the arrays.
