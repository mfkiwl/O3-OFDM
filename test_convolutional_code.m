%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Convolutional coding / decoding test.
%
% Requires the Octave communications package:
%
%   pkg install -forge communications
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear;
close all;

addpath(fullfile(fileparts(mfilename('fullpath')), 'BitProcessing'));

%% Variables
Ndata = 240;

pkg load communications;

global MCS_TAB MCS_MAX N_TAIL

% The model parameters normally come from IEEE80211ac_GlobalVariables.
IEEE80211ac_GlobalVariables;

% text name of each code rate, indexed by the rate code (2/3/4/6)
RATE_NAMES = {'', '1/2', '2/3', '3/4', '', '5/6'};

%% Encode / decode every code rate
RATES  = unique(MCS_TAB.rate(1: MCS_MAX));

rand('state', 2024);        % fixed seed: a failure can be reproduced

n_pass = 0;
for k = 1: numel(RATES)

    CodeRate = RATES(k);

    DataTX = randi([0, 1], [Ndata, 1]);
    DataTX = [DataTX; zeros(N_TAIL, 1)];          % 802.11 tail bits

    EncodedData = IEEE80211ac_ConvolutionalEncoder(DataTX, CodeRate);
    DataRX      = ViterbiDecoder(EncodedData, CodeRate);

    n_bad = sum(DataRX ~= DataTX);

    if n_bad == 0
        fprintf('  rate %-3s : %4d -> %4d bits   PASS\n', ...
                RATE_NAMES{CodeRate}, numel(DataTX), numel(EncodedData));
        n_pass = n_pass + 1;
    else
        fprintf('  rate %-3s : %4d -> %4d bits   FAIL  (%d of %d bits wrong)\n', ...
                RATE_NAMES{CodeRate}, numel(DataTX), numel(EncodedData), ...
                n_bad, numel(DataTX));
    end

end

%% Verdict
fprintf('\n');
if n_pass == numel(RATES)
    fprintf('=== BCC: PASS (%d/%d) ===\n\n', n_pass, numel(RATES));
else
    fprintf('=== BCC: FAIL (%d/%d) ===\n\n', n_pass, numel(RATES));
    error('BCC regression: %d of %d code rates failed the roundtrip.', ...
          numel(RATES) - n_pass, numel(RATES));
end
