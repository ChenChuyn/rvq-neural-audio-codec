# Phân công công việc – Codec âm thanh neural dùng RVQ

Bài tập lớn học phần **Hệ thống viễn thông**. GVHD: PGS. TS. Phạm Thành Chuyên.
Hạn nộp: **09/12/2026**. Điều phối và tích hợp: **Thành viên A** (chủ repo), làm việc cùng Claude Code. Mọi thay đổi vào `main` đều qua Pull Request và được A review trước khi merge.

> Thành viên B và C: điền GitHub username vào bảng dưới trong PR đầu tiên.

| | Họ tên | GitHub | Phần việc |
|---|---|---|---|
| A | | ChenChuyn | Khung báo cáo/slide, Ch. 1–4, tích hợp, review |
| B | | | **Sửa huấn luyện codec tích chập, viết script để A chạy trên máy chủ GPU** (Ch. 5, mục codec tích chập) |
| C | | | **Đánh giá, baseline, ablation** (Ch. 5, các mục `TODO(C)`) |

## Trạng thái hiện tại (03/12)

Báo cáo đã sắp lại **tuyến tính** (đọc `report/main.pdf` trước khi bắt đầu):

| Chương | File | Nội dung |
|---|---|---|
| 1 | `c1_gioithieu.tex` | Bài toán, mục tiêu 0,5–8 kbps |
| 2 | `c2_kientruc.tex` | Kiến trúc encoder → RVQ → decoder, codec tích chập của nhóm (Bảng số tham số sinh từ `src/codec/arch_numbers.py`) |
| 3 | `c3_huanluyen.tex` | Encoder/decoder học thế nào: loss, lan truyền ngược, Adam, 8 bước |
| 4 | `c4_rvq.tex` | RVQ: nguyên lý, xây dựng sổ mã, căn cứ chọn K, D, n_q |
| 5 | `c5_thucnghiem.tex` | Thực nghiệm. **B và C làm việc ở chương này** |
| 6 | `c6_ketluan.tex` | Đóng góp, kết luận |

Codec tích chập (PyTorch, `src/codec/`) đã train trên máy chủ: C16 / C32 / C64 (3,9 / 14,9 / 57,5 M tham số), mỗi cỡ 10k bước. Kết quả trong `results/snqr.csv`, `results/codec_visqol*.csv`:

- **RVQ hoạt động tốt:** SQNR latent 35–53 dB.
- **Encoder–decoder chưa học được:** ViSQOL chỉ 1,2–1,8, kém cả mốc nhiễu trắng 10 dB (2,38). Thử λ_t = 10 thì mô hình sụp về im lặng.
- Thí nghiệm học thuộc một đoạn (`overfit_check.py`) đạt 37 dB ⇒ kiến trúc đúng, **lỗi ở cấu hình huấn luyện**. Nghi vấn: (1) commitment loss cộng dồn qua tới 16 tầng (EnCodec lấy trung bình); (2) ngưỡng thay từ mã chết = 2 trong khi mỗi batch trung bình chỉ ~1,6 lần chọn/từ mã ⇒ sổ mã bị reset liên tục; (3) tập train trên máy chủ mới có 4 483 / ~28 500 file của `train-clean-100`.
- **Kết quả chẩn đoán 03/12** (`src/codec/run_diag.bat`, 3k bước C16, `results_diag/` trên máy chủ): E1 bỏ hẳn RVQ (`--no_rvq`) vẫn cho SNR −2,4 dB, SI-SNR −30 dB ở n_q = 0; E2 (`--cmt_mean`) giống vậy dù SQNR latent 12–24 dB. L1 huấn luyện đứng ở ~0,08 suốt 3k bước. ⇒ **Nghi vấn (1), (2) không phải nguyên nhân chính**: chính autoencoder không học được dạng sóng khi train trên nhiều đoạn với loss L1 + mel, trong khi học thuộc một đoạn với L1 thì được.

---

## Thành viên B – Sửa huấn luyện và train lại codec tích chập

**Mục tiêu:** codec C16/C32 có ViSQOL vượt mốc nhiễu 10 dB ở 8 kbps và tăng đơn điệu theo n_q; thay toàn bộ số liệu codec tích chập trong Ch. 5 và slide.

| Việc | Hạn | Xong khi |
|---|---|---|
| B1. Đọc `src/codec/README.md`, `train.py`, `model.py`, mục `sec:codec-discussion` trong `c5_thucnghiem.tex` và kết quả E1/E2 ở trên. Tìm vì sao autoencoder (không RVQ) không học: chạy `--no_rvq` (a) `--lf 0 --lt 1` chỉ L1, (b) như (a) nhưng `--lr` nhỏ hơn, (c) đo độ trễ đầu ra–đầu vào bằng tương quan chéo (lệch pha/độ trễ làm SNR âm dù mel đúng). Thử trước trên máy mình (CPU/GPU nhỏ, `dev-clean`, vài trăm bước); gửi A một `.bat` chạy cả ba, mỗi cái 3k bước C16 | 05/12 | A chạy xong, có cấu hình mà SNR test ở n_q = 0 > 5 dB sau 3k bước |
| B2. Khi B1 xong, bật lại RVQ với cấu hình đó; đồng thời sửa `model.py`/`train.py`: commitment lấy trung bình theo tầng (mặc định), ngưỡng mã chết tỉ lệ theo batch (ví dụ `N_k < 0,01·B·T/K` hoặc bỏ thay mã trong 1k bước đầu), thêm ghi **perplexity từng tầng** vào log. Thử trên máy mình vài trăm bước, rồi gửi A `.bat` chạy 1k bước C16 | 05/12 | Log 1k bước: mel giảm, L1 giảm, perplexity tầng 1 > 100 |
| B3. *(A làm)* Tải đủ `train-clean-100` vào máy chủ, chạy lại `prep.py` | 05/12 | A báo số file train |
| B4. Viết `.bat` train lại **C16 rồi C32**, ≥ 20k bước mỗi cỡ, thư mục mới `runs/C16_v2`, `runs/C32_v2` (không ghi đè run cũ, Ch. 5 vẫn dùng làm “trước khi sửa”). C64 chỉ làm nếu còn thời gian. A chạy | 07/12 | A chép log về repo |
| B5. Đánh giá (A chạy trên máy chủ, B chạy `visqol_codec.m` trên máy mình với wav A gửi): `eval_snqr.py` (→ `results/snqr_v2.csv`) và `src/codec/visqol_codec.m` (→ `results/codec_visqol_v2.csv`); `log_to_csv.py` → `results/codec_log_v2.csv`. Chép CSV về repo | 07/12 | CSV trong `results/` |
| B6. Viết vào `c5_thucnghiem.tex`: mục mới **“Sau khi sửa cấu hình huấn luyện”** ngay sau `sec:codec-discussion` (bảng trước/sau, hình loss + ViSQOL theo n_q bằng PGFPlots đọc CSV trong `report/data/`); điền `sec:codec-lt10` (A gửi `results_lt10/snqr.csv`). Slide trong `slides/parts/b_codec.py` | 08/12 | `build.ps1` và `build_slides.py` chạy không lỗi |

**Chỉ A làm việc với máy chủ GPU.** B không cần quyền SSH; quy trình:

1. B sửa code trong `src/codec/`, chạy thử vài trăm bước trên máy mình (`dev-clean`) để chắc không lỗi.
2. B viết một file `src/codec/run_*.bat` (xem `run_diag.bat` làm mẫu): train → eval → in log, mỗi thí nghiệm một thư mục `runs/<tên>` mới. Mở PR (hoặc nhắn A tên nhánh).
3. A kéo code lên máy chủ, chạy `.bat`, chép log và CSV về `results/` rồi push lên nhánh của B.
4. B đọc kết quả, quyết định bước tiếp. Mỗi vòng mất vài giờ train, nên gom nhiều thí nghiệm vào một `.bat`.

## Thành viên C – Đánh giá, baseline, ablation

**Mục tiêu:** điền ba mục `TODO(C)` cuối Ch. 5: so sánh với codec kinh điển, kết quả ablation, thảo luận. Giao thức đánh giá (`sec:eval-protocol`), phương pháp so sánh (`sec:eval-baselines`) và thiết kế ablation (`sec:eval-ablation`) đã viết sẵn, **làm đúng theo đó**.

| Việc | Hạn | Xong khi |
|---|---|---|
| C1. `src/eval/evaluate_codec.m`: nhận tín hiệu gốc + tái tạo, trả SNR, segSNR, ViSQOL (`visqol`, chế độ speech, như `src/codec/visqol_codec.m`) | 04/12 | `src/eval/test_evaluate.m` pass (giống hệt ⇒ SNR = Inf; nhiễu biết trước ⇒ SNR đúng ±0,1 dB) |
| C2. Baseline PCM (giảm bit), μ-law G.711, ADPCM, RVQ cổ điển (`src/baseline/rvq_*.m`) trên **cùng các câu `test-clean`** mà `eval_snqr.py` dùng (A gửi danh sách hoặc lấy từ `results/codec_wav/`), cùng hàm đo C1 | 05/12 | `results/eval_baselines.csv` (method, kbps, snr, segsnr, visqol) |
| C3. ViSQOL cho codec trên **≥ 20 câu** thay vì 3 (hiện `eval_snqr.py` chỉ ghi wav cho 3 câu đầu): thêm cờ ghi wav cho n câu vào `eval_snqr.py`, A chạy trên máy chủ và gửi wav; ViSQOL chạy trên máy mình | 07/12 | `results/codec_visqol_v2.csv` đủ 20 câu, có độ lệch chuẩn |
| C4. Ablation trên `src/baseline/exp_train_steps.m` theo Bảng thiết kế ablation: D ∈ {8,16,32}, β ∈ {0,1; 0,25; 1}, p_dropout ∈ {0; 0,5; 1}, ngưỡng mã chết ∈ {0; 0,05; 0,5}, mỗi lần đổi một tham số. Chạy được trên máy cá nhân | 06/12 | `results/ablation.csv` (tham số, giá trị, n_q, snr, perplexity) |
| C5. Viết `sec:eval-results` (hình ViSQOL và SNR theo kbps, thang log, gồm cả điểm codec tích chập của B), `sec:eval-ablation-results`, phần thảo luận. Slide trong `slides/parts/c_eval.py` | 08/12 | `build.ps1` và `build_slides.py` chạy không lỗi |

Ghi chú: ngưỡng mã chết trong ablation (C4) là câu hỏi B đang gặp ở codec tích chập, nên gửi B kết quả C4 sớm.

---

## Cách làm việc (bắt buộc)

1. **Lấy repo:** `git clone https://github.com/ChenChuyn/rvq-neural-audio-codec.git`. A sẽ mời bạn làm collaborator; chấp nhận lời mời qua email GitHub.
2. **Mỗi người một nhánh:** `git switch -c b/train-fix` (B) hoặc `git switch -c c/eval` (C). Không commit thẳng vào `main`.
3. **Chỉ sửa file của mình:** B: `src/codec/`, `slides/parts/b_codec.py`, các mục codec tích chập trong `c5_thucnghiem.tex`. C: `src/eval/`, `slides/parts/c_eval.py`, các mục `TODO(C)` trong `c5_thucnghiem.tex`. Hai người cùng sửa `c5_thucnghiem.tex` nhưng ở mục khác nhau; pull `main` trước khi mở PR. Cần sửa file chung (`main.tex`, `refs*.bib`, `build_slides.py`, `build.ps1`, `figs_all.tex`, `src/baseline/`) thì ghi rõ lý do trong PR.
4. **Số liệu có nguồn:** mọi con số trong báo cáo phải do một script trong repo sinh ra, ghi vào `results/*.csv`. Không chép số từ bài báo vào bảng kết quả của nhóm. Hình PGFPlots đọc CSV chép sang `report/data/`.
5. **Hình:** tự vẽ (TikZ/PGFPlots) hoặc sinh từ kết quả tự chạy. Hình kiến trúc lấy từ bài báo chỉ khi ghi nguồn ngay dưới hình ("Nguồn: [ref], Hình x"). Thêm hình TikZ mới phải thêm tên vào cả `report/figures/src/figs_all.tex` và danh sách `names` trong `report/build.ps1`, đúng thứ tự.
6. **Pull Request:** mở PR vào `main`, mô tả: đã làm gì, chạy lệnh gì để kiểm tra, kết quả chính (vài con số). A review và merge.
7. **Dữ liệu không đưa lên git:** LibriSpeech tải từ <https://www.openslr.org/12>. Máy cá nhân: `dev-clean` vào `data/librispeech/`. Máy chủ: `test-clean` + `train-clean-100` ở `D:\RVQ\data`. Checkpoint `.pt` không đưa lên git.

## Dùng AI (Claude Pro / ChatGPT Plus)

- **Claude Code** (có trong Claude Pro): mở thư mục repo, Claude tự đọc `CLAUDE.md`. Câu mở đầu gợi ý:
  > Đọc CLAUDE.md, TASKS.md và src/codec/README.md. Tôi là thành viên B, làm việc B1. Đọc mục "Codec tích chập: chẩn đoán" trong report/chapters/c5_thucnghiem.tex trước.
- **Codex** (có trong ChatGPT Plus): mở repo, Codex tự đọc `AGENTS.md` (trỏ về cùng hướng dẫn). Câu mở đầu tương tự, thay phần việc của bạn.
- AI viết code thì bạn vẫn phải **chạy và hiểu** kết quả; ghi trong PR những gì AI đã làm. Không dán khóa API, mật khẩu, địa chỉ máy chủ vào chat hay vào repo.
