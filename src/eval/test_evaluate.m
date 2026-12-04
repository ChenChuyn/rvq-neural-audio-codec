function tests = test_evaluate
%TEST_EVALUATE Kiểm thử evaluate_codec (việc C1).
%   Chạy từ gốc repo:
%   matlab -batch "addpath('src/eval'); r = runtests('src/eval/test_evaluate.m'); disp(table(r)); assert(all([r.Passed]))"
tests = functiontests(localfunctions);
end

function setupOnce(tc)
% Tín hiệu thật: câu gốc của codec tích chập (16 kHz), giữ nguyên mức âm.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
[x, fs] = audioread(fullfile(root, 'results/codec_wav/C16/utt0_ref.wav'));
tc.TestData.x = x(:, 1);
tc.TestData.fs = fs;
end

function testIdentical(tc)
% Giống hệt => SNR = Inf, segSNR chạm trần 35 dB, độ trễ 0.
x = tc.TestData.x;
m = evaluate_codec(x, x, tc.TestData.fs, Visqol=false);
verifyEqual(tc, m.snr, Inf);
verifyEqual(tc, m.segsnr, 35, AbsTol=1e-12);
verifyEqual(tc, m.delay, 0);
verifyEqual(tc, m.n, numel(x));
end

function testKnownNoise(tc)
% Nhiễu trắng chỉnh đúng công suất => SNR đo được đúng ±0,1 dB.
rng(1);
x = tc.TestData.x;
for target = [0 10 20 30]
    w = randn(size(x));
    w = w * sqrt(sum(x.^2) / sum(w.^2) / 10^(target / 10));
    m = evaluate_codec(x, x + w, tc.TestData.fs, Visqol=false);
    verifyEqual(tc, m.snr, target, sprintf('SNR mục tiêu %d dB', target), AbsTol=0.1);
    verifyEqual(tc, m.delay, 0);
end
end

function testKnownSegSnr(tc)
% Mỗi khung 20 ms có SNR đúng 15 dB => segSNR = 15 dB.
rng(2);
x = tc.TestData.x;
L = 320;
nSeg = floor(numel(x) / L);
x = x(1:nSeg * L);
w = zeros(size(x));
for i = 1:nSeg
    idx = (i - 1) * L + (1:L);
    wi = randn(L, 1);
    w(idx) = wi * sqrt(sum(x(idx).^2) / sum(wi.^2) / 10^(15 / 10));
end
m = evaluate_codec(x, x + w, tc.TestData.fs, Align=false, Visqol=false);
verifyEqual(tc, m.segsnr, 15, AbsTol=1e-6);
end

function testDelayCompensation(tc)
% deg trễ 37 mẫu (thêm 0 ở đầu) hoặc sớm 25 mẫu => căn đúng và SNR = Inf.
x = tc.TestData.x;
fs = tc.TestData.fs;
m = evaluate_codec(x, [zeros(37, 1); x], fs, Visqol=false);
verifyEqual(tc, m.delay, 37);
verifyEqual(tc, m.snr, Inf);
m = evaluate_codec(x, x(26:end), fs, Visqol=false);
verifyEqual(tc, m.delay, -25);
verifyEqual(tc, m.snr, Inf);
end

function testNoAlign(tc)
% Tắt căn: lệch 37 mẫu thì SNR không còn Inf.
x = tc.TestData.x;
m = evaluate_codec(x, [zeros(37, 1); x], tc.TestData.fs, Align=false, Visqol=false);
verifyEqual(tc, m.delay, 0);
verifyLessThan(tc, m.snr, 10);
end

function testVisqol(tc)
% ViSQOL: giống hệt cho điểm cao; nhiễu 0 dB thấp hơn hẳn.
rng(3);
x = tc.TestData.x;
fs = tc.TestData.fs;
mSame = evaluate_codec(x, x, fs);
w = randn(size(x)) * sqrt(mean(x.^2));
mNoisy = evaluate_codec(x, x + w, fs);
verifyGreaterThan(tc, mSame.visqol, 4);
verifyLessThanOrEqual(tc, mSame.visqol, 5);
verifyLessThan(tc, mNoisy.visqol, mSame.visqol - 1);
end
