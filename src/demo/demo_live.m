%% Demo codec neural RVQ (C32_v5b) trên MATLAB: ghi âm -> mã hóa -> bit -> giải mã -> phát lại
% Chạy: cd src/demo; demo_live          (hỏi số giây, số tầng)
%       demo_live(3, 16)                  (3 giây, 16 tầng = 8 kbps)
%       demo_live(0, 16)                  (sec = 0: dùng câu mẫu LibriSpeech, không ghi âm)
% Cần codec_C32_v5b.mat (trọng số xuất từ src/codec/export_matlab.py) cùng thư mục.
function demo_live(sec, nq)
fs = 16000; hop = 320; bitsPerIdx = 10;           % 50 khung/s, sổ mã 1024 từ = 10 bit
here = fileparts(mfilename('fullpath'));
persistent M                                       % nạp trọng số 1 lần mỗi phiên MATLAB
if isempty(M), M = codec_load(fullfile(here, 'codec_C32_v5b.mat')); end

if nargin < 1, sec = input('Số giây ghi âm (vd 3): '); end
if nargin < 2, nq = input('Số tầng RVQ 1..16 (Enter = 16, tức 8 kbps): '); end
if isempty(nq), nq = 16; end
assert(nq >= 1 && nq <= 16, 'nq phải trong 1..16');

%% 1. Ghi âm (không có micro thì dùng câu mẫu LibriSpeech kèm theo)
try
    assert(sec > 0, 'sec = 0: chọn câu mẫu');
    rec = audiorecorder(fs, 16, 1);
    fprintf('>>> Bắt đầu nói (%g giây)...\n', sec);
    recordblocking(rec, sec);
    x = getaudiodata(rec);
    fprintf('>>> Đã ghi xong.\n');
catch err
    warning('Không ghi âm được (%s). Dùng câu mẫu LibriSpeech.', err.message);
    R = load(fullfile(here, 'codec_C32_v5b.mat'), 'ref'); x = double(R.ref.x(:));
end
x = x(:) - mean(x);                                 % bỏ thành phần DC của micro
x = x / max(max(abs(x)), 1e-4) * 0.9;           % chuẩn hóa đỉnh như lúc huấn luyện

%% 2. Bộ phát: encoder + RVQ -> chỉ số -> chuỗi bit
tic; idx = codec_encode(M, x, nq); tEnc = toc;     % nq x T, giá trị 0..1023
bits = dec2bin(idx(:), bitsPerIdx)';               % mỗi chỉ số 10 bit, gửi theo từng khung
bits = bits(:)';
nFrames = size(idx, 2);
kbps = nq * bitsPerIdx * fs / hop / 1000;
fprintf('\n=== MÃ HÓA ===\n');
fprintf('%d mẫu PCM 16 bit = %d bit  ->  %d khung x %d tầng x %d bit = %d bit\n', ...
    numel(x), 16*numel(x), nFrames, nq, bitsPerIdx, numel(bits));
fprintf('Tốc độ bit: %.1f kbps (PCM gốc 256 kbps, nén %.0f lần)\n', kbps, 256/kbps);
fprintf('Chỉ số 3 khung đầu (hàng = tầng RVQ):\n'); disp(idx(:, 1:min(3, nFrames)));
fprintf('200 bit đầu:\n%s\n', bits(1:min(200, end)));
fid = fopen(fullfile(here, 'bitstream.txt'), 'w'); fprintf(fid, '%s', bits); fclose(fid);

%% 3. Bộ thu: bit -> chỉ số -> tra sổ mã -> decoder
idxRx = reshape(uint16(bin2dec(reshape(bits, bitsPerIdx, [])')), nq, []);
assert(isequal(idxRx, uint16(idx)), 'giải mã bit sai');
tic; y = codec_decode(M, idxRx, numel(x)); tDec = toc;
snr = 10*log10(sum(x.^2) / sum((x - y).^2));
fprintf('\n=== GIẢI MÃ ===\nSNR = %.2f dB | thời gian mã hóa %.2f s, giải mã %.2f s\n', snr, tEnc, tDec);
audiowrite(fullfile(here, 'goc.wav'), x, fs);
gain = sqrt(sum(x.^2) / max(sum(y.^2), eps));      % chỉ để nghe: đưa độ lớn (RMS) bằng bản gốc
yPlay = max(min(gain * y, 1), -1);
fprintf('Khuếch đại khi phát: x%.1f (%.1f dB)\n', gain, 20*log10(gain));
audiowrite(fullfile(here, 'giai_ma.wav'), yPlay, fs);

%% 4. Hình
t = (0:numel(x)-1)/fs;
figure('Name', 'Demo codec RVQ', 'Position', [80 80 1100 700]);
subplot(3,2,1); plot(t, x); title('Âm thanh gốc'); xlabel('t (s)'); axis tight;
subplot(3,2,2); plot(t, y, 'r'); title(sprintf('Giải mã: %.1f kbps, SNR %.1f dB', kbps, snr)); xlabel('t (s)'); axis tight;
subplot(3,2,3); spectrogram(x, 512, 384, 512, fs, 'yaxis'); title('Phổ gốc');
subplot(3,2,4); spectrogram(y, 512, 384, 512, fs, 'yaxis'); title('Phổ giải mã');
subplot(3,1,3); imagesc((0:nFrames-1)*hop/fs, 1:nq, double(idx)); colorbar;
xlabel('t (s)'); ylabel('tầng RVQ'); title(sprintf('Chỉ số truyền đi (%d bit)', numel(bits)));
drawnow;

%% 5. Phát lại
fprintf('\n>>> Phát âm thanh GỐC...\n');      playblocking(audioplayer(x, fs));
pause(0.5);
fprintf('>>> Phát âm thanh GIẢI MÃ...\n');    playblocking(audioplayer(yPlay, fs));
end
