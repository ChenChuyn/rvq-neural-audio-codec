% Huấn luyện ĐẦU-CUỐI codec MLP thu nhỏ có RVQ và ghi log từng bước,
% để minh họa quá trình huấn luyện trong báo cáo/slide:
%   B1 khởi tạo (He + k-means codebook)   B2 lan truyền xuôi + RVQ
%   B3 hàm mất mát (tái tạo + commitment) B4 lan truyền ngược qua STE
%   B5 cập nhật Adam                       B6 cập nhật codebook EMA + hồi sinh mã chết
%   B7 quantizer dropout                   B8 đánh giá trên tập test theo epoch
% Ra: results/train_*.csv, results/train_steps.mat, results/figures/train_*.{png,pdf}
baselineDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(baselineDir));
addpath(baselineDir);
rng(0);
warning('off', 'stats:kmeans:FailedToConverge');

cfg = struct('L', 64, 'D', 16, 'K', 256, 'M', 8, 'fs', 16000, ...
    'trainFiles', 300, 'testFiles', 20, 'maxTrainFrames', 300000, ...
    'maxTestFrames', 50000, 'silenceEnergy', 1e-6, ...
    'batchSize', 1024, 'epochs', 10, 'learnRate', 1e-3, ...
    'beta', 0.25, 'gamma', 0.99, 'epsLaplace', 1e-5, 'deadThreshold', 0.05, ...
    'dropoutProb', 1.0, 'initFrames', 20000, 'logEvery', 1);
cfg.useGPU = canUseGPU;
if cfg.useGPU, gpurng(0); end
resultsDir = fullfile(projectRoot, 'results');
figureDir = fullfile(resultsDir, 'figures');
if ~isfolder(figureDir), mkdir(figureDir); end

%% B0. Dữ liệu: chia theo người nói, chuẩn hóa bằng MỘT hệ số RMS chung.
subsetDir = fullfile(projectRoot, 'data', 'librispeech', 'LibriSpeech', 'dev-clean');
listing = dir(subsetDir);
names = string({listing([listing.isdir]).name});
spk = sort(str2double(names(~isnan(str2double(names)))));
split = floor(0.8 * numel(spk));
dataRoot = fullfile(projectRoot, 'data', 'librispeech');
Xtr = load_librispeech_frames(dataRoot, spk(1:split), cfg.trainFiles, cfg.L);
[Xte, testFiles] = load_librispeech_frames(dataRoot, spk(split+1:end), cfg.testFiles, cfg.L);
Xtr = keepVoiced(Xtr, cfg.maxTrainFrames, cfg.silenceEnergy);
Xte = keepVoiced(Xte, cfg.maxTestFrames, cfg.silenceEnergy);
scale = sqrt(mean(Xtr.^2, 'all'));          % x <- x/s: loss MSE ~ 1 lúc đầu, SNR không đổi
Xtr = Xtr / scale; Xte = Xte / scale;
fprintf('Train %d khung, test %d khung, s = %.4g.\n', size(Xtr,1), size(Xte,1), scale);
% Đoạn thoại liên tục 0,2 s để xem dạng sóng tái tạo qua các bước.
[snipAudio, ~] = audioread(testFiles{1});
snipStart = find(abs(snipAudio) > 0.05, 1);
snip = single(snipAudio(snipStart:snipStart + 50*cfg.L - 1)).' / scale;
snipFrames = reshape(snip, cfg.L, []);       % L x 50

%% B1. Khởi tạo: trọng số He; codebook = k-means trên latent của encoder ban đầu.
E = makeMLP(cfg.L, cfg.D);
G = makeMLP(cfg.D, cfg.L);
if cfg.useGPU
    E = dlupdate(@gpuArray, E); G = dlupdate(@gpuArray, G);
end
Z0 = gather(extractdata(predict(E, dlarray(dev(Xtr(1:cfg.initFrames, :).', cfg), 'CB')))).';
init = rvq_fit(double(Z0), cfg.K, cfg.M, struct('maxTrain', cfg.initFrames, 'maxIter', 30));
C = cell(1, cfg.M); Nema = cell(1, cfg.M); Mema = cell(1, cfg.M);
for m = 1:cfg.M
    C{m} = dev(init.codebooks{m}.', cfg);       % D x K
    Nema{m} = dev(ones(1, cfg.K), cfg);
    Mema{m} = C{m};
end
snapIters = [0 20 200];                         % thêm iteration cuối ở cuối vòng lặp
snaps = struct('iter', {}, 'wave', {}, 'Z', {}, 'C1', {});
snaps(end+1) = takeSnapshot(0, E, G, C, snipFrames, Xte, cfg);

%% B2-B7. Vòng lặp huấn luyện.
n = size(Xtr, 1);
itersPerEpoch = ceil(n / cfg.batchSize);
total = cfg.epochs * itersPerEpoch;
logRows = nan(total, 9 + cfg.M);   % iter epoch Lrec Lcommit Ltotal gE gG dead snr | perplexity_m
avgE = []; sqE = []; avgG = []; sqG = [];
epochSnr = nan(cfg.epochs + 1, cfg.M + 2);   % epoch | SNR(nq=1..M) | SNR không lượng tử
epochSnr(1, :) = [0, evalSnr(E, G, C, Xte, cfg)];
gradFn = @modelGradients;  % không dlaccelerate: hàm trả về cell và chỉ số CPU
it = 0;
for epoch = 1:cfg.epochs
    order = randperm(n);
    for first = 1:cfg.batchSize:n
        it = it + 1;
        rows = order(first:min(first + cfg.batchSize - 1, n));
        X = dlarray(dev(Xtr(rows, :).', cfg), 'CB');
        B = numel(rows);
        % B7: mỗi khung lấy n_q ~ U{1..M} với xác suất p, còn lại dùng đủ M tầng.
        nq = cfg.M * ones(1, B);
        drop = rand(1, B) < cfg.dropoutProb;
        nq(drop) = randi(cfg.M, 1, nnz(drop));
        mask = dev(single((1:cfg.M).' <= nq), cfg);       % M x B
        [Lrec, Lcom, gradE, gradG, R, idx] = dlfeval(gradFn, E, G, X, C, mask, cfg.beta);
        if it == 1
            onestep = firstStepReport(E, G, X, C, mask, cfg, Lrec, Lcom, gradE, gradG, R, idx);
        end
        % B5: Adam.
        [E, avgE, sqE] = adamupdate(E, gradE, avgE, sqE, it, cfg.learnRate);
        [G, avgG, sqG] = adamupdate(G, gradG, avgG, sqG, it, cfg.learnRate);
        % B6: EMA codebook trên phần dư của từng tầng, hồi sinh mã chết.
        perp = zeros(1, cfg.M); dead = 0;
        for m = 1:cfg.M
            onehot = dev(single(idx(m, :) == (1:cfg.K).'), cfg);   % K x B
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
                dead = dead + nnz(isDead);
            end
            p = cnt / B; p = p(p > 0);
            perp(m) = gather(exp(-sum(p .* log(p))));
        end
        lr = double(gather(extractdata(Lrec))); lc = double(gather(extractdata(Lcom)));
        logRows(it, :) = [it, epoch, lr, lc, lr + cfg.beta * lc, ...
            gradNorm(gradE), gradNorm(gradG), dead, -10*log10(lr), perp];
        if any(it == snapIters)
            snaps(end+1) = takeSnapshot(it, E, G, C, snipFrames, Xte, cfg); %#ok<SAGROW>
        end
    end
    epochSnr(epoch + 1, :) = [epoch, evalSnr(E, G, C, Xte, cfg)];
    fprintf('Epoch %2d: Lrec=%.4f, Lcommit=%.4f, SNR test (nq=1/%d/không lượng tử) = %.2f/%.2f/%.2f dB\n', ...
        epoch, lr, lc, cfg.M, epochSnr(epoch+1, 2), epochSnr(epoch+1, cfg.M+1), epochSnr(epoch+1, end));
end
snaps(end+1) = takeSnapshot(it, E, G, C, snipFrames, Xte, cfg);
assert(all(isfinite(logRows(:, 3:5)), 'all'), 'exp_train_steps: loss không hữu hạn');

%% Ghi kết quả.
perpNames = arrayfun(@(m) sprintf('perp%d', m), 1:cfg.M, 'UniformOutput', false);
T = array2table(logRows, 'VariableNames', [{'iter','epoch','L_rec','L_commit','L_total', ...
    'gnorm_E','gnorm_G','dead','snr_batch'}, perpNames]);
writetable(T(1:cfg.logEvery:end, :), fullfile(resultsDir, 'train_log.csv'));
snrNames = arrayfun(@(m) sprintf('snr_nq%d', m), 1:cfg.M, 'UniformOutput', false);
writetable(array2table(epochSnr, 'VariableNames', [{'epoch'}, snrNames, {'snr_noquant'}]), ...
    fullfile(resultsDir, 'train_epoch_snr.csv'));
writetable(onestep.table, fullfile(resultsDir, 'train_onestep.csv'));
save(fullfile(resultsDir, 'train_steps.mat'), 'cfg', 'T', 'epochSnr', 'snaps', 'onestep', 'scale');
makeFigures(T, epochSnr, snaps, onestep, cfg, figureDir, snip);
fprintf('Xong: %d iteration, SNR test cuối (nq=%d) = %.2f dB.\n', it, cfg.M, epochSnr(end, cfg.M+1));

%% ---------------- Hàm cục bộ ----------------
function [Lrec, Lcom, gradE, gradG, R, idx] = modelGradients(E, G, X, C, mask, beta)
% B2 xuôi: z = E(x); r_0 = z; q_m = c_{k*}, k* = argmin ||r_{m-1} - c_k||; r_m = r_{m-1} - q_m.
Z = forward(E, X);
z = extractdata(Z);
[Q, R, idx] = rvqForward(z, C);          % Q: D x B x M (đóng góp từng tầng)
zq = sum(Q .* reshape(mask.', 1, [], size(mask, 1)), 3);
% B4 STE: giá trị = zq, đạo hàm đi thẳng về z (sg = extractdata).
Zste = Z + (zq - z);
Xhat = forward(G, Zste);
% B3: L = ||x - x^||^2 + beta ||z - sg(zq)||^2 (codebook học bằng EMA, không bằng gradient).
Lrec = mean((Xhat - X).^2, 'all');
Lcom = mean((Z - zq).^2, 'all');
[gradE, gradG] = dlgradient(Lrec + beta * Lcom, E.Learnables, G.Learnables);
end

function [Q, R, idx] = rvqForward(z, C)
M = numel(C); [D, B] = size(z);
Q = zeros(D, B, M, 'like', z); R = cell(1, M); idx = zeros(M, B);
r = z;
for m = 1:M
    R{m} = r;                              % phần dư ĐẦU VÀO tầng m (dùng cho EMA)
    d = sum(C{m}.^2, 1).' - 2 * (C{m}.' * r);   % ||c||^2 - 2 c'r (bỏ ||r||^2 không đổi argmin)
    [~, k] = min(d, [], 1);
    Q(:, :, m) = C{m}(:, k);
    r = r - Q(:, :, m);
    idx(m, :) = gather(k);
end
end

function s = firstStepReport(E, G, X, C, mask, cfg, Lrec, Lcom, gradE, gradG, R, idx)
% Bảng số của ĐÚNG iteration 1 cho một khung, và kiểm tra STE bằng số.
x = X(:, 1);
z = extractdata(forward(E, x));
rn = zeros(cfg.M + 1, 1); rn(1) = gather(norm(z));
r = z;
for m = 1:cfg.M
    r = r - C{m}(:, idx(m, 1)); rn(m + 1) = gather(norm(r));
end
% STE: dL/dz (qua đường tắt) phải bằng dL/dzq khi đưa zq trực tiếp vào decoder.
z0 = extractdata(forward(E, X));
Q0 = rvqForward(z0, C);
zq0 = sum(Q0 .* reshape(mask.', 1, [], size(mask, 1)), 3);
[gz, gq] = dlfeval(@steCheck, G, dlarray(z0, 'CB'), dlarray(zq0, 'CB'), X);
relErr = gather(norm(gz(:) - gq(:)) / norm(gq(:)));
assert(relErr < 1e-4, 'exp_train_steps: STE sai, lệch %.3g', relErr);
stage = (0:cfg.M).';
code = [NaN; idx(:, 1)];
s.table = table(stage, code, rn, 'VariableNames', {'stage', 'code', 'residual_norm'});
s.Lrec = double(gather(extractdata(Lrec)));
s.Lcom = double(gather(extractdata(Lcom)));
s.gE = gradNorm(gradE); s.gG = gradNorm(gradG);
s.steRelErr = relErr; s.nqFirst = sum(gather(mask(:, 1)));
fprintf('Iteration 1: Lrec=%.4f Lcommit=%.4f |gE|=%.3g |gG|=%.3g, STE lệch %.2g\n', ...
    s.Lrec, s.Lcom, s.gE, s.gG, relErr);
end

function [gz, gq] = steCheck(G, Z, Zq, X)
zq = extractdata(Zq);
L1 = mean((forward(G, Z + (zq - extractdata(Z))) - X).^2, 'all');
L2 = mean((forward(G, Zq) - X).^2, 'all');
[gz, gq] = dlgradient(L1 + L2, Z, Zq);   % Z chỉ có trong L1, Zq chỉ có trong L2
gz = extractdata(gz); gq = extractdata(gq);
end

function out = evalSnr(E, G, C, X, cfg)
% SNR tập test theo số tầng n_q = 1..M, và trần không lượng tử G(E(x)).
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

function s = takeSnapshot(it, E, G, C, snipFrames, Xte, cfg)
x = dev(snipFrames, cfg);
z = extractdata(predict(E, dlarray(x, 'CB')));
y = extractdata(predict(G, dlarray(sum(rvqForward(z, C), 3), 'CB')));
Zt = extractdata(predict(E, dlarray(dev(Xte(1:3000, :).', cfg), 'CB')));
s = struct('iter', it, 'wave', gather(y(:)).', 'Z', gather(Zt).', 'C1', gather(C{1}).');
end

function v = gradNorm(g)
v = sqrt(sum(cellfun(@(w) double(gather(sum(extractdata(w).^2, 'all'))), g.Value)));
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

function makeFigures(T, S, snaps, onestep, cfg, dirOut, x)
blue = [0 0.447 0.741]; red = [0.784 0.063 0.18]; gray = [0.6 0.6 0.6];
ep = T.iter / max(T.iter) * cfg.epochs;
sm = @(v) movmean(v, 25);
% 1) Các thành phần loss theo iteration.
f = fig([100 100 900 360]);
tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
nexttile; semilogy(ep, T.L_rec, 'Color', [blue 0.25]); hold on;
semilogy(ep, sm(T.L_rec), 'Color', blue, 'LineWidth', 1.6);
semilogy(ep, cfg.beta * sm(T.L_commit), 'Color', red, 'LineWidth', 1.6);
semilogy(ep, sm(T.L_total), 'k--', 'LineWidth', 1.2);
xlabel('Epoch'); ylabel('Giá trị loss (thang log)');
legend({'L_{rec} (từng lô)', 'L_{rec} (trung bình trượt)', '\beta L_{commit}', 'L_{tổng}'}, 'Location', 'northeast');
title('(a) Hàm mất mát');
nexttile; semilogy(ep, sm(T.gnorm_E), 'Color', blue, 'LineWidth', 1.6); hold on;
semilogy(ep, sm(T.gnorm_G), 'Color', red, 'LineWidth', 1.6);
xlabel('Epoch'); ylabel('||\nabla_\theta L||_2'); legend({'Encoder', 'Decoder'});
title('(b) Chuẩn gradient');
save2(f, dirOut, 'train_loss');
% 2) SNR test theo epoch cho từng n_q.
f = fig([100 100 700 400]); hold on;
cols = parula(cfg.M + 1);
for m = 1:cfg.M
    plot(S(:, 1), S(:, m + 1), '-o', 'Color', cols(m, :), 'LineWidth', 1.3, 'MarkerSize', 4);
end
plot(S(:, 1), S(:, end), 'k--', 'LineWidth', 1.6);
xlabel('Epoch'); ylabel('SNR test (dB)');
legend([arrayfun(@(m) sprintf('n_q=%d', m), 1:cfg.M, 'UniformOutput', false), {'không lượng tử'}], ...
    'Location', 'eastoutside');
title('SNR tập test sau mỗi epoch (epoch 0 = sau khởi tạo k-means)');
save2(f, dirOut, 'train_snr_epochs');
% 3) Perplexity từng tầng + số mã chết được hồi sinh.
f = fig([100 100 900 340]);
tiledlayout(f, 1, 2, 'TileSpacing', 'compact');
nexttile; hold on;
for m = [1 2 4 cfg.M]
    plot(ep, sm(T.(sprintf('perp%d', m))), 'Color', cols(m, :), 'LineWidth', 1.4);
end
yline(cfg.K, ':', 'K'); xlabel('Epoch'); ylabel('Perplexity');
legend(arrayfun(@(m) sprintf('tầng %d', m), [1 2 4 cfg.M], 'UniformOutput', false), 'Location', 'southeast');
title('(a) Mức dùng codebook');
nexttile; bar(accumarray(T.epoch, T.dead), 'FaceColor', red);
xlabel('Epoch'); ylabel('Số mã được hồi sinh'); title('(b) Mã chết (N_k < ngưỡng)');
save2(f, dirOut, 'train_codebook');
% 4) Dạng sóng tái tạo tại các iteration.
f = fig([100 100 900 520]);
tl = tiledlayout(f, numel(snaps), 1, 'TileSpacing', 'tight');
t = (0:numel(snaps(1).wave) - 1) / cfg.fs * 1000;
for j = 1:numel(snaps)
    nexttile; plot(t, x, 'Color', gray, 'LineWidth', 1.0); hold on;
    plot(t, snaps(j).wave, 'Color', red, 'LineWidth', 1.0);
    snr = 10 * log10(sum(x.^2) / sum((x - snaps(j).wave).^2));
    ylabel(sprintf('it %d', snaps(j).iter));
    text(0.99, 0.85, sprintf('SNR = %.1f dB', snr), 'Units', 'normalized', 'HorizontalAlignment', 'right');
    if j < numel(snaps), set(gca, 'XTickLabel', []); end
end
xlabel(tl, 'Thời gian (ms)');
title(tl, 'Đoạn thoại test: gốc (xám) và tái tạo với n_q = 8 (đỏ)');
save2(f, dirOut, 'train_waveforms');
% 5) Latent và codebook tầng 1 chiếu lên 2 thành phần chính.
f = fig([100 100 1000 330]);
tiledlayout(f, 1, numel(snaps), 'TileSpacing', 'compact');
for j = 1:numel(snaps)
    Z = snaps(j).Z; mu = mean(Z, 1);
    [~, ~, V] = svd(Z - mu, 'econ'); P = V(:, 1:2);
    nexttile; scatter((Z - mu) * P(:, 1), (Z - mu) * P(:, 2), 3, gray, 'filled'); hold on;
    scatter((snaps(j).C1 - mu) * P(:, 1), (snaps(j).C1 - mu) * P(:, 2), 10, red, 'filled');
    title(sprintf('iteration %d', snaps(j).iter)); axis equal tight;
end
save2(f, dirOut, 'train_latent_codebook');
fprintf('STE: lệch tương đối %.2g; n_q khung đầu = %d.\n', onestep.steRelErr, onestep.nqFirst);
end

function f = fig(pos)
f = figure('Color', 'w', 'Position', pos, 'Visible', 'off', ...
    'DefaultAxesFontName', 'Arial', 'DefaultAxesFontSize', 11);
end

function save2(f, d, name)
for ax = findall(f, 'Type', 'axes').'
    grid(ax, 'on'); box(ax, 'on');
end
exportgraphics(f, fullfile(d, [name '.png']), 'Resolution', 200, 'BackgroundColor', 'white');
exportgraphics(f, fullfile(d, [name '.pdf']), 'ContentType', 'vector', 'BackgroundColor', 'white');
close(f);
end
