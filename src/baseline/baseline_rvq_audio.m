% VQ dạng sóng với khung rất ngắn giúp minh họa quan hệ tốc độ và méo.
baselineDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(baselineDir));
addpath(baselineDir);
rng(0, 'twister');
experimentTimer = tic;
dataRoot = fullfile(projectRoot, 'data', 'librispeech');
sampleRate = 16000;
frameLen = 8;
K = 256;
M = 8;
selectedStages = [1, 2, 4, 8];
% Giới hạn học để dành thời gian cho phép so sánh VQ với 1024 từ mã.
trainingOptions = struct('maxTrain', 50000, 'maxIter', 30);
comparisonOptions = struct('maxTrain', 100000, 'maxIter', 50);
config = struct('projectRoot', projectRoot, 'dataRoot', dataRoot, ...
    'sampleRate', sampleRate, 'frameLen', frameLen, 'K', K, 'M', M, ...
    'rngSeed', 0, 'trainingFileLimit', 400, 'testFileLimit', 40, ...
    'trainingFraction', 0.8, 'trainingOptions', trainingOptions, ...
    'comparisonOptions', comparisonOptions, 'segmentSamples', 320, ...
    'silenceEnergyThreshold', 1e-8, 'segmentSnrLimits', [-10, 35], ...
    'selectedVisqolStages', selectedStages, 'matlabRelease', version('-release'));

subsetDir = fullfile(dataRoot, 'LibriSpeech', 'dev-clean');
if ~isfolder(subsetDir)
    error('baseline_rvq_audio:MissingData', 'Directory not found: %s', subsetDir);
end
listing = dir(subsetDir);
listing = listing([listing.isdir]);
speakerNames = string({listing.name}).';
validSpeakers = ~cellfun('isempty', regexp(cellstr(speakerNames), '^\d+$', 'once'));
% Sắp xếp theo giá trị số để cách chia không phụ thuộc thứ tự của hệ tệp.
speakerIds = sort(str2double(speakerNames(validSpeakers)));
if numel(speakerIds) < 2
    error('baseline_rvq_audio:TooFewSpeakers', 'At least two numeric speaker folders are required.');
end
trainingCount = floor(config.trainingFraction * numel(speakerIds));
trainSpeakers = speakerIds(1:trainingCount);
testSpeakers = speakerIds(trainingCount + 1:end);
[Xtrain, trainFiles] = load_librispeech_frames(dataRoot, trainSpeakers, ...
    config.trainingFileLimit, frameLen);
[Xtest, testFiles] = load_librispeech_frames(dataRoot, testSpeakers, ...
    config.testFileLimit, frameLen);
if isempty(Xtrain) || isempty(Xtest)
    error('baseline_rvq_audio:EmptySplit', 'Both splits must contain audio frames.');
end
config.trainingFrameCount = size(Xtrain, 1);
config.testFrameCount = size(Xtest, 1);
testFrameCounts = zeros(numel(testFiles), 1);
for fileIndex = 1:numel(testFiles)
    info = audioinfo(testFiles{fileIndex});
    testFrameCounts(fileIndex) = floor(info.TotalSamples / frameLen);
end
if any(testFrameCounts == 0) || sum(testFrameCounts) ~= size(Xtest, 1)
    error('baseline_rvq_audio:FileBoundaries', 'Test files must contain frames and match the loaded sample counts.');
end
testFrameEdges = [0; cumsum(testFrameCounts)];
fprintf('Training: %d speakers, %d files, %d frames; test: %d speakers, %d files, %d frames.\n', ...
    numel(trainSpeakers), numel(trainFiles), size(Xtrain, 1), ...
    numel(testSpeakers), numel(testFiles), size(Xtest, 1));
fprintf('Training waveform RVQ: K=%d, M=%d.\n', K, M);
model = rvq_fit(Xtrain, K, M, trainingOptions);

% Cùng một tập con giúp phép so sánh ngang số bit có cùng dữ liệu học.
comparisonRows = randperm(size(Xtrain, 1), min(100000, size(Xtrain, 1)));
comparisonTraining = Xtrain(comparisonRows, :);
config.comparisonFrameCount = size(comparisonTraining, 1);
clear Xtrain

resultsDir = fullfile(projectRoot, 'results');
figureDir = fullfile(resultsDir, 'figures');
audioDir = fullfile(resultsDir, 'audio');
outputDirs = {resultsDir, figureDir, audioDir};
for directoryIndex = 1:numel(outputDirs)
    if ~isfolder(outputDirs{directoryIndex}), mkdir(outputDirs{directoryIndex}); end
end

% Mã hóa một lần: mọi tiền tố trùng với mã hóa riêng từng số tầng.
testIdx = rvq_encode(model, Xtest);
indexCounts = zeros(K, M);
indexEntropy = zeros(1, M);
for stage = 1:M
    indexCounts(:, stage) = accumarray(double(testIdx(:, stage)), 1, [K, 1]);
    probabilities = indexCounts(:, stage) / size(Xtest, 1);
    probabilities = probabilities(probabilities > 0);
    indexEntropy(stage) = -sum(probabilities .* log2(probabilities));
end
framesPerSecond = sampleRate / frameLen;
rateDistortion = table((1:M).', (1:M).' * framesPerSecond * log2(K) / 1000, ...
    nan(M, 1), nan(M, 1), framesPerSecond * cumsum(indexEntropy(:)) / 1000, ...
    nan(M, 1), 'VariableNames', ...
    {'nq', 'kbps', 'snr_db', 'segsnr_db', 'entropy_kbps', 'visqol'});
% Entropy biên từng tầng là giới hạn lý tưởng, chưa tính mào đầu hay từ điển.
qualityFileCount = min(5, numel(testFiles));
visqolByFile = nan(M, qualityFileCount);
visqolErrors = cell(M, qualityFileCount);
testDetails = cell(M, 1);
exampleAudio = struct('original', framesToWave(Xtest(1:testFrameEdges(2), :)));
for nq = 1:M
    Xhat = rvq_decode(model, testIdx(:, 1:nq));
    [rateDistortion.snr_db(nq), rateDistortion.segsnr_db(nq), testDetails{nq}] = ...
        evaluateAudio(Xtest, Xhat, testFrameEdges, config);
    if ismember(nq, selectedStages)
        exampleAudio.(sprintf('nq%d', nq)) = framesToWave(Xhat(1:testFrameEdges(2), :));
        for fileIndex = 1:qualityFileCount
            rows = testFrameEdges(fileIndex) + 1:testFrameEdges(fileIndex + 1);
            reference = framesToWave(Xtest(rows, :));
            degraded = framesToWave(Xhat(rows, :));
            try
                score = visqol(degraded, reference, sampleRate, 'Mode', 'speech');
                if ~isscalar(score) || ~isfinite(score)
                    error('baseline_rvq_audio:InvalidVisqol', 'ViSQOL returned a nonfinite or nonscalar score.');
                end
                visqolByFile(nq, fileIndex) = double(score);
            catch exception
                % ViSQOL có thể thiếu tài nguyên hoặc từ chối một câu quá ngắn.
                visqolByFile(nq, fileIndex) = NaN;
                visqolErrors{nq, fileIndex} = exception.message;
            end
        end
        rateDistortion.visqol(nq) = mean(visqolByFile(nq, :), 'omitnan');
    end
    fprintf('nq=%d: %3.0f kbps, SNR=%6.2f dB, segSNR=%6.2f dB.\n', ...
        nq, rateDistortion.kbps(nq), rateDistortion.snr_db(nq), rateDistortion.segsnr_db(nq));
    clear Xhat
end
clear testIdx

bits = [2; 4; 6; 8; 10];
comparisonResults = table(bits, nan(size(bits)), nan(size(bits)), ...
    2.^bits, (bits / 2) * 4, 'VariableNames', ...
    {'bits', 'vq_snr_db', 'rvq_snr_db', 'vq_cost', 'rvq_cost'});
fprintf('Training equal-bit comparison on %d shared frames.\n', size(comparisonTraining, 1));
comparisonRvq = rvq_fit(comparisonTraining, 4, max(bits) / 2, comparisonOptions);
comparisonIdx = rvq_encode(comparisonRvq, Xtest);
vqModels = cell(1, numel(bits));
for bitIndex = 1:numel(bits)
    bitCount = bits(bitIndex);
    fprintf('Equal-bit comparison: %d bits/frame, VQ K=%d.\n', bitCount, 2^bitCount);
    vqModels{bitIndex} = rvq_fit(comparisonTraining, 2^bitCount, 1, comparisonOptions);
    vqIdx = rvq_encode(vqModels{bitIndex}, Xtest);
    Xhat = rvq_decode(vqModels{bitIndex}, vqIdx);
    comparisonResults.vq_snr_db(bitIndex) = frameSnr(Xtest, Xhat);
    Xhat = rvq_decode(comparisonRvq, comparisonIdx(:, 1:bitCount / 2));
    comparisonResults.rvq_snr_db(bitIndex) = frameSnr(Xtest, Xhat);
    clear Xhat vqIdx
end
clear comparisonTraining comparisonIdx

stageMse = table((1:M).', model.stageMSE(:), 10 * log10(model.stageMSE(:)), ...
    'VariableNames', {'stage', 'train_mse', 'train_mse_db'});
writetable(rateDistortion, fullfile(resultsDir, 'rvq_rate_distortion.csv'));
writetable(comparisonResults, fullfile(resultsDir, 'vq_vs_rvq.csv'));
writetable(stageMse, fullfile(resultsDir, 'rvq_stage_mse.csv'));
writeExample(fullfile(audioDir, 'orig.wav'), exampleAudio.original, sampleRate);
for nq = selectedStages
    writeExample(fullfile(audioDir, sprintf('rvq_nq%d.wav', nq)), ...
        exampleAudio.(sprintf('nq%d', nq)), sampleRate);
end

rateFigure = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2, 2, 12, 8]);
ax = axes(rateFigure);
plot(ax, rateDistortion.kbps, rateDistortion.snr_db, '-o', ...
    'LineWidth', 1.2, 'MarkerSize', 5);
hold(ax, 'on');
plot(ax, rateDistortion.kbps, rateDistortion.segsnr_db, '-s', ...
    'LineWidth', 1.2, 'MarkerSize', 5);
xlabel(ax, 'Tốc độ bit (kbps)');
ylabel(ax, 'SNR (dB)');
title(ax, 'RVQ dạng sóng: D = 8, K = 256', 'FontWeight', 'normal');
legend(ax, {'SNR toàn bộ', 'SNR phân đoạn'}, 'Location', 'best');
grid(ax, 'on');
set(ax, 'FontSize', 9);
exportFigure(rateFigure, figureDir, 'rvq_rate_distortion');

comparisonFigure = figure('Color', 'w', 'Units', 'centimeters', 'Position', [3, 3, 12, 8]);
ax = axes(comparisonFigure);
plot(ax, bits, comparisonResults.vq_snr_db, '-o', 'LineWidth', 1.2, 'MarkerSize', 5);
hold(ax, 'on');
plot(ax, bits, comparisonResults.rvq_snr_db, '-s', 'LineWidth', 1.2, 'MarkerSize', 5);
xlabel(ax, 'Số bit mỗi khung (bit/khung)');
ylabel(ax, 'SNR (dB)');
title(ax, 'VQ và RVQ ở cùng số bit mỗi khung', 'FontWeight', 'normal');
legend(ax, {'VQ một tầng', 'RVQ: 4 từ mã mỗi tầng'}, 'Location', 'best');
xticks(ax, bits);
grid(ax, 'on');
set(ax, 'FontSize', 9);
exportFigure(comparisonFigure, figureDir, 'vq_vs_rvq');

% Chọn quanh đỉnh tín hiệu để ví dụ 30 ms không rơi vào khoảng lặng.
excerptLength = min(round(0.030 * sampleRate), numel(exampleAudio.original));
[~, peakIndex] = max(abs(exampleAudio.original));
excerptStart = min(max(1, peakIndex - floor(excerptLength / 2)), ...
    numel(exampleAudio.original) - excerptLength + 1);
excerptRows = excerptStart:excerptStart + excerptLength - 1;
config.excerptSampleRange = [excerptRows(1), excerptRows(end)];
timeMs = (0:excerptLength - 1).' * 1000 / sampleRate;
waveformFigure = figure('Color', 'w', 'Units', 'centimeters', 'Position', [4, 2, 18, 12]);
layout = tiledlayout(waveformFigure, 4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
waveAxes = gobjects(4, 1);
waveSignals = {exampleAudio.original, exampleAudio.nq1, exampleAudio.nq2, exampleAudio.nq8};
waveTitles = {'Tín hiệu gốc', 'RVQ: 1 tầng (16 kbps)', ...
    'RVQ: 2 tầng (32 kbps)', 'RVQ: 8 tầng (128 kbps)'};
amplitudeLimit = 0.01;
for panel = 1:4
    amplitudeLimit = max(amplitudeLimit, max(abs(waveSignals{panel}(excerptRows))));
end
for panel = 1:4
    waveAxes(panel) = nexttile(layout);
    plot(waveAxes(panel), timeMs, waveSignals{panel}(excerptRows), 'LineWidth', 0.9);
    title(waveAxes(panel), waveTitles{panel}, 'FontSize', 9, 'FontWeight', 'normal');
    ylabel(waveAxes(panel), 'Biên độ');
    ylim(waveAxes(panel), 1.05 * [-amplitudeLimit, amplitudeLimit]);
    grid(waveAxes(panel), 'on');
    set(waveAxes(panel), 'FontSize', 9);
end
linkaxes(waveAxes, 'xy');
if excerptLength > 1, xlim(waveAxes(1), [timeMs(1), timeMs(end)]); end
xlabel(waveAxes(end), 'Thời gian (ms)');
exportFigure(waveformFigure, figureDir, 'rvq_waveform_example');

config.elapsedSeconds = toc(experimentTimer);
save(fullfile(resultsDir, 'baseline_rvq.mat'), 'config', 'model', 'rateDistortion', ...
    'comparisonResults', 'stageMse', 'comparisonRvq', 'vqModels', ...
    'indexCounts', 'indexEntropy', 'visqolByFile', 'visqolErrors', 'testDetails', ...
    'trainSpeakers', 'testSpeakers', 'trainFiles', 'testFiles', 'testFrameCounts', ...
    'testFrameEdges', 'comparisonRows', 'exampleAudio', '-v7.3');
fprintf('\nWaveform RVQ (D=8); entropy rates exclude coding overhead:\n');
disp(rateDistortion);
fprintf('Equal-bit comparison (distance evaluations per frame):\n');
disp(comparisonResults);
fprintf('ViSQOL: mean of successful scores from the first %d test files; %d failed calls.\n', ...
    qualityFileCount, nnz(~cellfun('isempty', visqolErrors)));
fprintf('Elapsed: %.1f minutes. Results: %s\n', toc(experimentTimer) / 60, resultsDir);

function waveform = framesToWave(frames)
% Phép chuyển vị khôi phục thứ tự mẫu trong từng khung liên tiếp.
waveform = reshape(double(frames).', [], 1);
end

function [snrDb, segmentalSnrDb, details] = evaluateAudio(referenceFrames, decodedFrames, edges, config)
fileCount = numel(edges) - 1;
signalEnergies = zeros(fileCount, 1);
errorEnergies = zeros(fileCount, 1);
fileSnr = nan(fileCount, 1);
fileSegmentalSnr = nan(fileCount, 1);
segmentCounts = zeros(fileCount, 1);
segmentSnrSum = 0;
for fileIndex = 1:fileCount
    rows = edges(fileIndex) + 1:edges(fileIndex + 1);
    reference = framesToWave(referenceFrames(rows, :));
    decoded = framesToWave(decodedFrames(rows, :));
    errorSignal = reference - decoded;
    signalEnergies(fileIndex) = sum(reference.^2);
    errorEnergies(fileIndex) = sum(errorSignal.^2);
    fileSnr(fileIndex) = energySnr(signalEnergies(fileIndex), errorEnergies(fileIndex));
    % Bỏ đoạn cuối chưa đủ 20 ms; không nối hai tệp để tạo một đoạn giả.
    retained = floor(numel(reference) / config.segmentSamples) * config.segmentSamples;
    referenceSegments = reshape(reference(1:retained), config.segmentSamples, []);
    errorSegments = reshape(errorSignal(1:retained), config.segmentSamples, []);
    signalEnergy = sum(referenceSegments.^2, 1);
    errorEnergy = sum(errorSegments.^2, 1);
    active = signalEnergy >= config.silenceEnergyThreshold;
    values = 10 * log10(signalEnergy(active) ./ max(errorEnergy(active), realmin('double')));
    values = min(config.segmentSnrLimits(2), max(config.segmentSnrLimits(1), values));
    segmentCounts(fileIndex) = numel(values);
    if ~isempty(values), fileSegmentalSnr(fileIndex) = mean(values); end
    segmentSnrSum = segmentSnrSum + sum(values);
end
snrDb = energySnr(sum(signalEnergies), sum(errorEnergies));
segmentalSnrDb = NaN;
if sum(segmentCounts) > 0
    segmentalSnrDb = segmentSnrSum / sum(segmentCounts);
end
details = struct('signalEnergy', signalEnergies, 'errorEnergy', errorEnergies, ...
    'fileSnrDb', fileSnr, 'fileSegmentalSnrDb', fileSegmentalSnr, ...
    'segmentCounts', segmentCounts);
end

function value = frameSnr(reference, decoded)
signalEnergy = 0;
errorEnergy = 0;
for firstRow = 1:50000:size(reference, 1)
    rows = firstRow:min(firstRow + 49999, size(reference, 1));
    block = double(reference(rows, :));
    errorBlock = block - double(decoded(rows, :));
    signalEnergy = signalEnergy + sum(block.^2, 'all');
    errorEnergy = errorEnergy + sum(errorBlock.^2, 'all');
end
value = energySnr(signalEnergy, errorEnergy);
end

function value = energySnr(signalEnergy, errorEnergy)
if signalEnergy == 0
    value = NaN;
elseif errorEnergy == 0
    value = Inf;
else
    value = 10 * log10(signalEnergy / errorEnergy);
end
end

function writeExample(path, waveform, sampleRate)
% Chỉ giới hạn biên độ khi ghi WAV, không thay đổi tín hiệu dùng đo méo.
audiowrite(path, min(1, max(-1, waveform)), sampleRate, 'BitsPerSample', 16);
end

function exportFigure(handle, directory, name)
exportgraphics(handle, fullfile(directory, [name, '.pdf']), 'ContentType', 'vector');
exportgraphics(handle, fullfile(directory, [name, '.png']), 'Resolution', 200);
end
