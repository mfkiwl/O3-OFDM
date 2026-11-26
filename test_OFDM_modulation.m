%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% OFDM modulation / demodulation test.
%
% For every MCS of the IEEE 802.11ac table it modulates random symbols,
% passes them through the OFDM modulator and demodulator, and checks that
% every symbol comes back:
%
%   PASS  every symbol was recovered
%   FAIL  at least one symbol was wrong (the script then raises an error, so
%         a scripted run also sees a non-zero exit status)
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear;
close all;

% Module folders: BitDomain / FrequencyDomain / TimeDomain
addpath(fullfile(fileparts(mfilename('fullpath')), 'BitDomain'), ...
        fullfile(fileparts(mfilename('fullpath')), 'FrequencyDomain'), ...
        fullfile(fileparts(mfilename('fullpath')), 'TimeDomain'));

%% Model parameters
pkg load communications;

IEEE80211ac_GlobalVariables;

%% Variables
Ndata = 52;                 % one OFDM symbol worth of symbols
Ntxs  = 1;

global MCS_TAB MCS_MAX DATA_INDEX PILOT_INDEX N_PILOT N_FFT N_DATA N_CP

rand('state', 2024);        % fixed seed: a failure can be reproduced

%% OFDM modulator / demodulator roundtrip
n_pass = 0;

fprintf('\nOFDM modulator / demodulator roundtrip\n');

for MCS_Index = 1: MCS_MAX

    Mod = MCS_TAB.mod(MCS_Index);

    CSI = zeros(N_FFT, 1);
    CSI(DATA_INDEX)  = ones(N_DATA, 1);
    CSI(PILOT_INDEX) = ones(N_PILOT, 1);

    TxData = randi(Mod, [Ndata, Ntxs]) - 1;

    if Mod == 2
        TxModData = pskmod(TxData, Mod);
    else
        TxModData = qammod(TxData, Mod);
    end

    Payload_t = OFDM_Modulator(TxModData);
    Payload_f = OFDM_Demodulator(Payload_t, CSI);

    if Mod == 2
        RxData = pskdemod(Payload_f, Mod);
    else
        RxData = qamdemod(Payload_f, Mod);
    end

    n_bad = sum(RxData(:) ~= TxData(:));

    if n_bad == 0
        fprintf('  MCS %2d (%3d-QAM) : %4d symbols   PASS\n', ...
                MCS_Index, Mod, numel(TxData));
        n_pass = n_pass + 1;
    else
        fprintf('  MCS %2d (%3d-QAM) : %4d symbols   FAIL  (%d of %d symbols wrong)\n', ...
                MCS_Index, Mod, numel(TxData), n_bad, numel(TxData));
    end

end

%% Verdict
fprintf('\n');
if n_pass == MCS_MAX
    fprintf('=== OFDM MOD: PASS (%d/%d) ===\n\n', n_pass, MCS_MAX);
else
    fprintf('=== OFDM MOD: FAIL (%d/%d) ===\n\n', n_pass, MCS_MAX);
    error('OFDM modulation regression: %d of %d MCS failed the roundtrip.', ...
          MCS_MAX - n_pass, MCS_MAX);
end
