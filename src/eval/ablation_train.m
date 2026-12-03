function out = ablation_train(cfgIn)
%ABLATION_TRAIN Huấn luyện đầu-cuối codec MLP thu nhỏ có RVQ với cấu hình tùy chọn (việc C3).
%   out = ablation_train(cfg) chép thuật toán của src/baseline/exp_train_steps.m (STE, commitment,
%   EMA codebook + hồi sinh mã chết, quantizer dropout, Adam) nhưng là HÀM: các trường của cfg ghi đè
%   cấu hình gốc. Bỏ phần vẽ hình, snapshot và báo cáo iteration 1 cho nhanh; không sửa file gốc.
%   Trả về struct:
%     out.cfg        cấu hình đầy đủ đã dùng
%     out.epochSnr   (epochs+1) x (M+2): [epoch, SNR test n_q = 1..M, SNR không lượng tử]
%     out.snr        1 x M, SNR test (dB) cuối cùng theo n_q
%     out.perplexity 1 x M, perplexity từng tầng trên tập test (mã hóa đủ M tầng)
%     out.deadTotal  tổng số mã được hồi sinh trong cả quá trình
%     out.seconds    thời gian chạy
%   Ví dụ: out = ablation_train(struct('D', 8, 'epochs', 3));
if nargin < 1, cfgIn = struct; end
t0 = tic;
evalDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(evalDir));
addpath(fullfile(projectRoot, 'src', 'baseline'));
rng(0);
warning('off', 'stats:kmeans:FailedToConverge');

% Cấu hình gốc của exp_train_steps.m (riêng epochs mặc định 3 theo TASKS.md).
cfg = struct('L', 64, 'D', 16, 'K', 256, 'M', 8, 'fs', 16000, ...
    'trainFiles', 300, 'testFiles', 20, 'maxTrainFrames', 300000, ...
    'maxTestFrames', 50000, 'silenceEnergy', 1e-6, ...
    'batchSize', 1024, 'epochs', 3, 'learnRate', 1e-3, ...
    'beta', 0.25, 'gamma', 0.99, 'epsLaplace', 1e-5, 'deadThreshold', 0.05, ...
    'dropoutProb', 1.0, 'initFrames', 20000);
for f = fieldnames(cfgIn).'
    assert(isfield(cfg, f{1}), 'ablation_train: không có tham số "%s"', f{1});
    cfg.(f{1}) = cfgIn.(f{1});
end
cfg.useGPU = canUseGPU;
if cfg.useGPU, gpurng(0); end

%% B0. Dữ liệu: chia theo người nói, chuẩn hóa bằng MỘT hệ số RMS chung.
subsetDir = fullfile(projectRoot, 'data', 'librispeech', 'LibriSpeech', 'dev-clean');
listing = dir(subsetDir);
names = string({listing([listing.isdir]).name});
spk = sort(str2double(names(~isnan(str2double(names)))));
split = floor(0.8 * numel(spk));
dataRoot = fullfile(projectRoot, 'data', 'librispeech');
Xtr = load_librispeech_frames(dataRoot, spk(1:split), cfg.trainFiles, cfg.L);
Xte = load_librispeech_frames(dataRoot, spk(split+1:end), cfg.testFiles, cfg.L);
Xtr = keepVoiced(Xtr, cfg.maxTrainFrames, cfg.silenceEnergy);
Xte = keepVoiced(Xte, cfg.maxTestFrames, cfg.silenceEnergy);
scale = sqrt(mean(Xtr.^2, 'all'));
Xtr = Xtr / scale; Xte = Xte / scale;

%% B1. Khởi tạo: He + k-means codebook trên latent ban đầu.
E = makeMLP(cfg.L, cfg.D);
G = makeMLP(cfg.D, cfg.L);
if cfg.useGPU
    E = dlupdate(@gpuArray, E); G = dlupdate(@gpuArray, G);
end
Z0 = gather(extractdata(predict(E, dlarray(dev(Xtr(1:cfg.initFrames, :).', cfg), 'CB')))).';
init = rvq_fit(double(Z0), cfg.K, cfg.M, struct('maxTrain', cfg.initFrames, 'maxIter', 30));
C = cell(1, cfg.M); Nema = cell(1, cfg.M); Mema = cell(1, cfg.M);
for m = 1:cfg.M
    C{m} = dev(init.codebooks{m}.', cfg);
    Nema{m} = dev(ones(1, cfg.K), cfg);
    Mema{m} = C{m};
end

%% B2-B7. Vòng lặp huấn luyện (giống exp_train_steps.m).
n = size(Xtr, 1);
avgE = []; sqE = []; avgG = []; sqG = [];
epochSnr = nan(cfg.epochs + 1, cfg.M + 2);
epochSnr(1, :) = [0, evalSnr(E, G, C, Xte, cfg)];
deadTotal = 0;
it = 0;
for epoch = 1:cfg.epochs
    order = randperm(n);
    for first = 1:cfg.batchSize:n
        it = it + 1;
        rows = order(first:min(first + cfg.batchSize - 1, n));
        X = dlarray(dev(Xtr(rows, :).', cfg), 'CB');
        B = numel(rows);
        nq = cfg.M * ones(1, B);
        drop = rand(1, B) < cfg.dropoutProb;
        nq(drop) = randi(cfg.M, 1, nnz(drop));
        mask = dev(single((1:cfg.M).' <= nq), cfg);
        [Lrec, ~, gradE, gradG, R, idx] = dlfeval(@modelGradients, E, G, X, C, mask, cfg.beta);
        [E, avgE, sqE] = adamupdate(E, gradE, avgE, sqE, it, cfg.learnRate);
        [G, avgG, sqG] = adamupdate(G, gradG, avgG, sqG, it, cfg.learnRate);
        for m = 1:cfg.M
            onehot = dev(single(idx(m, :) == (1:cfg.K).'), cfg);
            cnt = sum(onehot, 2).';
            Nema{m} = cfg.gamma * Nema{m} + (1 - cfg.gamma) * cnt;
            Mema{m} = cfg.gamma * Mema{m} + (1 - cfg.gamma) * (R{m} * onehot.');
            tot = sum(Nema{m});
            Ns = (Nema{m} + cfg.epsLaplace) / (tot + cfg.K * cfg.epsLaplace) * tot;
            C{m} = Mema{m} ./ Ns;
            isDead = Nema{m} < cfg.deadThreshold;
            if any(isDead)
                pick = randi(B, 1, nnz(isDead));
                C{m}(:, isDead) = R{m}(:, pick);
                Mema{m}(:, isDead) = R{m}(:, pick);
                Nema{m}(isDead) = 1;
                deadTotal = deadTotal + nnz(isDead);
            end
        end
    end
    lr = double(gather(extractdata(Lrec)));
    assert(isfinite(lr), 'ablation_train: loss không hữu hạn');
    epochSnr(epoch + 1, :) = [epoch, evalSnr(E, G, C, Xte, cfg)];
    fprintf('  Epoch %d: Lrec=%.4f, SNR test (nq=1/%d) = %.2f/%.2f dB\n', ...
        epoch, lr, cfg.M, epochSnr(epoch+1, 2), epochSnr(epoch+1, cfg.M+1));
end

out.cfg = cfg;
out.epochSnr = epochSnr;
out.snr = epochSnr(end, 2:cfg.M + 1);
out.perplexity = testPerplexity(E, C, Xte, cfg);
out.deadTotal = deadTotal;
out.seconds = toc(t0);
end

%% ---------------- Hàm cục bộ (chép từ exp_train_steps.m) ----------------
function [Lrec, Lcom, gradE, gradG, R, idx] = modelGradients(E, G, X, C, mask, beta)
Z = forward(E, X);
z = extractdata(Z);
[Q, R, idx] = rvqForward(z, C);
zq = sum(Q .* reshape(mask.', 1, [], size(mask, 1)), 3);
Zste = Z + (zq - z);
Xhat = forward(G, Zste);
Lrec = mean((Xhat - X).^2, 'all');
Lcom = mean((Z - zq).^2, 'all');
[gradE, gradG] = dlgradient(Lrec + beta * Lcom, E.Learnables, G.Learnables);
end

function [Q, R, idx] = rvqForward(z, C)
M = numel(C); [D, B] = size(z);
Q = zeros(D, B, M, 'like', z); R = cell(1, M); idx = zeros(M, B);
r = z;
for m = 1:M
    R{m} = r;
    d = sum(C{m}.^2, 1).' - 2 * (C{m}.' * r);
    [~, k] = min(d, [], 1);
    Q(:, :, m) = C{m}(:, k);
    r = r - Q(:, :, m);
    idx(m, :) = gather(k);
end
end

function out = evalSnr(E, G, C, X, cfg)
num = sum(double(X).^2, 'all');
err = zeros(1, cfg.M + 1);
for first = 1:20000:size(X, 1)
    rows = first:min(first + 19999, size(X, 1));
    x = dev(X(rows, :).', cfg);
    z = extractdata(predict(E, dlarray(x, 'CB')));
    Q = rvqForward(z, C);
    zq = cumsum(Q, 3);
    for m = 1:cfg.M
        y = extractdata(predict(G, dlarray(zq(:, :, m), 'CB')));
        err(m) = err(m) + gather(sum(double(y - x).^2, 'all'));
    end
    y = extractdata(predict(G, dlarray(z, 'CB')));
    err(end) = err(end) + gather(sum(double(y - x).^2, 'all'));
end
out = 10 * log10(num ./ err);
end

function p = testPerplexity(E, C, X, cfg)
% Perplexity exp(H) của chỉ số từng tầng trên toàn tập test.
counts = zeros(cfg.M, cfg.K);
for first = 1:20000:size(X, 1)
    rows = first:min(first + 19999, size(X, 1));
    z = extractdata(predict(E, dlarray(dev(X(rows, :).', cfg), 'CB')));
    [~, ~, idx] = rvqForward(z, C);
    for m = 1:cfg.M
        counts(m, :) = counts(m, :) + accumarray(idx(m, :).', 1, [cfg.K 1]).';
    end
end
p = zeros(1, cfg.M);
for m = 1:cfg.M
    q = counts(m, :) / sum(counts(m, :)); q = q(q > 0);
    p(m) = exp(-sum(q .* log(q)));
end
end

function A = dev(A, cfg)
A = single(A);
if cfg.useGPU, A = gpuArray(A); end
end

function X = keepVoiced(X, limit, threshold)
X = single(X(randperm(size(X, 1), min(limit, size(X, 1))), :));
X = X(sum(X.^2, 2) >= threshold, :);
end

function net = makeMLP(nIn, nOut)
net = dlnetwork([
    featureInputLayer(nIn, 'Normalization', 'none')
    fullyConnectedLayer(256, 'WeightsInitializer', 'he')
    leakyReluLayer(0.2)
    fullyConnectedLayer(256, 'WeightsInitializer', 'he')
    leakyReluLayer(0.2)
    fullyConnectedLayer(nOut)]);
end
