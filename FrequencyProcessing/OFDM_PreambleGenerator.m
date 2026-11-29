%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Preamble Generation for OFDM. It supports MIMO communication
% Ntxs: The number of transmit chain
% STF: ((N_CP + N_FFT)*2, Ntxs);
% LTF1: ((N_CP + N_FFT)*2, Ntxs);
% LTFn: LTF for MIMO
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function [STF, LTF1, LTFn] = OFDM_PreambleGenerator(Ntxs)

global N_FFT N_TONE N_CP N_LTFN TONE_INDEX VHT_CS LTF_P
global STS LTS

if Ntxs <= 0
    error('Error: Ntx must be 1/2/3/4 !');
elseif Ntxs > 4
    error('Error: Ntx must be 1/2/3/4 !');
end

STF_f = zeros(N_FFT, 1);
LTF_f = zeros(N_FFT, 1);

STF_f(TONE_INDEX) = STS;
LTF_f(TONE_INDEX) = LTS;

STF_t = zeros(N_FFT, Ntxs);
LTF_t = zeros(N_FFT, Ntxs);

LTFn = zeros(N_LTFN * (N_CP + N_FFT), Ntxs);

for itx = 1: Ntxs

    STF_t(:, itx) = 1/sqrt(N_TONE) * N_FFT * ifft(fftshift(STF_f));
    LTF_t(:, itx) = 1/sqrt(N_TONE) * N_FFT * ifft(fftshift(LTF_f));

    % Cyclic shift delay (CSD) blocks
    STF_t(:, itx) = circshift(STF_t(:, itx), VHT_CS{Ntxs}(itx));
    LTF_t(:, itx) = circshift(LTF_t(:, itx), VHT_CS{Ntxs}(itx));

    % Data and extend LTF
    DLTF_t = zeros(N_CP + N_FFT, N_LTFN);
    for iltf = 1: N_LTFN
        DLTF_t(:, iltf) = LTF_P(iltf, itx) * ...
            [LTF_t(end - N_CP +1: end, itx); LTF_t(:, itx)];
    end
    LTFn(:, itx) = reshape(DLTF_t, [], 1);
end

STF = [STF_t(end - 2 * N_CP +1: end, :); STF_t; STF_t];
LTF1 = [LTF_t(end - 2 * N_CP +1: end, :); LTF_t; LTF_t];

