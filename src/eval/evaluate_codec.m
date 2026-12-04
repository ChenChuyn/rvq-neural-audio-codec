function m = evaluate_codec(ref, deg, fs, opts)
%EVALUATE_CODEC Hàm đo chung cho mọi codec (giao thức Ch. 5, sec:eval-protocol).
%   m = evaluate_codec(ref, deg, fs) so tín hiệu tái tạo deg với tín hiệu gốc ref
%   (cùng tần số lấy mẫu fs, đơn kênh) và trả về struct:
%     m.snr     SNR toàn câu (dB), công thức eq:snr. Giống hệt => Inf.
%     m.segsnr  segSNR (dB), khung 20 ms không chồng, mỗi khung cắt về [-10, 35] dB,
%               bỏ khung im lặng (năng lượng gốc < 1e-8, như baseline_rvq_audio.m).
%     m.visqol  ViSQOL MOS-LQO chế độ speech (Audio Toolbox), như src/codec/visqol_codec.m.
%     m.delay   độ trễ (mẫu) đã bù: deg trễ hơn ref bao nhiêu mẫu (dương = deg đến sau).
%     m.n       số mẫu dùng để đo sau khi căn và cắt.
%
%   Tùy chọn (name-value):
%     Align     (true)  căn deg theo ref bằng đỉnh tương quan chéo rồi cắt về cùng độ dài.
%     MaxDelay  (0.05)  độ trễ tìm kiếm tối đa, giây.
%     Visqol    (true)  có tính ViSQOL không (chậm hơn hẳn SNR); false => m.visqol = NaN.
%     SegMs     (20)    độ dài khung segSNR, ms.
%
%   Không chuẩn hóa mức âm: sai số tính trên mức âm thật.
%   Ví dụ: m = evaluate_codec(audioread('ref.wav'), audioread('deg.wav'), 16000);
arguments
    ref (:,:) double
    deg (:,:) double
    fs (1,1) double {mustBePositive}
    opts.Align (1,1) logical = true
    opts.MaxDelay (1,1) double {mustBeNonnegative} = 0.05
    opts.Visqol (1,1) logical = true
    opts.SegMs (1,1) double {mustBePositive} = 20
end
ref = toMono(ref);
deg = toMono(deg);

% --- Căn thời gian ---
delay = 0;
if opts.Align
    maxLag = min(round(opts.MaxDelay * fs), max(numel(ref), numel(deg)) - 1);
    delay = estimateDelay(ref, deg, maxLag);
end
if delay >= 0                      % deg đến sau: bỏ delay mẫu đầu của deg
    deg = deg(delay + 1:end);
else                               % deg đến trước: bỏ |delay| mẫu đầu của ref
    ref = ref(-delay + 1:end);
end
n = min(numel(ref), numel(deg));
ref = ref(1:n);
deg = deg(1:n);
err = ref - deg;

% --- SNR toàn câu ---
m.snr = energySnr(sum(ref.^2), sum(err.^2));

% --- segSNR ---
L = round(opts.SegMs * 1e-3 * fs);
nSeg = floor(n / L);               % bỏ đoạn cuối chưa đủ một khung
R = reshape(ref(1:nSeg * L), L, nSeg);
E = reshape(err(1:nSeg * L), L, nSeg);
sigE = sum(R.^2, 1);
errE = sum(E.^2, 1);
active = sigE >= 1e-8;             % ngưỡng im lặng giống baseline_rvq_audio.m
vals = 10 * log10(sigE(active) ./ max(errE(active), realmin('double')));
vals = min(35, max(-10, vals));
if isempty(vals)
    m.segsnr = NaN;
else
    m.segsnr = mean(vals);
end

% --- ViSQOL (chế độ speech) ---
m.visqol = NaN;
if opts.Visqol
    if fs ~= 16000                 % ViSQOL speech chạy ở 16 kHz
        m.visqol = visqol(resample(deg, 16000, fs), resample(ref, 16000, fs), 16000, Mode="speech");
    else
        m.visqol = visqol(deg, ref, fs, Mode="speech");
    end
    m.visqol = double(m.visqol);
end

m.delay = delay;
m.n = n;
end

function x = toMono(x)
if ~isvector(x)
    x = mean(x, 2);                % nhiều kênh -> trung bình
end
x = x(:);
end

function d = estimateDelay(ref, deg, maxLag)
% Đỉnh tương quan chéo r(l) = sum_n deg[n+l] ref[n], l trong [-maxLag, maxLag].
[r, lags] = xcorr(deg, ref, maxLag);
[~, k] = max(r);
d = lags(k);
end

function v = energySnr(sigE, errE)
if sigE == 0
    v = NaN;
elseif errE == 0
    v = Inf;
else
    v = 10 * log10(sigE / errE);
end
end
