% Hình 6 (hai cột, rộng 7,16 inch): SNR, ViSQOL theo bitrate; trục x logarit.
% CSV: results/eval_codec_mean.csv, eval_baselines_mean.csv.
% Nguồn: src/eval/eval_baselines.m; số câu lấy từ cột GroupCount.
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
out = fullfile(root, 'paper', 'figures');
if ~isfolder(out), mkdir(out); end
C = readtable(fullfile(root, 'results', 'eval_codec_mean.csv'), ...
    'VariableNamingRule', 'preserve', 'TextType', 'string');
B = readtable(fullfile(root, 'results', 'eval_baselines_mean.csv'), ...
    'VariableNamingRule', 'preserve', 'TextType', 'string');
assert(any(C.method == "C32_v5b"), 'fig6:ThieuMoHinh', ...
    'Không có method C32_v5b trong eval_codec_mean.csv. Các method: %s', strjoin(unique(C.method), ', '));
C = sortrows(C(C.method == "C32_v5b" & isfinite(C.kbps) & C.kbps > 0, :), 'kbps');
methods = unique(B.method, 'stable'); colors = lines(numel(methods));
assert(numel(unique(C.GroupCount)) == 1, 'fig6:SoCauKhacNhau', ...
    'Số câu C32_v5b phải nhất quán giữa các bitrate.');
fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [1 1 7.16 3.30]);
tl = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
metrics = {'mean_snr', 'mean_visqol'};
labels = {'SNR (dB)', 'ViSQOL (MOS-LQO)'};
for k = 1:2
    ax = nexttile(tl); hold(ax, 'on');
    plot(ax, C.kbps, C.(metrics{k}), 'o-', 'Color', [200 16 46]/255, ...
        'LineWidth', 1.3, 'MarkerSize', 4, ...
        'DisplayName', sprintf('C32_v5b (%d câu)', C.GroupCount(1)));
    for j = 1:numel(methods)
        T = sortrows(B(B.method == methods(j), :), 'kbps');
        values = T.(metrics{k});
        % Không đổi Inf thành số hữu hạn; PCM 16 bit có SNR=Inf được ghi chú riêng.
        values(~isfinite(values)) = NaN;
        use = isfinite(T.kbps) & T.kbps > 0;
        label = char(methods(j));
        style = 's-';
        if methods(j) == "mu-law", label = 'Luật μ'; style = 's'; end
        if methods(j) == "RVQ", label = 'RVQ dạng sóng'; end
        assert(numel(unique(T.GroupCount)) == 1, 'fig6:SoCauKhacNhau', ...
            'Số câu của %s phải nhất quán giữa các bitrate.', label);
        plot(ax, T.kbps(use), values(use), style, 'Color', colors(j, :), ...
            'LineWidth', 0.9, 'MarkerSize', 4, ...
            'DisplayName', sprintf('%s (%d câu)', label, T.GroupCount(1)));
    end
    set(ax, 'XScale', 'log'); xlim(ax, [0.4 320]);
    xticks(ax, [0.5 2 8 32 128 256]); xticklabels(ax, {'0,5', '2', '8', '32', '128', '256'});
    xlabel(ax, 'Tốc độ bit (kbps, thang log)'); ylabel(ax, labels{k});
    grid(ax, 'on'); box(ax, 'on');
    if k == 1
        text(ax, 0.02, 0.97, 'PCM 256 kbps: SNR = ∞', 'Units', 'normalized', ...
            'VerticalAlignment', 'top', 'FontSize', 8);
    else
        ylim(ax, [1 5.15]);
        lg = legend(ax, 'show', 'Location', 'southoutside', 'NumColumns', 2);
        lg.Layout.Tile = 'south';
    end
end
set(findall(fig, 'Type', 'axes'), 'FontName', 'Arial', 'FontSize', 8, ...
    'TitleFontSizeMultiplier', 1, 'LabelFontSizeMultiplier', 1, 'TickLabelInterpreter', 'none');
set(findall(fig, 'Type', 'text'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none');
set(findall(fig, 'Type', 'legend'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none', 'Box', 'off');
drawnow;
exportgraphics(fig, fullfile(out, 'fig6_rate_quality.pdf'), 'ContentType', 'vector', ...
    'Units', 'inches', 'Width', 7.16, 'Height', 3.30, 'Padding', 'figure', 'BackgroundColor', 'white');
exportgraphics(fig, fullfile(out, 'fig6_rate_quality.png'), 'Resolution', 300, ...
    'Units', 'inches', 'Width', 7.16, 'Height', 3.30, 'Padding', 'figure', 'BackgroundColor', 'white');
close(fig);
