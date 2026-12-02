# Phân công công việc – Codec âm thanh neural dùng RVQ

Hạn nộp: **09/12/2026**. Nhóm 3 người. Điều phối và tích hợp: **Thành viên A** (chủ repo), làm việc cùng Claude Code. Mọi thay đổi vào `main` đều qua Pull Request và được A review trước khi merge.

> Thành viên B và C: điền tên + GitHub username vào bảng dưới trong PR đầu tiên.

| | Họ tên | GitHub | Phần việc |
|---|---|---|---|
| A | (chủ repo) | ChenChuyn | Lý thuyết (Ch. 1–2), RVQ cổ điển và thí nghiệm codec thu nhỏ (Ch. 3), tích hợp báo cáo/slide, review |
| B | | | **Codec neural tích chập đầy đủ + huấn luyện GPU** (Ch. 4) |
| C | | | **Đánh giá, baseline, ablation** (Ch. 5) |

## Trạng thái hiện tại (02/12)

Đã xong, đọc trước khi bắt đầu:

- Báo cáo `report/main.pdf`: Ch. 2 (lý thuyết VQ/RVQ, kiến trúc codec, **quy trình huấn luyện 8 bước** ở Mục 2.x "Quy trình huấn luyện đầu–cuối từng bước"), Ch. 3 (kết quả RVQ cổ điển, sai số RVQ qua decoder, **thí nghiệm huấn luyện đầu–cuối**).
- Code mẫu huấn luyện đầu–cuối: `src/baseline/exp_train_steps.m` (MLP + RVQ 8×256, STE, commitment, EMA, dropout, Adam, log từng bước). **Phần của B và C dựng tiếp trên file này, không viết lại từ đầu.**
- Slide: `slides/RVQ_bao_cao_tien_do_v3.pptx` (sinh bởi `slides/build_slides.py`).

---

## Thành viên B – Codec neural tích chập đầy đủ (Ch. 4)

**Mục tiêu:** thay MLP trong `exp_train_steps.m` bằng encoder/decoder tích chập 1D kiểu SoundStream thu gọn, huấn luyện trên máy chủ GPU, ra đường cong SNR theo bitrate.

| Việc | Hạn | Xong khi |
|---|---|---|
| B1. Script `src/codec/train_codec.m`: cài **đúng kiến trúc Bảng 4.1 của báo cáo** (kênh 32→64→128→256→512, stride 2-4-5-8 ⇒ 320 mẫu/vector, latent D = 64, khối dư dilation 1,3,9, ELU), decoder đối xứng dùng `transposedConv1dLayer`. Đổi kiến trúc thì sửa `src/codec/arch_numbers.py` và Bảng 4.1 cho khớp. Giữ nguyên phần RVQ/STE/EMA/dropout/Adam của `exp_train_steps.m` | 04/12 | Chạy 50 iteration trên CPU với dữ liệu nhỏ không lỗi; số tham số in ra khớp `arch_numbers.py` (9 510 977) |
| B2. Loss: L1 miền thời gian + mel đa thang (dùng `melSpectrogram`, Audio Toolbox) + β·commitment, theo Mục 2 "Hàm mất mát" | 04/12 | Mỗi thành phần loss được ghi riêng vào log |
| B3. Huấn luyện trên máy chủ GPU (RTX 4060, xin A quyền truy cập), LibriSpeech `train-clean-100` hoặc `dev-clean`, lưu checkpoint | 06/12 | `results/codec_log.csv`, `results/codec_snr_nq.csv` (SNR test theo n_q = 1..8), checkpoint để C đánh giá |
| B4. Mục 4.1–4.2 (kiến trúc, cấu hình) đã viết sẵn. B điền Mục 4.3–4.5 (các `TODO(B)`) trong `ch4_codec_day_du.tex` + slide trong `slides/parts/b_codec.py` | 07/12 | `build.ps1` và `build_slides.py` chạy không lỗi |

Lưu ý: bitrate = (16000/320) · n_q · log2(K). Với K = 1024 mỗi tầng là 0,5 kbps.

## Thành viên C – Đánh giá, baseline, ablation (Ch. 5)

**Mục tiêu:** một bộ đo thống nhất cho mọi codec của nhóm, so với codec kinh điển cùng bitrate, và chọn thông số bằng ablation.

| Việc | Hạn | Xong khi |
|---|---|---|
| C1. `src/eval/evaluate_codec.m`: nhận tín hiệu gốc + tái tạo, trả SNR, segSNR, ViSQOL (`visqol`, Audio Toolbox, chế độ speech), entropy chỉ số và perplexity | 04/12 | Unit test `src/eval/test_evaluate.m` chạy pass (tín hiệu giống hệt ⇒ SNR = Inf, thêm nhiễu biết trước ⇒ SNR đúng ±0,1 dB) |
| C2. Baseline theo **giao thức Mục 5.1–5.2** (Bảng 5.1): PCM, μ-law G.711, ADPCM, RVQ cổ điển (`src/baseline/rvq_*.m`), cùng tập test, cùng hàm đo C1 | 05/12 | `results/eval_baselines.csv` |
| C3. Ablation trên `exp_train_steps.m` (đổi tham số qua `cfg`): đúng Bảng 5.2: D ∈ {8,16,32}, β ∈ {0,1; 0,25; 1}, p_dropout ∈ {0; 0,5; 1}, ngưỡng mã chết ∈ {0; 0,05; 0,5}; mỗi lần chỉ đổi một tham số | 06/12 | `results/ablation.csv` + hình |
| C4. Đánh giá checkpoint của B bằng C1. Mục 5.1–5.3 (giao thức, phương pháp so sánh, thiết kế ablation) đã viết sẵn; C điền Mục 5.4–5.6 (các `TODO(C)`) + `slides/parts/c_eval.py` | 07/12 | Bảng tổng hợp mọi phương pháp theo bitrate |

---

## Cách làm việc (bắt buộc)

1. **Lấy repo:** `git clone https://github.com/ChenChuyn/rvq-neural-audio-codec.git`. A sẽ mời bạn làm collaborator; chấp nhận lời mời qua email GitHub.
2. **Mỗi người một nhánh:** `git switch -c b/codec` (B) hoặc `git switch -c c/eval` (C). Không commit thẳng vào `main`.
3. **Chỉ sửa file của mình:** B: `src/codec/`, `ch4_*.tex`, `slides/parts/b_codec.py`. C: `src/eval/`, `ch5_*.tex`, `slides/parts/c_eval.py`. Cần sửa file chung (`main.tex`, `refs*.bib`, `build_slides.py`, `src/baseline/`) thì ghi rõ lý do trong PR.
4. **Số liệu có nguồn:** mọi con số trong báo cáo phải do một script trong repo sinh ra, ghi vào `results/*.csv`. Không chép số từ bài báo vào bảng kết quả của nhóm.
5. **Hình:** tự vẽ (TikZ/PGFPlots) hoặc sinh từ kết quả tự chạy. Hình kiến trúc lấy từ bài báo chỉ khi ghi nguồn ngay dưới hình ("Nguồn: [ref], Hình x").
6. **Pull Request:** mở PR vào `main`, mô tả: đã làm gì, chạy lệnh gì để kiểm tra, kết quả chính (vài con số). A review và merge.
7. **Dữ liệu không đưa lên git:** LibriSpeech tải từ <https://www.openslr.org/12> (`dev-clean.tar.gz`), giải nén vào `data/librispeech/`.

## Dùng AI (Claude Pro / ChatGPT Plus)

- **Claude Code** (có trong Claude Pro): mở thư mục repo, Claude tự đọc `CLAUDE.md`. Câu mở đầu gợi ý:
  > Đọc CLAUDE.md và TASKS.md. Tôi là thành viên B, làm việc B1. Đọc src/baseline/exp_train_steps.m trước, giữ nguyên phần RVQ/STE/EMA, chỉ thay encoder/decoder.
- **Codex** (có trong ChatGPT Plus): mở repo, Codex tự đọc `AGENTS.md` (trỏ về cùng hướng dẫn). Câu mở đầu tương tự, thay "thành viên B" bằng phần của bạn.
- AI viết code thì bạn vẫn phải **chạy và hiểu** kết quả; ghi trong PR những gì AI đã làm. Không dán khóa API, mật khẩu, địa chỉ máy chủ vào chat hay vào repo.
