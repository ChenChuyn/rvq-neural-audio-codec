% Dựng hình 2..8 từ số liệu có sẵn; báo thời gian và lỗi của từng hình.
% Hình 1 là TikZ: tại paper/figures chạy pdflatex fig1_system.tex.
% Từng script chạy trong vùng biến riêng, không cần đổi thư mục làm việc trước.
codeDir = fileparts(mfilename('fullpath'));
fprintf('Hình 1: tại paper/figures chạy: pdflatex fig1_system.tex\n');
scripts = {'fig2_rvq_2d', 'fig3_sqnr_bits', 'fig4_vq_vs_rvq', ...
    'fig5_codec_training', 'fig6_rate_quality', 'fig7_demo', 'fig8_ablation'};
failures = {};
totalStart = tic;
for i = 1:numel(scripts)
    started = tic;
    fprintf('\nĐang dựng %s...\n', scripts{i});
    try
        runIsolated(fullfile(codeDir, [scripts{i} '.m']));
        fprintf('HOÀN TẤT %s: %.2f giây.\n', scripts{i}, toc(started));
    catch err
        failures{end + 1} = scripts{i}; %#ok<SAGROW>
        fprintf(2, 'LỖI %s sau %.2f giây:\n%s\n', scripts{i}, toc(started), ...
            getReport(err, 'extended', 'hyperlinks', 'off'));
    end
end
fprintf('\nĐã dựng %d/%d hình trong %.2f giây.\n', ...
    numel(scripts) - numel(failures), numel(scripts), toc(totalStart));
if ~isempty(failures)
    error('run_all_figs:ChuaDuHinh', 'Các hình chưa dựng được: %s. Xem hướng dẫn lỗi ở trên.', ...
        strjoin(failures, ', '));
end

function runIsolated(scriptPath)
% Tránh script con ghi đè biến vòng lặp hoặc bộ đếm thời gian của script tổng.
run(scriptPath);
end
