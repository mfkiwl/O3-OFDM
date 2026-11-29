%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% BLE modulator with Gaussian frequency shift keying (FSK)
% This function uses minimum shift keying (MSK) MSK to introduce the theory
% Bits: Input bits
% SamplesPerSymbol: Samples in one symbol
% Sensitivity: sensitivity = deviation / fs
% ModData: Modulated data
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function ModData = BLE_Modulator(Bits, SamplesPerSymbol, Sensitivity)

Nbits = size(Bits, 1);

NRZ = Bits * 2 -1;

Samples = reshape(repmat(NRZ, 1, SamplesPerSymbol).', [], 1);

Phase = zeros(Nbits * SamplesPerSymbol, 1);
% Phase(1) == 0, so we start at the 2nd index
for index = 2: Nbits * SamplesPerSymbol
    Phase(index) = Phase(index -1) + Sensitivity * Samples(index -1);
end

ModData = exp(1j * (Phase));
