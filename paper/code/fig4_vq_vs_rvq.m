% Hình 4 (một cột, rộng 3,5 inch): chất lượng và chi phí sổ mã VQ/RVQ.
% CSV: results/vq_vs_rvq.csv (bits là bit/vector; cost là số từ mã lưu trữ).
% Nguồn sinh CSV: src/baseline/baseline_rvq_audio.m; không học lại sổ mã.
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
out = fullfile(root, 'paper', 'figures');
if ~isfolder(out), mkdir(out); end
T = readtable(fullfile(root, 'results', 'vq_vs_rvq.csv'), 'VariableNamingRule', 'preserve');
T = sortrows(T, 'bits');
fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [1 1 3.5 4.2]);
tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
red = [200 16 46] / 255;
ax = nexttile(tl);
plot(ax, T.bits, T.vq_snr_db, 'o-', 'LineWidth', 1, 'MarkerSize', 4);
hold(ax, 'on');
plot(ax, T.bits, T.rvq_snr_db, 's-', 'Color', red, 'LineWidth', 1, 'MarkerSize', 4);
xlabel(ax, 'Số bit/vector'); ylabel(ax, 'SNR (dB)');
title(ax, '(a) Chất lượng tái tạo');
grid(ax, 'on'); box(ax, 'on');
ax = nexttile(tl);
semilogy(ax, T.bits, T.vq_cost, 'o-', 'LineWidth', 1, 'MarkerSize', 4);
hold(ax, 'on');
semilogy(ax, T.bits, T.rvq_cost, 's-', 'Color', red, 'LineWidth', 1, 'MarkerSize', 4);
xlabel(ax, 'Số bit/vector'); ylabel(ax, 'Số từ mã lưu trữ (thang log)');
title(ax, '(b) Chi phí sổ mã');
ylim(ax, [1 1.25 * max([T.vq_cost; T.rvq_cost; 1024])]);
lg = legend(ax, {'VQ', 'RVQ'}, 'Location', 'southoutside', 'NumColumns', 2);
lg.Layout.Tile = 'south';
grid(ax, 'on'); box(ax, 'on');
set(findall(fig, 'Type', 'axes'), 'FontName', 'Arial', 'FontSize', 8, ...
    'TitleFontSizeMultiplier', 1, 'LabelFontSizeMultiplier', 1);
set(findall(fig, 'Type', 'text'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none');
set(findall(fig, 'Type', 'legend'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none', 'Box', 'off');
drawnow;
exportgraphics(fig, fullfile(out, 'fig4_vq_vs_rvq.pdf'), 'ContentType', 'vector', ...
    'Units', 'inches', 'Width', 3.5, 'Height', 4.2, 'Padding', 'figure', 'BackgroundColor', 'white');
exportgraphics(fig, fullfile(out, 'fig4_vq_vs_rvq.png'), 'Resolution', 300, ...
    'Units', 'inches', 'Width', 3.5, 'Height', 4.2, 'Padding', 'figure', 'BackgroundColor', 'white');
close(fig);
