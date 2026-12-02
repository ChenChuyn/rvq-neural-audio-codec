function tests = test_rvq_basic
tests = functiontests(localfunctions);
end

function setup(testCase)
testCase.TestData.randomState = rng;
testCase.TestData.originalPath = path;
addpath(fileparts(mfilename('fullpath')));
rng(0, 'twister');
end

function teardown(testCase)
rng(testCase.TestData.randomState);
path(testCase.TestData.originalPath);
end

function testTrainingErrorIsNonIncreasing(testCase)
% Đo MSE trung bình trên tập học; từng điểm kiểm thử không có bảo đảm đơn điệu.
X = randn(1500, 4);
model = rvq_fit(X, 8, 4, struct('maxIter', 40));
idx = rvq_encode(model, X);
errors = zeros(1, model.M + 1);
errors(1) = mean(X.^2, 'all');
for nq = 1:model.M
    Xhat = rvq_decode(model, idx(:, 1:nq));
    errors(nq + 1) = mean((X - Xhat).^2, 'all');
end
verifyLessThanOrEqual(testCase, diff(errors), 1e-12 * max(1, errors(1)));
verifyEqual(testCase, model.stageMSE, errors(2:end), 'AbsTol', 1e-12);
verifyEqual(testCase, sum(model.usage, 1), repmat(size(X, 1), 1, model.M));
end

function testExactReconstructionWithEnoughCodewords(testCase)
X = [0, 0; 1, 0; 0, 2; 1, 0; 0, 0];
% Thử cả K vượt số điểm phân biệt và vượt tổng số hàng.
for K = [3, 4, 8]
    model = rvq_fit(X, K, 1);
    Xhat = rvq_decode(model, rvq_encode(model, X));
    verifyEqual(testCase, Xhat, X, 'AbsTol', 1e-12);
    verifySize(testCase, model.codebooks{1}, [K, size(X, 2)]);
end
end

function testIndexShapeAndClass(testCase)
X = single(randn(80, 3));
model = rvq_fit(X, 4, 3, struct('maxIter', 20, 'maxTrain', 50));
idx = rvq_encode(model, X, 2);
verifyClass(testCase, idx, 'uint16');
verifySize(testCase, idx, [size(X, 1), 2]);
verifyGreaterThanOrEqual(testCase, idx, uint16(1));
verifyLessThanOrEqual(testCase, idx, uint16(model.K));
verifySize(testCase, rvq_encode(model, X), [size(X, 1), model.M]);
verifyClass(testCase, rvq_decode(model, idx), 'single');
end
