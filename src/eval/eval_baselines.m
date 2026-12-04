% C2. Đo các codec kinh điển trên 10 câu LibriSpeech test-clean bằng hàm đo chung evaluate_codec.
%   PCM tuyến tính b = 4..16 bit/mẫu (16b kbps), mu-law G.711 8 bit (128 kbps),
%   ADPCM tự cài (dự đoán LMS bậc 2 + lượng tử thích nghi Jayant, 2..5 bit => 32..80 kbps),
%   RVQ cổ điển trên dạng sóng (src/baseline/rvq_*.m, khung 8 mẫu, K = 256, n_q = 1..8 => 16..128 kbps).
% Ngoài ra đo lại wav của codec tích chập (results/codec_wav) bằng cùng hàm, để mọi điểm trên đồ thị C4
% đến từ một hàm đo.
% Vào: data/librispeech/LibriSpeech/{test-clean,dev-clean}. dev-clean chỉ dùng để học sổ mã RVQ
%      (người nói của test-clean không có trong dev-clean).
% Ra:  results/eval_baselines.csv (method, kbps, file, snr, segsnr, visqol),
%      results/eval_baselines_mean.csv, results/eval_codec.csv, results/eval_codec_mean.csv
% Chạy từ gốc repo: matlab -batch "run('src/eval/eval_baselines.m')"
evalDir = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(evalDir));
addpath(evalDir, fullfile(root, 'src', 'baseline'));
rng(0, 'twister');
warning('off', 'stats:kmeans:FailedToConverge');
t0 = tic;
fs = 16000;
nFiles = 10;                 % chậm thì giảm còn 5 (luôn giữ 3 câu của codec_wav)
resultsDir = fullfile(root, 'results');
testDir = fullfile(root, 'data', 'librispeech', 'LibriSpeech', 'test-clean');
assert(isfolder(testDir), 'Thiếu dữ liệu: %s', testDir);

%% Chọn câu: 3 câu của codec_wav + các câu rải đều trên các người nói còn lại.
L = dir(fullfile(testDir, '**', '*.flac'));
allFiles = sort(string(fullfile({L.folder}, {L.name})));
N = numel(allFiles);
% eval_snqr.py lấy files[::N//200][:200] trên danh sách đã sắp xếp => utt0..2 = phần tử 0, s, 2s.
s = floor(N / 200);
codecIdx = [1, 1 + s, 1 + 2*s];
for u = 1:3                  % kiểm tra lại bằng tương quan với utt*_ref.wav
    ref = audioread(fullfile(resultsDir, 'codec_wav', 'C16', sprintf('utt%d_ref.wav', u - 1)));
    x = audioread(allFiles(codecIdx(u)));
    ok = numel(x) == numel(ref) && abs(corr(x, ref)) > 0.999;
    assert(ok, 'Câu %s không khớp utt%d_ref.wav', allFiles(codecIdx(u)), u - 1);
end
extra = round((1:nFiles - 3) / (nFiles - 2) * N);
idx = [codecIdx, setdiff(extra, codecIdx, 'stable')];
files = allFiles(idx(1:nFiles));
[~, shortNames] = fileparts(files);
fprintf('%d câu test: %s\n', numel(files), strjoin(shortNames, ', '));

%% Học sổ mã RVQ cổ điển trên dev-clean (như baseline_rvq_audio.m: khung 8, K = 256, M = 8).
dataRoot = fullfile(root, 'data', 'librispeech');
devDir = fullfile(dataRoot, 'LibriSpeech', 'dev-clean');
lst = dir(devDir);
spk = sort(str2double(string({lst([lst.isdir]).name})));
spk = spk(~isnan(spk));
Xtr = load_librispeech_frames(dataRoot, spk(1:floor(0.8 * numel(spk))), 100, 8);
rvq = rvq_fit(Xtr, 256, 8, struct('maxTrain', 50000, 'maxIter', 30));
clear Xtr
fprintf('Đã học RVQ (%.0f s).\n', toc(t0));

%% Đo các baseline.
rows = {};
for f = 1:numel(files)
    x = audioread(files(f));
    x = x(:, 1);
    % PCM tuyến tính b bit, lượng tử đều giữa [-1, 1).
    for b = 4:16
        rows = addRow(rows, 'PCM', 16 * b, shortNames(f), x, pcmCodec(x, b), fs);
    end
    % mu-law G.711 (mu = 255, 8 bit).
    rows = addRow(rows, 'mu-law', 128, shortNames(f), x, mulawCodec(x, 8), fs);
    % ADPCM 2..5 bit.
    for b = 2:5
        rows = addRow(rows, 'ADPCM', 16 * b, shortNames(f), x, adpcmCodec(x, b), fs);
    end
    % RVQ cổ điển n_q tầng: 8 bit / 8 mẫu / tầng => 16 kbps / tầng.
    n = numel(x);
    nPad = ceil(n / 8) * 8;
    X = reshape([x; zeros(nPad - n, 1)], 8, []).';
    code = rvq_encode(rvq, X, 8);
    for nq = 1:8
        y = reshape(rvq_decode(rvq, code(:, 1:nq)).', [], 1);
        rows = addRow(rows, 'RVQ', 16 * nq, shortNames(f), x, y(1:n), fs);
    end
    fprintf('Câu %d/%d xong (%.0f s).\n', f, numel(files), toc(t0));
end
T = cell2table(rows, VariableNames=["method" "kbps" "file" "snr" "segsnr" "visqol"]);
writetable(T, fullfile(resultsDir, 'eval_baselines.csv'));
G = groupsummary(T, ["method" "kbps"], ["mean" "std"], ["snr" "segsnr" "visqol"]);
writetable(G, fullfile(resultsDir, 'eval_baselines_mean.csv'));
disp(G(:, ["method" "kbps" "mean_snr" "mean_segsnr" "mean_visqol"]));

%% Codec tích chập: đo lại wav có sẵn bằng cùng hàm (có căn trễ). Bitrate = 50 vector/s x 10 bit x n_q.
% Mỗi thư mục con của codec_wav là một mô hình (C16, C32, C64, C16_v3a, ...).
rows = {};
W = dir(fullfile(resultsDir, 'codec_wav', 'C*'));
for name = string({W([W.isdir]).name})
    d = fullfile(resultsDir, 'codec_wav', name);
    for u = 0:2
        ref = audioread(fullfile(d, sprintf('utt%d_ref.wav', u)));
        for nq = [0 1 2 4 8 16]
            deg = audioread(fullfile(d, sprintf('utt%d_nq%d.wav', u, nq)));
            m = evaluate_codec(ref, deg, fs);
            kbps = 0.5 * nq;
            if nq == 0, kbps = NaN; end   % n_q = 0: không lượng tử (trần của encoder-decoder)
            rows(end+1, :) = {char(name), nq, kbps, char(shortNames(u + 1)), ...
                m.snr, m.segsnr, m.visqol, m.delay}; %#ok<SAGROW>
        end
    end
end
Tc = cell2table(rows, VariableNames=["method" "n_q" "kbps" "file" "snr" "segsnr" "visqol" "delay"]);
writetable(Tc, fullfile(resultsDir, 'eval_codec.csv'));
Gc = groupsummary(Tc, ["method" "n_q" "kbps"], ["mean" "std"], ["snr" "segsnr" "visqol" "delay"], ...
    IncludeMissingGroups=true);
writetable(Gc, fullfile(resultsDir, 'eval_codec_mean.csv'));
disp(Gc(:, ["method" "n_q" "kbps" "mean_snr" "mean_visqol" "mean_delay"]));
fprintf('Xong C2 trong %.1f phút.\n', toc(t0) / 60);

%% ---------------- Hàm cục bộ ----------------
function rows = addRow(rows, method, kbps, file, x, y, fs)
% Các codec kinh điển không trễ => tắt căn để không "sửa giúp" sai số.
m = evaluate_codec(x, y, fs, Align=false);
rows(end+1, :) = {method, kbps, char(file), m.snr, m.segsnr, m.visqol};
end

function y = pcmCodec(x, b)
% Lượng tử đều mid-tread b bit trên [-1, 1).
q = 2^(b - 1);
y = min(max(round(x * q), -q), q - 1) / q;
end

function y = mulawCodec(x, b)
% G.711 mu-law: nén logarit, lượng tử đều b bit, giãn.
mu = 255;
c = sign(x) .* log1p(mu * abs(x)) / log1p(mu);
c = pcmCodec(c, b);
y = sign(c) .* ((1 + mu).^abs(c) - 1) / mu;
end

function y = adpcmCodec(x, b)
% ADPCM: dự đoán LMS chuẩn hóa bậc 2 trên tín hiệu tái tạo + lượng tử mid-rise b bit,
% bước lượng tử thích nghi lùi kiểu Jayant (không cần gửi thông tin phụ).
Lh = 2^(b - 1);                          % số mức mỗi phía
switch b
    case 2, Mj = [0.8 1.6];
    case 3, Mj = [0.9 0.9 1.25 1.75];
    case 4, Mj = [0.9 0.9 0.9 0.9 1.2 1.6 2.0 2.4];
    otherwise, Mj = [0.9 * ones(1, Lh / 2), linspace(1.2, 2.4, Lh / 2)];
end
n = numel(x);
y = zeros(n, 1);
a = [0; 0];
h = [0; 0];                              % [y(n-1); y(n-2)]
step = 1e-3;
for k = 1:n
    p = a.' * h;
    e = x(k) - p;
    j = min(floor(abs(e) / step), Lh - 1);   % chỉ số mức 0..Lh-1
    eq = sign(e + (e == 0)) * (j + 0.5) * step;
    y(k) = max(min(p + eq, 1), -1);
    a = 0.9995 * a + 0.05 * eq * h / (h.' * h + 1e-6);
    a = max(min(a, [1.9; 0.95]), [-1.9; -0.95]);
    h = [y(k); h(1)];
    step = min(max(step * Mj(j + 1), 1e-5), 0.25);
end
end
