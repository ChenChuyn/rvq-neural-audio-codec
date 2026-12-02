function idx = rvq_encode(model, X, nq)
% Chặn cả số hàng và kích thước ma trận khoảng cách để giữ bộ nhớ hữu hạn.
if nargin < 3 || isempty(nq)
    nq = model.M;
end
validateattributes(X, {'single','double'}, ...
    {'2d','real','finite','nonsparse'}, mfilename, 'X');
validateattributes(nq, {'numeric'}, ...
    {'scalar','integer','positive','finite','<=',model.M}, mfilename, 'nq');
validateattributes(model.K, {'numeric'}, ...
    {'scalar','integer','positive','<=',double(intmax('uint16'))}, mfilename, 'model.K');
if size(X, 2) ~= size(model.codebooks{1}, 2)
    error('rvq_encode:DimensionMismatch', 'X and the codebooks must have the same number of columns.');
end
rowCount = size(X, 1);
idx = zeros(rowCount, double(nq), 'uint16');
chunkSize = min(50000, max(1, floor(8e6 / double(model.K))));
for firstRow = 1:chunkSize:rowCount
    rows = firstRow:min(firstRow + chunkSize - 1, rowCount);
    residual = X(rows, :);
    for stage = 1:double(nq)
        centers = cast(model.codebooks{stage}, 'like', X);
        if ~isequal(size(centers), [double(model.K), size(X, 2)])
            error('rvq_encode:InvalidCodebook', 'Every codebook must be K-by-D.');
        end
        distances = -2 * (residual * centers.');
        distances = distances + sum(residual.^2, 2) + sum(centers.^2, 2).';
        [~, nearest] = min(distances, [], 2);
        idx(rows, stage) = uint16(nearest);
        residual = residual - centers(nearest, :);
    end
end
end
