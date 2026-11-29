%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Received power estimation from CSI for OFDM system
% CSI: N_FFT x Nrxs x Ntxs
% SNR: Ntxs x 1
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function RxPower = OFDM_RxPowerEstimation(CSI)

global PILOT_INDEX N_PILOT

Nrxs = size(CSI, 2);
Ntxs = size(CSI, 3);

RxPower = zeros(Ntxs, 1);

for itx = 1: Ntxs
    for irx = 1: Nrxs
        RxPower = RxPower + CSI(PILOT_INDEX, irx, itx)' * CSI(PILOT_INDEX, irx, itx);
    end
    RxPower(itx) = 10 * log10(RxPower / N_PILOT);
end