function [idx, z] = codec_encode(M, x, nq)
% Mã hóa mono 16 kHz; idx là chỉ số 0-based, bitrate = nq * 0,5 kbps.
if nargin < 3, nq = M.n_q; end
validateattributes(x, {'numeric'}, {'vector', 'real', 'finite', 'nonempty'});
validateattributes(nq, {'numeric'}, ...
    {'scalar', 'integer', '>=', 1, '<=', M.n_q});
f = M.ops;
z = f.conv(M, 'enc_net_0_c', single(x(:).'));
ratios = [2 4 5 8];
for j = 1:4
    z = f.res(M, sprintf('enc_net_%d', 3 * j - 2), z);
    z = f.conv(M, sprintf('enc_net_%d_c', 3 * j), f.elu(z), ratios(j));
end
z = f.lstm(M, 'enc_net_13_l', z);
z = f.conv(M, 'enc_net_15_c', f.elu(z));

residual = z;
idx = zeros(nq, size(z, 2), 'uint16');
for q = 1:nq
    e = M.(sprintf('rvq_layers_%d_embed', q - 1));
    % Bỏ ||residual||^2 vì giống nhau với mọi từ mã.
    dist = M.book_norms{q} - 2 * (e * residual);
    [~, chosen] = min(dist, [], 1);
    idx(q, :) = uint16(chosen - 1);
    residual = residual - e(chosen, :).';
end
end
