% Hình 5 (một cột, rộng 3,5 inch): SNR và SI-SNR theo số tầng sau khi sửa huấn luyện.
% CSV: results/snqr_v4_c16.csv, snqr_v5_100k.csv (chỉ 17 dòng đầu: C32_v4), snqr_v5b.csv.
% Nguồn: src/codec/eval_snqr.py (ghi snqr.csv rồi lưu theo phiên; run_v4.bat, run_v5.bat, run_v5b.bat).
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
out = fullfile(root, 'paper', 'figures');
if ~isfolder(out), mkdir(out); end
files = {'snqr_v4_c16.csv', 'snqr_v5_100k.csv', 'snqr_v5b.csv'};
names = {'C16_v4', 'C32_v4', 'C32_v5b'};
data = cell(1, 3);
for j = 1:3
    T = readtable(fullfile(root, 'results', files{j}), 'VariableNamingRule', 'preserve');
    if j == 2
        assert(height(T) >= 17, 'fig5:ThieuDong', 'Cần 17 dòng đầu của snqr_v5_100k.csv.');
        T = T(1:17, :);
    end
    assert(isequal(T.n_q(:), (0:16)'), 'fig5:SaiKhoi', ...
        'CSV %s phải chứa đúng n_q=0..16 theo thứ tự.', files{j});
    data{j} = T;
end
fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [1 1 3.5 4.8]);
tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
colors = [0 0.40 0.70; 0.15 0.55 0.25; 200/255 16/255 46/255];
metrics = {'snr', 'sisnr'}; labels = {'SNR (dB)', 'SI-SNR (dB)'};
for k = 1:2
    ax = nexttile(tl); hold(ax, 'on');
    for j = 1:3
        T = data{j}; values = T.(metrics{k}); use = T.n_q >= 1 & T.n_q <= 16;
        plot(ax, T.n_q(use), values(use), 'o-', 'Color', colors(j, :), 'LineWidth', 1, ...
            'MarkerSize', 3, 'DisplayName', names{j});
        % AE không phải điểm 0 kbps: marker rời, không nối với đường RVQ.
        plot(ax, 0, values(T.n_q == 0), 'd', 'Color', colors(j, :), ...
            'MarkerFaceColor', colors(j, :), 'MarkerSize', 5, 'HandleVisibility', 'off');
    end
    xline(ax, 0.5, ':', 'Color', [0.6 0.6 0.6], 'HandleVisibility', 'off');
    xlim(ax, [-0.7 16.5]); xticks(ax, [0 4 8 12 16]);
    xticklabels(ax, {'0 (AE)', '4', '8', '12', '16'});
    xlabel(ax, {'Số tầng n_q; AE: không lượng tử', 'Bitrate = n_q × 0,5 kbps (n_q ≥ 1)'});
    ylabel(ax, labels{k}); grid(ax, 'on'); box(ax, 'on');
end
% Marker đại diện giải thích AE cho cả hai ô, không phụ thuộc màu mô hình.
plot(ax, NaN, NaN, 'kd', 'MarkerFaceColor', 'k', 'MarkerSize', 5, ...
    'DisplayName', 'AE: không lượng tử');
lg = legend(ax, 'show', 'Location', 'southoutside', 'NumColumns', 2);
lg.Layout.Tile = 'south';
set(findall(fig, 'Type', 'axes'), 'FontName', 'Arial', 'FontSize', 8, ...
    'TitleFontSizeMultiplier', 1, 'LabelFontSizeMultiplier', 1, 'TickLabelInterpreter', 'none');
set(findall(fig, 'Type', 'text'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none');
axesList = findall(fig, 'Type', 'axes');
for k = 1:numel(axesList), axesList(k).XLabel.Interpreter = 'tex'; end
set(findall(fig, 'Type', 'legend'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none', 'Box', 'off');
drawnow;
exportgraphics(fig, fullfile(out, 'fig5_codec_training.pdf'), 'ContentType', 'vector', ...
    'Units', 'inches', 'Width', 3.5, 'Height', 4.8, 'Padding', 'figure', 'BackgroundColor', 'white');
exportgraphics(fig, fullfile(out, 'fig5_codec_training.png'), 'Resolution', 300, ...
    'Units', 'inches', 'Width', 3.5, 'Height', 4.8, 'Padding', 'figure', 'BackgroundColor', 'white');
close(fig);
