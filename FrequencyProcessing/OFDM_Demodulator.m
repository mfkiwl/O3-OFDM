%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Demodulation process
% Payload_t: (N_FFT * Nsym) x Ntxs matrix in time domain
% CSI: Estimated CSI
% enable_phase_tracking: optional flag (default true).
% RxAmbientData: Demodulated data for ambient source
% TrackPhase: Phase caused by CFO
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function [RxAmbientData, TrackPhase] = OFDM_Demodulator(Payload_t, CSI, enable_phase_tracking)

global N_CP N_FFT N_DATA PILOT_INDEX
global TONE_INDEX DATA_INDEX
global PILOTS

if nargin < 3 || isempty(enable_phase_tracking)
    enable_phase_tracking = true;
end

Nsym = size(Payload_t, 1) / (N_CP + N_FFT);
Nrxs = size(CSI, 2);
Ntxs = size(CSI, 3);

%% Reshape
RxPayload = zeros(N_FFT, Nsym, Nrxs);
for irx = 1: Nrxs
for isym = 1: Nsym
    RxPayload(:, isym, irx) = ...
        Payload_t((isym -1) * (N_CP + N_FFT) + N_CP +1: isym * (N_CP + N_FFT), irx);
    RxPayload(:, isym, irx) = ...
        fftshift(1 / sqrt(N_FFT) * fft(RxPayload(:, isym, irx)));
end
end

%% Channel Equalization
EqualizedData = zeros(N_FFT, Nsym, Ntxs);
for fft_index = TONE_INDEX
for isym  = 1: Nsym
    EqualizedData(fft_index, isym, :) = reshape( ...
        reshape(CSI(fft_index, :, :), Nrxs, Ntxs) \ ...
        reshape(RxPayload(fft_index, isym, :), Nrxs, 1), ...
        1, 1, Ntxs);
end
end

%% Phase Tracking with Pilot
% Pilot is required for Rician channel
TrackPhase = zeros(Nsym, Ntxs);
if enable_phase_tracking
    EqualizedPilot = EqualizedData(PILOT_INDEX, :, :);
    for itx = 1: Ntxs
    for isym = 1: Nsym
        TrackPhase(isym, itx) = mean(angle(EqualizedPilot(:, isym, itx) ./ PILOTS{Ntxs}(:, itx)));
        EqualizedData(:, isym, itx) = EqualizedData(:, isym, itx) * exp(-1j * TrackPhase(isym, itx));
    end
    end
end

%% Reshape
RxAmbientData = zeros(N_DATA * Nsym, Ntxs);
for itx = 1: Ntxs
    RxAmbientData(:, itx) = reshape(EqualizedData(DATA_INDEX, :, itx), N_DATA * Nsym, 1);
end
