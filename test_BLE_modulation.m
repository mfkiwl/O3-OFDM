%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% BLE modulation
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear; close all;

% Module folders: BitDomain / FrequencyDomain / TimeDomain
addpath(fullfile(fileparts(mfilename('fullpath')), 'BitDomain'), ...
        fullfile(fileparts(mfilename('fullpath')), 'FrequencyDomain'), ...
        fullfile(fileparts(mfilename('fullpath')), 'TimeDomain'));

%% Variables
Nbits = 4;
Preamble = repmat([1; 0], 4, 1);    % Preamble for 1Msym/s
SamplesPerBits = 2;
Sensitivity = pi / 2 / SamplesPerBits; % Phase difference between the adjacent samples

%% BLE modulation
TxBits = [Preamble; randi(2, [Nbits, 1])-1];

BLE_Frame = BLE_Modulator(TxBits, SamplesPerBits, Sensitivity);

%% figure;
figure; hold on;
plot(real(BLE_Frame));
plot(imag(BLE_Frame));
ylim([-1.2, 1.2]);
title("I/Q data");

figure;
plot(angle(BLE_Frame));
ylim([-4, 4]);
title("Phase");
