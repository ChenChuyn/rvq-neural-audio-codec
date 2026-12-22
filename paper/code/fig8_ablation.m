% Hình 8 (một cột, rộng 3,5 inch): ảnh hưởng từng tham số đến SNR theo n_q.
% CSV: results/ablation.csv, các cột param,value,n_q,snr,perplexity (chỉ vẽ snr).
% Nguồn sinh CSV: src/eval/run_ablation.m (gọi src/eval/ablation_train.m); không học lại.
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
out = fullfile(root, 'paper', 'figures');
if ~isfolder(out), mkdir(out); end
A = readtable(fullfile(root, 'results', 'ablation.csv'), ...
    'VariableNamingRule', 'preserve', 'TextType', 'string');
params = ["D", "deadThreshold"];
assert(all(ismember(params, A.param)), 'fig8:ThieuThamSo', ...
    'ablation.csv phải có cả D và deadThreshold.');
fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [1 1 3.5 4.8]);
tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
colors = lines(6);
styles = {'o-', 's--', 'd:', '^-.', 'v--', 'x:'};
legendLabels = cell(1, 6);
for p = 1:2
    ax = nexttile(tl); hold(ax, 'on');
    T = A(A.param == params(p), :); values = unique(T.value, 'sorted');
    assert(numel(values) == 3, 'fig8:ThieuGiaTri', 'Mỗi tham số cần đúng ba giá trị.');
    for j = 1:3
        U = sortrows(T(T.value == values(j), :), 'n_q');
        entry = (p - 1) * 3 + j;
        valueLabel = strrep(sprintf('%g', values(j)), '.', ',');
        if p == 1, prefix = 'D'; else, prefix = 'Ngưỡng'; end
        legendLabels{entry} = [prefix ' = ' valueLabel];
        plot(ax, U.n_q, U.snr, styles{entry}, 'Color', colors(entry, :), ...
            'LineWidth', 1, 'MarkerSize', 3, 'HandleVisibility', 'off');
    end
    if p == 1, label = '(a) Chiều không gian ẩn D';
    else, label = '(b) Ngưỡng thay mã chết'; end
    title(ax, label); xlabel(ax, 'Số tầng n_q'); ylabel(ax, 'SNR (dB)');
    grid(ax, 'on'); box(ax, 'on');
end
% Đại diện cả sáu đường trên cùng một trục để tạo một legend chung.
handles = gobjects(1, 6);
for j = 1:6
    handles(j) = plot(ax, NaN, NaN, styles{j}, 'Color', colors(j, :), ...
        'LineWidth', 1, 'MarkerSize', 3);
end
lg = legend(ax, handles, legendLabels, 'Location', 'southoutside', 'NumColumns', 2);
lg.Layout.Tile = 'south';
set(findall(fig, 'Type', 'axes'), 'FontName', 'Arial', 'FontSize', 8, ...
    'TitleFontSizeMultiplier', 1, 'LabelFontSizeMultiplier', 1);
set(findall(fig, 'Type', 'text'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none');
axesList = findall(fig, 'Type', 'axes');
for k = 1:numel(axesList), axesList(k).XLabel.Interpreter = 'tex'; end
set(findall(fig, 'Type', 'legend'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none', 'Box', 'off');
drawnow;
exportgraphics(fig, fullfile(out, 'fig8_ablation.pdf'), 'ContentType', 'vector', ...
    'Units', 'inches', 'Width', 3.5, 'Height', 4.8, 'Padding', 'figure', 'BackgroundColor', 'white');
exportgraphics(fig, fullfile(out, 'fig8_ablation.png'), 'Resolution', 300, ...
    'Units', 'inches', 'Width', 3.5, 'Height', 4.8, 'Padding', 'figure', 'BackgroundColor', 'white');
close(fig);
