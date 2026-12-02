%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% QAM modulator with normalization coefficients.
%
% Symbols : integer symbol indices in [0, Nbpsc-1] (vector or matrix)
%           For BPSK the indices are the bits 0/1.
% Nbpsc     : 2 (BPSK), 4, 16, 64, 256
% ModData : normalized complex constellation
%
% The average constellation power of square M-QAM is
%
%   P_avg = 2 * (Nbpsc - 1) / 3
%
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function ModData = QAM_Modulator(Symbols, Nbpsc)

if Nbpsc == 2
    ModData = pskmod(Symbols, 2);
else
    normalizar = sqrt(2 * (Nbpsc - 1) / 3);
    ModData  = qammod(Symbols, Nbpsc) / normalizar;
end
