% Các phần dư cho thấy mỗi tầng sửa sai cho các tầng trước như thế nào.
baselineDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(baselineDir));
addpath(baselineDir);
rng(0, 'twister');
figureDir = fullfile(projectRoot, 'results', 'figures');
if ~isfolder(figureDir), mkdir(figureDir); end

componentCounts = [1600, 1400, 1000];
componentMeans = [-2.5, -0.5; 2.2, 1.5; 0.4, -2.5];
transforms = cat(3, [1.1, 0.7; 0, 0.28], ...
    [0.35, -0.25; 0.45, 0.95], [0.9, -0.5; 0.15, 0.3]);
X = zeros(sum(componentCounts), 2);
firstRow = 1;
for component = 1:3
    rows = firstRow:firstRow + componentCounts(component) - 1;
    X(rows, :) = randn(componentCounts(component), 2) * transforms(:, :, component) ...
        + componentMeans(component, :);
    firstRow = rows(end) + 1;
end
X = X(randperm(size(X, 1)), :);
model = rvq_fit(X, 4, 3);
idx = rvq_encode(model, X);
Xhat = rvq_decode(model, idx);
residuals = {X, X - rvq_decode(model, idx(:, 1)), ...
    X - rvq_decode(model, idx(:, 1:2))};

stageFigure = figure('Color', 'w', 'Units', 'centimeters', ...
    'Position', [2, 2, 18, 5]);
layout = tiledlayout(stageFigure, 1, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
stageTitles = {{'(a) Tầng 1: dữ liệu', 'và từ mã'}, ...
    {'(b) Phần dư tầng 1', 'và từ mã tầng 2'}, ...
    {'(c) Phần dư tầng 2', 'và từ mã tầng 3'}};
for stage = 1:3
    ax = nexttile(layout);
    drawCodebook(ax, residuals{stage}, model.codebooks{stage}, stage == 1);
    title(ax, stageTitles{stage}, 'FontSize', 9, 'FontWeight', 'normal');
end
ax = nexttile(layout);
scatter(ax, X(:, 1), X(:, 2), 3, [0.70, 0.70, 0.70], 'filled');
hold(ax, 'on');
scatter(ax, Xhat(:, 1), Xhat(:, 2), 8, [0.0, 0.35, 0.70], 'filled');
formatAxes(ax);
legend(ax, {'Gốc', 'Tái tạo'}, 'Location', 'best', 'FontSize', 9);
title(ax, {'(d) Gốc và tái tạo', ...
    sprintf('MSE 1–3: %.2g, %.2g, %.2g', model.stageMSE)}, ...
    'FontSize', 9, 'FontWeight', 'normal');
exportgraphics(stageFigure, fullfile(figureDir, 'rvq_2d_stages.pdf'), 'ContentType', 'vector');
exportgraphics(stageFigure, fullfile(figureDir, 'rvq_2d_stages.png'), 'Resolution', 200);

vqModel = rvq_fit(X, 8, 1);
vqFigure = figure('Color', 'w', 'Units', 'centimeters', 'Position', [3, 3, 8, 7]);
ax = axes(vqFigure);
drawCodebook(ax, X, vqModel.codebooks{1}, true);
title(ax, 'VQ thường: 8 từ mã và vùng Voronoi', 'FontSize', 9, 'FontWeight', 'normal');
exportgraphics(vqFigure, fullfile(figureDir, 'vq_voronoi_2d.pdf'), 'ContentType', 'vector');
exportgraphics(vqFigure, fullfile(figureDir, 'vq_voronoi_2d.png'), 'Resolution', 200);

function drawCodebook(ax, points, centers, showVoronoi)
scatter(ax, points(:, 1), points(:, 2), 3, [0.45, 0.58, 0.70], 'filled');
hold(ax, 'on');
if showVoronoi
    % Đường biên giữ PDF dạng vectơ, tránh lưới ảnh màu quá lớn.
    [vx, vy] = voronoi(centers(:, 1), centers(:, 2));
    plot(ax, vx, vy, '-', 'Color', [0.4, 0.4, 0.4], 'LineWidth', 0.7);
end
scatter(ax, centers(:, 1), centers(:, 2), 40, [0.80, 0.10, 0.10], ...
    'x', 'LineWidth', 1.4);
formatAxes(ax);
bounds = [min([points; centers], [], 1); max([points; centers], [], 1)];
padding = max(0.08 * (bounds(2, :) - bounds(1, :)), 0.1);
xlim(ax, [bounds(1, 1) - padding(1), bounds(2, 1) + padding(1)]);
ylim(ax, [bounds(1, 2) - padding(2), bounds(2, 2) + padding(2)]);
end

function formatAxes(ax)
axis(ax, 'equal');
grid(ax, 'on');
box(ax, 'on');
xlabel(ax, 'x_1');
ylabel(ax, 'x_2');
set(ax, 'FontSize', 9);
end
