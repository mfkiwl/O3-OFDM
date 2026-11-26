%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Modulation process
% Data: (N_FFT * Nsym) x Ntxs matrix in frequency domain
% Payload_t: column vector
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function Payload_t = OFDM_Modulator(ModDataTX)

global N_CP N_FFT N_DATA
global PILOTS
global PILOT_INDEX DATA_INDEX

Nsym = size(ModDataTX, 1) / N_DATA;
Ntxs = size(ModDataTX, 2);

%% OFDM modulator
Payload_t = zeros((N_CP + N_FFT) * Nsym, Ntxs);
Payload_f_itx = zeros(N_FFT, Nsym);
for itx = 1: Ntxs

    % Pilot insertion
    Payload_f_itx(PILOT_INDEX, :) = repmat(PILOTS{Ntxs}(:, itx), 1, Nsym);

    % Data insertion
    Payload_f_itx(DATA_INDEX, :) = reshape(ModDataTX(:, itx), N_DATA, Nsym);

    % IFFT
    Payload_t_itx = sqrt(N_FFT) * ifft(fftshift(Payload_f_itx, 1), N_FFT, 1);

    % CP addition
    Payload_t(:, itx) = reshape([Payload_t_itx(end-N_CP+1: end, :); Payload_t_itx], [], 1);
end

