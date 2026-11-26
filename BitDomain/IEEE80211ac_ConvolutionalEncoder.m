%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% IEEE 802.11 convolutional encoder.
%
% InputData : Column vector of unencoded bits (0/1)
% CodeRate  : scalar, 2 -> code rate 1/2, 3 -> 2/3, 4 -> 3/4, 6 -> 5/6
% OutputData: Column vector of encoded bits
%
% The mother code is the rate-1/2, K = 7 code of IEEE 802.11 (g0 = 133 octal,
% g1 = 171 octal); the higher rates are puncture_patternured versions of it.
%
% This version uses the OFFICIAL Octave communications package for the
% trellis and the rate-1/2 mother code (poly2trellis / convenc).  Install it
% once with
%
%   pkg install -forge communications
%
% The puncture_pattern input of convenc is not implemented in the Octave package yet
% ("ignoring puncture_pattern, puncture_patternuring is not yet implemented"), so the puncture_patternuring
% itself - a plain bit selection - is done here.
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function [OutputData] = IEEE80211ac_ConvolutionalEncoder(InputData, CodeRate)

    global CONV_TRELLIS

    % rate-1/2 mother code, computed by the official convenc
    CodeData = convenc(InputData(:), CONV_TRELLIS);

    % puncture_patternuring (the Octave convenc does not support its puncture_pattern argument)
    switch CodeRate
        case 2
            puncture_pattern = [];
        case 3
            puncture_pattern = [1; 1; 1; 0];
        case 4
            puncture_pattern = [1; 1; 1; 0; 0; 1];
        case 6
            puncture_pattern = [1; 1; 1; 0; 0; 1; 1; 0; 0; 1];
        otherwise
            error('ERROR: CodeRate must be 2/3/4/6');
    end

    if isempty(puncture_pattern)
        OutputData = CodeData;
    else
        mask = repmat(puncture_pattern(:), ceil(numel(CodeData) / numel(puncture_pattern)), 1);
        OutputData = CodeData(mask(1: numel(CodeData)) == 1);
    end

end

