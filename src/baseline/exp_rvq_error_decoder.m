% Codec nhỏ: đo truyền sai số RVQ qua bộ giải mã phi tuyến.
baselineDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(baselineDir));
addpath(baselineDir);
rng(0);
warning('off', 'stats:kmeans:FailedToConverge');
experimentTimer = tic;

cfg = struct('projectRoot', projectRoot, ...
    'dataRoot', fullfile(projectRoot, 'data', 'librispeech'), ...
    'sampleRate', 16000, 'L', 64, 'D', 16, 'K', 256, 'M', 8, ...
    'trainFiles', 300, 'testFiles', 20, ...
    'maxTrainFrames', 600000, 'maxTestFrames', 150000, ...
    'silenceEnergy', 1e-6, 'batchSize', 1024, 'learnRate', 1e-3, ...
    'aeEpochs', 12, 'decoderEpochs', 8, 'inferenceBatch', 65536, ...
    'jvpEpsilon', 1e-3, 'jacobianStep', 1e-3, ...
    'sensitivityFrames', 2000, 'psdFrames', 50000, 'absFrames', 3000, ...
    'rvqOptions', struct('maxTrain', 100000, 'maxIter', 50), ...
    'rngSeed', 0, 'matlabRelease', version('-release'));
cfg.energyDefinition = 'sum(x.^2,2); subsample before silence rejection';
cfg.useGPU = canUseGPU;
if cfg.useGPU
    device = gpuDevice;
    cfg.device = device.Name;
    gpurng(0);
else
    cfg.device = 'CPU';
end
fprintf('Thiết bị: %s.\n', cfg.device);
resultsDir = fullfile(projectRoot, 'results');
figureDir = fullfile(resultsDir, 'figures');
if ~isfolder(resultsDir), mkdir(resultsDir); end
if ~isfolder(figureDir), mkdir(figureDir); end

%% Dữ liệu: chia theo người nói, giữ nguyên mức âm.
subsetDir = fullfile(cfg.dataRoot, 'LibriSpeech', 'dev-clean');
if ~isfolder(subsetDir)
    error('exp_decoder:MissingData', 'Không tìm thấy %s.', subsetDir);
end
listing = dir(subsetDir);
listing = listing([listing.isdir]);
names = string({listing.name}).';
numericNames = ~cellfun('isempty', regexp(cellstr(names), '^\d+$', 'once'));
speakerIds = sort(str2double(names(numericNames)));
if numel(speakerIds) < 2
    error('exp_decoder:Speakers', 'Cần ít nhất hai người nói.');
end
split = floor(0.8 * numel(speakerIds));
trainSpeakers = speakerIds(1:split);
testSpeakers = speakerIds(split+1:end);
[Xtr, trainFiles] = load_librispeech_frames(cfg.dataRoot, trainSpeakers, cfg.trainFiles, cfg.L);
[Xte, testFiles] = load_librispeech_frames(cfg.dataRoot, testSpeakers, cfg.testFiles, cfg.L);
cfg.loadedTrainFrames = size(Xtr, 1);
cfg.loadedTestFrames = size(Xte, 1);
[Xtr, trainSourceRows] = selectFrames(Xtr, cfg.maxTrainFrames, cfg.silenceEnergy);
[Xte, testSourceRows] = selectFrames(Xte, cfg.maxTestFrames, cfg.silenceEnergy);
cfg.trainFrameCount = size(Xtr, 1);
cfg.testFrameCount = size(Xte, 1);
if size(Xtr, 1) < cfg.K || isempty(Xte)
    error('exp_decoder:Frames', 'Thiếu khung có năng lượng đủ lớn.');
end
fprintf('Train: %d tệp, %d khung; test: %d tệp, %d khung.\n', ...
    numel(trainFiles), size(Xtr, 1), numel(testFiles), size(Xte, 1));
timing.data = toc(experimentTimer);

%% A. Autoencoder không lượng tử hóa.
E = makeMLP(cfg.L, cfg.D);
G0 = makeMLP(cfg.D, cfg.L);
if cfg.useGPU
    E = dlupdate(@gpuArray, E);
    G0 = dlupdate(@gpuArray, G0);
end
trainDevice = onDevice(Xtr.', cfg.useGPU);
stageTimer = tic;
[E, G0, lossAE, timeAE] = trainAE(E, G0, trainDevice, cfg);
timing.ae = toc(stageTimer);
Ztr = inferRows(E, Xtr, cfg.D, cfg);
Zte = inferRows(E, Xte, cfg.D, cfg);
Xae = inferRows(G0, Zte, cfg.L, cfg);
SNR_AE = frameSnr(Xte, Xae);
signalEnergy = energy(Xte);
latentEnergy = energy(Zte);
eAE = double(Xte) - double(Xae);
aeErrorEnergy = energy(eAE);
dec_train = table((1:cfg.aeEpochs).', lossAE, ...
    'VariableNames', {'epoch', 'loss_ae'});
fprintf('SNR_AE = %.3f dB.\n', SNR_AE);

%% B. Học RVQ và mã hóa mỗi tập đúng một lần.
stageTimer = tic;
fprintf('Học RVQ: K=%d, M=%d.\n', cfg.K, cfg.M);
model = rvq_fit(Ztr, cfg.K, cfg.M, cfg.rvqOptions);
idxTr = rvq_encode(model, Ztr, cfg.M);
idxTe = rvq_encode(model, Zte, cfg.M);
timing.rvq = toc(stageTimer);
nq = (1:cfg.M).';
kbps = cfg.sampleRate / cfg.L * log2(cfg.K) / 1000 * nq;
unaware = nan(cfg.M, 9);
noiseCov = zeros(cfg.D, cfg.D, cfg.M);
noisePower = zeros(cfg.M, 1);
noiseRng = cell(cfg.M, 1);
selectedResiduals = cell(2, 1);
psdRows = randperm(size(Xte, 1), min(cfg.psdFrames, size(Xte, 1)));
psdPower = nan(cfg.L/2+1, 4);
psdPower(:, 1) = framePsd(Xte(psdRows, :));
energyG0 = nan(cfg.M, 1);

%% C-D. Sai số thực, xấp xỉ cục bộ và nhiễu đối chứng.
% Tất cả phép cộng năng lượng dùng double.
stageTimer = tic;
for q = 1:cfg.M
    Zhat = rvq_decode(model, idxTe(:, 1:q));
    r = Zte - Zhat;
    Xhat = inferRows(G0, Zhat, cfg.L, cfg);
    eQ = double(Xae) - double(Xhat);
    qEnergy = energy(eQ);
    snrQ = energySnr(signalEnergy, qEnergy);
    predicted = -10 * log10(10^(-SNR_AE/10) + 10^(-snrQ/10));
    Xplus = inferRows(G0, Zte + single(cfg.jvpEpsilon) * r, cfg.L, cfg);
    Jr = (double(Xplus) - double(Xae)) / cfg.jvpEpsilon;
    unaware(q, 1:7) = [energySnr(latentEnergy, energy(r)), ...
        frameSnr(Xte, Xhat), snrQ, predicted, centeredCorrelation(eAE, eQ), ...
        powerRatio(qEnergy, energy(r)), powerRatio(qEnergy, energy(Jr))];
    energyG0(q) = powerRatio(energy(Xhat), signalEnergy);
    if q == 1
        selectedResiduals{1} = r;
        psdPower(:, 2) = framePsd(Xhat(psdRows, :));
    elseif q == 4
        selectedResiduals{2} = r;
    end
    noiseCov(:, :, q) = cov(double(r));
    noisePower(q) = energy(r) / numel(r);
    noiseRng{q} = rng;
    R = chol(noiseCov(:, :, q) + 1e-12 * eye(cfg.D));
    noise = single(randn(size(r)) * R);
    Xalt = inferRows(G0, Zte - noise, cfg.L, cfg);
    unaware(q, 8) = frameSnr(Xte, Xalt);
    noise = single(randn(size(r)) * sqrt(noisePower(q)));
    Xalt = inferRows(G0, Zte - noise, cfg.L, cfg);
    unaware(q, 9) = frameSnr(Xte, Xalt);
    fprintf('G0 nq=%d: SNR=%.2f, dự đoán=%.2f, rho=%.3f.\n', ...
        q, unaware(q, 2), predicted, unaware(q, 5));
end
dec_unaware = [table(nq, kbps), array2table(unaware, 'VariableNames', ...
    {'snr_latent', 'snr_out', 'snr_qout', 'snr_pred', 'rho', 'gain_db', ...
    'lin_ratio_db', 'snr_out_gausscov', 'snr_out_iso'})];
timing.unaware = toc(stageTimer);
clear r noise Xalt Xhat Xplus Jr eQ Zhat eAE

%% E. Ma trận nhạy trung bình từ Jacobian sai phân hữu hạn.
stageTimer = tic;
sensitivityRows = randperm(size(Zte, 1), min(cfg.sensitivityFrames, size(Zte, 1)));
Zs = Zte(sensitivityRows, :);
ns = size(Zs, 1);
perturbed = repmat(Zs, cfg.D, 1);
for d = 1:cfg.D
    rows = (d-1)*ns + (1:ns);
    perturbed(rows, d) = perturbed(rows, d) + single(cfg.jacobianStep);
end
Ys = inferRows(G0, Zs, cfg.L, cfg);
Yperturbed = inferRows(G0, perturbed, cfg.L, cfg);
% J có thứ tự: khung, mẫu đầu ra, chiều latent.
J = reshape((double(Yperturbed) - repmat(double(Ys), cfg.D, 1)) ...
    / cfg.jacobianStep, ns, cfg.L, cfg.D);
Jstack = reshape(J, ns*cfg.L, cfg.D);
sensitivityM = (Jstack.' * Jstack) / ns;
sensitivityM = (sensitivityM + sensitivityM.') / 2;
[eigenvectors, eigenvalues] = eig(sensitivityM, 'vector');
[eigenvalues, order] = sort(real(eigenvalues), 'descend');
eigenvalues = max(eigenvalues, 0);
eigenvectors = eigenvectors(:, order);
singval = sqrt(eigenvalues);
fractions = nan(cfg.D, 2);
for j = 1:2
    residual = double(selectedResiduals{j});
    projections = residual * eigenvectors;
    fractions(:, j) = sum(projections.^2, 1).' / energy(residual);
end
dec_sens = table((1:cfg.D).', singval, fractions(:, 1), fractions(:, 2), ...
    'VariableNames', {'i', 'singval', 'frac_r_nq1', 'frac_r_nq4'});
sensitivity = struct('rows', sensitivityRows, 'J', J, 'M', sensitivityM, ...
    'eigenvalues', eigenvalues, 'eigenvectors', eigenvectors, ...
    'singularValues', singval, 'residualEnergyFractions', fractions);
timing.sensitivity = toc(stageTimer);
clear perturbed Yperturbed Ys J Jstack residual projections selectedResiduals

%% F. Giữ encoder và RVQ cố định, chỉ học lại decoder.
stageTimer = tic;
% Lưu các tiền tố trên thiết bị: khoảng 307 MB ở mức tối đa.
trainBank = makePrefixBank(model, idxTr, cfg);
G1 = G0;
G2 = G0;
[G1, lossG1, timeG1, dropoutCounts] = trainDecoder(G1, ...
    trainDevice, trainBank, true, cfg);
[G2, lossG2, timeG2] = trainDecoder(G2, ...
    trainDevice, trainBank, false, cfg);
timing.finetune = toc(stageTimer);
clear trainDevice trainBank

%% G-H. Năng lượng MMSE và phổ trung bình từng khung.
stageTimer = tic;
snrG1 = nan(cfg.M, 1);
snrG2 = nan(cfg.M, 1);
energyG1 = nan(cfg.M, 1);
for q = 1:cfg.M
    Zhat = rvq_decode(model, idxTe(:, 1:q));
    Xhat1 = inferRows(G1, Zhat, cfg.L, cfg);
    Xhat2 = inferRows(G2, Zhat, cfg.L, cfg);
    snrG1(q) = frameSnr(Xte, Xhat1);
    snrG2(q) = frameSnr(Xte, Xhat2);
    energyG1(q) = powerRatio(energy(Xhat1), signalEnergy);
    if q == 1
        psdPower(:, 3) = framePsd(Xhat1(psdRows, :));
    elseif q == 8
        psdPower(:, 4) = framePsd(Xhat1(psdRows, :));
    end
end
mmseG0 = mmsePrediction(dec_unaware.snr_out);
mmseG1 = mmsePrediction(snrG1);
dec_aware = table(nq, kbps, dec_unaware.snr_out, snrG1, snrG2, ...
    energyG0, energyG1, mmseG1, 'VariableNames', ...
    {'nq', 'kbps', 'snr_g0', 'snr_g1', 'snr_g2', 'energy_g0_db', ...
    'energy_g1_db', 'energy_mmse_pred_g1_db'});
energyCheck = table(nq, energyG0, energyG1, mmseG0, mmseG1, ...
    'VariableNames', {'nq', 'energy_g0_db', 'energy_g1_db', ...
    'energy_mmse_pred_g0_db', 'energy_mmse_pred_g1_db'});
f_khz = (0:cfg.L/2).' * cfg.sampleRate / cfg.L / 1000;
psdDb = 10 * log10(max(psdPower, realmin('double')));
dec_psd = [table(f_khz), array2table(psdDb, 'VariableNames', ...
    {'psd_orig', 'psd_g0_nq1', 'psd_g1_nq1', 'psd_g1_nq8'})];
timing.aware = toc(stageTimer);
clear Zhat Xhat1 Xhat2

%% I. Tìm kiếm AbS tham lam theo sai số đầu ra của G1.
stageTimer = tic;
absRows = randperm(size(Xte, 1), min(cfg.absFrames, size(Xte, 1)));
Xabs = Xte(absRows, :);
Zabs = Zte(absRows, :);
idxNN = idxTe(absRows, :);
idxAbs = absEncode(G1, model, Xabs, cfg);
absMetrics = nan(cfg.M, 4);
for q = 1:cfg.M
    Znn = rvq_decode(model, idxNN(:, 1:q));
    Za = rvq_decode(model, idxAbs(:, 1:q));
    Ynn = inferRows(G1, Znn, cfg.L, cfg);
    Ya = inferRows(G1, Za, cfg.L, cfg);
    absMetrics(q, :) = [frameSnr(Xabs, Ynn), frameSnr(Xabs, Ya), ...
        frameSnr(Zabs, Znn), frameSnr(Zabs, Za)];
end
dec_abs = [table(nq), array2table(absMetrics, 'VariableNames', ...
    {'snr_out_nn', 'snr_out_abs', 'snr_latent_nn', 'snr_latent_abs'})];
absResult = struct('rows', absRows, 'idxNN', idxNN, 'idxAbs', idxAbs, ...
    'outputImprovementDb', dec_abs.snr_out_abs - dec_abs.snr_out_nn, ...
    'latentChangeDb', dec_abs.snr_latent_abs - dec_abs.snr_latent_nn);
timing.abs = toc(stageTimer);
clear Xabs Zabs Znn Za Ynn Ya

%% Xuất bảng và hình.
tables = {dec_unaware, dec_aware, dec_abs, dec_sens, dec_psd, dec_train};
tableNames = {'dec_unaware', 'dec_aware', 'dec_abs', 'dec_sens', 'dec_psd', 'dec_train'};
for j = 1:numel(tables)
    writetable(tables{j}, fullfile(resultsDir, [tableNames{j}, '.csv']));
end
stageTimer = tic;
figureFiles = makeFigures(dec_unaware, dec_aware, dec_sens, dec_psd, ...
    dec_abs, dec_train, SNR_AE, figureDir);
timing.figures = toc(stageTimer);

% Lưu mạng trên CPU để mở lại không cần GPU.
E = dlupdate(@gather, E);
G0 = dlupdate(@gather, G0);
G1 = dlupdate(@gather, G1);
G2 = dlupdate(@gather, G2);
training = struct('lossAE', lossAE, 'lossG1', lossG1, 'lossG2', lossG2, ...
    'epochSecondsAE', timeAE, 'epochSecondsG1', timeG1, ...
    'epochSecondsG2', timeG2, 'dropoutCounts', dropoutCounts);
noiseTest = struct('covariance', noiseCov, 'meanSquare', noisePower, ...
    'rngBeforeGaussian', {noiseRng});
finalRng = rng;
timing.beforeSave = toc(experimentTimer);
% Lưu dữ liệu, chỉ số và mạng: tái tạo được mọi mức nq.
savePath = fullfile(resultsDir, 'exp_dec.mat');
save(savePath, 'cfg', 'timing', 'E', 'G0', 'G1', 'G2', 'model', ...
    'Xtr', 'Xte', 'Ztr', 'Zte', 'Xae', 'idxTr', 'idxTe', ...
    'trainSpeakers', 'testSpeakers', 'trainFiles', 'testFiles', ...
    'trainSourceRows', 'testSourceRows', 'SNR_AE', 'signalEnergy', ...
    'latentEnergy', 'aeErrorEnergy', 'training', 'noiseTest', ...
    'sensitivity', 'energyCheck', 'absResult', 'psdRows', 'psdPower', ...
    'dec_unaware', 'dec_aware', 'dec_abs', 'dec_sens', 'dec_psd', ...
    'dec_train', 'figureFiles', 'finalRng', '-v7.3');
timing.totalSeconds = toc(experimentTimer);
save(savePath, 'timing', '-append');
fprintf('\nSNR_AE = %.3f dB; thiết bị: %s.\n', SNR_AE, cfg.device);
format short g
for j = 1:numel(tables)
    fprintf('\n%s\n', tableNames{j});
    disp(tables{j});
end
fprintf('AbS tốt hơn đầu ra ở %d/8 mức; SQNR latent thấp hơn ở %d/8 mức.\n', ...
    nnz(absResult.outputImprovementDb > 0), nnz(absResult.latentChangeDb < 0));
fprintf('Tổng thời gian: %.2f phút. Kết quả: %s\n', timing.totalSeconds/60, savePath);

function [X, sourceRows] = selectFrames(X, limit, threshold)
% Lấy mẫu trước, rồi bỏ khung im lặng; không chuẩn hóa.
sourceRows = randperm(size(X, 1), min(limit, size(X, 1))).';
X = single(X(sourceRows, :));
keep = sum(X.^2, 2) >= threshold;
X = X(keep, :);
sourceRows = sourceRows(keep);
end

function net = makeMLP(nIn, nOut)
net = dlnetwork([
    featureInputLayer(nIn, 'Normalization', 'none', 'Name', 'input')
    fullyConnectedLayer(256, 'WeightsInitializer', 'he', 'Name', 'fc1')
    leakyReluLayer(0.2, 'Name', 'act1')
    fullyConnectedLayer(256, 'WeightsInitializer', 'he', 'Name', 'fc2')
    leakyReluLayer(0.2, 'Name', 'act2')
    fullyConnectedLayer(nOut, 'Name', 'output')]);
end

function A = onDevice(A, useGPU)
A = single(A);
if useGPU, A = gpuArray(A); end
end

function [E, G, losses, seconds] = trainAE(E, G, X, cfg)
% Dữ liệu và mạng cùng thiết bị, định dạng đặc trưng x batch.
n = size(X, 2);
losses = zeros(cfg.aeEpochs, 1);
seconds = zeros(cfg.aeEpochs, 1);
avgE = []; sqE = []; avgG = []; sqG = [];
iteration = 0;
lossFunction = dlaccelerate(@aeGradients);
for epoch = 1:cfg.aeEpochs
    epochTimer = tic;
    order = randperm(n);
    totalLoss = 0;
    for first = 1:cfg.batchSize:n
        rows = order(first:min(first+cfg.batchSize-1, n));
        B = dlarray(X(:, rows), 'CB');
        [loss, gradE, gradG] = dlfeval(lossFunction, E, G, B);
        iteration = iteration + 1;
        [E, avgE, sqE] = adamupdate(E, gradE, avgE, sqE, iteration, cfg.learnRate);
        [G, avgG, sqG] = adamupdate(G, gradG, avgG, sqG, iteration, cfg.learnRate);
        totalLoss = totalLoss + extractdata(loss) * numel(rows);
    end
    losses(epoch) = double(gather(totalLoss)) / n;
    if ~isfinite(losses(epoch)), error('exp_decoder:Loss', 'Loss AE không hữu hạn.'); end
    seconds(epoch) = toc(epochTimer);
    fprintf('AE %2d/%d: MSE=%.6g (%.1f s).\n', epoch, cfg.aeEpochs, losses(epoch), seconds(epoch));
end
end

function [loss, gradE, gradG] = aeGradients(E, G, X)
Y = forward(G, forward(E, X));
loss = mean((Y-X).^2, 'all');
[gradE, gradG] = dlgradient(loss, E.Learnables, G.Learnables);
end

function Y = inferRows(net, X, nOut, cfg)
% predict theo lô 65536, trả ma trận hàng trên CPU.
Y = zeros(size(X, 1), nOut, 'single');
for first = 1:cfg.inferenceBatch:size(X, 1)
    rows = first:min(first+cfg.inferenceBatch-1, size(X, 1));
    B = dlarray(onDevice(X(rows, :).', cfg.useGPU), 'CB');
    P = predict(net, B);
    Y(rows, :) = gather(extractdata(P)).';
end
end

function bank = makePrefixBank(model, indices, cfg)
% Mỗi khối n cột chứa một tiền tố; tránh giải mã lại mỗi epoch.
n = size(indices, 1);
prototype = onDevice(single(0), cfg.useGPU);
bank = zeros(cfg.D, n*cfg.M, 'like', prototype);
prefix = zeros(cfg.D, n, 'like', prototype);
for q = 1:cfg.M
    contribution = model.codebooks{q}(double(indices(:, q)), :).';
    prefix = prefix + onDevice(contribution, cfg.useGPU);
    bank(:, (q-1)*n+(1:n)) = prefix;
end
end

function [G, losses, seconds, dropoutCounts] = trainDecoder(G, X, bank, dropout, cfg)
n = size(X, 2);
losses = zeros(cfg.decoderEpochs, 1);
seconds = zeros(cfg.decoderEpochs, 1);
dropoutCounts = zeros(cfg.M, cfg.decoderEpochs);
avg = []; sq = []; iteration = 0;
lossFunction = dlaccelerate(@decoderGradients);
if dropout, name = 'G1'; else, name = 'G2'; end
for epoch = 1:cfg.decoderEpochs
    epochTimer = tic;
    order = randperm(n);
    totalLoss = 0;
    for first = 1:cfg.batchSize:n
        rows = order(first:min(first+cfg.batchSize-1, n));
        if dropout
            active = randi(cfg.M, 1, numel(rows));
        else
            active = ones(1, numel(rows));
        end
        dropoutCounts(:, epoch) = dropoutCounts(:, epoch) ...
            + accumarray(active(:), 1, [cfg.M, 1]);
        % Chọn tiền tố tương đương mặt nạ stage <= nq cho từng mẫu.
        Q = dlarray(bank(:, rows+(active-1)*n), 'CB');
        T = dlarray(X(:, rows), 'CB');
        [loss, grad] = dlfeval(lossFunction, G, Q, T);
        iteration = iteration + 1;
        [G, avg, sq] = adamupdate(G, grad, avg, sq, iteration, cfg.learnRate);
        totalLoss = totalLoss + extractdata(loss) * numel(rows);
    end
    losses(epoch) = double(gather(totalLoss)) / n;
    if ~isfinite(losses(epoch)), error('exp_decoder:Loss', 'Loss decoder không hữu hạn.'); end
    seconds(epoch) = toc(epochTimer);
    fprintf('%s %d/%d: MSE=%.6g (%.1f s).\n', name, epoch, cfg.decoderEpochs, losses(epoch), seconds(epoch));
end
end

function [loss, grad] = decoderGradients(G, Z, X)
Y = forward(G, Z);
loss = mean((Y-X).^2, 'all');
grad = dlgradient(loss, G.Learnables);
end

function indices = absEncode(G, model, X, cfg)
% Tối đa 65536 ứng viên; tính khoảng cách ngay trên thiết bị.
n = size(X, 1);
T = onDevice(X.', cfg.useGPU);
prefix = zeros(cfg.D, n, 'like', T);
indices = zeros(n, cfg.M, 'uint16');
framesPerChunk = max(1, floor(cfg.inferenceBatch/cfg.K));
for q = 1:cfg.M
    codebook = onDevice(model.codebooks{q}.', cfg.useGPU);
    for first = 1:framesPerChunk:n
        rows = first:min(first+framesPerChunk-1, n);
        b = numel(rows);
        candidates = reshape(prefix(:, rows), cfg.D, b, 1) ...
            + reshape(codebook, cfg.D, 1, cfg.K);
        prediction = predict(G, dlarray(reshape(candidates, cfg.D, b*cfg.K), 'CB'));
        errors = reshape(extractdata(prediction), cfg.L, b, cfg.K) ...
            - reshape(T(:, rows), cfg.L, b, 1);
        distances = reshape(sum(errors.^2, 1), b, cfg.K);
        [~, best] = min(distances, [], 2);
        chosen = gather(best);
        indices(rows, q) = uint16(chosen);
        prefix(:, rows) = prefix(:, rows) + codebook(:, chosen);
    end
    fprintf('AbS: xong tầng %d/%d (%d khung).\n', q, cfg.M, n);
end
end

function value = energy(X)
value = 0;
for first = 1:65536:size(X, 1)
    rows = first:min(first+65535, size(X, 1));
    B = double(X(rows, :));
    value = value + sum(B.^2, 'all');
end
end

function value = frameSnr(X, Y)
signal = 0; noise = 0;
for first = 1:65536:size(X, 1)
    rows = first:min(first+65535, size(X, 1));
    B = double(X(rows, :));
    R = B - double(Y(rows, :));
    signal = signal + sum(B.^2, 'all');
    noise = noise + sum(R.^2, 'all');
end
value = energySnr(signal, noise);
end

function value = energySnr(signal, noise)
value = powerRatio(signal, noise);
end

function value = powerRatio(numerator, denominator)
% Giữ Inf và NaN để không che trường hợp suy biến.
value = 10 * log10(numerator / denominator);
end

function rho = centeredCorrelation(A, B)
% Pearson trên toàn bộ phần tử, không nhầm với cosine.
sumA = 0; sumB = 0; squareA = 0; squareB = 0; cross = 0;
for first = 1:65536:size(A, 1)
    rows = first:min(first+65535, size(A, 1));
    a = double(A(rows, :)); b = double(B(rows, :));
    sumA = sumA + sum(a, 'all'); sumB = sumB + sum(b, 'all');
    squareA = squareA + sum(a.^2, 'all');
    squareB = squareB + sum(b.^2, 'all');
    cross = cross + sum(a.*b, 'all');
end
count = numel(A);
denominator = sqrt(max(0, squareA-sumA^2/count) * max(0, squareB-sumB^2/count));
rho = (cross-sumA*sumB/count) / denominator;
if isfinite(rho), rho = max(-1, min(1, rho)); end
end

function prediction = mmsePrediction(snrDb)
% SNR âm không cho dự đoán năng lượng MMSE thực.
p = 1 - 10.^(-snrDb/10);
prediction = nan(size(p));
prediction(p >= 0) = 10 * log10(p(p >= 0));
end

function P = framePsd(X)
% Phổ từng khung Hann; không nối các khung đã xáo trộn.
window = hann(size(X, 2));
F = fft(double(X).*window.', [], 2);
P = mean(abs(F(:, 1:size(X, 2)/2+1)).^2, 1).';
end

function files = makeFigures(U, A, S, P, B, T, aeSnr, directory)
red = [0.784, 0.063, 0.180]; blue = [0.1, 0.3, 0.7];
gray = [0.45, 0.45, 0.45]; orange = [0.9, 0.5, 0.1];
files = cell(7, 2);

f = newFigure([100, 100, 860, 520]); ax = axes(f);
plot(ax, U.nq, A.snr_g0, '-o', 'Color', gray, 'LineWidth', 1.4); hold(ax, 'on');
plot(ax, U.nq, A.snr_g1, '-s', 'Color', red, 'LineWidth', 1.4);
plot(ax, U.nq, A.snr_g2, '-^', 'Color', blue, 'LineWidth', 1.4);
plot(ax, U.nq, U.snr_latent, '-d', 'Color', orange, 'LineWidth', 1.4);
yline(ax, aeSnr, '--', 'Trần autoencoder', 'Color', gray, 'LineWidth', 1.2, ...
    'FontName', 'Arial', 'FontSize', 11);
plot(ax, U.nq, U.snr_pred, ':', 'Color', red, 'LineWidth', 1.8);
xlabel(ax, 'Số tầng lượng tử nq'); ylabel(ax, 'SNR (dB)');
title(ax, 'Ảnh hưởng của lượng tử hóa qua bộ giải mã');
legend(ax, {'G0: chưa thích nghi', 'G1: thích nghi nhiều mức', ...
    'G2: chuyên mức 1', 'SQNR latent', 'Trần autoencoder', 'Dự đoán tổng sai số'}, ...
    'Location', 'best');
xticks(ax, U.nq); files(1, :) = exportFigure(f, directory, 'dec_snr_vs_nq');

f = newFigure([100, 100, 860, 520]); ax = axes(f);
bars = bar(ax, U.nq, [U.snr_out, U.snr_out_gausscov, U.snr_out_iso], 'grouped');
bars(1).FaceColor = red; bars(2).FaceColor = blue; bars(3).FaceColor = orange;
xlabel(ax, 'Số tầng lượng tử nq'); ylabel(ax, 'SNR đầu ra (dB)');
title(ax, 'Cấu trúc nhiễu và chất lượng đầu ra G0');
legend(ax, {'Sai số RVQ', 'Gauss cùng hiệp phương sai', 'Gauss đẳng hướng'}, 'Location', 'best');
xticks(ax, U.nq); files(2, :) = exportFigure(f, directory, 'dec_noise_type');

f = newFigure([100, 100, 1100, 470]);
layout = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(layout); bar(ax, S.i, S.singval, 'FaceColor', red);
xlabel(ax, 'Hướng riêng i'); ylabel(ax, 'Căn trị riêng của M');
title(ax, 'Phổ độ nhạy của Jacobian');
ax = nexttile(layout);
plot(ax, S.i, S.frac_r_nq1, '-o', 'Color', red, 'LineWidth', 1.4); hold(ax, 'on');
plot(ax, S.i, S.frac_r_nq4, '-s', 'Color', blue, 'LineWidth', 1.4);
xlabel(ax, 'Hướng riêng i'); ylabel(ax, 'Tỷ phần năng lượng sai số');
title(ax, 'Phân bố năng lượng theo hướng riêng'); legend(ax, {'nq = 1', 'nq = 4'}, 'Location', 'best');
files(3, :) = exportFigure(f, directory, 'dec_sensitivity');

f = newFigure([100, 100, 860, 520]); ax = axes(f);
plot(ax, A.nq, A.energy_g0_db, '-o', 'Color', gray, 'LineWidth', 1.4); hold(ax, 'on');
plot(ax, A.nq, A.energy_g1_db, '-s', 'Color', red, 'LineWidth', 1.4);
plot(ax, A.nq, A.energy_mmse_pred_g1_db, '--^', 'Color', blue, 'LineWidth', 1.4);
xlabel(ax, 'Số tầng lượng tử nq'); ylabel(ax, 'Năng lượng đầu ra / gốc (dB)');
title(ax, 'Kiểm tra quan hệ năng lượng MMSE');
legend(ax, {'G0', 'G1', 'Dự đoán MMSE của G1'}, 'Location', 'best');
xticks(ax, A.nq); files(4, :) = exportFigure(f, directory, 'dec_energy');

f = newFigure([100, 100, 860, 520]); ax = axes(f);
plot(ax, P.f_khz, P.psd_orig, '-', 'Color', gray, 'LineWidth', 1.5); hold(ax, 'on');
plot(ax, P.f_khz, P.psd_g0_nq1, '-o', 'Color', blue, 'LineWidth', 1.2, 'MarkerSize', 3);
plot(ax, P.f_khz, P.psd_g1_nq1, '-s', 'Color', red, 'LineWidth', 1.2, 'MarkerSize', 3);
plot(ax, P.f_khz, P.psd_g1_nq8, '--', 'Color', orange, 'LineWidth', 1.5);
xlabel(ax, 'Tần số (kHz)'); ylabel(ax, 'Công suất khung Hann (dB)');
title(ax, 'Phổ trung bình từng khung 64 mẫu');
legend(ax, {'Gốc', 'G0, nq = 1', 'G1, nq = 1', 'G1, nq = 8'}, 'Location', 'best');
xlim(ax, [0, 8]); files(5, :) = exportFigure(f, directory, 'dec_psd');

f = newFigure([100, 100, 1100, 470]);
layout = tiledlayout(f, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(layout);
plot(ax, B.nq, B.snr_out_nn, '-o', 'Color', blue, 'LineWidth', 1.4); hold(ax, 'on');
plot(ax, B.nq, B.snr_out_abs, '-s', 'Color', red, 'LineWidth', 1.4);
xlabel(ax, 'Số tầng lượng tử nq'); ylabel(ax, 'SNR đầu ra G1 (dB)');
title(ax, 'Tìm kiếm theo sai số đầu ra'); legend(ax, {'Láng giềng gần nhất', 'AbS'}, 'Location', 'best');
xticks(ax, B.nq);
ax = nexttile(layout);
plot(ax, B.nq, B.snr_latent_nn, '-o', 'Color', blue, 'LineWidth', 1.4); hold(ax, 'on');
plot(ax, B.nq, B.snr_latent_abs, '-s', 'Color', red, 'LineWidth', 1.4);
xlabel(ax, 'Số tầng lượng tử nq'); ylabel(ax, 'SQNR latent (dB)');
title(ax, 'Sai số latent trên cùng tập khung'); legend(ax, {'Láng giềng gần nhất', 'AbS'}, 'Location', 'best');
xticks(ax, B.nq); files(6, :) = exportFigure(f, directory, 'dec_abs');

f = newFigure([100, 100, 760, 460]); ax = axes(f);
semilogy(ax, T.epoch, T.loss_ae, '-o', 'Color', red, 'LineWidth', 1.4);
xlabel(ax, 'Epoch'); ylabel(ax, 'MSE huấn luyện'); title(ax, 'Đường học autoencoder');
xticks(ax, T.epoch); files(7, :) = exportFigure(f, directory, 'dec_train');
end

function f = newFigure(position)
f = figure('Color', 'w', 'Position', position, 'Visible', 'off', ...
    'DefaultAxesFontName', 'Arial', 'DefaultAxesFontSize', 11, ...
    'DefaultTextFontName', 'Arial', 'DefaultTextFontSize', 11);
end

function files = exportFigure(f, directory, name)
axesList = findall(f, 'Type', 'axes');
for j = 1:numel(axesList)
    ax = axesList(j);
    set(ax, 'FontName', 'Arial', 'FontSize', 11, 'Color', 'w');
    ax.Toolbar = [];
    grid(ax, 'on'); box(ax, 'on');
end
set(findall(f, '-property', 'FontName'), 'FontName', 'Arial');
set(findall(f, '-property', 'FontSize'), 'FontSize', 11);
files = {fullfile(directory, [name, '.png']), fullfile(directory, [name, '.pdf'])};
exportgraphics(f, files{1}, 'Resolution', 200, 'BackgroundColor', 'white');
exportgraphics(f, files{2}, 'ContentType', 'vector', 'BackgroundColor', 'white');
close(f);
end
