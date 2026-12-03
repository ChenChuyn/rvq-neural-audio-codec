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

*Dùng AI:* Claude Code viết `evaluate_codec.m`, `test_evaluate.m` và bản nháp báo cáo này; mình đã chạy lại kiểm thử và kiểm tra các số trên.
