# Phân công công việc – Codec âm thanh neural dùng RVQ

Bài tập lớn học phần **Hệ thống viễn thông**. GVHD: PGS. TS. Phạm Thành Chuyên.
Hạn nộp: **09/12/2026**. Điều phối và tích hợp: **Thành viên A** (chủ repo), làm việc cùng Claude Code. Mọi thay đổi vào `main` đều qua Pull Request và được A review trước khi merge.

> Thành viên B và C: điền GitHub username vào bảng dưới trong PR đầu tiên.

| | Họ tên | GitHub | Phần việc |
|---|---|---|---|
| A | | ChenChuyn | Báo cáo/slide, chạy máy chủ GPU, tích hợp báo cáo của B, C, review |
| B | | TranThanhDat300505 | **Chẩn đoán codec tích chập ở quy mô nhỏ** (Python, máy cá nhân) |
| C | | cuogrec | **Đánh giá, baseline, ablation** (MATLAB, máy cá nhân) |

## Trạng thái hiện tại (03/12)

Báo cáo đã sắp lại **tuyến tính** (đọc `report/main.pdf` trước khi bắt đầu):

| Chương | File | Nội dung |
|---|---|---|
| 1 | `c1_gioithieu.tex` | Bài toán, mục tiêu 0,5–8 kbps |
| 2 | `c2_kientruc.tex` | Kiến trúc encoder → RVQ → decoder, codec tích chập của nhóm (Bảng số tham số sinh từ `src/codec/arch_numbers.py`) |
| 3 | `c3_huanluyen.tex` | Encoder/decoder học thế nào: loss, lan truyền ngược, Adam, 8 bước |
| 4 | `c4_rvq.tex` | RVQ: nguyên lý, xây dựng sổ mã, căn cứ chọn K, D, n_q |
| 5 | `c5_thucnghiem.tex` | Thực nghiệm. A điền từ báo cáo `notes/B.md`, `notes/C.md` |
| 6 | `c6_ketluan.tex` | Đóng góp, kết luận |

Codec tích chập (PyTorch, `src/codec/`) đã train trên máy chủ: C16 / C32 / C64 (3,9 / 14,9 / 57,5 M tham số), mỗi cỡ 10k bước. Kết quả trong `results/snqr.csv`, `results/codec_visqol*.csv`:

- **RVQ hoạt động tốt:** SQNR latent 35–53 dB.
- **Encoder–decoder chưa học được:** ViSQOL chỉ 1,2–1,8, kém cả mốc nhiễu trắng 10 dB (2,38). Thử λ_t = 10 thì mô hình sụp về im lặng.
- Thí nghiệm học thuộc một đoạn (`overfit_check.py`) đạt 37 dB ⇒ kiến trúc đúng, **lỗi ở cấu hình huấn luyện**. Nghi vấn: (1) commitment loss cộng dồn qua tới 16 tầng (EnCodec lấy trung bình); (2) ngưỡng thay từ mã chết = 2 trong khi mỗi batch trung bình chỉ ~1,6 lần chọn/từ mã ⇒ sổ mã bị reset liên tục; (3) tập train trên máy chủ mới có 4 483 / ~28 500 file của `train-clean-100`.
- **Kết quả chẩn đoán 03/12** (`src/codec/run_diag.bat`, 3k bước C16, `results_diag/` trên máy chủ): E1 bỏ hẳn RVQ (`--no_rvq`) vẫn cho SNR −2,4 dB, SI-SNR −30 dB ở n_q = 0; E2 (`--cmt_mean`) giống vậy dù SQNR latent 12–24 dB. L1 huấn luyện đứng ở ~0,08 suốt 3k bước. ⇒ **Nghi vấn (1), (2) không phải nguyên nhân chính**: chính autoencoder không học được dạng sóng khi train trên nhiều đoạn với loss L1 + mel, trong khi học thuộc một đoạn với L1 thì được.

---

## Nguyên tắc chung cho B và C

- **B và C chỉ chạy trên máy cá nhân.** Không cần quyền vào máy chủ GPU; mọi việc huấn luyện lớn do A chạy.
- **Ngân sách thời gian: tổng thời gian máy chạy ≤ 2–3 giờ** mỗi người (tính cho laptop yếu, chỉ CPU). Lần chạy đầu tiên của mỗi việc: ghi lại thời gian; nếu dự tính vượt ngân sách thì giảm số bước/số câu theo ghi chú trong bảng, không cần hỏi lại.
- Mỗi việc nộp lại gồm: **script** đã chạy, **CSV** trong `results/`, và **một báo cáo ngắn** `notes/B.md` hoặc `notes/C.md` (Markdown, tiếng Việt): mục đích, lệnh đã chạy, cấu hình máy (CPU/GPU, thời gian chạy), bảng số liệu, 3–5 câu nhận xét. A chuyển báo cáo này vào LaTeX (Ch. 5) và slide, nên B, C **không cần cài LaTeX**.
- Nộp bằng Pull Request (mục "Cách làm việc" dưới). Không quen git thì nén thư mục gửi A, nhưng PR được ưu tiên.

---

## Việc chính – A (máy chủ GPU)

Tìm cấu hình để autoencoder học được dạng sóng (đang chạy `src/codec/run_fix.bat`: chỉ L1, giảm lr, giảm trọng số mel, đo độ trễ bằng `delay_check.py`), sửa huấn luyện, train lại C16/C32, đánh giá, viết kết quả codec tích chập vào Ch. 5. **B và C không phụ thuộc vào việc này và ngược lại.**

## Thành viên B – Kiểm chứng độc lập trên máy cá nhân (Python, phụ trợ)

**Mục tiêu:** lặp lại chẩn đoán của A trên dữ liệu khác (`dev-clean`) và máy khác để kết luận chắc hơn, rồi viết phần giải thích + slide. Nếu không kịp, báo cáo vẫn đủ phần chính.

Chuẩn bị: Python 3.12, `pip install torch torchaudio soundfile numpy` (bản CPU được). Tải `dev-clean.tar.gz` từ <https://www.openslr.org/12>, giải nén vào `data/librispeech/`. Các script trong `src/codec/` tự chạy trên CPU nếu không có GPU.

| Việc | Hạn | Nộp lại |
|---|---|---|
| B1. Kiểm tra môi trường: `python src/codec/overfit_check.py --data data/librispeech/LibriSpeech/dev-clean --steps 200` (≈ 5–10 phút) | 04/12 | Dòng log cuối + thời gian chạy trong `notes/B.md` |
| B2. Hai lần chạy **không RVQ**, C = 16, `--bs 8 --steps 300` (≈ 20–40 phút mỗi lần; quá 45 phút thì giảm `--steps 150`): (a) `--no_rvq --lt 1 --lf 1` (cấu hình đang lỗi); (b) `--no_rvq --lt 1 --lf 0` (chỉ L1). Rồi `python src/codec/delay_check.py --data <dev-clean> --runs runs/<a> runs/<b> --n_files 5` | 06/12 | `results/diag_local.csv` (cấu hình, L1 đầu/cuối, SNR trước/sau bù trễ) + nhận xét: có giống kết quả máy chủ không |
| B3. Viết đoạn giải thích (Markdown) vì sao loss mel không ràng buộc pha nên dạng sóng có thể sai dù phổ đúng, dùng số của B2 và số A gửi; slide trong `slides/parts/b_codec.py` | 08/12 | `notes/B.md` + `python slides/build_slides.py` chạy không lỗi |

## Thành viên C – So sánh với codec kinh điển và ablation (MATLAB)

**Mục tiêu:** so codec của nhóm với codec kinh điển cùng bitrate, và chọn thông số bằng ablation. Giao thức đã viết sẵn ở Ch. 5 (`sec:eval-protocol`, `sec:eval-baselines`, `sec:eval-ablation`), **làm đúng theo đó**.

Chuẩn bị: MATLAB có Audio Toolbox (cho `visqol`), Signal Processing, Statistics, Deep Learning Toolbox. Tải `test-clean.tar.gz` từ <https://www.openslr.org/12> vào `data/librispeech/`. Wav đầu ra của codec tích chập đã có sẵn ở `results/codec_wav/` (3 câu × 3 cỡ mô hình × n_q).

| Việc | Hạn | Nộp lại |
|---|---|---|
| C1. `src/eval/evaluate_codec.m`: nhận tín hiệu gốc + tái tạo, trả SNR, segSNR, ViSQOL (chế độ speech, như `src/codec/visqol_codec.m`) | 04/12 | `src/eval/test_evaluate.m` pass (giống hệt ⇒ SNR = Inf; nhiễu biết trước ⇒ SNR đúng ±0,1 dB) |
| C2. Baseline PCM (giảm bit), μ-law G.711, RVQ cổ điển (`src/baseline/rvq_*.m`) trên **10 câu `test-clean`** (≈ 20–30 phút gồm ViSQOL; chậm thì giảm còn 5 câu, phải giữ 3 câu của `results/codec_wav/`), trong đó có 3 câu gốc của `results/codec_wav/`; đo bằng C1 | 05/12 | `results/eval_baselines.csv` (method, kbps, file, snr, segsnr, visqol) |
| C3. Ablation: chép `src/baseline/exp_train_steps.m` thành hàm `src/eval/ablation_train.m(cfg)` (không sửa file gốc), chạy 6 lần, mỗi lần đổi một tham số: D ∈ {8, 16, 32} và ngưỡng mã chết ∈ {0; 0,05; 0,5}. Đặt `cfg.epochs = 3` (bản gốc 10; SNR đã gần bão hòa ở epoch 3–4). Đo thời gian lần đầu; nếu > 20 phút/lần thì chỉ chạy D ∈ {8, 16, 32} | 06/12 | `results/ablation.csv` (tham số, giá trị, n_q, snr, perplexity) |
| C4. Hình ViSQOL và SNR theo kbps (thang log) cho mọi baseline + điểm codec tích chập (`results/codec_visqol.csv`), vẽ bằng MATLAB lưu `results/figures/`; bảng tổng hợp; nhận xét: cần bao nhiêu kbps để đạt cùng ViSQOL, tham số ablation nào quan trọng nhất | 07/12 | Hình + `notes/C.md` |
| C5. Slide trong `slides/parts/c_eval.py` | 08/12 | `python slides/build_slides.py` chạy không lỗi |

Ghi chú: ngưỡng mã chết (C3) cũng là nghi vấn ở codec tích chập; có kết quả thì gửi A sớm.

---

## Cách làm việc (bắt buộc)

1. **Lấy repo:** `git clone https://github.com/ChenChuyn/rvq-neural-audio-codec.git`. A sẽ mời bạn làm collaborator; chấp nhận lời mời qua email GitHub.
2. **Mỗi người một nhánh:** `git switch -c b/train-fix` (B) hoặc `git switch -c c/eval` (C). Không commit thẳng vào `main`.
3. **Chỉ sửa file của mình:** B: `src/codec/`, `notes/B.md`, `slides/parts/b_codec.py`. C: `src/eval/`, `notes/C.md`, `slides/parts/c_eval.py`. `report/` do A sửa. Cần sửa file chung (`build_slides.py`, `src/baseline/`) thì ghi rõ lý do trong PR.
4. **Số liệu có nguồn:** mọi con số trong báo cáo phải do một script trong repo sinh ra, ghi vào `results/*.csv`. Không chép số từ bài báo vào bảng kết quả của nhóm. Hình PGFPlots đọc CSV chép sang `report/data/`.
5. **Hình:** tự vẽ (TikZ/PGFPlots) hoặc sinh từ kết quả tự chạy. Hình kiến trúc lấy từ bài báo chỉ khi ghi nguồn ngay dưới hình ("Nguồn: [ref], Hình x"). Thêm hình TikZ mới phải thêm tên vào cả `report/figures/src/figs_all.tex` và danh sách `names` trong `report/build.ps1`, đúng thứ tự.
6. **Pull Request:** mở PR vào `main`, mô tả: đã làm gì, chạy lệnh gì để kiểm tra, kết quả chính (vài con số). A review và merge.
7. **Dữ liệu không đưa lên git:** LibriSpeech tải từ <https://www.openslr.org/12> vào `data/librispeech/` (B: `dev-clean`; C: `test-clean`). Checkpoint `.pt` và `runs/` không đưa lên git.

## Dùng AI (Claude Pro / ChatGPT Plus)

- **Claude Code** (có trong Claude Pro): mở thư mục repo, Claude tự đọc `CLAUDE.md`. Câu mở đầu gợi ý:
  > Đọc CLAUDE.md, TASKS.md và src/codec/README.md. Tôi là thành viên B, làm việc B1 trên máy cá nhân. Đọc mục "Kết quả chẩn đoán 03/12" trước.
- **Codex** (có trong ChatGPT Plus): mở repo, Codex tự đọc `AGENTS.md` (trỏ về cùng hướng dẫn). Câu mở đầu tương tự, thay phần việc của bạn.
- AI viết code thì bạn vẫn phải **chạy và hiểu** kết quả; ghi trong PR những gì AI đã làm. Không dán khóa API, mật khẩu, địa chỉ máy chủ vào chat hay vào repo.
