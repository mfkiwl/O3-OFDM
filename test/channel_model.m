%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% TEST_TVCH  Test and visualisation of the time-varying channel model.
%
% Six figures are produced:
%
%   Fig.1  Path loss versus distance with log-normal shadowing
%   Fig.2  Power delay profile (PDP) and cumulative power
%   Fig.3  Time-varying tap gains |h_l(k)|
%   Fig.4  Statistical validation: Rayleigh envelope, Doppler PSD,
%          autocorrelation in the sample-lag domain versus Bessel J0
%   Fig.5  Time-varying impulse response at two instants
%   Fig.6  Real-time animation of the tap weights
%
% The channel itself is configured inside TVCH_RUN (parameter block at the
% top of the TVCH_FADING subfunction).  This script only chooses the model
% and the number of points to look at.
%
% At the link rate (100 MHz) one Doppler cycle spans fs/f_D ~ 9e6 samples,
% so adjacent samples are visually identical.  To *see* the fading, the
% script samples the channel every STRIDE samples through the nstart
% argument of TVCH_FADING; that is equivalent to observing it at fs/stride.
%
% See also TVCHCHANNEL.
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

clear; close all; clc;

% Module folders: BitProcessing / FrequencyProcessing / TimeProcessing
addpath(fullfile(fileparts(mfilename('fullpath')), 'BitProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'FrequencyProcessing'), ...
        fullfile(fileparts(mfilename('fullpath')), 'TimeProcessing'));

% Make sure the model files are on the path even when the script is started
% from another directory.
if exist('ChannelModel', 'class') ~= 8
    try
        addpath(fileparts(mfilename('fullpath')));
    catch
    end
end

fprintf('\n');
fprintf('=====================================================\n');
fprintf('        Time-varying (TV) channel model test          \n');
fprintf('=====================================================\n\n');

%% =======================================================================
%% 0. Build the channel
%% =======================================================================
model = 'D';                 % TGn style model D (office)
ch    = ChannelModel(model);    % one object = one channel realisation

fprintf('Channel summary\n');
fprintf('  model             : %s\n', ch.model);
fprintf('  taps              : %d  (%d delay bins)\n', ch.Ntap, ch.Nbin);
fprintf('  sample rate       : %g Hz\n', ch.fs);
fprintf('  max Doppler f_D   : %.2f Hz\n', ch.fd);
fprintf('  coherence length  : %.0f samples\n', 0.423 * ch.fs / ch.fd);
fprintf('  RMS delay spread  : %.2f samples\n', ch.sigma_m);
fprintf('  path loss         : %.2f dB\n', ch.PL);

%% =======================================================================
%% 1. Large scale: path loss and shadow fading
%% =======================================================================
dd = 1.5: 0.5: 150;
bp = ch.breakpoint;

% deterministic curve: switch the shadowing off on the object
ch.shadow = false;
PL_det = zeros(size(dd));
for k = 1: numel(dd)
    PL_det(k) = ch.pathloss(dd(k));
end

% shadowed realisations
ch.shadow = true;
Nmc   = 40;
PL_mc = zeros(numel(dd), Nmc);
for k = 1: numel(dd)
    for m = 1: Nmc
        PL_mc(k, m) = ch.pathloss(dd(k));
    end
end

figure('Name', 'Fig.1  Path loss', 'NumberTitle', 'off');
semilogx(dd, PL_det, 'b-', 'LineWidth', 2); hold on;
semilogx(dd, PL_mc, '-', 'Color', [0.75 0.75 0.75]);
grid on;
xlabel('Distance d (m)');
ylabel('Path loss PL (dB)');
title(sprintf('Path loss, model %s, breakpoint %.0f m', ch.model, bp));
legend('deterministic', 'shadowed realisations', 'Location', 'northwest');

%% =======================================================================
%% 2. Power delay profile
%% =======================================================================
% The tap powers already include the path loss, so the profile is plotted
% relative to its strongest tap (the usual PDP convention).
pdp_rel = 10 * log10(ch.power / max(ch.power));

figure('Name', 'Fig.2  Power delay profile', 'NumberTitle', 'off');

subplot(1, 2, 1);
stem(ch.m, pdp_rel, 'filled');
grid on;
xlabel('Tap delay m (samples)');
ylabel('Relative tap power (dB)');
title(sprintf('%d taps, %d delay bins, model %s', ...
              ch.Ntap, ch.Nbin, ch.model));

subplot(1, 2, 2);
plot(ch.m, cumsum(ch.power) / sum(ch.power), 'o-', 'LineWidth', 1.5);
grid on;
xlabel('Tap delay m (samples)');
ylabel('Cumulative power');
title(sprintf('Cumulative, \\sigma_m = %.2f samples', ch.sigma_m));

%% =======================================================================
%% 3. Time-varying tap gains
%% =======================================================================
% Observe T_obs seconds of fading with Nfade points, i.e. every STRIDE
% samples.  The effective observation rate is fs/stride.
T_obs  = 5;                        % seconds of fading
Nfade  = 1000;                     % points in that window
eff_fs = Nfade / T_obs;            % effective observation rate (Hz)
stride = max(1, round(ch.fs / eff_fs));
eff_fs = ch.fs / stride;           % actual rate after rounding

fprintf('\nTap gains: %d points over %.1f s (one point every %d samples, %.1f Hz)\n', ...
        Nfade, T_obs, stride, eff_fs);

Hc = zeros(ch.Ntap, Nfade);
for k = 1: Nfade
    Hc(:, k) = ch.gains(1, (k - 1) * stride);
end

figure('Name', 'Fig.3  Time-varying tap gains', 'NumberTitle', 'off');
set(gcf, 'Position', [100 100 760 620]);

subplot(2, 1, 1);
plot(1: Nfade, abs(Hc(1, :)), '-', 'LineWidth', 1.0); hold on;
if ch.Ntap > 3
    plot(1: Nfade, abs(Hc(3, :)), '-', 'LineWidth', 1.0);
end
grid on;
xlabel(sprintf('Observation index  (%g Hz)', eff_fs));
ylabel('|h_l|');
title('Tap gain envelopes (tap 1 is the LOS tap)');
legend('tap 1', 'tap 3', 'Location', 'northeast');

subplot(2, 1, 2);
imagesc(1: Nfade, 1: ch.Ntap, 20 * log10(abs(Hc) + 1e-6));
set(gca, 'YDir', 'normal');
colorbar;
xlabel(sprintf('Observation index  (%g Hz)', eff_fs));
ylabel('Tap index');
title('Tap gains (dB)');

%% =======================================================================
%% 4. Statistical validation against theory
%% =======================================================================
% Every tap is an independent Rayleigh/Rician process with the classical
% Clarke Doppler spectrum (isotropic scattering).  Model A is a single
% Rayleigh tap (L = 1, K = 0), which isolates one tap cleanly.
ch_a = ChannelModel('A');

Nstat  = 8192;                     % points
T_stat = 20;                       % seconds (about 220 Doppler cycles)
eff_fs = ch_a.fs / max(1, round(ch_a.fs / (Nstat / T_stat)));
stride = round(ch_a.fs / eff_fs);

h_iso = zeros(Nstat, 1);                 % column: the PSD loop assumes it
for k = 1: Nstat
    h_iso(k) = ch_a.gains(1, (k - 1) * stride);
end
h_iso = h_iso - mean(h_iso);

fprintf('\nStatistics: %d points over %.1f s, effective rate %.2f Hz\n', ...
        Nstat, T_stat, eff_fs);

% ---- 4a. Rayleigh envelope -------------------------------------------
a = abs(h_iso) / sqrt(ch_a.power(1));         % unit mean power

edges = linspace(0, 3, 60);
[nn, cc] = hist(a, edges);
binw  = mean(diff(edges));
pdf_e = nn / (numel(a) * binw);
pdf_t = 2 * cc .* exp(-cc .^ 2);

% ---- 4b. Doppler spectrum --------------------------------------------
% Segment averaging: with a finite number of rays the fading process has a
% line spectrum, and averaging reveals the underlying Clarke shape.
Nseg = 8;
Lseg = floor(Nstat / Nseg);
S    = zeros(Lseg, 1);
for k = 1: Nseg
    seg = h_iso((k - 1) * Lseg + (1: Lseg));
    S   = S + abs(fftshift(fft(seg))) .^ 2;
end
S    = S / Nseg;
fax  = linspace(-eff_fs / 2, eff_fs / 2, Lseg);
S_dB = 10 * log10(S / max(S));

f_ok = abs(fax) < 0.98 * ch_a.fd;
S_th = (1 ./ (pi * ch_a.fd * sqrt(1 - (fax / ch_a.fd) .^ 2))) ...
       * (pi * ch_a.fd / 2);                  % normalised to its peak

% ---- 4c. Autocorrelation in the sample-lag domain --------------------
% For isotropic scattering the discrete autocorrelation is
%   R[l] = J0(Omega_D * l),   Omega_D = 2*pi*f_D/eff_fs
h_a = h_iso / sqrt(mean(abs(h_iso) .^ 2));
L   = round(0.24 * eff_fs);                      % +-0.24 s of lag

R = []; lag_k = [];
try
    if exist('OCTAVE_VERSION', 'builtin') && exist('xcorr', 'file') ~= 2
        pkg load signal;
    end
    [Rc, lags] = xcorr(h_a, L, 'unbiased');
    R     = real(Rc).';
    R     = R / max(R);
    lag_k = lags;
catch
    % dependency free fallback: R[l] is symmetric, mirror the positive lags
    Rp = zeros(1, L + 1);
    for lag = 0: L
        Rp(lag + 1) = mean(h_a(1: end - lag) .* conj(h_a(1 + lag: end)));
    end
    Rp    = real(Rp);
    R     = [fliplr(Rp(2: end)), Rp];
    lag_k = -L: L;
    R     = R / max(R);
end

Omega_D = 2 * pi * ch_a.fd / eff_fs;           % rad per observation
R_t     = besselj(0, Omega_D * lag_k);

figure('Name', 'Fig.4  Statistical validation', 'NumberTitle', 'off');
set(gcf, 'Position', [100 100 1100 340]);

subplot(1, 3, 1);
plot(cc, pdf_e, 'o', cc, pdf_t, 'r-', 'LineWidth', 1.5);
grid on;
xlabel('|h| / \surdP');
ylabel('PDF');
title('Rayleigh envelope');
legend('empirical', 'theory', 'Location', 'northeast');

subplot(1, 3, 2);
plot(fax, S_dB, 'LineWidth', 1.0); hold on;
plot(fax(f_ok), 10 * log10(S_th(f_ok)), 'r--', 'LineWidth', 1.4);
grid on;
xlim([-2.5 * ch_a.fd, 2.5 * ch_a.fd]);
ylim([-60 3]);
xlabel('Doppler f (Hz)');
ylabel('Normalised PSD (dB)');
title(sprintf('Doppler PSD, f_D = %.1f Hz', ch_a.fd));

subplot(1, 3, 3);
plot(lag_k, R, 'o', lag_k, R_t, 'r-', 'LineWidth', 1.4);
grid on;
xlabel('Lag \ell');
ylabel('R[\ell]');
title('Autocorrelation');
legend('measured', 'J_0(\Omega_D \ell)', 'Location', 'northeast');

%% 4d. Ensemble power check --------------------------------------------
% A single realisation is not ergodic over a short window, so average the
% mean tap power over independent realisations instead.
Nens = 300;
acc  = zeros(ch.Ntap, 1);
for k = 1: Nens
    tk = ChannelModel(model);                 % seed [] -> new realisation
    Hk = tk.gains(1);
    acc = acc + abs(Hk) .^ 2 ./ tk.power;  % normalise per realisation
end
acc = acc / Nens;

fprintf('Ensemble power check (%d realisations):\n', Nens);
fprintf('  mean over taps of  E|h|^2 / P_l = %.4f   (1.000 expected)\n', ...
        mean(acc));
fprintf('  max |E|h|^2 / P_l - 1|          = %.4f   (MC noise ~%.2f %%)\n', ...
        max(abs(acc - 1)), 100 / sqrt(Nens));
fprintf('  K = 0 taps : %.4f   K > 0 taps : %.4f\n\n', ...
        mean(acc(ch.K == 0)), mean(acc(ch.K > 0)));

%% =======================================================================
%% 5. The time-varying impulse response
%% =======================================================================
% The model output IS the impulse response: h(l, n) is the gain of the tap
% whose delay is ch.m(l), at instant n.
ch_d = ChannelModel('D');

stride_d = round(ch_d.fs / ch_d.fd);           % one Doppler cycle in samples
h_d      = [ch_d.gains(1, 0), ch_d.gains(1, stride_d)];
k_d      = [0, stride_d];

fprintf('Impulse response snapshots: k = %d and k = %d (one Doppler cycle apart)\n\n', ...
        k_d(1), k_d(2));

figure('Name', 'Fig.5  Time-varying impulse response', 'NumberTitle', 'off');
set(gcf, 'Position', [100 100 820 380]);

ymax = 1.1 * max(abs(h_d(:)));
for j = 1: 2
    subplot(1, 2, j);
    stem(ch_d.m, abs(h_d(:, j)), 'filled', 'MarkerSize', 4);
    grid on;
    xlim([-1, max(ch_d.m) + 2]);
    ylim([0, ymax]);
    xlabel('Tap delay m (samples)');
    ylabel('|h(m, k)|');
    title(sprintf('impulse response at k = %d', k_d(j)));
end

%% 6. Real-time animation
%% =======================================================================
% Each frame jumps ahead by a fixed stride so that the whole animation
% covers about five Doppler cycles.  The gains are still evaluated at fs.
Nanim  = 200;
T_span = 5 / max(ch.fd, eps);                 % five Doppler cycles (s)
stride = max(1, round(ch.fs * T_span / Nanim));

Han = zeros(ch.Ntap, Nanim);
for n = 1: Nanim
    Han(:, n) = ch.gains(1, (n - 1) * stride);
end

amp_max = max(abs(Han(:)));
if amp_max <= 0
    amp_max = 1;
end

figure('Name', 'Fig.6  Real-time tap weights', 'NumberTitle', 'off');

fprintf('Animation: %d frames, %d samples apart, %.2f s of channel.\n', ...
        Nanim, stride, Nanim * stride / ch.fs);
fprintf('Close Fig.6 to return control.\n\n');

for n = 1: Nanim

    h_n = Han(:, n);

    subplot(1, 2, 1);
    stem(ch.m, abs(h_n), 'filled', 'MarkerSize', 4);
    grid on;
    axis([-1, max(ch.m) + 2, 0, 1.15 * amp_max]);
    xlabel('Tap delay m (samples)');
    ylabel('|h_l(n)|');
    title(sprintf('Tap weights, n = %d', n));

    subplot(1, 2, 2);
    plot(1: n, abs(Han(1, 1: n)), 'LineWidth', 1.2); hold on;
    plot(n, abs(Han(1, n)), 'o', 'MarkerSize', 5);
    hold off;
    grid on;
    xlim([1, Nanim]);
    ylim([0, 1.15 * amp_max]);
    xlabel('Frame index');
    ylabel('|h_1|');
    title('Envelope of tap 1');

    drawnow;
    pause(0.02);

end

fprintf('Test finished.\n\n');
