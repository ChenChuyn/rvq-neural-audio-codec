% Hình 7 (hai cột, rộng 7,16 inch): dạng sóng và phổ của câu gốc, 0,5 kbps, 8 kbps.
% Không dùng CSV: src/demo/codec_C32_v5b.mat chứa trọng số và ref.x (2 giây LibriSpeech, chuẩn hóa).
% Nguồn sinh MAT: src/codec/export_matlab.py; suy luận bằng codec_load/codec_encode/codec_decode trong src/demo.
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
demoDir = fullfile(root, 'src', 'demo');
matFile = fullfile(demoDir, 'codec_C32_v5b.mat');
if ~isfile(matFile)
    error('fig7:ThieuTrongSo', ['Thiếu %s (khoảng 63 MB, không nằm trong git).\n' ...
        'Lấy bản xuất của nhóm hoặc, từ gốc repo, chạy:\n' ...
        'python src/codec/export_matlab.py --ckpt runs/C32_v5b/model.pt ' ...
        '--wav <cau_test_16kHz.wav> --out src/demo/codec_C32_v5b.mat\n' ...
        'Cần checkpoint đã huấn luyện; không huấn luyện lại.'], matFile);
end
oldPath = path;
pathCleanup = onCleanup(@() path(oldPath));
addpath(demoDir);
S = load(matFile, 'ref');
assert(isfield(S, 'ref') && isfield(S.ref, 'x'), 'fig7:ThieuTinHieu', ...
    'MAT phải có ref.x; hãy xuất lại bằng src/codec/export_matlab.py với --wav là câu 16 kHz.');
x = double(S.ref.x(:)); fs = 16000;
validateattributes(x, {'double'}, {'vector', 'real', 'finite', 'nonempty'});
assert(numel(x) == 32000, 'fig7:DoDai', ...
    'Hình paper cần ref.x đúng 32000 mẫu (2 giây ở 16 kHz); dùng bản MAT nhóm nộp kèm.');
assert(sum(x.^2) > 0, 'fig7:ImLang', 'ref.x chỉ có số 0; hãy xuất lại với một câu có tiếng nói.');
M = codec_load(matFile);
signals = {x, [], []}; snrDb = [Inf NaN NaN]; stages = [1 16];
for j = 1:2
    tStart = tic;
    idx = codec_encode(M, x, stages(j));
    signals{j + 1} = double(codec_decode(M, idx, numel(x)));
    % Đo trực tiếp, không căn trễ hoặc đổi biên độ riêng cho tín hiệu tái tạo.
    errPower = sum((x - signals{j + 1}).^2);
    snrDb(j + 1) = 10 * log10(sum(x.^2) / errPower);
    fprintf('n_q=%d, %.1f kbps: SNR %.2f dB, suy luận %.2f s.\n', ...
        stages(j), 0.5 * stages(j), snrDb(j + 1), toc(tStart));
end
spectra = cell(1, 3); times = cell(1, 3); freqs = cell(1, 3);
for j = 1:3
    [~, freqs{j}, times{j}, P] = spectrogram(signals{j}, 512, 384, 512, fs);
    spectra{j} = 10 * log10(max(P, realmin('double')));
end
% Dùng chung thang biên độ và dB/Hz để không che suy giảm năng lượng.
peak = max(cellfun(@(y) max(abs(y)), signals));
maxDb = max(cellfun(@(p) max(p, [], 'all'), spectra));
t = (0:numel(x)-1)' / fs;
out = fullfile(root, 'paper', 'figures');
if ~isfolder(out), mkdir(out); end
fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [1 1 7.16 5.55]);
tl = tiledlayout(fig, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
labels = {'Gốc; SNR = ∞', ...
    strrep(sprintf('0,5 kbps; SNR = %.2f dB', snrDb(2)), '.', ','), ...
    strrep(sprintf('8 kbps; SNR = %.2f dB', snrDb(3)), '.', ',')};
colors = [0.2 0.2 0.2; 0 0.40 0.70; 200/255 16/255 46/255];
for j = 1:3
    ax = nexttile(tl);
    plot(ax, t, signals{j}, 'Color', colors(j, :), 'LineWidth', 0.5);
    xlim(ax, [0 numel(x)/fs]); ylim(ax, 1.05 * [-peak peak]);
    xlabel(ax, 'Thời gian (s)'); ylabel(ax, 'Biên độ');
    title(ax, labels{j}); grid(ax, 'on'); box(ax, 'on');
    ax = nexttile(tl);
    imagesc(ax, times{j}, freqs{j}/1000, spectra{j}); axis(ax, 'xy');
    xlim(ax, [0 numel(x)/fs]); ylim(ax, [0 8]); clim(ax, [maxDb - 80 maxDb]);
    xlabel(ax, 'Thời gian (s)'); ylabel(ax, 'Tần số (kHz)');
    title(ax, ['Phổ: ' labels{j}]);
end
colormap(fig, parula(256));
cb = colorbar(ax); cb.Layout.Tile = 'east';
cb.Label.String = 'Mật độ công suất (dB/Hz)'; cb.Label.Interpreter = 'none';
set(cb, 'FontName', 'Arial', 'FontSize', 8);
set(findall(fig, 'Type', 'axes'), 'FontName', 'Arial', 'FontSize', 8, ...
    'TitleFontSizeMultiplier', 1, 'LabelFontSizeMultiplier', 1);
set(findall(fig, 'Type', 'text'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none');
drawnow;
exportgraphics(fig, fullfile(out, 'fig7_demo.pdf'), 'ContentType', 'vector', ...
    'Units', 'inches', 'Width', 7.16, 'Height', 5.55, 'Padding', 'figure', 'BackgroundColor', 'white');
exportgraphics(fig, fullfile(out, 'fig7_demo.png'), 'Resolution', 300, ...
    'Units', 'inches', 'Width', 7.16, 'Height', 5.55, 'Padding', 'figure', 'BackgroundColor', 'white');
close(fig);
clear pathCleanup
