% Đối chiếu suy luận MATLAB thuần với kết quả PyTorch đã xuất.
matfile = fullfile(fileparts(mfilename('fullpath')), 'codec_C32_v5b.mat');
total_timer = tic;
load_timer = tic;
M = codec_load(matfile);
load_time = toc(load_timer);
S = load(matfile, 'ref');
ref = S.ref;

encode_timer = tic;
[idx, z] = codec_encode(M, ref.x, 16);
encode_time = toc(encode_timer);
z_error = max(abs(double(z) - double(ref.z)), [], 'all');
idx_errors = nnz(int64(idx) ~= ref.idx);
assert(isa(idx, 'uint16') && isequal(size(idx), size(ref.idx)), ...
    'Kiểu hoặc kích thước idx không đúng.');
fprintf('max|z - ref.z| = %.9g\n', z_error);
fprintf('Số chỉ số khác ref.idx (16 tầng) = %d / %d\n', idx_errors, numel(idx));
fprintf('Thời gian nạp: %.3f s; encode: %.3f s\n', load_time, encode_time);

snr_values = zeros(1, 2);
decode_times = zeros(1, 2);
depths = [4 16];
for j = 1:2
    nq = depths(j);
    decode_timer = tic;
    y = codec_decode(M, idx(1:nq, :), numel(ref.x));
    decode_times(j) = toc(decode_timer);
    target = double(ref.(sprintf('y%d', nq)));
    target = target(:);
    assert(iscolumn(y) && numel(y) == numel(ref.x), ...
        'Dạng hoặc chiều dài tín hiệu giải mã không đúng.');
    snr_values(j) = 10 * log10(sum(target .^ 2) / sum((double(y) - target) .^ 2));
    fprintf('y%d (%.1f kbps): SNR = %.6f dB; decode: %.3f s\n', ...
        nq, nq * 0.5, snr_values(j), decode_times(j));
end
fprintf('Tổng thời gian: %.3f s\n', toc(total_timer));
assert(isfinite(z_error) && z_error < 1e-3, 'Sai số encoder vượt 1e-3.');
assert(idx_errors == 0, 'Chỉ số RVQ chưa khớp hoàn toàn với PyTorch.');
assert(all(snr_values > 40), 'SNR so với tham chiếu phải lớn hơn 40 dB.');
fprintf('ĐẠT: encoder, RVQ và decoder đều khớp tham chiếu.\n');
