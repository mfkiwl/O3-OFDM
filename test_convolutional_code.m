%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Convolutional coding / decoding test.
%
% For every code rate of the IEEE 802.11ac MCS table it encodes random bits,
% decodes them again and checks that every bit comes back:
%
%   PASS  every bit was recovered
%   FAIL  at least one bit was wrong (the script then raises an error, so a
%         scripted run also sees a non-zero exit status)
%
% Requires the Octave communications package:
%
%   pkg install -forge communications
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear;
close all;

% Module folders: BitDomain / FrequencyDomain / TimeDomain
addpath(fullfile(fileparts(mfilename('fullpath')), 'BitDomain'), ...
        fullfile(fileparts(mfilename('fullpath')), 'FrequencyDomain'), ...
        fullfile(fileparts(mfilename('fullpath')), 'TimeDomain'));

%% Variables
Ndata = 240;

% The model functions themselves do no package checking; the test does it
% here, once, before anything is called.
NEEDED = {'poly2trellis', 'convenc'};

if any(cellfun(@(f) isempty(which(f)), NEEDED))
    try
        pkg load communications;
    catch
    end
end

missing = NEEDED(cellfun(@(f) isempty(which(f)), NEEDED));
if ~isempty(missing)
    error(['The Octave communications package is required (missing: %s).  ', ...
           'Install it with: pkg install -forge communications'], ...
          strjoin(missing, ', '));
end

global MCS_TAB MCS_MAX N_TAIL

% The model parameters normally come from IEEE80211ac_GlobalVariables.
if isempty(MCS_MAX)
    try
        IEEE80211ac_GlobalVariables;
    catch
    end
end

if isempty(MCS_MAX)
    MCS_MAX      = 10;
    MCS_TAB.rate = [2, 2, 4, 2, 4, 3, 4, 6, 4, 6];
    MCS_TAB.mod  = [2, 4, 4, 16, 16, 64, 64, 64, 256, 256];
    N_TAIL       = 6;
end

% text name of each code rate, indexed by the rate code (2/3/4/6)
RATE_NAMES = {'', '1/2', '2/3', '3/4', '', '5/6'};

%% Encode / decode every code rate
RATES  = unique(MCS_TAB.rate(1: MCS_MAX));
n_pass = 0;

rand('state', 2024);        % fixed seed: a failure can be reproduced

fprintf('\nConvolutional encoder / decoder roundtrip\n');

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
