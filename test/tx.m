%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Transmitter energy test.
%
% Builds TxFrame for every MCS using a single transmit antenna and checks
% the energy of every OFDM symbol.
%
% Tsym = N_CP + N_FFT = 80 samples.
% The total symbol energy is
%
%   Power = sum(|x[n]|^2)  / Tsym, n = 0 .. Tsym-1
%
% Why the normalized energy is not always 1
% -----------------------------------------
%
%   STF : only 12 of the N_TONE = 56 subcarriers are non-zero
%         -> 12 / 56 = 0.2142857
%   LTF : all 56 subcarriers are non-zero
%   DLTF: copies of LTF
%         -> 56 / 56 = 1.0
%   Data: N_DATA + N_PILOT = 52 + 4 = 56 active subcarriers out of N_FFT = 64
%         -> 56 / 64 = 0.875
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear;
close all;

%% Model parameters
pkg load communications;

IEEE80211ac_GlobalVariables;

%% Variables
global MCS_TAB MCS_MAX N_CP N_FFT N_DATA N_PILOT N_TONE STS LTS

NsymPayload = 200;              % payload symbols, to average random QAM power
Tsym        = N_CP + N_FFT;     % 80 samples, CP included
TOL         = 2e-3;             % LTF/DLTF tolerance (CP sample power varies)
PAYLOAD_TOL = 3e-2;             % payload mean tolerance (random QAM)

STF_EXPECTED      = nnz(STS) / N_TONE;
PREAMBLE_EXPECTED = sum(abs(LTS) .^ 2) / N_TONE;
PAYLOAD_EXPECTED  = (N_DATA + N_PILOT) / N_FFT;

rand('state', 2026);            % fixed seed: a failure can be reproduced

%% TxFrame energy
n_pass = 0;

fprintf('\nTxFrame energy / Tsym (Tsym = %d samples, CP included)\n', Tsym);
fprintf('  expected: STF = %.7f, LTF/DLTF = %.7f, payload = %.7f\n', ...
        STF_EXPECTED, PREAMBLE_EXPECTED, PAYLOAD_EXPECTED);

for MCSi = 1: MCS_MAX

    Mod = MCS_TAB.mod(MCSi);
    TxSymbols = randi(Mod, [N_DATA * NsymPayload, 1]) - 1;

    TxModData = QAM_Modulator(TxSymbols, Mod);

    [STF, LTF, DLTF] = OFDM_PreambleGenerator(1);
    TxFrame = [STF; LTF; DLTF; OFDM_Modulator(TxModData)];


    % Total energy of every OFDM symbol, including CP, normalized by Tsym
    Nsym = size(TxFrame, 1) / Tsym;
    TxFrame_reshape = reshape(TxFrame, Tsym, Nsym);
    Power    = sum(abs(TxFrame_reshape) .^ 2, 1).' / Tsym;

    % Preamble layout: STF(2) + LTF(2) + DLTF(4), then payload
    stf_err      = max(abs(Power(1: 2) - STF_EXPECTED));
    preamble_err = max(abs(Power(3: 8) - PREAMBLE_EXPECTED));
    payload_mean = mean(Power(9: end));
    payload_err  = abs(payload_mean - PAYLOAD_EXPECTED);

    if stf_err < TOL && preamble_err < TOL && payload_err < PAYLOAD_TOL
        fprintf(['  MCS %2d : STF=%.4f LTF/DLTF=%.4f ' ...
                 'payload_mean=%.4f   PASS\n'], ...
                MCSi, Power(1), Power(3), payload_mean);
        n_pass = n_pass + 1;
    else
        fprintf(['  MCS %2d : STF=%.4f LTF/DLTF=%.4f ' ...
                 'payload_mean=%.4f   FAIL  (err %.1e / %.1e / %.1e)\n'], ...
                MCSi, Power(1), Power(3), payload_mean, ...
                stf_err, preamble_err, payload_err);
    end

end

%% Verdict
fprintf('\n');
if n_pass == MCS_MAX
    fprintf('=== TX: PASS (%d/%d) ===\n\n', n_pass, MCS_MAX);
else
    fprintf('=== TX: FAIL (%d/%d) ===\n\n', n_pass, MCS_MAX);
    error('TX energy regression: %d of %d cases failed.', ...
          MCS_MAX - n_pass, MCS_MAX);
end
