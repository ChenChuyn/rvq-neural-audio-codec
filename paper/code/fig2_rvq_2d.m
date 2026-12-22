% Hình 2 (một cột, rộng 3,5 inch): minh họa RVQ 2D qua ba tầng và tái tạo.
% Không có CSV: dữ liệu giả lập cố định rng(0), chuyển thể từ src/baseline/demo_rvq_2d.m.
% Chỉ fit ví dụ 2D nhỏ bằng rvq_fit/rvq_encode/rvq_decode; không huấn luyện lại codec âm thanh.
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(here));
oldPath = path;
pathCleanup = onCleanup(@() path(oldPath));
addpath(fullfile(root, 'src', 'baseline'));
oldRng = rng;
rngCleanup = onCleanup(@() rng(oldRng));
rng(0, 'twister');
out = fullfile(root, 'paper', 'figures');
if ~isfolder(out), mkdir(out); end
counts = [1600 1400 1000];
means = [-2.5 -0.5; 2.2 1.5; 0.4 -2.5];
transforms = cat(3, [1.1 0.7; 0 0.28], [0.35 -0.25; 0.45 0.95], [0.9 -0.5; 0.15 0.3]);
X = zeros(sum(counts), 2); first = 1;
for c = 1:3
    rows = first:first + counts(c) - 1;
    X(rows, :) = randn(counts(c), 2) * transforms(:, :, c) + means(c, :);
    first = rows(end) + 1;
end
X = X(randperm(size(X, 1)), :);
model = rvq_fit(X, 4, 3);
idx = rvq_encode(model, X);
Xhat = rvq_decode(model, idx);
residuals = {X, X - rvq_decode(model, idx(:, 1)), X - rvq_decode(model, idx(:, 1:2))};
fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [1 1 3.5 3.8]);
tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
red = [200 16 46] / 255;
for q = 1:3
    ax = nexttile(tl);
    p = residuals{q}; centers = model.codebooks{q};
    % Thưa điểm hiển thị để PDF vectơ nhẹ; phép tính vẫn dùng đủ 4000 điểm.
    scatter(ax, p(1:4:end, 1), p(1:4:end, 2), 3, [0.45 0.58 0.70], 'filled');
    hold(ax, 'on');
    if q == 1
        [vx, vy] = voronoi(centers(:, 1), centers(:, 2));
        plot(ax, vx, vy, '-', 'Color', [0.5 0.5 0.5], 'LineWidth', 0.6, 'HandleVisibility', 'off');
    end
    scatter(ax, centers(:, 1), centers(:, 2), 30, red, 'x', 'LineWidth', 1);
    axis(ax, 'equal');
    bounds = [min([p; centers], [], 1); max([p; centers], [], 1)];
    pad = max(0.08 * (bounds(2, :) - bounds(1, :)), 0.1);
    xlim(ax, [bounds(1, 1)-pad(1), bounds(2, 1)+pad(1)]);
    ylim(ax, [bounds(1, 2)-pad(2), bounds(2, 2)+pad(2)]);
    if q == 1, label = '(a) Dữ liệu, tầng 1';
    else, label = sprintf('(%s) Dư sau %d tầng', char('a' + q - 1), q - 1); end
    title(ax, {label, sprintf('Từ mã tầng %d', q)});
    xlabel(ax, 'Thành phần 1'); ylabel(ax, 'Thành phần 2'); grid(ax, 'on'); box(ax, 'on');
end
ax = nexttile(tl);
scatter(ax, X(1:4:end, 1), X(1:4:end, 2), 3, [0.7 0.7 0.7], 'filled');
hold(ax, 'on');
scatter(ax, Xhat(1:4:end, 1), Xhat(1:4:end, 2), 7, [0 0.40 0.70], 'filled');
axis(ax, 'equal'); grid(ax, 'on'); box(ax, 'on');
xlabel(ax, 'Thành phần 1'); ylabel(ax, 'Thành phần 2');
title(ax, {'(d) Gốc và tái tạo', strrep(sprintf('MSE = %.3f', mean((X - Xhat).^2, 'all')), '.', ',')});
legend(ax, {'Gốc', 'Tái tạo'}, 'Location', 'southoutside');
set(findall(fig, 'Type', 'axes'), 'FontName', 'Arial', 'FontSize', 8, ...
    'TitleFontSizeMultiplier', 1, 'LabelFontSizeMultiplier', 1);
set(findall(fig, 'Type', 'text'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none');
set(findall(fig, 'Type', 'legend'), 'FontName', 'Arial', 'FontSize', 8, 'Interpreter', 'none', 'Box', 'off');
drawnow;
exportgraphics(fig, fullfile(out, 'fig2_rvq_2d.pdf'), 'ContentType', 'vector', ...
    'Units', 'inches', 'Width', 3.5, 'Height', 3.8, 'Padding', 'figure', 'BackgroundColor', 'white');
exportgraphics(fig, fullfile(out, 'fig2_rvq_2d.png'), 'Resolution', 300, ...
    'Units', 'inches', 'Width', 3.5, 'Height', 3.8, 'Padding', 'figure', 'BackgroundColor', 'white');
close(fig);
clear rngCleanup pathCleanup
