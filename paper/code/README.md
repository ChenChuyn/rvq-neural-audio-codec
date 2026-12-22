# Dựng lại các hình trong báo cáo

Các script yêu cầu **MATLAB R2025a trở lên**, tự tìm gốc repo từ `mfilename('fullpath')`, chạy được từ bất kỳ thư mục nào. Không cần tải LibriSpeech hoặc huấn luyện lại codec để dựng hình. Mỗi script độc lập, không phụ thuộc script hình khác.

**Trọng số demo không có trong git:** nhóm nộp kèm `codec_C32_v5b.mat` (khoảng 63 MB); đặt file tại **`src/demo/codec_C32_v5b.mat`** trước khi chạy hình 7. File chứa cả trọng số và tín hiệu tham chiếu LibriSpeech **2 s** (`ref.x`, 32000 mẫu, 16 kHz).

Hình 1 dùng **TikZ, biên dịch bằng `pdflatex`**. Hình 2 dùng **dữ liệu giả lập với RNG cố định**. Hình **3–6 và 8 đọc CSV**. Hình 7 chạy suy luận từ **trọng số và đoạn tham chiếu 2 s trong MAT**.

| Hình | Script | Dữ liệu đầu vào trong `results/` (trừ khi ghi rõ) | Script sinh dữ liệu trong repo | File đầu ra trong `paper/figures/` |
|---|---|---|---|---|
| 1 — Hệ thống | `../figures/fig1_system.tex` (TikZ) | Không dùng CSV; chuyển thể `report/figures/src/fig_codec_arch.tex` | Kiến trúc trong `src/codec/model.py`, `src/demo/codec_encode.m`, `codec_decode.m` | `fig1_system.pdf`; `fig1_system.png` qua lệnh chuyển bên dưới |
| 2 — RVQ 2D | `fig2_rvq_2d.m` | Giả lập cố định `rng(0, 'twister')` theo `src/baseline/demo_rvq_2d.m` | Gọi `src/baseline/rvq_fit.m`, `rvq_encode.m`, `rvq_decode.m` trên 4000 điểm 2D, K=4, 3 tầng | `fig2_rvq_2d.{pdf,png}` |
| 3 — SQNR/bit | `fig3_sqnr_bits.m` | `sqnr_pcm.csv`; `sqnr_vq_D2.csv`, `sqnr_vq_D4.csv`, `sqnr_vq_D8.csv`; `sqnr_rvq_D8_K256.csv`, `sqnr_rvq_D16_K256.csv`, `sqnr_rvq_D4_K16.csv` | `src/baseline/sweep_sqnr_bits.m` | `fig3_sqnr_bits.{pdf,png}` |
| 4 — VQ/RVQ | `fig4_vq_vs_rvq.m` | `vq_vs_rvq.csv` | `src/baseline/baseline_rvq_audio.m` | `fig4_vq_vs_rvq.{pdf,png}` |
| 5 — Huấn luyện | `fig5_codec_training.m` | `snqr_v4_c16.csv`, `snqr_v5_100k.csv` (17 dòng dữ liệu đầu), `snqr_v5b.csv` | `src/codec/eval_snqr.py`, được gọi bởi `run_v4.bat`, `run_v5.bat`, `run_v5b.bat` trong `src/codec/` | `fig5_codec_training.{pdf,png}` |
| 6 — Bitrate/chất lượng | `fig6_rate_quality.m` | `eval_codec_mean.csv` (method `C32_v5b`), `eval_baselines_mean.csv` | `src/eval/eval_baselines.m` | `fig6_rate_quality.{pdf,png}` |
| 7 — Demo | `fig7_demo.m` | `src/demo/codec_C32_v5b.mat`: trọng số và `ref.x` 2 s | `src/codec/export_matlab.py`; suy luận bằng ba hàm `codec_load/codec_encode/codec_decode` trong `src/demo/` | `fig7_demo.{pdf,png}` |
| 8 — Ablation | `fig8_ablation.m` | `ablation.csv` (`param,value,n_q,snr,perplexity`) | `src/eval/run_ablation.m`, gọi `src/eval/ablation_train.m` | `fig8_ablation.{pdf,png}` |

## Cách chạy

Trong MATLAB, chạy **từ gốc repo**:

```matlab
run('paper/code/fig6_rate_quality.m'); % Một hình
run('paper/code/run_all_figs.m');      % Lần lượt hình 2..8
```

Hoặc từ PowerShell tại gốc repo:

```powershell
matlab -batch "run('paper/code/run_all_figs.m')"
```

Hình 1 dùng pdfLaTeX, không chạy trong MATLAB:

```powershell
Set-Location paper/figures
pdflatex fig1_system.tex
```

Để có PNG của hình 1 cho slide, dùng PyMuPDF nếu đã cài:

```powershell
python -c "import pymupdf; d=pymupdf.open('fig1_system.pdf'); d[0].get_pixmap(dpi=300).save('fig1_system.png'); d.close()"
```

Các script MATLAB xuất cả `paper/figures/figN_ten.pdf` với `ContentType='vector'` và `figN_ten.png` ở **300 dpi**, font Arial **8 pt**. Hình **2, 3, 4, 5, 8 rộng 3,5 inch (một cột)**; hình **6, 7 rộng 7,16 inch (hai cột)**. Hình 2 dùng lưới **2×2**; hình 4, 5, 8 xếp **2×1 dọc**, mỗi hình có một legend chung ngoài trục; hình 3 có legend ngoài trục, hai cột. Chiều cao tương ứng hình 2–8: 3,8 / 3,8 / 4,2 / 4,8 / 3,30 / 5,55 / 4,8 inch. Chiều rộng/cao được đặt ngay trong `exportgraphics` (tùy chọn có từ R2025a), tránh sai cỡ do cắt lề tự động. Mọi figure dùng `Visible='off'` và đóng sau khi xuất đủ PDF/PNG. Phổ trong hình 7 là ảnh dữ liệu trong PDF; trục và chữ vẫn xuất vectơ.

Yêu cầu: MATLAB cơ bản cho hình 3..6, 8; Statistics and Machine Learning Toolbox (`kmeans`, `statset`) cho hình 2; Signal Processing Toolbox (`spectrogram`) cho hình 7. Cổng suy luận demo dùng phép toán MATLAB cơ bản, không cần PyTorch hoặc Deep Learning Toolbox để chạy hình 7.

## Truy xuất và đọc đúng số liệu

- Tất cả `readtable` giữ nguyên tên header bằng `VariableNamingRule='preserve'`; các bảng có cột văn bản dùng thêm `TextType='string'`.
- Hình 2 là minh họa giả lập, chỉ fit ví dụ 2D rất nhỏ, không đọc CSV và không học lại mô hình âm thanh. Không dùng nó làm kết quả chất lượng codec.
- Hình 3 dùng cột `R` (bit/**mẫu**). Tại 1 bit/mẫu, VQ D=8 và RVQ D=8, K=256 cùng đạt SQNR 13,67 dB; PCM −13,92 dB, chênh lệch **27,58 dB**. Hình 4 dùng `bits` (bit/**vector**); `vq_cost`, `rvq_cost` là **số từ mã lưu**, không phải thời gian chạy. Ở 10 bit/vector: VQ 1024 từ mã, RVQ 20 từ mã; SNR tương ứng 16,06 và 11,08 dB. RVQ tiết kiệm sổ mã nhưng vẫn có chênh lệch chất lượng.
- Các CSV `snqr_*.csv` do `eval_snqr.py` sinh với tên đầu ra gốc `snqr.csv`, sau đó được lưu theo phiên đánh giá. Trong `src/` không có chuỗi tên phiên đầy đủ; grep `snqr.csv` và lệnh `eval_snqr.py` trong các file `.bat` xác nhận nguồn. Không chạy lại các file `.bat` chỉ để dựng hình vì chúng có lệnh huấn luyện.
- `snqr_v5_100k.csv` ghép hai khối: **17 dòng đầu là C32_v4**, khối sau là C32_v5 bị sụp. Hình 5 chỉ lấy khối đầu đúng như hình gốc `report/figures/src/fig_codec_v5.tex`. Điểm `n_q=0` là trần autoencoder không lượng tử, hiển thị hình thoi rời tại tick **`0 (AE)`**, giải thích trong legend chung; **không phải codec 0 kbps**. Nhãn trục có `n_q` dùng `Interpreter='tex'`, legend tên mô hình có dấu gạch dưới dùng `Interpreter='none'`.
- Hình 5 theo mô tả báo cáo là đánh giá trên **200 câu** test-clean. Hình 6 dùng `eval_codec_mean.csv`: codec neural **3 câu**, baseline **10 câu**, cùng hàm đo `evaluate_codec.m` (codec neural có căn trễ). Ba câu codec nằm trong tập 10 câu baseline, nhưng hai tập lấy trung bình không trùng hoàn toàn; so sánh có tính thăm dò, chưa chứng minh ưu thế trên cùng toàn bộ tập đo. Hình 6 **không vẽ RVQ minh họa dev-clean**; mỗi đường ghi số câu từ `GroupCount` trong legend. Luật μ chỉ có marker rời, không nối nét. ViSQOL thiếu (`NaN`) không bị thay bằng số giả; PCM 256 kbps có SNR vô hạn được ghi chú và bỏ khỏi đường SNR.
- **Không trộn giao thức:** tại 0,5 / 2 / 8 kbps, `snqr_v5b.csv` cho SNR **2,61 / 5,84 / 7,67 dB**; `eval_codec_mean.csv` cho SNR **2,61 / 6,70 / 9,05 dB**, ViSQOL **1,75 / 2,00 / 2,15**. Slide hiển thị rõ các nguồn/tập đo. Cỡ tập 200 câu được ghi theo báo cáo và cấu hình đánh giá; CSV trung bình `snqr` không lưu số câu thực chạy.
- Hình 7 giữ nguyên `ref.x` đã chuẩn hóa, đúng 2 s, không đổi gain, không căn trễ khi đo SNR; dùng cùng thang biên độ và dB/Hz cho ba hàng. Với bản MAT nhóm nộp kèm, SNR ở 0,5 / 8 kbps là **2,71 / 8,90 dB**. SNR trên một câu demo không thay thế SNR trung bình. Mất năng lượng trên 3 kHz giúp giải thích hạn chế ViSQOL. Đây là suy luận trên đoạn thu sẵn; chưa đo hay khẳng định xử lý streaming thời gian thực.
- Hình 8 là ablation codec MLP thu nhỏ, không phải C32_v5b. Mỗi tham số một ô, mỗi giá trị một đường khác màu/nét/marker; legend chung ghi **D = 8/16/32** và **Ngưỡng = 0/0,05/0,5**. Cột perplexity được giữ trong CSV nhưng không vẽ trong hình này.

## Nếu thiếu trọng số demo

`codec_C32_v5b.mat` khoảng 63 MB, **không nằm trong git, nhóm nộp kèm và người chạy đặt vào `src/demo/`**. Bản nộp kèm là nguồn chuẩn để tái lập đúng hình 7 và SNR trên slide. Có thể xuất bản khác từ **checkpoint đã huấn luyện** và một câu test 16 kHz dài ít nhất 2 s:

```powershell
python src/codec/export_matlab.py --ckpt runs/C32_v5b/model.pt --wav <cau_test_16kHz.wav> --out src/demo/codec_C32_v5b.mat
```

Lệnh này chỉ xuất trọng số, không huấn luyện. Script xuất lấy tối đa 2 giây, chuẩn hóa đỉnh về 0,9 và lưu `ref.x`; hình 7 kiểm tra đúng 32000 mẫu. **Đổi câu tham chiếu sẽ đổi SNR demo**, nên không dùng bản MAT khác để đối chiếu số 2,71 / 8,90 dB trên slide. `fig7_demo.m` dừng với hướng dẫn rõ nếu thiếu MAT. `run_all_figs.m` vẫn thử các hình còn lại, in thời gian từng hình, rồi báo lỗi tổng nếu có hình chưa thành công.

## Dựng slide tóm tắt

Sau khi dựng PNG (hoặc trước đó để kiểm tra nội dung):

```powershell
python slides/build_short.py
```

Kết quả: `slides/RVQ_tom_tat.pptx`, **9 slide** theo template HUST, mỗi slide có ghi chú tiếng Việt; slide 8 thêm hình ablation. Slide 5 đọc SNR/AE từ CSV, bảng slide 6 dùng hai chữ số thập phân. Entropy chỉ số C32_v5b lấy trung bình 16 tầng từ `entropy_bits` trong `snqr_v5b.csv`: **9,188 ≈ 9,2 bit/chỉ số so với 10 bit đóng gói cố định**; hệ thống chưa triển khai mã entropy. Trên phần chữ của slide, dùng **N** cho số tầng và **2ᴮ** cho số từ mã VQ.

Sau khi dựng lại hình bằng MATLAB và TikZ, **chạy lại script slide** để nhúng PNG mới. Nếu thiếu PNG, script in cảnh báo và để trống vùng hình. Không nhập `build_slides.py` vì script đó dựng toàn bộ deck ngay khi import.
