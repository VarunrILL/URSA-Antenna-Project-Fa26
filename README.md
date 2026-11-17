# URSA Antenna Measurement GUI (MATLAB)

A MATLAB app for antenna radiation-pattern measurements, meant to replace EMQuest.
It connects to the Keysight VNA, the EMCenter AUT positioner and (optionally) the old
sensing-horn controller. It runs dual-polarization sphere scans with a live view, applies
gain-substitution calibration, and plots and exports the results. It can also load EMQuest
`TableData.csv` exports, so you can compare the two.

Requires MATLAB R2021a or newer with the Instrument Control Toolbox (`visadev`) and Keysight IO Libraries (VISA).

## Folder layout

```
URSA-Antenna-Project-Fa26\
├── GUI\
│   ├── URSA_Measurement_GUI.m      <- the app (class file)
│   ├── Run_URSA_GUI.m              <- press Run on this to start
│   ├── README_GUI.md
│   ├── gui_functions\
│   │   ├── gui_make_dataset.m          dataset struct used everywhere
│   │   ├── gui_dataset_from_scan.m     scan result + calibration -> dataset
│   │   ├── gui_dataset_from_emquest.m  EMQuest TableData.csv -> dataset
│   │   ├── gui_calibration_factor.m    gain substitution, per frequency
│   │   ├── gui_total_dataset.m         theta-pol + phi-pol -> total gain
│   │   ├── gui_plot_pattern.m          all Results-tab plots
│   │   ├── gui_export_dataset.m        .mat / .csv export
│   │   ├── gui_export_fields.m         E_theta/E_phi/E_x/E_y (PreProcess_Results format)
│   │   ├── horn_connect.m              old sensing-horn controller
│   │   ├── horn_get_angle.m
│   │   └── horn_set_polarization.m
│   └── EMQuest_Plotting\
│       ├── readEMQuestPattern.m
│       ├── readEMQuestResponse.m
│       └── Plot_EMQuest_Patterns.m
└── MATLAB_Script_Consolidation\
    ├── New_OAM_Chamber_Measurements.m
    ├── tested\URSA_test4.m
    └── functions\
        ├── ursa_scan_sphere.m      <- updated version adds PointFcn (live view)
        └── ursa_config.m, ursa_connect.m, ursa_disconnect.m, ursa_move_axis.m, ...
```

The GUI finds `..\MATLAB_Script_Consolidation\functions` relative to its own folder, so keep the two folders side by side.

## Start

Open `GUI\Run_URSA_GUI.m` in MATLAB and press **Run**.

## Tabs

1. **Instruments**: VISA addresses, Connect/Disconnect, the VNA calibration state, manual theta/phi moves, STOP, VNA sweep read/apply, and Test sweep. The sensing-horn panel is optional.
2. **Measurement Setup**: AUT name, operator, comments, output folder, theta/phi ranges, motion settings, polarizations and how they are switched (manual prompt, automatic horn, or none). Save/Load setup works like an EMQuest `.prm` file.
3. **Calibration**: gain substitution, `G(dBi) = |S21_AUT| - |S21_ref| + G_ref`. The reference is measured here with the standard gain horn, loaded from a saved `.mat` or an EMQuest `.rsp`, or entered as a constant. The horn gain is a constant or a table.
4. **Run & Monitor**: Start, "Stop after current point", E-STOP, a progress bar with time left, a live |S21| map and the current phi cut.
5. **Results & Export**: load GUI `.mat`, raw `sphere_scan_*.mat` or EMQuest CSV files. Plots: elevation cut, azimuth cut, gain map, phase map, 3D, peak gain vs frequency, and OAM spectrum. Optional total (θ+φ), polar/rectangular axes, normalization, and a pop-out figure. Export `.mat`, `.csv`, Eθ/Eφ fields and images.

## What a measurement saves

Each Start creates `<output folder>\<AUT>_<timestamp>\` containing:

- `setup.mat`: every GUI setting, including the calibration
- `measurement_log.txt`
- `sphere_scan_<time>.mat`: raw S21 from `ursa_scan_sphere`, with checkpoints during the scan
- `<AUT>_ThetaPol_<timestamp>.mat` and `<AUT>_PhiPol_<timestamp>.mat`: the variable `DS` (calibrated field `E`, raw `S21`, angles, frequencies, calibration, metadata)

## First run (no hardware needed)

1. Start the GUI.
2. Results tab → **Load EMQuest CSV** → select both 22 September Transient Slot `TableData.csv` files.
3. Try every plot type. Peak gains should match `Plot_EMQuest_Patterns.m`.

## Hardware bring-up order (with Gabriel)

1. Instruments tab → **List VISA instruments** → **Connect**. The VNA calibration line should say **ON**.
2. **Test sweep**.
3. **Read position**, then a small **Move phi**. Check that **STOP motion** works.
4. Run a tiny scan with polarization mode "None": for example theta 0:10:20 and phi 0:10:30. Then try "Stop after current point".
5. Calibration tab → **Measure reference now** with the standard gain horn.
6. Sensing horn (optional): **Connect horn**, **Read horn angle**, then **Go to Theta-pol** and **Go to Phi-pol**, watching the hardware.

## Status of each part

| Part | Status |
|---|---|
| VNA connect/sweep, EMCenter moves (`ursa_*` functions) | Tested by the consolidation team (see `URSA_test4.m`) |
| Position polling (`1ACP?`) | Marked unverified in `URSA_test4.m`. If it fails, use wait mode "delay" |
| GUI, calibration, plots, export | Written for this project, not yet run on the lab PC |
| Sensing-horn commands | Taken from `rangemeasure.py`. **Unverified**: confirm the address, which angle gives Theta-pol vs Phi-pol, and the CW direction |
| EMQuest `.rsp` reader | Format worked out from one file. Compare with the EMQuest display |

## Live view

The live map needs the updated `ursa_scan_sphere.m`, which adds an optional `PointFcn` callback. The change is backward compatible, so `URSA_run.m` and existing calls work unchanged. With the old file, the GUI still measures and saves, but the live map stays empty.
