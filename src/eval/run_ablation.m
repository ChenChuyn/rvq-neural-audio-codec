% C3. Ablation codec MLP thu nhỏ: mỗi lần đổi MỘT tham số so với cấu hình gốc (D = 16, ngưỡng mã chết 0,05).
%   D in {8, 16, 32};  ngưỡng mã chết in {0, 0.05, 0.5};  epochs = 3.
%   Cấu hình gốc (D = 16, ngưỡng 0,05) có mặt ở cả hai nhóm: cùng seed nên chỉ chạy một lần, ghi cho cả hai.
% Ra: results/ablation.csv (param, value, n_q, snr, perplexity), results/ablation_runs.csv (thời gian, mã chết)
% Chạy từ gốc repo: matlab -batch "run('src/eval/run_ablation.m')"
evalDir = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(evalDir));
addpath(evalDir);
runs = {'D', 8; 'D', 16; 'D', 32; 'deadThreshold', 0; 'deadThreshold', 0.05; 'deadThreshold', 0.5};
base = struct('D', 16, 'deadThreshold', 0.05);
cache = containers.Map();
rows = {}; info = {};
for r = 1:size(runs, 1)
    cfg = base;
    cfg.(runs{r, 1}) = runs{r, 2};
    cfg.epochs = 3;
    key = sprintf('D%g_dead%g', cfg.D, cfg.deadThreshold);
    if isKey(cache, key)
        out = cache(key);
        fprintf('[%d/6] %s = %g: dùng lại kết quả %s\n', r, runs{r, 1}, runs{r, 2}, key);
    else
        fprintf('[%d/6] %s = %g\n', r, runs{r, 1}, runs{r, 2});
        out = ablation_train(cfg);
        cache(key) = out;
        fprintf('  -> %.1f phút\n', out.seconds / 60);
    end
    for nq = 1:out.cfg.M
        rows(end+1, :) = {runs{r, 1}, runs{r, 2}, nq, out.snr(nq), out.perplexity(nq)}; %#ok<SAGROW>
    end
    info(end+1, :) = {runs{r, 1}, runs{r, 2}, out.epochSnr(end, end), out.deadTotal, ...
        out.seconds, out.cfg.useGPU}; %#ok<SAGROW>
end
T = cell2table(rows, VariableNames=["param" "value" "n_q" "snr" "perplexity"]);
writetable(T, fullfile(root, 'results', 'ablation.csv'));
I = cell2table(info, VariableNames=["param" "value" "snr_noquant" "dead_total" "seconds" "gpu"]);
writetable(I, fullfile(root, 'results', 'ablation_runs.csv'));
disp(I);
disp(T(T.n_q == 1 | T.n_q == 8, :));
