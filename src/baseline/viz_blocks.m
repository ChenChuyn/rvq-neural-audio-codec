% Minh họa từng khối RVQ cho báo cáo và trình chiếu.
baselineDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(baselineDir));
addpath(baselineDir);
rng(0);
warning('off', 'stats:kmeans:FailedToConverge');
runTimer = tic;

red = [0.784, 0.063, 0.180];
blue = [0.1, 0.3, 0.7];
gray = [0.6, 0.6, 0.6];
orange = [0.9, 0.5, 0.1];
lightGray = 0.4 * gray + 0.6 * [1, 1, 1];
palette = [red; blue; gray; orange];
clusterColors = [palette; 0.5 * red + 0.5; 0.5 * blue + 0.5];
figureDir = fullfile(projectRoot, 'results', 'figures');
if ~isfolder(figureDir), mkdir(figureDir); end

%% 1. Lloyd: khởi tạo, gán cụm, cập nhật, hội tụ.
toyMeans = [-2.5, -1.6; 2.6, -1.2; -1.8, 2.4; 2.8, 2.0];
toyTransforms = cat(3, [0.95, 0.45; 0, 0.28], ...
    [0.35, -0.25; 0.35, 0.85], [0.8, -0.4; 0.1, 0.35], ...
    [0.3, 0.2; -0.25, 0.8]);
toy = zeros(3000, 2);
for component = 1:4
    rows = (component - 1) * 750 + (1:750);
    toy(rows, :) = randn(750, 2) * toyTransforms(:, :, component) ...
        + toyMeans(component, :);
end
toy = toy(randperm(size(toy, 1)), :);
toyK = 6;
initialCenters = plusInit(toy, toyK);
[firstAssignment, initialDist2] = nearestCenters(toy, initialCenters);
firstCenters = centroidUpdate(toy, firstAssignment, initialDist2, toyK);
initialMse = mean(initialDist2);
updateMse = mean(sum((toy - firstCenters(firstAssignment, :)).^2, 2));

centers = initialCenters;
previousAssignment = zeros(size(toy, 1), 1);
converged = false;
for lloydIteration = 1:500
    [assignment, dist2] = nearestCenters(toy, centers);
    centers = centroidUpdate(toy, assignment, dist2, toyK);
    if isequal(assignment, previousAssignment)
        converged = true;
        break
    end
    previousAssignment = assignment;
end
if ~converged
    error('viz_blocks:LloydLimit', 'Lloyd chưa hội tụ sau 500 vòng.');
end
[finalAssignment, finalDist2] = nearestCenters(toy, centers);
toyBounds = pointBounds([toy; initialCenters; centers], 0.06);

fig = newFigure('Các bước k-means', [1600, 420]);
layout = tiledlayout(fig, 1, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(layout);
scatter(ax, toy(:, 1), toy(:, 2), 5, gray, 'filled');
hold(ax, 'on');
drawCodewords(ax, initialCenters, red);
formatPlane(ax, toyBounds);
title(ax, {'(a) Khởi tạo k-means++', sprintf('MSE = %.2f', initialMse)});

ax = nexttile(layout);
drawClusters(ax, toy, firstAssignment, clusterColors);
drawVoronoi(ax, initialCenters, toyBounds, gray);
drawCodewords(ax, initialCenters, red);
formatPlane(ax, toyBounds);
title(ax, {'(b) Vòng 1: gán cụm', sprintf('MSE = %.2f', initialMse)});

ax = nexttile(layout);
drawClusters(ax, toy, firstAssignment, clusterColors);
plot(ax, initialCenters(:, 1), initialCenters(:, 2), 'o', ...
    'Color', gray, 'MarkerFaceColor', 'w', 'MarkerSize', 8, 'LineWidth', 1.2);
quiver(ax, initialCenters(:, 1), initialCenters(:, 2), ...
    firstCenters(:, 1) - initialCenters(:, 1), ...
    firstCenters(:, 2) - initialCenters(:, 2), 0, ...
    'Color', blue, 'LineWidth', 1.2, 'MaxHeadSize', 0.6);
drawCodewords(ax, firstCenters, red);
formatPlane(ax, toyBounds);
title(ax, {'(c) Vòng 1: cập nhật trọng tâm', sprintf('MSE = %.2f', updateMse)});

ax = nexttile(layout);
drawClusters(ax, toy, finalAssignment, clusterColors);
drawVoronoi(ax, centers, toyBounds, gray);
drawCodewords(ax, centers, red);
formatPlane(ax, toyBounds);
title(ax, {sprintf('(d) Hội tụ (vòng %d)', lloydIteration), ...
    sprintf('MSE = %.2f', mean(finalDist2))});
exportFigure(fig, figureDir, 'viz_kmeans_steps', 'image');

%% Dữ liệu và mô hình dùng chung cho ba hình tiếng nói.
dataRoot = fullfile(projectRoot, 'data', 'librispeech');
subsetDir = fullfile(dataRoot, 'LibriSpeech', 'dev-clean');
if ~isfolder(subsetDir)
    error('viz_blocks:MissingData', 'Không tìm thấy dữ liệu: %s', subsetDir);
end
listing = dir(subsetDir);
listing = listing([listing.isdir]);
speakerNames = string({listing.name}).';
numericNames = ~cellfun('isempty', regexp(cellstr(speakerNames), '^\d+$', 'once'));
speakerIds = sort(str2double(speakerNames(numericNames)));
if numel(speakerIds) < 2
    error('viz_blocks:TooFewSpeakers', 'Cần ít nhất hai thư mục người nói dạng số.');
end
trainingCount = floor(0.8 * numel(speakerIds));
trainSpeakers = speakerIds(1:trainingCount);
testSpeakers = speakerIds(trainingCount + 1:end);
fs = 16000;
D = 8;
K = 256;
M = 8;
opts = struct('maxTrain', 100000, 'maxIter', 40);
[Xtrain, trainFiles] = load_librispeech_frames(dataRoot, trainSpeakers, 200, D);
if size(Xtrain, 1) < K
    error('viz_blocks:SmallTrainingSet', 'Tập huấn luyện phải có ít nhất %d khung.', K);
end
loadedTrainCount = size(Xtrain, 1);
% Lấy mẫu một lần để tám tầng không phải quét lại hàng triệu khung.
if loadedTrainCount > opts.maxTrain
    trainRows = randperm(loadedTrainCount, opts.maxTrain);
    Xtrain = Xtrain(trainRows, :);
end
fprintf('Học RVQ: %d tệp, %d/%d khung, D=%d, K=%d, M=%d.\n', ...
    numel(trainFiles), size(Xtrain, 1), loadedTrainCount, D, K, M);
model = rvq_fit(Xtrain, K, M, opts);
clear Xtrain trainRows

% Mã hóa toàn bộ test một lần, dùng chung cho cả tám thống kê.
fprintf('Đang nạp và mã hóa toàn bộ tập test...\n');
[Xtest, testFiles] = load_librispeech_frames(dataRoot, testSpeakers, Inf, D);
if isempty(Xtest)
    error('viz_blocks:EmptyTestSet', 'Tập test không có khung tiếng nói.');
end
testFrameCount = size(Xtest, 1);
testIdx = rvq_encode(model, Xtest, M);
clear Xtest
usageCounts = zeros(K, M);
entropyBits = zeros(M, 1);
for stage = 1:M
    usageCounts(:, stage) = accumarray(double(testIdx(:, stage)), 1, [K, 1]);
    probabilities = usageCounts(:, stage) / testFrameCount;
    probabilities = probabilities(probabilities > 0);
    entropyBits(stage) = -sum(probabilities .* log2(probabilities));
end
clear testIdx
perplexities = 2.^entropyBits;
usedPct = 100 * sum(usageCounts > 0, 1).' / K;
usageSummary = table((1:M).', perplexities, usedPct, entropyBits, ...
    'VariableNames', {'stage', 'perplexity', 'used_pct', 'entropy_bits'});
writetable(usageSummary, fullfile(projectRoot, 'results', 'codebook_usage.csv'));
fprintf('Test: %d tệp, %d khung, %d người nói.\n', ...
    numel(testFiles), testFrameCount, numel(testSpeakers));

% Cửa sổ năng lượng 20 ms, đặt đỉnh sau đầu đoạn trích 0,3 s.
[audio, fileFs] = audioread(testFiles{1});
if fileFs ~= fs
    error('viz_blocks:SampleRate', 'Tệp test đầu tiên phải có tần số lấy mẫu 16000 Hz.');
end
audio = mean(audio, 2);
excerptLength = min(round(1.2 * fs), floor(numel(audio) / D) * D);
if excerptLength < 512
    error('viz_blocks:ShortExcerpt', 'Tệp test đầu tiên quá ngắn để vẽ phổ 512 mẫu.');
end
shortEnergy = movmean(audio.^2, round(0.020 * fs));
[~, peakSample] = max(shortEnergy);
excerptStart = min(max(1, peakSample - round(0.3 * fs)), ...
    numel(audio) - excerptLength + 1);
x = double(audio(excerptStart:excerptStart + excerptLength - 1));
originalEnergy = sum(x.^2);
if originalEnergy <= 0
    error('viz_blocks:SilentExcerpt', 'Đoạn test được chọn chỉ chứa tín hiệu bằng không.');
end
excerptFrames = reshape(single(x), D, []).';
excerptIdx = rvq_encode(model, excerptFrames, M);
reconstructions = cell(M, 1);
residualDb = zeros(M, 1);
for stage = 1:M
    decodedFrames = rvq_decode(model, excerptIdx(:, 1:stage));
    reconstructions{stage} = reshape(double(decodedFrames).', [], 1);
    errorEnergy = sum((x - reconstructions{stage}).^2);
    residualDb(stage) = 10 * log10(max(errorEnergy, realmin('double')) / originalEnergy);
end
residualStages = [0, 1, 2, 4];
speechSignals = {x, x - reconstructions{1}, ...
    x - reconstructions{2}, x - reconstructions{4}};
reconstructionStages = [1, 2, 4, 8];
allSignals = [speechSignals, reshape(reconstructions(reconstructionStages), 1, [])];
spectraDb = cell(1, numel(allSignals));
for panel = 1:numel(allSignals)
    [S, frequencies, specTime] = spectrogram(allSignals{panel}, ...
        hann(512, 'periodic'), 384, 512, fs);
    if panel == 1
        spectralReference = max(abs(S), [], 'all');
    end
    spectraDb{panel} = 20 * log10(max(abs(S) / spectralReference, realmin('double')));
end
% Chung mốc dB và dải màu để giữ chênh lệch năng lượng.
specMaximum = max(cellfun(@(values) max(values, [], 'all'), spectraDb));
specLimits = [specMaximum - 80, specMaximum];
specColors = interp1(linspace(0, 1, 5), ...
    [1, 1, 1; lightGray; blue; orange; red], linspace(0, 1, 256));

%% 2. Phần dư giữ nguyên thang biên độ của tín hiệu gốc.
time = (0:excerptLength - 1).' / fs;
amplitudeLimit = max(abs(x)) * 1.05;
fig = newFigure('Phần dư RVQ trên tiếng nói', [1500, 1100]);
layout = tiledlayout(fig, 4, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
colormap(fig, specColors);
for row = 1:4
    if row == 1
        signalTitle = 'Tín hiệu gốc (0.0 dB)';
    else
        signalTitle = sprintf('Phần dư sau tầng %d (%s dB)', ...
            residualStages(row), signedDb(residualDb(residualStages(row))));
    end
    ax = nexttile(layout);
    plot(ax, time, speechSignals{row}, 'Color', blue, 'LineWidth', 1.2);
    xlim(ax, [0, excerptLength / fs]);
    ylim(ax, [-amplitudeLimit, amplitudeLimit]);
    xlabel(ax, 'Thời gian (s)');
    ylabel(ax, 'Biên độ');
    title(ax, signalTitle);
    grid(ax, 'on');
    ax = nexttile(layout);
    drawSpectrum(ax, specTime, frequencies, spectraDb{row}, ...
        specLimits, excerptLength / fs);
    title(ax, signalTitle);
end
cb = colorbar(ax);
cb.Layout.Tile = 'east';
cb.Label.String = 'Biên độ phổ (dB so với đỉnh phổ gốc)';
exportFigure(fig, figureDir, 'viz_rvq_speech', 'image');

%% 3. Phổ tái tạo với các tiền tố của cùng một mã RVQ.
fig = newFigure('Phổ tái tạo RVQ', [1600, 380]);
layout = tiledlayout(fig, 1, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
colormap(fig, specColors);
for panel = 1:4
    nq = reconstructionStages(panel);
    bitRate = nq * log2(K) * fs / D / 1000;
    ax = nexttile(layout);
    drawSpectrum(ax, specTime, frequencies, spectraDb{4 + panel}, ...
        specLimits, excerptLength / fs);
    title(ax, {sprintf('n_q = %d (%g kbps),', nq, bitRate), ...
        sprintf('SNR = %.1f dB', -residualDb(nq))});
end
cb = colorbar(ax);
cb.Layout.Tile = 'east';
cb.Label.String = 'Biên độ phổ (dB so với đỉnh phổ gốc)';
exportFigure(fig, figureDir, 'viz_rvq_reconstruction_spec', 'image');

%% 4. Entropy và độ phủ từ mã trên tập test.
fig = newFigure('Mức sử dụng từ mã', [1500, 380]);
layout = tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
usageStages = [1, 4, 8];
usageColors = [red; blue; orange];
for panel = 1:3
    stage = usageStages(panel);
    counts = sort(usageCounts(:, stage), 'descend');
    % Không vẽ số không trên trục log; không thêm lượt dùng giả.
    positiveRanks = find(counts > 0);
    ax = nexttile(layout);
    bar(ax, positiveRanks, counts(positiveRanks), 1, ...
        'FaceColor', usageColors(panel, :), 'EdgeColor', 'none', ...
        'LineWidth', 1.2, 'BaseValue', 0.5);
    ax.YScale = 'log';
    xlim(ax, [0.5, K + 0.5]);
    ylim(ax, [0.5, max(2, 1.2 * max(usageCounts, [], 'all'))]);
    xlabel(ax, 'Từ mã (xếp theo số lượt dùng)');
    ylabel(ax, 'Số lượt dùng trên tập test');
    title(ax, {sprintf('Tầng %d: perplexity = %.1f / %d,', ...
        stage, perplexities(stage), K), sprintf('dùng %.1f%% từ mã', usedPct(stage))});
    grid(ax, 'on');
end
exportFigure(fig, figureDir, 'viz_codebook_usage', 'vector');

%% 5. EMA có làm trơn Laplace và thay thế từ mã chết.
emaData = zeros(2000, 2);
emaMeans = [-2, -2; -2, 2; 2, -2; 2, 2];
for component = 1:4
    rows = (component - 1) * 500 + (1:500);
    emaData(rows, :) = randn(500, 2) .* [0.45, 0.35] + emaMeans(component, :);
end
emaK = 4;
emaSteps = 60;
batchSize = 128;
g = 0.9;
laplaceEps = 1e-5;
emaInitial = [-5.2, -5.2; -5.1, -5.2; -5.2, -5.1; -5.1, -5.1];
emaCenters = emaInitial;
emaN = ones(emaK, 1);
emaSums = emaInitial;
trajectories = zeros(emaSteps + 1, emaK, 2);
trajectories(1, :, :) = reshape(emaCenters, [1, emaK, 2]);
replacementMask = false(emaSteps, emaK);
emaMse = zeros(emaSteps, 1);
emaUsed = zeros(emaSteps, 1);
for step = 1:emaSteps
    batch = emaData(randperm(size(emaData, 1), batchSize), :);
    batchAssignment = nearestCenters(batch, emaCenters);
    batchCounts = accumarray(batchAssignment, 1, [emaK, 1]);
    batchSums = zeros(emaK, 2);
    for coordinate = 1:2
        batchSums(:, coordinate) = accumarray(batchAssignment, ...
            batch(:, coordinate), [emaK, 1]);
    end
    emaN = g * emaN + (1 - g) * batchCounts;
    emaSums = g * emaSums + (1 - g) * batchSums;
    totalCount = sum(emaN);
    smoothedN = (emaN + laplaceEps) / (totalCount + emaK * laplaceEps) * totalCount;
    emaCenters = emaSums ./ smoothedN;
    if step > 5
        deadCodes = find(emaN < 0.05);
        for code = deadCodes.'
            emaCenters(code, :) = batch(randi(batchSize), :);
            emaN(code) = 1;
            emaSums(code, :) = emaCenters(code, :);
            replacementMask(step, code) = true;
        end
    end
    trajectories(step + 1, :, :) = reshape(emaCenters, [1, emaK, 2]);
    [~, emaDist2] = nearestCenters(emaData, emaCenters);
    emaMse(step) = mean(emaDist2);
    emaUsed(step) = nnz(batchCounts);
end
emaBounds = pointBounds([emaData; emaInitial; reshape(trajectories, [], 2)], 0.06);
fig = newFigure('Cập nhật từ mã bằng EMA', [1400, 430]);
layout = tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(layout);
scatter(ax, emaData(:, 1), emaData(:, 2), 6, lightGray, 'filled');
hold(ax, 'on');
drawCodewords(ax, emaInitial, red);
formatPlane(ax, emaBounds);
title(ax, '(a) Khởi tạo xấu');

ax = nexttile(layout);
scatter(ax, emaData(:, 1), emaData(:, 2), 6, lightGray, 'filled');
hold(ax, 'on');
for code = 1:emaK
    path = squeeze(trajectories(:, code, :));
    plot(ax, path(:, 1), path(:, 2), '-', 'Color', palette(code, :), 'LineWidth', 1.2);
    plot(ax, path(1, 1), path(1, 2), 'o', 'Color', palette(code, :), ...
        'MarkerFaceColor', 'w', 'MarkerSize', 7, 'LineWidth', 1.2);
    plot(ax, path(end, 1), path(end, 2), 's', 'Color', palette(code, :), ...
        'MarkerFaceColor', palette(code, :), 'MarkerSize', 8, 'LineWidth', 1.2);
    replacedSteps = find(replacementMask(:, code)) + 1;
    plot(ax, path(replacedSteps, 1), path(replacedSteps, 2), '*', ...
        'Color', palette(code, :), 'MarkerSize', 11, 'LineWidth', 1.2);
end
formatPlane(ax, emaBounds);
title(ax, {'(b) Quỹ đạo từ mã qua 60 bước EMA', ...
    'Tròn: đầu; vuông: cuối; sao: thay mã chết'});

ax = nexttile(layout);
yyaxis(ax, 'left');
plot(ax, 1:emaSteps, emaMse, '-', 'Color', red, 'LineWidth', 1.2);
ylabel(ax, 'MSE lượng tử hóa (toàn bộ dữ liệu)');
ax.YAxis(1).Color = red;
yyaxis(ax, 'right');
stairs(ax, 1:emaSteps, emaUsed, '-', 'Color', blue, 'LineWidth', 1.2);
ylabel(ax, 'Số từ mã dùng trong batch');
ylim(ax, [0, emaK + 0.2]);
yticks(ax, 0:emaK);
ax.YAxis(2).Color = blue;
xlim(ax, [1, emaSteps]);
xlabel(ax, 'Bước cập nhật EMA');
title(ax, {'(c) Méo giảm khi từ mã', 'dịch về trọng tâm'});
grid(ax, 'on');
exportFigure(fig, figureDir, 'viz_ema_update', 'image');

%% 6. Dropout chỉ giữ một tiền tố liên tiếp của tám tầng.
sampledNq = randi(M, 64, 1);
activeStages = (1:M) <= sampledNq;
usageFraction = mean(activeStages, 1);
fig = newFigure('Quantizer dropout', [900, 420]);
% Hai ô có tỷ lệ cao 1:3, dùng gộp ô vì tiledlayout không có RowHeight.
layout = tiledlayout(fig, 4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
title(layout, {'Quantizer dropout: tầng 1 luôn được huấn luyện,', ...
    'tầng 8 chỉ ~1/8 số mẫu'}, 'FontName', 'Arial', 'FontSize', 11);
ax = nexttile(layout, 1);
bar(ax, 1:M, usageFraction, 0.65, 'FaceColor', red, ...
    'EdgeColor', 'none', 'LineWidth', 1.2);
xlim(ax, [0.5, M + 0.5]);
ylim(ax, [0, 1.05]);
xticks(ax, 1:M);
ax.XTickLabel = [];
yticks(ax, [0, 0.5, 1]);
yticklabels(ax, {'0%', '50%', '100%'});
ylabel(ax, 'Tỷ lệ dùng');
ax = nexttile(layout, 2, [3, 1]);
imagesc(ax, 1:M, 1:64, double(activeStages), [0, 1]);
colormap(fig, [lightGray; red]);
ax.YDir = 'reverse';
xticks(ax, 1:M);
yticks(ax, [1, 16, 32, 48, 64]);
xlabel(ax, 'Tầng RVQ');
ylabel(ax, 'Mẫu trong batch');
title(ax, 'Đỏ: tầng hoạt động; xám: tầng bị bỏ qua');
exportFigure(fig, figureDir, 'viz_quantizer_dropout', 'image');

%% Tóm tắt để đối chiếu với hình và CSV.
fprintf('\nPerplexity trên toàn bộ tập test:\n');
disp(usageSummary);
fprintf('Năng lượng phần dư so với tín hiệu gốc (đoạn test):\n');
for stage = 1:M
    fprintf('  Tầng %d: %.2f dB\n', stage, residualDb(stage));
end
fprintf('Đoạn trích: %s\n', testFiles{1});
fprintf('Bắt đầu %.3f s, dài %.3f s; EMA thay mã chết %d lần.\n', ...
    (excerptStart - 1) / fs, excerptLength / fs, nnz(replacementMask));
fprintf('Đã xuất 6 hình PNG/PDF và codebook_usage.csv trong %.1f phút.\n', ...
    toc(runTimer) / 60);
fprintf('Thư mục hình: %s\n', figureDir);

%% Hàm cục bộ.
function fig = newFigure(name, pixelSize)
fig = figure('Name', name, 'NumberTitle', 'off', 'Color', 'w', ...
    'WindowStyle', 'normal', 'Units', 'pixels', ...
    'Position', [40, 40, pixelSize], 'ToolBar', 'none');
end

function centers = plusInit(points, count)
% Chọn tâm tiếp theo theo xác suất tỷ lệ với bình phương khoảng cách.
centers = zeros(count, size(points, 2));
centers(1, :) = points(randi(size(points, 1)), :);
closestDist2 = sum((points - centers(1, :)).^2, 2);
for code = 2:count
    cumulative = cumsum(closestDist2);
    if cumulative(end) > 0
        row = find(cumulative > rand * cumulative(end), 1, 'first');
    else
        row = randi(size(points, 1));
    end
    centers(code, :) = points(row, :);
    closestDist2 = min(closestDist2, sum((points - centers(code, :)).^2, 2));
end
end

function [assignment, dist2] = nearestCenters(points, centers)
distances = sum(points.^2, 2) + sum(centers.^2, 2).' - 2 * (points * centers.');
[dist2, assignment] = min(max(distances, 0), [], 2);
end

function centers = centroidUpdate(points, assignment, dist2, count)
% Cụm rỗng nhận điểm đang có sai số lớn nhất.
centers = zeros(count, size(points, 2));
for code = 1:count
    members = assignment == code;
    if any(members)
        centers(code, :) = mean(points(members, :), 1);
    else
        [~, row] = max(dist2);
        centers(code, :) = points(row, :);
        dist2(row) = -Inf;
    end
end
end

function bounds = pointBounds(points, fraction)
lower = min(points, [], 1);
upper = max(points, [], 1);
padding = max(fraction * (upper - lower), 0.1);
bounds = [lower - padding; upper + padding];
end

function drawClusters(ax, points, assignment, colors)
hold(ax, 'on');
for code = 1:size(colors, 1)
    members = assignment == code;
    scatter(ax, points(members, 1), points(members, 2), 5, colors(code, :), 'filled');
end
end

function drawCodewords(ax, centers, color)
plot(ax, centers(:, 1), centers(:, 2), 'p', 'LineStyle', 'none', ...
    'Color', color, 'MarkerFaceColor', color, 'MarkerEdgeColor', 'w', ...
    'MarkerSize', 12, 'LineWidth', 1.2);
end

function drawVoronoi(ax, centers, bounds, color)
[vx, vy] = voronoi(centers(:, 1), centers(:, 2));
plot(ax, vx, vy, '-', 'Color', color, 'LineWidth', 1.2, 'Clipping', 'on');
% Giới hạn cố định cắt các tia Voronoi tại mép khung hình.
xlim(ax, bounds(:, 1).');
ylim(ax, bounds(:, 2).');
end

function formatPlane(ax, bounds)
axis(ax, 'equal');
xlim(ax, bounds(:, 1).');
ylim(ax, bounds(:, 2).');
xlabel(ax, 'Tọa độ x_1');
ylabel(ax, 'Tọa độ x_2');
box(ax, 'on');
end

function text = signedDb(value)
text = strrep(sprintf('%.1f', value), '-', '−');
end

function drawSpectrum(ax, time, frequency, values, limits, duration)
imagesc(ax, time, frequency / 1000, values, limits);
axis(ax, 'xy');
xlim(ax, [0, duration]);
ylim(ax, [0, 8]);
yticks(ax, 0:2:8);
xlabel(ax, 'Thời gian (s)');
ylabel(ax, 'Tần số (kHz)');
end

function exportFigure(fig, directory, name, pdfType)
% Định dạng tại chỗ, không thay đổi mặc định của phiên MATLAB.
set(findall(fig, '-property', 'FontName'), 'FontName', 'Arial');
set(findall(fig, '-property', 'FontSize'), 'FontSize', 11);
set(findall(fig, '-property', 'LineWidth'), 'LineWidth', 1.2);
set(findall(fig, '-property', 'FontWeight'), 'FontWeight', 'normal');
axesList = findall(fig, 'Type', 'axes');
for index = 1:numel(axesList)
    ax = axesList(index);
    ax.FontName = 'Arial';
    ax.FontSize = 11;
    ax.TitleFontSizeMultiplier = 1;
    ax.LabelFontSizeMultiplier = 1;
    ax.Toolbar.Visible = 'off';
end
drawnow;
exportgraphics(fig, fullfile(directory, [name, '.png']), ...
    'Resolution', 200, 'BackgroundColor', 'white');
exportgraphics(fig, fullfile(directory, [name, '.pdf']), ...
    'ContentType', pdfType, 'Resolution', 200, 'BackgroundColor', 'white');
end
