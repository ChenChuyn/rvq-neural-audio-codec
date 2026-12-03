# Báo cáo thành viên C

## C1. Hàm đo chung `src/eval/evaluate_codec.m`

**Mục đích:** một hàm đo dùng chung cho mọi phương pháp (baseline PCM/μ-law/RVQ cổ điển ở C2, codec tích chập), đúng giao thức Ch. 5 (`sec:eval-protocol`).

**Giao diện:** `m = evaluate_codec(ref, deg, fs, Align=true, MaxDelay=0.05, Visqol=true, SegMs=20)` trả về `m.snr`, `m.segsnr`, `m.visqol`, `m.delay` (mẫu), `m.n`.

- **Căn thời gian:** đỉnh tương quan chéo (`xcorr`, tìm trễ trong ±50 ms), bỏ phần lệch rồi cắt hai tín hiệu về cùng độ dài.
- **SNR:** công thức `eq:snr` trên cả câu; giống hệt ⇒ `Inf`.
- **segSNR:** khung 20 ms không chồng, cắt mỗi khung về [−10, 35] dB, bỏ khung im lặng (năng lượng gốc < 1e-8, cùng ngưỡng với `baseline_rvq_audio.m`).
- **ViSQOL:** `visqol(deg, ref, fs, Mode="speech")` như `src/codec/visqol_codec.m`; nếu fs ≠ 16 kHz thì resample về 16 kHz trước.
- Không chuẩn hóa mức âm; tín hiệu nhiều kênh được lấy trung bình về đơn kênh.

**Lệnh kiểm tra** (từ gốc repo):

```powershell
matlab -batch "addpath('src/eval'); r = runtests('src/eval/test_evaluate.m'); disp(table(r)); assert(all([r.Passed]))"
```

**Cấu hình máy:** Intel Core i7-11800H, 16 GB RAM, chỉ CPU, MATLAB R2024b. Cả bộ kiểm thử chạy hết ≈ 20 s (gồm khởi động MATLAB).

**Kết quả:** 6/6 kiểm thử pass, trên câu thật `results/codec_wav/C16/utt0_ref.wav`:

| Kiểm thử | Kỳ vọng | Kết quả |
|---|---|---|
| `testIdentical` | SNR = Inf, segSNR = 35 dB, trễ 0 | pass |
| `testKnownNoise` | nhiễu trắng 0/10/20/30 dB ⇒ SNR đúng ±0,1 dB | pass |
| `testKnownSegSnr` | mỗi khung 15 dB ⇒ segSNR = 15 dB | pass |
| `testDelayCompensation` | trễ +37 / −25 mẫu ⇒ đo đúng trễ, SNR = Inf | pass |
| `testNoAlign` | tắt căn ⇒ trễ 0, SNR không còn Inf | pass |
| `testVisqol` | giống hệt ⇒ ViSQOL > 4; nhiễu 0 dB thấp hơn > 1 điểm | pass |

Một vài giá trị đo thử (câu utt0):

| Trường hợp | SNR (dB) | segSNR (dB) | ViSQOL | Trễ (mẫu) |
|---|---|---|---|---|
| Giống hệt | Inf | 35,00 | 5,000 | 0 |
| Cộng nhiễu trắng 0 dB | −0,02 | −5,18 | 1,484 | 0 |
| Codec tích chập C16, n_q = 8 | −2,19 | −5,48 | 1,650 | 148 |

**Nhận xét:**

- Hàm đo cho đúng SNR/segSNR trên các trường hợp biết trước đáp án, và tự bù được độ trễ dương lẫn âm.
- Với wav của codec tích chập C16, bộ căn tìm được trễ 148 mẫu (≈ 9,3 ms). Dù đã bù trễ, SNR vẫn âm (−2,2 dB): khớp với chẩn đoán của A rằng encoder–decoder chưa học được dạng sóng, không phải chỉ do lệch thời gian.
- ViSQOL của C16 (1,65) chỉ ngang mức nhiễu trắng 0 dB (1,48).
- Hàm sẽ được dùng cho C2 (`results/eval_baselines.csv`).

*Dùng AI (cho toàn bộ C1–C5):* Claude Code viết các script trong `src/eval/`, `slides/parts/c_eval.py` và bản nháp báo cáo này, rồi chạy chúng trên máy mình; mình kiểm tra lại kết quả và số liệu.

---

## C2. Baseline kinh điển trên 10 câu `test-clean` — `src/eval/eval_baselines.m`

**Mục đích:** đặt codec kinh điển và codec tích chập lên cùng một đồ thị chất lượng theo bitrate, mọi số đo đều qua `evaluate_codec` (C1).

**Lệnh:** `matlab -batch "run('src/eval/eval_baselines.m')"` (từ gốc repo). Thời gian: **4,3 phút** (gồm học sổ mã RVQ 21 s và mọi lần gọi ViSQOL).

**Dữ liệu:** 10 câu LibriSpeech `test-clean` thuộc 8 người nói khác nhau, giữ nguyên mức âm. Ba câu đầu `1089-134686-0000/0013/0026` chính là `utt0..2` của `results/codec_wav/`: script tự kiểm tra bằng tương quan > 0,999 với `utt*_ref.wav`, lệch thì báo lỗi. Bảy câu còn lại rải đều trên danh sách đã sắp xếp: `1320-122617-0035, 237-134493-0014, 3575-170457-0012, 4970-29095-0004, 5683-32866-0013, 6930-75918-0013, 8224-274381-0012`.

**Phương pháp** (theo Bảng `tab:eval-baselines`):

| Phương pháp | Cài đặt | kbps |
|---|---|---|
| PCM tuyến tính | lượng tử đều mid-tread b = 4..16 bit trên [−1, 1) | 64–256 |
| μ-law G.711 | μ = 255, nén → lượng tử đều 8 bit → giãn | 128 |
| ADPCM (tự cài, kiểu G.726) | dự đoán LMS chuẩn hóa bậc 2 trên tín hiệu tái tạo + lượng tử thích nghi lùi Jayant, b = 2..5 bit | 32–80 |
| RVQ dạng sóng | `rvq_fit/encode/decode`, khung 8 mẫu, K = 256, n_q = 1..8; sổ mã học trên 100 câu của người nói train `dev-clean` (không trùng người nói test-clean) | 16–128 |

Codec kinh điển không có trễ nên đo với `Align=false`. Wav của codec tích chập (`results/codec_wav/`) được đo lại bằng cùng hàm (có căn trễ), ghi vào `results/eval_codec.csv`. ViSQOL đo lại khớp với `results/codec_visqol_mean.csv` của A (vd. C16, n_q = 0: 1,556 so với 1,556).

**Kết quả** (`results/eval_baselines.csv`, trung bình ± độ lệch chuẩn giữa 10 câu trong `results/eval_baselines_mean.csv`; trích):

| Phương pháp | kbps | SNR (dB) | segSNR (dB) | ViSQOL |
|---|---|---|---|---|
| RVQ, n_q = 1 | 16 | 11,1 ± 3,7 | 8,0 | 3,09 ± 0,23 |
| RVQ, n_q = 2 | 32 | 16,0 ± 4,4 | 12,7 | 3,66 ± 0,17 |
| ADPCM 2 bit | 32 | 14,6 ± 4,2 | 17,6 | 4,19 ± 0,12 |
| ADPCM 3 bit | 48 | 20,8 ± 4,2 | 23,8 | 4,60 ± 0,08 |
| RVQ, n_q = 3 | 48 | 19,7 ± 4,7 | 16,4 | 4,09 ± 0,11 |
| PCM 4 bit | 64 | 7,4 ± 2,5 | 2,9 | 2,32 ± 0,34 |
| RVQ, n_q = 8 | 128 | 34,8 ± 6,9 | 28,4 | 4,86 ± 0,04 |
| PCM 8 bit | 128 | 28,8 ± 3,3 | 18,7 | 4,31 ± 0,31 |
| μ-law 8 bit | 128 | 37,7 ± 0,2 | 33,0 | 4,88 ± 0,08 |
| PCM 16 bit | 256 | Inf (không mất mát) | 35,0 | 5,00 |
| Codec tích chập C64, n_q = 16 | 8 | −1,9 | — | 1,84 |

Codec tích chập (`results/eval_codec_mean.csv`, 3 câu): ViSQOL 1,1–1,8, SNR −1,7 đến −3,0 dB ở mọi n_q. Độ trễ do bộ căn tìm được nhảy lung tung giữa các n_q (−88 đến +120 mẫu), tức tín hiệu ra gần như không tương quan với dạng sóng gốc: căn trễ không cứu được SNR.

## C3. Ablation codec MLP thu nhỏ — `src/eval/ablation_train.m`, `src/eval/run_ablation.m`

**Cách làm:** `ablation_train(cfg)` chép thuật toán của `src/baseline/exp_train_steps.m` (không sửa file gốc). Bỏ phần vẽ hình/snapshot, thêm đo perplexity từng tầng trên tập test; các trường của `cfg` ghi đè cấu hình gốc. `epochs = 3`. Mỗi lần đổi một tham số so với gốc (D = 16, ngưỡng mã chết 0,05). Cấu hình gốc thuộc cả hai nhóm và có cùng seed, nên chạy một lần và ghi kết quả cho cả hai: 5 lần chạy thật, 6 dòng cấu hình.

**Lệnh:** `matlab -batch "run('src/eval/run_ablation.m')"`. MATLAB tự dùng GPU (RTX 3060 Laptop 6 GB): **0,5–0,9 phút mỗi lần**, tổng khoảng 3,5 phút. Không cần cắt bớt cấu hình.

**Kết quả** (`results/ablation.csv`: SNR test và perplexity từng tầng theo n_q; `results/ablation_runs.csv`: trần không lượng tử, số mã hồi sinh, thời gian):

| Tham số | Giá trị | SNR n_q = 1 | SNR n_q = 8 | SNR không lượng tử | Perplexity tầng 1 | Số mã hồi sinh |
|---|---|---|---|---|---|---|
| D | 8 | 3,62 | 7,74 | 8,32 | 108,9 | 144 |
| D | **16 (gốc)** | 3,65 | 11,05 | 13,75 | 106,8 | 178 |
| D | 32 | 3,65 | 11,23 | 14,61 | 114,5 | 272 |
| Ngưỡng mã chết | 0 | 3,36 | 11,11 | 13,73 | **28,1** | 0 |
| Ngưỡng mã chết | 0,05 (gốc) | 3,65 | 11,05 | 13,75 | 106,8 | 178 |
| Ngưỡng mã chết | 0,5 | 3,68 | 10,53 | 13,70 | 113,0 | 898 |

Hình: `results/figures/ablation.{png,pdf}`.

## C4. Hình và bảng tổng hợp — `src/eval/plot_eval.m`

**Lệnh:** `matlab -batch "run('src/eval/plot_eval.m')"` (< 1 phút). Ra:
- `results/figures/eval_visqol_kbps.{png,pdf}`, `results/figures/eval_snr_kbps.{png,pdf}`: ViSQOL và SNR theo bitrate (thang log), mọi baseline cùng 3 cỡ codec tích chập.
- `results/eval_summary.csv`: bảng gộp mọi điểm (method, kbps, SNR, segSNR, ViSQOL, độ lệch chuẩn).
- `results/eval_kbps_for_visqol.csv`: bitrate nhỏ nhất để ViSQOL trung bình đạt ngưỡng:

| Phương pháp | ≥ 2,5 | ≥ 3,0 | ≥ 3,5 | ≥ 4,0 | ≥ 4,5 |
|---|---|---|---|---|---|
| RVQ dạng sóng | 16 | 16 | 32 | 48 | 80 |
| ADPCM | 32* | 32* | 32* | 32* | 48 |
| PCM | 80 | 96 | 96 | 128 | 144 |
| μ-law | 128* | 128* | 128* | 128* | 128* |
| Codec tích chập C16/C32/C64 | — | — | — | — | — |

(*) là điểm thấp nhất đã đo của phương pháp đó, nên bitrate cần thật có thể còn thấp hơn. "—": chưa đạt trong dải 0,5–8 kbps.

**Nhận xét:**

1. **Cần bao nhiêu kbps để đạt cùng ViSQOL:** để ViSQOL ≥ 4, RVQ dạng sóng cần 48 kbps, ADPCM 32 kbps, PCM 128 kbps. RVQ tiết kiệm gần 3 lần so với PCM nhờ lượng tử vector khai thác tương quan giữa các mẫu, nhưng ADPCM (dự đoán + lượng tử thích nghi) còn tốt hơn RVQ không dự đoán ở 32–48 kbps.
2. **Codec tích chập hiện chưa cạnh tranh được:** ở 8 kbps chỉ đạt ViSQOL 1,84 (C64), thấp hơn cả RVQ dạng sóng 16 kbps (3,09) và PCM 4 bit (2,32). Muốn có lợi thế bitrate như SoundStream/EnCodec thì phải sửa xong huấn luyện encoder–decoder (việc của A); hàm đo và đồ thị đã sẵn để cắm điểm mới vào.
3. **SNR và ViSQOL không đồng nhất:** ở 128 kbps, μ-law có SNR 37,7 dB so với RVQ 8 tầng 34,8 dB nhưng ViSQOL gần bằng nhau (4,88 / 4,86). PCM 8 bit có SNR 28,8 dB mà ViSQOL chỉ 4,31, do nhiễu đều làm hỏng các đoạn nhỏ tiếng (segSNR chỉ 18,7 dB). Vì vậy dùng segSNR và ViSQOL kèm SNR là đúng.
4. **Tham số ablation quan trọng nhất là D:** D = 8 kéo trần autoencoder từ 13,8 xuống 8,3 dB, nên SNR với 8 tầng mất 3,3 dB. Tăng lên D = 32 chỉ thêm 0,2 dB. Tầng 1 gần như không đổi theo D (3,6 dB), vì lúc đó lỗi lượng tử chiếm ưu thế.
5. **Ngưỡng mã chết chủ yếu đổi mức dùng sổ mã, không đổi SNR:** không hồi sinh (ngưỡng 0) thì tầng 1 chỉ dùng hiệu dụng 28/256 từ mã (sổ mã sụp), nhưng SNR với 8 tầng vẫn 11,1 dB vì các tầng sau bù lại. Ngưỡng 0,5 reset 898 lần (gấp 5 lần gốc) và làm mất 0,5 dB ở n_q = 8. Gợi ý cho codec tích chập: ngưỡng quá cao so với số lần chọn mỗi từ mã trong một batch là có hại, khớp với nghi vấn (2) của A, dù ảnh hưởng ở đây nhỏ.

## C5. Slide — `slides/parts/c_eval.py`

Hai slide, chèn trước phần "Đóng góp", số liệu đọc thẳng từ CSV nên chạy lại script là slide tự cập nhật:
1. "So sánh với codec kinh điển: chất lượng theo bitrate": hình ViSQOL–kbps + bảng 5 điểm + số kbps để đạt ViSQOL 4.
2. "Ablation codec MLP thu nhỏ: D và ngưỡng hồi sinh mã chết": hình ablation + bảng SNR / perplexity.

`python slides/build_slides.py` chạy không lỗi (59 slide, slide 54–55 là của C), đã xuất ảnh kiểm tra bố cục. Cần `pip install python-pptx`.

## Cấu hình máy và tổng thời gian

Intel Core i7-11800H, 16 GB RAM, GPU RTX 3060 Laptop 6 GB (chỉ C3 dùng GPU), Windows 11, MATLAB R2024b (CLAUDE.md ghi R2025b; mọi script chạy được trên R2024b), Python 3.12. Tổng thời gian máy chạy khoảng 10 phút, trong ngân sách 2–3 giờ.
