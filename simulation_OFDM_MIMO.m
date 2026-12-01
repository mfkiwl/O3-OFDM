%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% MIMO (multiplexer) IEEE 802.11n/ac simulation with an AWGN channel
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
clear; close all;

% Module folders: BitProcessing / FrequencyProcessing / TimeProcessing
addpath(fullfile(fileparts(mfilename('fullpath')), 'BitProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'FrequencyProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'TimeProcessing'));

%% Model parameters
pkg load communications;
IEEE80211ac_GlobalVariables;

%% Variables
global MCS_TAB
global N_CP N_LTF N_FFT N_LTFN N_DATA

MHz         = 1e6;          % 1MHz

Nbits       = 8192;
MCSi        = 4;
Ntxs        = 2;
Nrxs        = Ntxs;

SNR         = 30;           % AWGN SNR (dB)
BW          = 20 * MHz;     % Bandwidth (20 MHz)

Mod = MCS_TAB.mod(MCSi);
kb  = log2(Mod);
Nbps = kb * N_DATA;         % Bits per OFDM symbol

%% Transmitter
TxBits = randi(2, [Nbits, Ntxs]) -1;

Npad = Nbps - mod(Nbits, Nbps);
TxPadBits = [TxBits; zeros(Npad, Ntxs)];

[STF, LTF, DLTF] = OFDM_PreambleGenerator(Ntxs);

% Bit -> integer symbol index -> QAM constellation
TxInts = zeros(size(TxPadBits, 1) / kb, Ntxs);
for itx = 1: Ntxs
    TxInts(:, itx) = bi2de(reshape(TxPadBits(:, itx), kb, []).', 'left-msb');
end
TxModData = qammod(TxInts, Mod);

Payload_t = OFDM_Modulator(TxModData);
TxFrame = [STF; LTF; DLTF; Payload_t];

%% Channel model: Direct channel with AWGN
RxFrame = awgn(TxFrame, SNR, 'measured');

%% Receiver
% The AWGN channel has no per-antenna delay, so one receive chain is enough
% for timing synchronization.  (With CSD preambles, summing the correlation
% of every RX chain would shift the peak.)
[SyncResults, LTF_index] = SymbolSync(RxFrame(:, 1), LTF(2*N_CP +1: end, 1));

if LTF_index == N_LTF * 2   % If sync is correct

    RxDLTF = RxFrame(LTF_index +1: LTF_index + (N_CP + N_FFT) * N_LTFN, :);
    RxPayload_t = RxFrame(LTF_index + (N_CP + N_FFT) * N_LTFN +1: end, :);

    CSI = OFDM_ChannelEstimator(RxDLTF, Ntxs, Nrxs);

    RxModData = OFDM_Demodulator(RxPayload_t, CSI);

    RxPadBits = zeros(size(RxModData, 1) * kb, Ntxs);
    for itx = 1: Ntxs
        RxPadBits(:, itx) = reshape( ...
            de2bi(qamdemod(RxModData(:, itx), Mod), kb, 'left-msb').', [], 1);
    end
    RxBits = RxPadBits(1: end - Npad, :);

end

%% Transmission result
if LTF_index == N_LTF * 2   % If sync is correct

    % BER
    error_bits = xor(RxBits, TxBits);
    BER = sum(error_bits(:)) / (Nbits * Ntxs);

    clc;
    disp(['*********Frame Configuration********']);
    disp(['    MCS: ' num2str(MCSi)]);
    disp(['    TX antennas: ' num2str(Ntxs)]);
    disp(['*********AWGN Channel Model********']);
    disp(['    SNR: ' num2str(SNR) ' dB']);
    disp(['*********Transmission Result*********']);
    disp(['    Packet length: ' num2str(size(RxFrame, 1) / BW * MHz) ' us']);
    if BER == 0
        disp(['    Frame reception successful!']);
    else
        disp(['    Frame reception failed!']);
        disp(['    BER: ' num2str(BER)]);
    end
    disp(['*************************************']);

    % Estimated channel
    figure;
    for itx = 1: Ntxs
    for irx = 1: Nrxs
        subplot(Ntxs, Nrxs, (itx -1) * Nrxs + irx);
        plot(abs(CSI(:, irx, itx)));
        title(['Amp (TX: ' num2str(itx) '; RX: ' num2str(irx) ')']);
    end
    end

    figure;
    for itx = 1: Ntxs
    for irx = 1: Nrxs
        subplot(Ntxs, Nrxs, (itx -1) * Nrxs + irx);
        plot(angle(CSI(:, irx, itx)));
        title(['Phase (TX: ' num2str(itx) '; RX: ' num2str(irx) ')']);
    end
    end

    % Received payload constellations
    for itx = 1: Ntxs
        figure;
        scatter(real(RxModData(:, itx)), imag(RxModData(:, itx)));
        xlim([-4, 4]); ylim([-4, 4]);
        title(['RX payload constellation (TX antenna ' num2str(itx) ')']);
    end

    figure;
    stem(sum(error_bits, 2));
    title('Error bits per symbol (sum over TX)');

else
    clc;

    disp(['*************************************']);
    disp(['Time synchronization error: Index = ' num2str(LTF_index)]);
    disp(['*************************************']);
    figure;
    plot(abs(sum(SyncResults, 2)));
    title('Time synchronization results');
end
