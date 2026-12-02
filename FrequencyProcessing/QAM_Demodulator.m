%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Demodulator for the ormalized constellation produced by
% QAM_Modulator.
%
% ModData : normalized complex constellation
% Nbpsc     : 2 (BPSK), 4, 16, 64, 256
% Symbols : integer symbol indices in [0, Nbpsc-1]
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function Symbols = QAM_Demodulator(ModData, Nbpsc)

if Nbpsc == 2
    Symbols = pskdemod(ModData, 2);
else
    normalizar = sqrt(2 * (Nbpsc - 1) / 3);
    Symbols  = qamdemod(ModData * normalizar, Nbpsc);
end
