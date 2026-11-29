%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% OFDM-MIMO channel estimation test.
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear;
close all;

addpath(fullfile(fileparts(mfilename('fullpath')), 'BitProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'FrequencyProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'TimeProcessing'));

%% Model parameters
pkg load communications;

IEEE80211ac_GlobalVariables;


%% Variables
global N_FFT N_CP N_LTFN TONE_INDEX

TOL   = 1e-10;
NtxMax = 4;                 % the preamble generator supports 1..4 antennas

rand('state', 2024);        % fixed seed: a failure can be reproduced

%% Channel estimation roundtrip
n_pass = 0;

fprintf('\nChannel estimation roundtrip\n');

for Ntxs = 1: NtxMax

    % ---- true channel: unit-magnitude random MIMO matrix -----------------
    H = exp(2j * pi * rand(Ntxs, Ntxs));

    % ---- received DLTF: every subcarrier of every LTF through H ----------
    [~, ~, DLTF] = OFDM_PreambleGenerator(Ntxs);

    DLTFRX = zeros(size(DLTF));
    for idltf = 1: size(DLTF, 1)
        DLTFRX(idltf, :) = (H * DLTF(idltf, :).').';
    end

    % ---- estimate --------------------------------------------------------
    CSI = OFDM_ChannelEstimator(DLTFRX, Ntxs, Ntxs);

    % ---- compare on the excited subcarriers ------------------------------
    max_err = 0;
    for f = TONE_INDEX(:).'
        max_err = max(max_err, max(max(abs(squeeze(CSI(f, :, :)) - H))));
    end

    if max_err < TOL
        fprintf('  Ntxs = %d : max |CSI - H| = %.1e   PASS\n', Ntxs, max_err);
        n_pass = n_pass + 1;
    else
        fprintf('  Ntxs = %d : max |CSI - H| = %.1e   FAIL\n', Ntxs, max_err);
    end

end

%% Verdict
fprintf('\n');
if n_pass == NtxMax
    fprintf('=== CH EST: PASS (%d/%d) ===\n\n', n_pass, NtxMax);
else
    fprintf('=== CH EST: FAIL (%d/%d) ===\n\n', n_pass, NtxMax);
    error('Channel estimation regression: %d of %d cases failed.', ...
          NtxMax - n_pass, NtxMax);
end
