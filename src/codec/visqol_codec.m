% ViSQOL (chế độ thoại) cho wav mẫu của codec tích chập, kèm mốc nhiễu trắng biết trước SNR.
% Vào: results/codec_wav/C*/utt{0,1,2}_{ref,nq*}.wav (do eval_snqr.py ghi). Ra: results/codec_visqol.csv
% Chạy từ gốc repo: matlab -batch "run('src/codec/visqol_codec.m')"
rng(0);
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));  % gốc repo (run() đổi thư mục hiện hành)
fs = 16000;
rows = {};
for C = [16 32 64]
    d = fullfile(root, sprintf('results/codec_wav/C%d', C));
    for u = 0:2
        ref = audioread(sprintf('%s/utt%d_ref.wav', d, u));
        for nq = [0 1 2 4 8 16]
            deg = audioread(sprintf('%s/utt%d_nq%d.wav', d, u, nq));
            rows(end+1, :) = {sprintf('C%d', C), nq, u, visqol(deg, ref, fs, Mode="speech")}; %#ok<SAGROW>
        end
        if C == 16  % mốc: cùng câu gốc cộng nhiễu trắng (công suất đo trên chính câu đó)
            for snr = [0 10 20 30]
                noisy = ref + randn(size(ref)) * sqrt(mean(ref.^2) / 10^(snr/10));
                rows(end+1, :) = {sprintf('noise%ddB', snr), NaN, u, visqol(noisy, ref, fs, Mode="speech")}; %#ok<SAGROW>
            end
        end
    end
end
T = cell2table(rows, VariableNames=["method" "n_q" "utt" "moslqo"]);
writetable(T, fullfile(root, 'results/codec_visqol.csv'));
G = groupsummary(T, ["method" "n_q"], ["mean" "std"], "moslqo");
G.C = str2double(extractAfter(G.method, "C"));  % cột số để PGFPlots lọc theo cỡ mô hình (mốc nhiễu: NaN)
writetable(G, fullfile(root, 'results/codec_visqol_mean.csv'));  % đọc bởi PGFPlots (Ch. 4)
disp(G);
