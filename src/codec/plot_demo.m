% Hình demo mã hóa của codec tích chập cho báo cáo, từ dữ liệu demo_page.py --dump.
% Vào: results/demo/v5b/{ref,nq1,nq2,nq4,nq8,nq16}.wav, idx.csv (hàng = tầng, cột = khung), snr.csv
% Ra:  results/figures/demo_spec.{png,pdf}  phổ gốc và giải mã ở 0,5 / 2 / 8 kbps
%      results/figures/demo_wave.{png,pdf}  dạng sóng cả câu và đoạn phóng to 40 ms
%      results/figures/demo_idx.{png,pdf}   ma trận chỉ số RVQ 16 tầng x khung
% Chạy từ gốc repo: matlab -batch "run('src/codec/plot_demo.m')"
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
d = fullfile(root, 'results', 'demo', 'v5b');
figDir = fullfile(root, 'results', 'figures');
fs = 16000;
x = audioread(fullfile(d, 'ref.wav'));
S = readtable(fullfile(d, 'snr.csv'));
I = readmatrix(fullfile(d, 'idx.csv'));
y = @(nq) audioread(fullfile(d, sprintf('nq%d.wav', nq)));
snr = @(nq) S.snr(S.n_q == nq);

%% 1) Phổ: gốc, 0,5 / 2 / 8 kbps
f = figure('Color', 'w', 'Position', [100 100 1000 560], 'Visible', 'off');
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
sig = {x, y(1), y(4), y(16)};
ttl = {'Gốc (PCM 16 bit, 256 kbps)', ...
       sprintf('n_q = 1, 0,5 kbps (SNR %.1f dB)', snr(1)), ...
       sprintf('n_q = 4, 2 kbps (SNR %.1f dB)', snr(4)), ...
       sprintf('n_q = 16, 8 kbps (SNR %.1f dB)', snr(16))};
for k = 1:4
    nexttile;
    [s, fr, t] = spectrogram(sig{k}, hann(512), 384, 512, fs);
    imagesc(t, fr / 1000, 20 * log10(abs(s) + 1e-6)); axis xy;
    clim([-80 20]); colormap(gca, 'turbo');
    title(strrep(ttl{k}, '.', ','), 'FontWeight', 'normal');
    xlabel('Thời gian (s)'); ylabel('Tần số (kHz)');
end
cb = colorbar; cb.Layout.Tile = 'east'; cb.Label.String = 'dB';
save2(f, figDir, 'demo_spec');

%% 2) Dạng sóng: cả câu + phóng to 40 ms
f = figure('Color', 'w', 'Position', [100 100 1000 500], 'Visible', 'off');
tl = tiledlayout(f, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; t = (0:numel(x) - 1) / fs;
plot(t, x, 'Color', [0.11 0.30 0.85]); hold on; plot(t, x - y(16), 'Color', [0.85 0.25 0.1]);
legend('Gốc', 'Sai số ở 8 kbps (gốc − giải mã)', 'Location', 'northeast'); xlim([0 t(end)]);
xlabel('Thời gian (s)'); ylabel('Biên độ'); grid on;
[~, c] = max(movmean(x .^ 2, 640));           % đoạn 40 ms quanh chỗ năng lượng lớn nhất
r = max(1, c - 320):min(numel(x), c + 319);
nexttile; tz = (r - 1) / fs * 1000;
plot(tz, x(r), 'k', 'LineWidth', 1.6); hold on;
y1 = y(1); y4 = y(4); y16 = y(16);
plot(tz, y1(r), 'Color', [0.93 0.6 0.1], 'LineWidth', 1.1);
plot(tz, y4(r), 'Color', [0.2 0.6 0.3], 'LineWidth', 1.1);
plot(tz, y16(r), '--', 'Color', [0.85 0.1 0.2], 'LineWidth', 1.3);
legend('Gốc', '0,5 kbps', '2 kbps', '8 kbps', 'Location', 'eastoutside');
xlabel('Thời gian (ms)'); ylabel('Biên độ'); grid on; axis tight;
save2(f, figDir, 'demo_wave');

%% 3) Ma trận chỉ số RVQ
f = figure('Color', 'w', 'Position', [100 100 1000 330], 'Visible', 'off');
imagesc((0:size(I, 2) - 1) / 50, 1:size(I, 1), I); colormap(gca, 'parula');
cb = colorbar; cb.Label.String = 'Chỉ số từ mã (0–1023)';
xlabel('Thời gian (s), 50 khung/s'); ylabel('Tầng RVQ m'); yticks([1 2 4 8 16]);
title(strrep(sprintf('%d tầng × %d khung × 10 bit = %d bit cho %.2f s âm thanh (8 kbps)', size(I, 1), size(I, 2), ...
      numel(I) * 10, numel(x) / fs), '.', ','), 'FontWeight', 'normal');
save2(f, figDir, 'demo_idx');
fprintf('Đã ghi demo_spec, demo_wave, demo_idx vào %s\n', figDir);

function save2(f, figDir, name)
exportgraphics(f, fullfile(figDir, [name '.png']), 'Resolution', 200);
exportgraphics(f, fullfile(figDir, [name '.pdf']), 'ContentType', 'vector');
close(f);
end
