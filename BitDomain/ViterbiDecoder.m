%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% VITERBIDECODER  IEEE 802.11 convolutional decoder (hard decision).
%
% InputData : Column vector of encoded bits (hard decisions, 0/1)
% CodeRate  : scalar, 2 -> code rate 1/2, 3 -> 2/3, 4 -> 3/4, 6 -> 5/6
% OutputData: Column vector of decoded bits, same length as the encoder input
%
% The trellis comes from poly2trellis() of the OFFICIAL Octave
% communications package.  That package does not implement vitdec() yet
% ("belongs to the communications package ... but has not yet been
% implemented"), so the hard-decision Viterbi search below is done here.
% Punctured positions are treated as erasures.
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
function [OutputData] = ViterbiDecoder(InputData, CodeRate)

    global CONV_TRELLIS

    trellis = CONV_TRELLIS;

    % ---- puncture pattern -------------------------------------------------
    switch CodeRate
        case 2
            punct = [];
        case 3
            punct = [1; 1; 1; 0];
        case 4
            punct = [1; 1; 1; 0; 0; 1];
        case 6
            punct = [1; 1; 1; 0; 0; 1; 1; 0; 0; 1];
        otherwise
            error('ERROR: CodeRate must be 2/3/4/6');
    end

    % ---- depuncture: rebuild the rate-1/2 stream --------------------------
    % Punctured positions are returned as erasures (valid = 0).
    [full, valid, L2] = depuncture(InputData(:), punct);

    nS = trellis.numStates;
    nI = trellis.numInputSymbols;
    nO = trellis.numOutputSymbols;
    nB = round(log2(nO));              % output bits per branch

    N = round(L2 / nB);                % decoded bits
    if N < 1
        OutputData = zeros(0, 1);
        return
    end

    % expected output bits of every (state, input symbol), 1-based states
    outb = zeros(nS, nI, nB);
    for s = 1: nS
        for i = 1: nI
            v = trellis.outputs(s, i);
            for b = 1: nB
                outb(s, i, b) = bitget(v, nB + 1 - b);
            end
        end
    end

    % all transitions of the trellis, grouped by their next state
    ns_all   = trellis.nextStates(:) + 1;      % 1-based next state
    sym_all  = kron((1: nI).', ones(nS, 1));
    pred_all = kron(ones(nI, 1), (1: nS).');

    pm = inf(nS, 1);
    pm(1) = 0;                         % the encoder starts in state 0

    surv_state = zeros(N, nS);
    surv_sym   = zeros(N, nS);

    % ---- Viterbi ----------------------------------------------------------
    for t = 1: N
        % hard branch metric, erasures cost nothing
        cost = zeros(nS, nI);
        for b = 1: nB
            p = (t - 1) * nB + b;
            if valid(p)
                r = full(p);
                for i = 1: nI
                    cost(:, i) = cost(:, i) + (outb(:, i, b) ~= r);
                end
            end
        end

        cand = pm + cost;
        vals = cand(:);                % path metric of every transition

        % for every next state keep the cheapest incoming transition
        [~, ord]  = sort(vals);
        [gu, ia]  = unique(ns_all(ord));

        nm = inf(nS, 1);
        nm(gu) = vals(ord(ia));

        surv_sym(t, gu)   = sym_all(ord(ia)).';
        surv_state(t, gu) = pred_all(ord(ia)).';

        pm = nm;
    end

    % ---- traceback from the most likely final state -----------------------
    [~, s] = min(pm);

    dec = zeros(N, 1);
    for t = N: -1: 1
        dec(t) = surv_sym(t, s) - 1;   % input symbol, 0-based (a bit here)
        s = surv_state(t, s);
    end

    OutputData = dec;

end

%% =======================================================================
% Rebuild the punctured positions of the rate-1/2 stream.  Punctured
% positions are marked as erasures (valid = 0).
%% =======================================================================
function [full, valid, L2] = depuncture(code, punct)

    R = numel(code);

    if isempty(punct)
        full  = code;
        valid = true(R, 1);
        L2    = R;
        return
    end

    L = numel(punct);
    maxlen = 2 * R + 4 * L;

    mask = repmat(punct(:), ceil(maxlen / L), 1);
    mask = mask(1: maxlen);

    kept = find(mask == 1);
    if numel(kept) < R
        error('ERROR: the input is too short for this puncture pattern.');
    end

    % The stream ends at sample L2, whose position may itself be punctured,
    % so round up to the smallest even length that still holds R kept bits.
    L2 = kept(R);
    while mod(L2, 2) ~= 0 || sum(mask(1: L2) == 1) ~= R
        L2 = L2 + 1;
        if L2 > maxlen
            error('ERROR: cannot reconstruct the punctured stream length.');
        end
    end

    full  = zeros(L2, 1);
    full(kept(1: R)) = code;
    valid = (mask(1: L2) == 1);

end
