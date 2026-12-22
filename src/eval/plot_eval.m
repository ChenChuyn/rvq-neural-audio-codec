% C4. Hình ViSQOL và SNR theo bitrate (thang log) cho mọi baseline + codec tích chập, và bảng tổng hợp.
% Vào: results/eval_baselines_mean.csv, results/eval_codec_mean.csv (eval_baselines.m), results/ablation.csv
% Ra:  results/figures/eval_visqol_kbps.{png,pdf}, results/figures/eval_snr_kbps.{png,pdf},
%      results/figures/ablation.{png,pdf}, results/eval_summary.csv, results/eval_kbps_for_visqol.csv
% Chạy từ gốc repo: matlab -batch "run('src/eval/plot_eval.m')"
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
resultsDir = fullfile(root, 'results');
figDir = fullfile(resultsDir, 'figures');
if ~isfolder(figDir), mkdir(figDir); end
B = readtable(fullfile(resultsDir, 'eval_baselines_mean.csv'), TextType="string");
Cc = readtable(fullfile(resultsDir, 'eval_codec_mean.csv'), TextType="string");
Cc = Cc(Cc.n_q > 0, :);                              % bỏ n_q = 0 (không có bitrate)

% Gộp thành một bảng: method, kbps, snr, segsnr, visqol (trung bình) + độ lệch chuẩn.
S = [B(:, ["method" "kbps" "mean_snr" "std_snr" "mean_segsnr" "mean_visqol" "std_visqol"]);
     Cc(:, ["method" "kbps" "mean_snr" "std_snr" "mean_segsnr" "mean_visqol" "std_visqol"])];
S.method(startsWith(S.method, "C")) = "Codec tích chập " + S.method(startsWith(S.method, "C"));
S = sortrows(S, ["method" "kbps"]);
writetable(S, fullfile(resultsDir, 'eval_summary.csv'));

% Bitrate nhỏ nhất để đạt ViSQOL trung bình >= ngưỡng (NaN: không đạt trong dải đã đo).
methods = unique(S.method, 'stable');
thr = [2.5 3.0 3.5 4.0 4.5];
K = nan(numel(methods), numel(thr));
for i = 1:numel(methods)
    Si = S(S.method == methods(i), :);
    for j = 1:numel(thr)
        k = Si.kbps(Si.mean_visqol >= thr(j));
        if ~isempty(k), K(i, j) = min(k); end
    end
end
Tk = array2table(K, VariableNames=compose("kbps_visqol_%.1f", thr));
Tk = addvars(Tk, methods, Before=1, NewVariableNames="method");
writetable(Tk, fullfile(resultsDir, 'eval_kbps_for_visqol.csv'));
disp(Tk);

% Kiểu vẽ cho từng phương pháp.
style = containers.Map( ...
    {'PCM', 'mu-law', 'ADPCM', 'RVQ', 'Codec tích chập C16', 'Codec tích chập C32', 'Codec tích chập C64'}, ...
    {{'-o', [0 0.447 0.741]}, {'p', [0.494 0.184 0.556]}, {'-s', [0.466 0.674 0.188]}, ...
     {'-d', [0.929 0.694 0.125]}, {'-^', [0.85 0.325 0.098]}, {'-v', [0.784 0.063 0.18]}, ...
     {'-x', [0.4 0.4 0.4]}});
style('Codec tích chập C16_v3a') = {'-o', [0.85 0.1 0.45]};   % codec tích chập sau khi sửa huấn luyện (v3)
style('Codec tích chập C16_v4') = {'-s', [0.55 0.0 0.55]};   % v3a train tiếp tới 30k bước
style('Codec tích chập C32_v4') = {'-d', [0.2 0.3 0.8]};      % C32 hai giai đoạn, 20k bước
style('Codec tích chập C32_v5b') = {'-p', [0.0 0.5 0.3]};     % C32_v4 train tiếp trên đủ dữ liệu tới 40k bước
plotMetric(S, methods, style, 'mean_visqol', 'ViSQOL MOS-LQO (chế độ thoại)', [1 5], figDir, 'eval_visqol_kbps');
plotMetric(S, methods, style, 'mean_snr', 'SNR (dB)', [], figDir, 'eval_snr_kbps');

% Hình ablation: SNR test theo n_q cho từng giá trị tham số.
A = readtable(fullfile(resultsDir, 'ablation.csv'), TextType="string");
f = figure('Color', 'w', 'Position', [100 100 900 360], 'Visible', 'off');
tl = tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
params = ["D" "deadThreshold"];
titles = ["(a) Số chiều latent D", "(b) Ngưỡng hồi sinh mã chết"];
for p = 1:2
    nexttile; hold on;
    Ap = A(A.param == params(p), :);
    vals = unique(Ap.value);
    for v = vals.'
        r = Ap(Ap.value == v, :);
        plot(r.n_q, r.snr, '-o', 'LineWidth', 1.4, 'MarkerSize', 4, 'DisplayName', sprintf('%s = %g', params(p), v));
    end
    xlabel('Số tầng n_q'); ylabel('SNR test (dB)'); title(titles(p)); legend(Location='southeast');
    grid on; box on;
end
title(tl, 'Ablation codec MLP thu nhỏ (3 epoch)');
save2(f, figDir, 'ablation');
fprintf('Đã ghi hình vào %s\n', figDir);

function plotMetric(S, methods, style, col, ylab, ylims, figDir, name)
f = figure('Color', 'w', 'Position', [100 100 760 440], 'Visible', 'off');
ax = axes(f); hold(ax, 'on');
for i = 1:numel(methods)
    Si = S(S.method == methods(i), :);
    st = style(char(methods(i)));
    plot(ax, Si.kbps, Si.(col), st{1}, 'Color', st{2}, 'LineWidth', 1.4, 'MarkerSize', 6, ...
        'MarkerFaceColor', st{2}, 'DisplayName', methods(i));
end
set(ax, 'XScale', 'log');
xticks(ax, [0.5 1 2 4 8 16 32 64 128 256]);
xlim(ax, [0.4 300]);
if ~isempty(ylims), ylim(ax, ylims); end
xlabel(ax, 'Bitrate (kbps, thang log)'); ylabel(ax, ylab);
legend(ax, Location='eastoutside', Interpreter='none'); grid(ax, 'on'); box(ax, 'on');
title(ax, 'Trung bình trên các câu LibriSpeech test-clean');
save2(f, figDir, name);
end

function save2(f, d, name)
exportgraphics(f, fullfile(d, [name '.png']), 'Resolution', 200, 'BackgroundColor', 'white');
exportgraphics(f, fullfile(d, [name '.pdf']), 'ContentType', 'vector', 'BackgroundColor', 'white');
close(f);
end
