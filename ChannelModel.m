%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Time-varying (TV) channel model, IEEE 802.11 TGn indoor profiles A..F.
%
% One object holds the channel parameters, the tap set and ONE realisation
% of the fading (ray directions + initial phases).  Calling gains() on the
% same object always returns the same waveform, so consecutive blocks join
% without a phase jump.
%
%   ch = ChannelModel('D');         % build a model D channel
%   h  = ch.gains(4096);            % [26 x 4096] time-varying impulse response
%   h2 = ch.gains(4096, 4096);      % next block, same realisation
%   PL = ch.pathloss(25);           % path loss at 25 m (shadowing on)
%
% Parameters live in the properties block below; set them on the object
% before calling gains()/pathloss(), e.g.
%
%   ch.shadow = false;              % deterministic path loss
%   ch.Nray   = 64;                 % more rays per tap
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
classdef ChannelModel

    properties

        % --- link parameters ---------------------------------------------

        % Sample rate (Hz).  Must be a multiple of 100 MHz for the 10 ns
        % profile delays to land exactly on integer samples.
        fs = 160e6

        % Sample interval (s)
        Ts

        % Carrier frequency (Hz)
        fc = 2.4e9

        % TX-RX distance (m)
        d = 10

        % Mobile speed (m/s)
        v = 1.4

        % Speed of light (m/s)
        c = 299792458

        % Maximum Doppler shift (Hz), f_D = v*fc/c
        fd

        % --- profile ------------------------------------------------------

        % Channel model letter, 'A'..'F'
        model = 'D'

        % Breakpoint distance of the two-slope path loss (m)
        breakpoint

        % Rician K factor, LINEAR, applied to the first arriving tap only
        K_linear

        % Tap delays of the selected profile (ns, as published)
        delays_ns

        % Relative tap powers of the selected profile (dB)
        powers_dB

        % --- path loss parameters -----------------------------------------

        % Path loss at the reference distance (dB)
        PL0 = 40

        % Reference distance (m)
        d0 = 1

        % Path loss exponents before / after the breakpoint
        n1 = 2.0
        n2 = 3.5

        % Shadow fading on/off and its standard deviation (dB)
        shadow = true
        shadow_sigma = 6

        % Path loss of this link (dB), with shadowing if enabled
        PL

        % --- fading parameters --------------------------------------------

        % Rays per tap (diffuse rays; the LOS ray is always added)
        Nray = 24

        % Direction cosine of the deterministic LOS ray, in [-1, 1]
        los_cos = 0.5

        % Time variation on/off
        doppler = true

        % Random seed, [] = draw a new realisation on every construction
        seed = []

        % --- tap set and realisation --------------------------------------

        % Number of taps and number of distinct integer delay bins
        Ntap
        Nbin

        % Tap delays (samples, integer >= 0)
        m

        % Mean tap power (linear), sum(power) = 10^(-PL/10)
        power

        % Rician K factor of each tap (linear)
        K

        % RMS delay spread (samples)
        sigma_m

        % Direction cosine of each ray, [Ntap x (Nray+1)], column 1 = LOS
        ray_u

        % Initial phase of each ray, [Ntap x (Nray+1)]
        ray_phi

        % First sample index used when gains() is called without one
        Nstart = 0

    endproperties

    methods

        %% =============================================================
        % Constructor
        %% =============================================================
        function H = ChannelModel(model, fs, fc, d, v, Nray)

            if nargin >= 1 && ~isempty(model), H.model = upper(model); end
            if nargin >= 2 && ~isempty(fs),    H.fs    = fs;           end
            if nargin >= 3 && ~isempty(fc),    H.fc    = fc;           end
            if nargin >= 4 && ~isempty(d),     H.d     = d;            end
            if nargin >= 5 && ~isempty(v),     H.v     = v;            end
            if nargin >= 6 && ~isempty(Nray),  H.Nray  = Nray;         end

            H.Ts = 1 / H.fs;
            H.fd = H.v * H.fc / H.c;

            %% ---- random seed ---------------------------------------------
            % rand('state', s) / randn('state', s) are state-setting calls,
            % not assignments: they reset the generator and return nothing.
            if ~isempty(H.seed)
                try
                    rand('state', H.seed);
                    randn('state', H.seed);
                catch
                    warning('ChannelModel: could not set the random seed.');
                end
            end

            %% ---- profile table -------------------------------------------
            % breakpoint is a per-model parameter, as in the standard.
            switch (H.model)
                case 'A'
                    % Flat Rayleigh channel, one tap (sanity / reference)
                    H.delays_ns = 0;
                    H.powers_dB = 0;
                    H.K_linear     = 0;
                    H.breakpoint   = 5;

                case 'B'
                    % Residential
                    H.delays_ns = [0, 10, 20, 30, 40, 20, 30, 40, 50, 60, 70, 80];
                    H.powers_dB = [0, -5.4, -10.8, -16.2, -21.7, ...
                                   -3.2, -6.3, -9.4, -12.5, -15.6, -18.7, -21.8];
                    H.K_linear     = 0;
                    H.breakpoint   = 5;

                case 'C'
                    % Residential / small office
                    H.delays_ns = [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, ...
                                   60, 70, 80, 90, 110, 140, 170, 200];
                    H.powers_dB = [0, -2.1, -4.3, -6.5, -8.6, -10.8, ...
                                   -13.0, -15.2, -17.3, -19.5, ...
                                   -5, -7.2, -9.3, -11.5, -13.7, -15.8, -18, -20.2];
                    H.K_linear     = 0;
                    H.breakpoint   = 5;

                case 'D'
                    % Typical office, K = 3 dB
                    H.delays_ns = [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, ...
                                   110, 140, 170, 200, 240, 290, ...
                                   140, 170, 200, 240, 290, 340, ...
                                   240, 290, 340, 390];
                    H.powers_dB = [0, -0.9, -1.7, -2.6, -3.5, -4.3, -5.2, -6.1, ...
                                   -6.9, -7.8, -9, -11.1, -13.7, -16.3, -19.3, -23.2, ...
                                   -6.6, -9.5, -12.1, -14.7, -21.9, -25.5, ...
                                   -18.8, -23.2, -25.2, -26.7];
                    H.K_linear     = 10^(3 / 10);      % 3 dB
                    H.breakpoint   = 10;

                case 'E'
                    % Large office, K = 6 dB
                    H.delays_ns = [0, 10, 20, 30, 50, 80, 110, 140, 180, 230, ...
                                   280, 330, 380, 430, 490, ...
                                   50, 80, 110, 140, 180, 230, 280, 330, 380, ...
                                   430, 490, 560, ...
                                   180, 230, 280, 330, 380, 430, 490, ...
                                   490, 560, 640, 730];
                    H.powers_dB = [-2.6, -3, -3.5, -3.9, -4.5, -5.6, -6.9, -8.2, ...
                                   -9.8, -11.7, -13.9, -16.1, -18.3, -20.5, -22.9, ...
                                   -1.8, -3.2, -4.5, -5.8, -7.1, -9.9, -10.3, ...
                                   -14.3, -14.7, -18.7, -19.9, -22.4, ...
                                   -7.9, -9.6, -14.2, -13.8, -18.6, -18.1, -22.8, ...
                                   -20.6, -20.5, -20.7, -24.6];
                    H.K_linear     = 10^(6 / 10);      % 6 dB
                    H.breakpoint   = 15;

                case 'F'
                    % Large space, K = 6 dB
                    H.delays_ns = [0, 10, 20, 30, 50, 80, 110, 140, 180, 230, ...
                                   280, 330, 400, 490, 600, ...
                                   50, 80, 110, 140, 180, 230, 280, 330, 400, ...
                                   490, 600, 730, ...
                                   180, 230, 280, 330, 400, 490, 600, ...
                                   400, 490, 600, ...
                                   600, 730, ...
                                   880, 1050];
                    H.powers_dB = [-3.3, -3.6, -3.9, -4.2, -4.6, -5.3, -6.2, -7.1, ...
                                   -8.2, -9.5, -11.0, -12.1, -14.3, -16.7, -19.9, ...
                                   -1.8, -2.8, -3.5, -4.4, -5.3, -7.4, -7.0, ...
                                   -10.3, -10.4, -13.8, -15.7, -19.9, ...
                                   -5.7, -6.7, -10.4, -9.6, -14.1, -12.7, -18.5, ...
                                   -8.8, -13.3, -18.7, ...
                                   -12.9, -14.2, ...
                                   -16.3, -21.2];
                    H.K_linear     = 10^(6 / 10);      % 6 dB
                    H.breakpoint   = 20;

                otherwise
                    error('ChannelModel: channel model must be A/B/C/D/E/F!');
            endswitch

            %% ---- path loss -----------------------------------------------
            H.PL = H.pathloss(H.d);

            %% ---- tap powers ----------------------------------------------
            % relative powers from dB, normalised, then scaled by the loss
            w = 10 .^ (H.powers_dB / 10);
            w = w / sum(w);
            power = w * 10^(-H.PL / 10);     % sum(power) = 10^(-PL/10)

            %% ---- Rician K on the first arriving tap only -----------------
            K = zeros(size(power));
            [~, ilos] = min(H.delays_ns);
            K(ilos)   = H.K_linear;

            %% ---- integer sample delays -----------------------------------
            % The model lives entirely on the sample grid.  The profile
            % delays are published in ns, so they are converted once here.
            m = round(H.delays_ns * 1e-9 * H.fs);
            m(m < 0) = 0;

            %% ---- sort by physical delay ----------------------------------
            [~, order] = sort(H.delays_ns);
            m     = m(order);
            power = power(order);
            K     = K(order);

            %% ---- RMS delay spread (samples) ------------------------------
            pm      = power / sum(power);
            mean_m  = sum(pm .* m);
            sigma_m = sqrt(max(sum(pm .* (m - mean_m) .^ 2), 0));

            %% ---- store the tap set ---------------------------------------
            H.Ntap    = numel(m);
            H.Nbin    = numel(unique(m));
            H.m       = m(:);
            H.power   = power(:);
            H.K       = K(:);
            H.sigma_m = sigma_m;

            %% ---- draw ONE channel realisation ----------------------------
            % Isotropic scattering: the direction cosine u = cos(theta) is
            % drawn from a uniform angle, which gives the Clarke U-shaped
            % Doppler spectrum.  Column 1 is the deterministic LOS ray.
            H.ray_u   = [repmat(H.los_cos, H.Ntap, 1), ...
                         cos(2 * pi * rand(H.Ntap, H.Nray))];
            H.ray_phi = 2 * pi * rand(H.Ntap, H.Nray + 1);

        endfunction

        %% =============================================================
        % Two-slope log-distance path loss with log-normal shadowing
        %
        %   PL = ch.pathloss(d)
        %   [PL, info] = ch.pathloss(d)
        %
        % Set ch.shadow = false for the deterministic curve.
        %% =============================================================
        function [PL_dB, info] = pathloss(H, d)

            if nargin < 2 || isempty(d)
                d = H.d;
            end

            if ~(d > H.d0)
                error('ChannelModel: the distance must exceed d0 = %g m.', H.d0);
            end

            if d <= H.breakpoint
                PL     = H.PL0 + 10 * H.n1 * log10(d / H.d0);
                regime = 'before breakpoint';
            else
                PL     = H.PL0 ...
                       + 10 * H.n1 * log10(H.breakpoint / H.d0) ...
                       + 10 * H.n2 * log10(d / H.breakpoint);
                regime = 'after breakpoint';
            end

            % zero-mean log-normal shadowing, not truncated
            S = 0;
            if H.shadow
                S = H.shadow_sigma * randn();
            end

            PL_dB = PL + S;

            info = struct('PL_deterministic_dB', PL, ...
                          'shadow_dB',           S, ...
                          'regime',              regime, ...
                          'breakpoint_m',        H.breakpoint, ...
                          'distance_m',          d);

        endfunction

        %% =============================================================
        % Time-varying tap gains (sum-of-sinusoids, unified Rician)
        %
        %   h = ch.gains(N)
        %   h = ch.gains(N, nstart)
        %
        %   h : [Ntap, N] complex tap gains
        %
        % The gain of tap l at sample k = nstart+n-1 is
        %
        %   h_l[k] = sqrt(P_l) * [ sqrt(K_l/(K_l+1)) * e^(j*(2*pi*f_D*u_{l,0}*k/fs + phi_{l,0}))
        %                        + 1/sqrt((K_l+1)*Nray) * sum_{i=1}^{Nray}
        %                              e^(j*(2*pi*f_D*u_{l,i}*k/fs + phi_{l,i})) ]
        %
        % Squaring and taking the mean gives E[|h_l|^2] = P_l for every K_l,
        % so K_l = 0 gives Rayleigh, K_l > 0 gives Rician and K_l -> Inf
        % gives the deterministic LOS channel.
        %
        % The realisation is fixed at construction, so this method is a pure
        % function of (object, time): repeated calls agree and consecutive
        % blocks join seamlessly when nstart is advanced.
        %% =============================================================
        function H_out = gains(H, N, nstart)

            if nargin < 2 || isempty(N)
                error('ChannelModel: the number of samples N is required.');
            end
            if nargin < 3 || isempty(nstart)
                nstart = H.Nstart;
            end
            if N < 1
                error('ChannelModel: N must be a positive integer.');
            end

            Nray = size(H.ray_u, 2) - 1;    % diffuse rays, column 1 is LOS

            fd = H.fd;
            if ~H.doppler
                fd = 0;
            end

            % discrete time index (row vector)
            k = nstart + (0: N - 1);

            H_out = zeros(H.Ntap, N);

            for l = 1: H.Ntap

                P = H.power(l);
                K = H.K(l);

                % ray 1 is deterministic, the rest are diffuse
                w = [sqrt(K / (K + 1)), ...
                     sqrt(1 / ((K + 1) * Nray)) * ones(1, Nray)];

                u   = H.ray_u(l, :).';      % direction cosines
                phi = H.ray_phi(l, :).';

                % per-sample phase increment (rad/sample)
                omega = 2 * pi * fd * u / H.fs;

                % (Nray+1) x N, then collapse the ray dimension
                E = exp(1j * (omega * k + repmat(phi, 1, N)));

                H_out(l, :) = sqrt(P) * (w * E);

            endfor

        endfunction

    endmethods

endclassdef
