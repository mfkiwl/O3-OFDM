%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% BER vs SNR curve with AWGN channel
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear;
close all;

% Module folders: BitProcessing / FrequencyProcessing / TimeProcessing
addpath(fullfile(fileparts(mfilename('fullpath')), 'BitProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'FrequencyProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'TimeProcessing'));

%% Model parameters
% The OFDM blocks read their constants from the globals set by
% IEEE80211ac_GlobalVariables, which needs the communications package.
if isempty(which('qammod')) || isempty(which('poly2trellis'))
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
global MCS_TAB MCS_MAX
global N_CP N_LTF N_FFT N_LTFN N_TAIL
global MIN_BITS

MHz         = 1e6;          % 1MHz
Hz          = 1;

Nbits       = 1024;

SNR_TAB = 1: 3: 30;
BW = 20 * MHz;

BER = zeros(length(SNR_TAB), MCS_MAX);

%% Scrambler
% The IEEE 802.11 scrambler is not available in Octave (there is no
% comm.Scrambler / comm.Descrambler), so it is left out of the chain: the
% padded payload goes straight to the convolutional encoder and the Viterbi
% output goes straight to the bit comparison.  Both sides drop the same
% block, so the BER measurement is unchanged.

%% Transmisstion
snr_i = 0;
for SNR = SNR_TAB
snr_i = snr_i + 1;
for MCSi = 1: MCS_MAX
    Mod = MCS_TAB.mod(MCSi);
    Rate = MCS_TAB.rate(MCSi);

    % Transmitter
    BitsTX = randi(2, [Nbits, 1]) -1;

    Npad = MIN_BITS - mod(size(BitsTX, 1) + N_TAIL, MIN_BITS);
    PadedBitsTX = [BitsTX; zeros(Npad + N_TAIL, 1)];

    EncodedBits = IEEE80211ac_ConvolutionalEncoder(PadedBitsTX, Rate);

    % Bit -> symbol.  Octave's qammod takes integers (M >= 4 only) and does
    % not normalise, so the unit-average-power scaling of the MATLAB original
    % is applied here; otherwise the payload would be far stronger than the
    % preamble and the correlation-based synchroniser would fail.
    if Mod == 2
        ModDataTX = pskmod(EncodedBits, Mod);
        QamScale  = 1;
    else
        kb = log2(Mod);
        QamRef   = qammod((0: Mod - 1).', Mod);
        QamScale = sqrt(mean(abs(QamRef) .^ 2));
        ModDataTX = qammod(bi2de(reshape(EncodedBits, kb, []).', 'left-msb'), Mod) / QamScale;
    end

    Payload_t = OFDM_Modulator(ModDataTX);

    [STF, LTF, DLTF] = OFDM_PreambleGenerator(1);

    FrameTX = [STF; LTF; DLTF; Payload_t];

    % Channel model: awgn channel
    FrameRX = awgn(FrameTX, SNR, 'measured');

    % Receiver
    [sync_results, LTF_index] = SymbolSync(FrameRX, LTF(2*N_CP +1: end, 1));

    if LTF_index == N_LTF * 2   % If sync is correct

        LTF_RX = FrameRX(LTF_index - N_LTF +1: LTF_index);
        DLTF_RX = FrameRX(LTF_index +1: LTF_index + (N_CP + N_FFT) * N_LTFN);
        Payload_RX_t = FrameRX(LTF_index + (N_CP + N_FFT) * N_LTFN +1: end);

        CSI = OFDM_ChannelEstimator(DLTF_RX, 1, 1);

        Payload_RX_f = OFDM_Demodulator(Payload_RX_t, CSI);

        % Symbol -> bit (undo the unit-average-power scaling first)
        if Mod == 2
            DecodedBits = pskdemod(Payload_RX_f, Mod);
        else
            kb = log2(Mod);
            DecodedBits = reshape(de2bi(qamdemod(Payload_RX_f * QamScale, Mod), ...
                                        kb, 'left-msb').', [], 1);
        end

        DecodedBits = ViterbiDecoder(DecodedBits, Rate);

        % The scrambler is left out, so the decoded bits go straight through
        BitsRX = DecodedBits(1: end - N_TAIL - Npad);

        % Transmission result
        error_bits = xor(BitsRX, BitsTX);
        BER(snr_i, MCSi) = sum(error_bits) / Nbits;

        clc;
        disp(['*********Frame Configuration********']);
        disp(['    MCS: ' num2str(MCSi)]);
        disp(['*********AWGN Channel Model********']);
        disp(['    SNR: ' num2str(SNR) ' dB']);
        disp(['*********Transmission Result*********']);
        disp(['    Packet length: ' num2str(length(FrameRX) / BW) ' us']);
        disp(['    Time synchronization successful!']);
        disp(['    BER: ' num2str(BER(snr_i, MCSi))]);

    else
        BER(snr_i, MCSi) = 1;
        clc;
        disp(['*************************************']);
        disp(['    Time synchronization error !']);
    end
    disp(['*************************************']);

end % End of MCS
end % End of SNR

figure;
plot(SNR_TAB, BER);
xlabel('SNR'); ylabel('BER');
title('BER at different SNRs');
