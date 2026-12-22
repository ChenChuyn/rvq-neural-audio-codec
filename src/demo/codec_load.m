function M = codec_load(matfile)
% Nạp trọng số một lần; các hàm suy luận dùng chung phép toán cơ bản.
S = load(matfile, 'W', 'C', 'n_q');
M = S.W;
names = fieldnames(M);
for j = 1:numel(names)
    M.(names{j}) = single(M.(names{j}));
end
M.C = double(S.C);
M.n_q = double(S.n_q);
M.ops = struct('conv', @sconv, 'convT', @sconv_transpose, ...
    'res', @resunit, 'lstm', @lstm_skip, 'elu', @elu);
M.book_norms = cell(1, M.n_q);
for q = 1:M.n_q
    e = M.(sprintf('rvq_layers_%d_embed', q - 1));
    M.book_norms{q} = sum(e .* e, 2);
end
end

function y = sconv(M, name, x, s, d)
% PyTorch dùng tương quan chéo, thứ tự cột là kênh rồi vị trí kernel.
if nargin < 4, s = 1; end
if nargin < 5, d = 1; end
w = M.([name '_weight']);
b = M.([name '_bias']);
[co, ci, k] = size(w);
n = size(x, 2);
pad = (k - 1) * d + 1 - s;
left = pad - floor(pad / 2);
right = floor(pad / 2) + mod(-n, s);
if n > pad
    x = x(:, [left + 1:-1:2, 1:n, n - 1:-1:n - right]);
else
    % Chuỗi ngắn: đệm zero giống pad_same trong model.py.
    x = [zeros(ci, left, 'like', x), x, zeros(ci, right, 'like', x)];
end
T = ceil(n / s);
pos = (0:k - 1)' * d + (0:T - 1) * s + 1;
patches = reshape(x(:, pos(:)), ci * k, T);
y = reshape(w, co, ci * k) * patches + b(:);
end

function y = sconv_transpose(M, name, x, s)
% Nhân ma trận một lần, sau đó cộng chồng từng vị trí kernel.
w = M.([name '_weight']);
b = M.([name '_bias']);
[ci, co, k] = size(w);
T = size(x, 2);
v = reshape(permute(w, [2 3 1]), co * k, ci) * x;
v = reshape(v, co, k, T);
y = zeros(co, (T - 1) * s + k, 'like', x);
for j = 1:k
    pos = j:s:j + (T - 1) * s;
    y(:, pos) = y(:, pos) + reshape(v(:, j, :), co, T);
end
trim = k - s;
right = floor(trim / 2);
y = y(:, trim - right + 1:end - right) + b(:);
end

function y = resunit(M, name, x)
y = sconv(M, [name '_b_1_c'], elu(x));
y = sconv(M, [name '_b_3_c'], elu(y));
y = sconv(M, [name '_sc_c'], x) + y;
end

function y = lstm_skip(M, name, x)
% Hai tầng, gate i/f/g/o; chiếu đầu vào cả chuỗi trước vòng lặp.
skip = x;
[c, T] = size(x);
for layer = 0:1
    suffix = sprintf('_l%d', layer);
    wi = M.([name '_weight_ih' suffix]);
    wh = M.([name '_weight_hh' suffix]);
    bi = M.([name '_bias_ih' suffix]);
    bh = M.([name '_bias_hh' suffix]);
    gates = wi * x + (bi(:) + bh(:));
    h = zeros(c, 1, 'like', x);
    state = h;
    y = zeros(c, T, 'like', x);
    for t = 1:T
        g = gates(:, t) + wh * h;
        i = 1 ./ (1 + exp(-g(1:c)));
        f = 1 ./ (1 + exp(-g(c + 1:2 * c)));
        a = tanh(g(2 * c + 1:3 * c));
        o = 1 ./ (1 + exp(-g(3 * c + 1:4 * c)));
        state = f .* state + i .* a;
        h = o .* tanh(state);
        y(:, t) = h;
    end
    x = y;
end
y = x + skip;
end

function y = elu(x)
y = x;
neg = x < 0;
y(neg) = expm1(x(neg));
end
