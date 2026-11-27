%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% BFi Encoder
% In BFi (BLE) transmitter, one BFi bit is related to four BLE symbols,
% which is equal to the Wi-Fi symbol duration.
% Symbol 1: 1010; Symbol 0: 0000
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function EncodedBits = BFi_Encoder(UncodedBits)

Nbits = size(UncodedBits, 1);
CodeRate = 4;
CodeWord{1} = [0; 0; 0; 0];
CodeWord{2} = [1; 0; 1; 0];

EncodedBits = zeros(Nbits * CodeRate, 1);
for ib = 1: Nbits
    EncodedBits((ib -1) * CodeRate +1: ib * CodeRate) = CodeWord{UncodedBits(ib) +1};
end
