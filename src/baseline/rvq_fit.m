function model = rvq_fit(X, K, M, opts)
% Lấy mẫu để giảm thời gian học, nhưng đo lỗi trên toàn bộ dữ liệu.
if nargin < 4 || isempty(opts)
    opts = struct;
end
validateattributes(X, {'single','double'}, ...
    {'2d','real','finite','nonempty','nonsparse'}, mfilename, 'X');
validateattributes(K, {'numeric'}, ...
    {'scalar','integer','positive','finite','<=',double(intmax('uint16'))}, mfilename, 'K');
validateattributes(M, {'numeric'}, {'scalar','integer','positive','finite'}, mfilename, 'M');
validateattributes(opts, {'struct'}, {'scalar'}, mfilename, 'opts');
if ~isfield(opts, 'maxIter'), opts.maxIter = 100; end
if ~isfield(opts, 'maxTrain'), opts.maxTrain = 200000; end
validateattributes(opts.maxIter, {'numeric'}, ...
    {'scalar','integer','positive','finite'}, mfilename, 'opts.maxIter');
validateattributes(opts.maxTrain, {'numeric'}, ...
    {'scalar','integer','positive','finite'}, mfilename, 'opts.maxTrain');
K = double(K);
M = double(M);
sampleCount = min(size(X, 1), double(opts.maxTrain));
if sampleCount < K && size(X, 1) >= K
    error('rvq_fit:SmallSample', 'opts.maxTrain must be at least K.');
end

% Cố định phép học mà không đổi trạng thái ngẫu nhiên của bên gọi.
randomState = rng;
randomCleanup = onCleanup(@() rng(randomState)); %#ok<NASGU>
rng(0, 'twister');
residual = X;
rowCount = size(X, 1);
model = struct('codebooks', {cell(1, M)}, 'K', K, 'M', M, ...
    'stageMSE', zeros(1, M), 'usage', zeros(K, M));
for stage = 1:M
    if sampleCount < rowCount
        sampleRows = randperm(rowCount, sampleCount);
        fittingResidual = residual(sampleRows, :);
    else
        fittingResidual = residual;
    end

    % Tầng cuối có thể chỉ còn vài điểm khác nhau, kể cả phần dư bằng không.
    distinctCount = size(unique(fittingResidual, 'rows'), 1);
    activeK = min(K, distinctCount);
    [~, centers] = kmeans(fittingResidual, activeK, 'Start', 'plus', ...
        'MaxIter', double(opts.maxIter), 'Replicates', 1, ...
        'OnlinePhase', 'off', 'EmptyAction', 'singleton', 'Display', 'off', ...
        'Options', statset('UseParallel', false));
    centers = cast(centers, 'like', X);
    centers = centers(mod(0:K-1, activeK) + 1, :);
    model.codebooks{stage} = centers;
    clear fittingResidual

    stageModel = struct('codebooks', {{centers}}, 'K', K, 'M', 1);
    assignment = rvq_encode(stageModel, residual);
    model.usage(:, stage) = accumarray(double(assignment), 1, [K, 1]);
    squaredError = 0;
    for firstRow = 1:50000:rowCount
        rows = firstRow:min(firstRow + 49999, rowCount);
        block = residual(rows, :) - centers(double(assignment(rows)), :);
        residual(rows, :) = block;
        % Cộng bằng double để sai số tích lũy không che lỗi nhỏ ở tầng sâu.
        squaredError = squaredError + sum(double(block).^2, 'all');
    end
    model.stageMSE(stage) = squaredError / numel(X);
end
end
