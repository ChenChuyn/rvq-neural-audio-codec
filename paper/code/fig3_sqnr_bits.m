% Hình 3 (một cột, rộng 3,5 inch): SQNR theo số bit trên mỗi mẫu.
% CSV: results/sqnr_pcm.csv, sqnr_vq_D{2,4,8}.csv, sqnr_rvq_D{8,16}_K256.csv, sqnr_rvq_D4_K16.csv.
% Nguồn sinh toàn bộ CSV: src/baseline/sweep_sqnr_bits.m; chỉ đọc kết quả, không học lại.
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
out = fullfile(root, 'paper', 'figures');
if ~isfolder(out), mkdir(out); end
fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [1 1 3.5 3.8]);
ax = axes(fig); hold(ax, 'on');
T = readtable(fullfile(root, 'results', 'sqnr_pcm.csv'), 'VariableNamingRule', 'preserve');
plot(ax, T.R, T.sqnr, 'ko-', 'LineWidth', 1, 'MarkerSize', 3, 'DisplayName', 'PCM đo');
plot(ax, T.R, T.theory, 'k--', 'LineWidth', 1, 'DisplayName', 'PCM lý thuyết');
colors = [0 0.40 0.70; 0.15 0.55 0.25; 0.55 0.25 0.65];
for j = 1:3
    dims = [2 4 8]; D = dims(j);
    T = readtable(fullfile(root, 'results', sprintf('sqnr_vq_D%d.csv', D)), ...
        'VariableNamingRule', 'preserve');
    plot(ax, T.R, T.sqnr, 's-', 'Color', colors(j, :), 'LineWidth', 1, ...
        'MarkerSize', 3, 'DisplayName', sprintf('VQ D=%d', D));
end
configs = [8 256; 16 256; 4 16];
colors = [200/255 16/255 46/255; 0.85 0.45 0.05; 0.1 0.55 0.65];
for j = 1:3
    D = configs(j, 1); K = configs(j, 2);
    T = readtable(fullfile(root, 'results', sprintf('sqnr_rvq_D%d_K%d.csv', D, K)), ...
        'VariableNamingRule', 'preserve');
    plot(ax, T.R, T.sqnr, 'd--', 'Color', colors(j, :), 'LineWidth', 1, ...
        'MarkerSize', 3, 'DisplayName', sprintf('RVQ D=%d, K=%d', D, K));
end
xlabel(ax, 'Số bit/mẫu R'); ylabel(ax, 'SQNR (dB)');
grid(ax, 'on'); box(ax, 'on'); xlim(ax, [0 8]);
legend(ax, 'show', 'Location', 'southoutside', 'NumColumns', 2);
set(findall(fig, 'Type', 'axes'), 'FontName', 'Arial', 'FontSize', 8, ...
    'TitleFontSizeMultiplier', 1, 'LabelFontSizeMultiplier', 1);
set(findall(fig, 'Type', 'text'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none');
set(findall(fig, 'Type', 'legend'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none', 'Box', 'off');
drawnow;
exportgraphics(fig, fullfile(out, 'fig3_sqnr_bits.pdf'), 'ContentType', 'vector', ...
    'Units', 'inches', 'Width', 3.5, 'Height', 3.8, 'Padding', 'figure', 'BackgroundColor', 'white');
exportgraphics(fig, fullfile(out, 'fig3_sqnr_bits.png'), 'Resolution', 300, ...
    'Units', 'inches', 'Width', 3.5, 'Height', 3.8, 'Padding', 'figure', 'BackgroundColor', 'white');
close(fig);
