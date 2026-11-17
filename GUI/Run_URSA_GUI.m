%% Run_URSA_GUI.m
% Starts the URSA antenna measurement GUI. Press Run (F5) on this file, or
% type  app = URSA_Measurement_GUI;  with the GUI folder as Current Folder.
% The GUI adds gui_functions, EMQuest_Plotting and
% ..\MATLAB_Script_Consolidation\functions to the path by itself.

addpath(fileparts(mfilename('fullpath')));
app = URSA_Measurement_GUI;
