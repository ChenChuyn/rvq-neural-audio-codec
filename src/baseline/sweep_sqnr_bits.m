% Quét SQNR theo số bit/mẫu: PCM đều, VQ đơn tầng và RVQ trên giọng nói LibriSpeech.
% Mục đích: kiểm chứng quy tắc 6,02 dB/bit (theo bit/MẪU, không phải bit/vector) và lợi ích tương quan của VQ.
baselineDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(baselineDir));
addpath(baselineDir);
rng(0, 'twister');
warning('off', 'stats:kmeans:FailedToConverge');
t0 = tic;
dataRoot = fullfile(projectRoot, 'data', 'librispeech');
outDir = fullfile(projectRoot, 'results');

% Chia theo người nói giống baseline_rvq_audio.m (80% train, 20% test).
subsetDir = fullfile(dataRoot, 'LibriSpeech', 'dev-clean');
listing = dir(subsetDir); listing = listing([listing.isdir]);
names = string({listing.name}).';
speakerIds = sort(str2double(names(~cellfun('isempty', regexp(cellstr(names), '^\d+$', 'once')))));
nTrain = floor(0.8 * numel(speakerIds));
% Khung 16 mẫu chia hết cho mọi D cần quét, nên chỉ cần đọc dữ liệu một lần.
X16tr = load_librispeech_frames(dataRoot, speakerIds(1:nTrain), 300, 16);
X16te = load_librispeech_frames(dataRoot, speakerIds(nTrain+1:end), 20, 16);
toFrames = @(X16, D) reshape(X16.', D, []).';   % giữ thứ tự mẫu liên tiếp
xtr = reshape(X16tr.', [], 1); xte = reshape(X16te.', [], 1);
sqnr = @(X, Xh) 10*log10(sum(X(:).^2) / sum((X(:) - Xh(:)).^2));
fprintf('Train %d mẫu, test %d mẫu.\n', numel(xtr), numel(xte));

%% 1) PCM đều b bit, dải [-A, A] với A = max|x| trên tập train
A = max(abs(xtr)); sigma = std(xtr);
pcmBits = (1:8).';
pcmSqnr = zeros(size(pcmBits));
for i = 1:numel(pcmBits)
    L = 2^pcmBits(i); step = 2*A/L;
    q = (floor(min(max(xte, -A), A - eps(A)) / step) + 0.5) * step;   % lượng tử mid-rise
    pcmSqnr(i) = sqnr(xte, q);
end
% Lý thuyết: SQNR = 6,02 b + 4,77 - 20 log10(A/sigma)
pcmTheory = 6.02*pcmBits + 4.77 - 20*log10(A/sigma);
writetable(table(pcmBits, pcmSqnr, pcmTheory, 'VariableNames', {'R','sqnr','theory'}), ...
    fullfile(outDir, 'sqnr_pcm.csv'));

%% 2) VQ đơn tầng: D in {2,4,8}, K = 2^b
vqOpts = struct('maxTrain', 100000, 'maxIter', 50);
for D = [2 4 8]
    Xtr = toFrames(X16tr, D); Xte = toFrames(X16te, D);
    bits = (2:2:10).'; s = zeros(size(bits));
    for i = 1:numel(bits)
        m = rvq_fit(Xtr, 2^bits(i), 1, vqOpts);
        s(i) = sqnr(Xte, rvq_decode(m, rvq_encode(m, Xte)));
    end
    writetable(table(bits/D, bits, s, 'VariableNames', {'R','bits_per_vector','sqnr'}), ...
        fullfile(outDir, sprintf('sqnr_vq_D%d.csv', D)));
    fprintf('VQ D=%d: %s dB\n', D, mat2str(round(s.', 2)));
end

%% 3) RVQ: (D,K) cho 1 hoặc 0,5 bit/mẫu mỗi tầng, M = 1..8
rvqCfg = [4 16; 8 256; 16 256];
rvqOpts = struct('maxTrain', 100000, 'maxIter', 50);
for c = 1:size(rvqCfg, 1)
    D = rvqCfg(c, 1); K = rvqCfg(c, 2); Mmax = 8;
    Xtr = toFrames(X16tr, D); Xte = toFrames(X16te, D);
    m = rvq_fit(Xtr, K, Mmax, rvqOpts);
    idx = rvq_encode(m, Xte, Mmax);
    s = zeros(Mmax, 1);
    for nq = 1:Mmax
        s(nq) = sqnr(Xte, rvq_decode(m, idx(:, 1:nq)));
    end
    stage = (1:Mmax).'; R = stage * log2(K) / D;
    gain = [s(1); diff(s)];
    ideal = 6.02 * log2(K) / D * ones(Mmax, 1);
    writetable(table(stage, R, s, gain, ideal, 'VariableNames', {'M','R','sqnr','gain','ideal_gain'}), ...
        fullfile(outDir, sprintf('sqnr_rvq_D%d_K%d.csv', D, K)));
    fprintf('RVQ D=%d K=%d: %s dB\n', D, K, mat2str(round(s.', 2)));
end
fprintf('PCM: %s dB (lý thuyết %s)\n', mat2str(round(pcmSqnr.', 2)), mat2str(round(pcmTheory.', 2)));
fprintf('A/sigma = %.2f (%.2f dB). Xong sau %.1f phút.\n', A/sigma, 20*log10(A/sigma), toc(t0)/60);
