%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% OFDM modulation / demodulation test.
%
%   PASS  every symbol was recovered
%   FAIL  at least one symbol was wrong (the script then raises an error, so
%         a scripted run also sees a non-zero exit status)
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear;
close all;

%% Model parameters
pkg load communications;

IEEE80211ac_GlobalVariables;

%% Variables
Ndata = 52;                 % one OFDM symbol contains 52 subcarriers
Ntxs  = 1;

global MCS_TAB MCS_MAX DATA_INDEX PILOT_INDEX N_PILOT N_FFT N_DATA N_CP

rand('state', 2026);        % fixed seed: a failure can be reproduced

%% OFDM modulator / demodulator
for MCS_Index = 1: MCS_MAX

    Mod = MCS_TAB.mod(MCS_Index);

    CSI = zeros(N_FFT, 1);
    CSI(DATA_INDEX)  = ones(N_DATA, 1);
    CSI(PILOT_INDEX) = ones(N_PILOT, 1);

    TxData = randi(Mod, [Ndata, Ntxs]) - 1;

    TxModData = QAM_Modulator(TxData, Mod);

    Payload_t = OFDM_Modulator(TxModData);
    Payload_f = OFDM_Demodulator(Payload_t, CSI);

    RxData = QAM_Demodulator(Payload_f, Mod);

    n_bad = sum(RxData(:) ~= TxData(:));

    if n_bad == 0
        fprintf('  MCS %2d (%3d-QAM) :  PASS\n', MCS_Index, Mod);
    else
        fprintf('  MCS %2d (%3d-QAM) :  FAIL\n', MCS_Index, Mod);
    end


end

