function Xhat = rvq_decode(model, idx)
% Chỉ cộng các tầng đã truyền để một mã đầy đủ dùng được cho nhiều tốc độ.
validateattributes(idx, {'numeric'}, ...
    {'2d','real','finite','integer','>=',1,'<=',model.K}, mfilename, 'idx');
stageCount = size(idx, 2);
if stageCount > model.M
    error('rvq_decode:TooManyStages', 'idx has more stages than the model.');
end
Xhat = zeros(size(idx, 1), size(model.codebooks{1}, 2), ...
    'like', model.codebooks{1});
for firstRow = 1:50000:size(idx, 1)
    rows = firstRow:min(firstRow + 49999, size(idx, 1));
    block = zeros(numel(rows), size(Xhat, 2), 'like', Xhat);
    for stage = 1:stageCount
        block = block + model.codebooks{stage}(double(idx(rows, stage)), :);
    end
    Xhat(rows, :) = block;
end
end
