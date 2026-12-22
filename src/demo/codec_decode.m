function y = codec_decode(M, idx, nLen)
% Cộng các từ mã rồi giải mã; đầu ra là vector cột.
validateattributes(idx, {'numeric'}, ...
    {'2d', 'real', 'finite', 'integer', '>=', 0, '<=', 1023, 'nonempty'});
nq = size(idx, 1);
assert(nq <= M.n_q, 'codec:SoTang', 'Số tầng vượt quá số codebook.');
if nargin < 3, nLen = size(idx, 2) * 320; end
validateattributes(nLen, {'numeric'}, ...
    {'scalar', 'integer', '>=', 0, '<=', size(idx, 2) * 320});
e = M.rvq_layers_0_embed;
z = zeros(size(e, 2), size(idx, 2), 'like', e);
for q = 1:nq
    e = M.(sprintf('rvq_layers_%d_embed', q - 1));
    z = z + e(double(idx(q, :)) + 1, :).';
end

f = M.ops;
z = f.conv(M, 'dec_net_0_c', z);
z = f.lstm(M, 'dec_net_1_l', z);
ratios = [8 5 4 2];
for j = 1:4
    z = f.convT(M, sprintf('dec_net_%d_c', 3 * j), f.elu(z), ratios(j));
    z = f.res(M, sprintf('dec_net_%d', 3 * j + 1), z);
end
z = f.conv(M, 'dec_net_15_c', f.elu(z));
y = z(1:nLen).';
end
