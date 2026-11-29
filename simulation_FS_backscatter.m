%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Frequency shift backscatter
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear;
close all;

% Module folders: BitProcessing / FrequencyProcessing / TimeProcessing
addpath(fullfile(fileparts(mfilename('fullpath')), 'BitProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'FrequencyProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'TimeProcessing'));

%% Model parameters
% awgn() and the OFDM blocks need the communications package and the frame
% parameters set by IEEE80211ac_GlobalVariables.
if isempty(which('awgn')) || isempty(which('poly2trellis'))
    try
        pkg load communications;
    catch
    end
end

try
    IEEE80211ac_GlobalVariables;
catch
    % poly2trellis is not needed by this script
end

%% Variables
global MCS_TAB
global N_CP N_LTF N_FFT N_DATA N_LTFN N_TAIL

MHz         = 1e6;          % 1MHz
Hz          = 1;

Nsymbol     = 10;
MCSi        = 2;

SNR         = 40;       % AWGN SNR (dB)

%% Transmitter
TxSymbols = randi(MCS_TAB.mod(MCSi), [N_DATA * Nsymbol, 1]) - 1;

% The scrambler is not available in Octave (comm.Scrambler), so the padded
% payload goes straight to the modulator.
[STF, LTF, DLTF] = OFDM_PreambleGenerator(1);
TxModData = qammod(TxSymbols, MCS_TAB.mod(MCSi));
Payload_t = OFDM_Modulator(TxModData);

TxFrame = [STF; LTF; DLTF; Payload_t];

%% Backscatter
Nts = Nsymbol;                % Tag symbol is related to Ambient transmitter

TagBits = randi(2, [Nts, 1]) -1;    % Backscatter only uses BPSK modulation
TagBits = ones(Nts, 1);
TagModData = pskmod(TagBits, 2);

% Reflection STF and LTF (4 symbols)
% Channel estimation training sequence (4 symbols);
TagTrainBits = [zeros(4, 1); zeros(2, 1); 1; 1];
BTF = pskmod(TagTrainBits, 2);

% Backscatter embeds one symbol for each OFDM symbol
TagFrame = kron([BTF; TagModData], ones(N_CP + N_FFT, 1));

%% Direct channel and double-fading channel
RxFrame = awgn(TxFrame, SNR, 'measured');

% Tag shifts the frequency into another channel
IncomingFrame = RxFrame;
RxHybridFrame = awgn(IncomingFrame .* TagFrame, SNR, 'measured');

%% Receiver 1: Ambient receiver
[~, AmbientIndex] = SymbolSync(RxFrame, LTF(2*N_CP +1: end, 1));

if AmbientIndex == N_LTF * 2   % If sync is correct

    RxDLTF = RxFrame(AmbientIndex +1: AmbientIndex + (N_CP + N_FFT) * N_LTFN);
    RxPayload_t = RxFrame(AmbientIndex + (N_CP + N_FFT) * N_LTFN +1: end);

    CSId = OFDM_ChannelEstimator(RxDLTF, 1, 1);

    % Phase tracking is disabled here: the tag flips the pilot signs as well,
    % so the tracker would interpret the tag as a common phase and remove it.
    RxPayload_f = OFDM_Demodulator(RxPayload_t, CSId, false);

    RxSymbols = qamdemod(RxPayload_f, MCS_TAB.mod(MCSi));

end

%% Receiver 2: Backscatter receiver
[~, TagIndex] = SymbolSync(RxHybridFrame, LTF(2*N_CP +1: end, 1));

if TagIndex == N_LTF * 2   % If sync is correct

    HybridDLTF = RxHybridFrame(TagIndex +1: TagIndex + (N_CP + N_FFT) * N_LTFN);
    HybridPayload_t = RxHybridFrame(TagIndex + (N_CP + N_FFT) * N_LTFN +1: end);

    CSIr = OFDM_ChannelEstimator(HybridDLTF, 1, 1);

    HybridPayload_f = OFDM_Demodulator(HybridPayload_t, CSIr, false);

    HybridSymbols = qamdemod(HybridPayload_f, MCS_TAB.mod(MCSi));

end

%% Codebook-based backscatter decoding
% Reference: Zhang, Pengyu, Colleen Josephson, Dinesh Bharadia, and Sachin
% Katti. "Freerider: Backscatter communication using commodity radios." In
% Proceedings of ACM CoNEXT, pp. 389-401. 2017.

if AmbientIndex == N_LTF * 2 && TagIndex == N_LTF * 2
    TagDecodedBits = zeros(Nts, 1);

    % If pilot is available, the frequency shift will be compensated, and
    % the frequency-shift backscatter cannot be decoded
    for its = 1: Nts
        DecodedCodeword = HybridSymbols((its -1) * N_DATA +1: its * N_DATA) ~= RxSymbols((its -1) * N_DATA +1: its * N_DATA);
        sum(DecodedCodeword)

        TagDecodedBits(its) = sum(DecodedCodeword) >= N_DATA/2
    end
end

%% Transmission result
if AmbientIndex == N_LTF * 2

    ambient_error_symbols = RxSymbols(:) ~= TxSymbols(:);

    figure;
    scatter(1: size(ambient_error_symbols), ambient_error_symbols);
    ylim([0, 2]);
    title('Error bits');

else
    clc;
    disp(['*************************************']);
    disp(['    Ambient source time sync error !']);
    disp(['*************************************']);
end

if TagIndex == N_LTF * 2

    tag_error_bits = xor(TagDecodedBits, TagBits);

    figure;
    scatter(1: Nts, tag_error_bits);
    ylim([0, 2]);
    title('Error bits');

else
    clc;
    disp(['*************************************']);
    disp(['    Ambient source time sync error !']);
    disp(['*************************************']);
end
