# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Đề tài

Bài tập lớn HUST (Trường Điện – Điện tử): **mã hóa âm thanh bằng mạng neural dùng lượng tử hóa vector dư (RVQ)**, kiểu SoundStream/EnCodec. Nhóm 3 người; phân công và trạng thái nằm ở `TASKS.md`. Mọi văn bản (báo cáo, slide, comment code, commit) viết bằng tiếng Việt.

## Lệnh thường dùng

```powershell
# Báo cáo LaTeX (TinyTeX + latexmk, pdfLaTeX). Ra report/main.pdf
cd report; .\build.ps1                # biên dịch lại cả hình TikZ rồi báo cáo
cd report; .\build.ps1 -SkipFigures   # chỉ báo cáo

# Slide (python-pptx, cần hust_powerpoint_template_part01.pptx ở gốc repo)
python slides/build_slides.py         # chạy từ gốc repo, ghi slides/RVQ_bao_cao_tien_do_v3.pptx
# Công thức trên slide: LaTeX -> PNG (python-pptx không gõ được công thức)
cd slides/eqs; pdflatex eq_train.tex; python -c "import pymupdf; [p.get_pixmap(dpi=300).save(f'eq{i+1}.png') for i,p in enumerate(pymupdf.open('eq_train.pdf'))]"

# MATLAB (R2025b, Deep Learning + Statistics + Signal + Audio Toolbox), chạy từ gốc repo
matlab -batch "addpath('src/baseline'); results = runtests('src/baseline/test_rvq_basic.m')"
matlab -batch "run('src/baseline/exp_train_steps.m')"   # thí nghiệm huấn luyện từng bước
```

Dữ liệu: LibriSpeech `dev-clean` giải nén vào `data/librispeech/LibriSpeech/dev-clean` (không có trong git).

## Kiến trúc

- `src/baseline/` – MATLAB. `rvq_fit/encode/decode.m` là RVQ cổ điển (k-means từng tầng, mã hóa tham lam). `load_librispeech_frames.m` cắt khung, giữ nguyên mức âm, chia train/test theo người nói. Các script `exp_*.m`, `viz_blocks.m`, `sweep_sqnr_bits.m`, `baseline_rvq_audio.m` sinh số liệu vào `results/*.csv` và hình vào `results/figures/*.{png,pdf}`.
- `exp_rvq_error_decoder.m`: codec MLP thu nhỏ (khung 64 mẫu, latent 16, RVQ 8×256), học autoencoder trước rồi RVQ; đo sai số RVQ lan qua decoder.
- `exp_train_steps.m`: cùng codec nhưng học **đầu-cuối** (STE, commitment loss, EMA codebook, quantizer dropout, Adam) và ghi log từng bước để minh họa quá trình huấn luyện.
- Luồng số liệu sang báo cáo: script ghi `results/*.csv` → chép sang `report/data/` → PGFPlots đọc CSV. Hình PNG của MATLAB được chép sang `report/figures/{dec,viz,train}/`.
- `report/`: `main.tex` + `tomtat.tex`, `viettat.tex`, `chapters/c{1..6}_*.tex`, đi tuyến tính: c1 giới thiệu → c2 kiến trúc hệ thống → c3 encoder/decoder học thế nào (sai số, cập nhật; nhúng `ch2_train_steps.tex`) → c4 RVQ: nguyên lý, xây dựng, chọn K/D/n_q (nhúng `c4_choose_params.tex`) → c5 thực nghiệm (nhúng `ch3_exp_train.tex`; còn `TODO(C)` phần so sánh/ablation) → c6 đóng góp + kết luận (nhúng `c6_contrib.tex`). Giữ thứ tự này khi thêm nội dung. Số tham số codec tích chập (Bảng 2.x) sinh từ `src/codec/arch_numbers.py`. Hình TikZ nguồn ở `report/figures/src/`, gom trong `figs_all.tex`; `build.ps1` tách từng trang theo danh sách `names` — **thêm hình mới phải thêm tên vào cả `figs_all.tex` và danh sách trong `build.ps1` đúng thứ tự**. Tài liệu tham khảo: `refs.bib`, `refs_extra.bib`.
- `slides/build_slides.py`: dựng toàn bộ deck từ đầu bằng code (layout 13 = slide tiêu đề, 4 = nội dung), mỗi slide có ghi chú thuyết trình qua `notes()`. Sửa slide bằng cách sửa script, không sửa tay file .pptx. Deck đi cùng mạch với báo cáo (6 phần, cùng thứ tự chương). Công thức của codec tích chập: `slides/eqs/eq_codec.tex` → `eqc*.png`. Slide bổ sung của thành viên B/C nằm ở `slides/parts/*.py`, được `exec()` cuối phần 5 (trước "Đóng góp") và dùng chung các hàm của script. Nếu PowerPoint đang mở file .pptx thì lưu sẽ lỗi `PermissionError`.
- `sources/`: tóm tắt tài liệu (`sources.md`, `lit_decoder_error.md`) và prompt đã giao cho agent khác.

## Máy chủ GPU (chỉ thành viên A dùng)

Thành viên B, C không có quyền vào máy chủ: chạy `src/codec/*.py` trên máy cá nhân (tự dùng CPU nếu không có GPU) theo `TASKS.md`. Phần dưới chỉ dành cho A.

Máy chủ là Windows 11 (RTX 4060 8 GB), vào bằng SSH qua Tailscale, chỉ dùng khóa (địa chỉ không ghi vào repo vì repo công khai; xem memory của Claude hoặc hỏi A). Shell mặc định là cmd; chạy PowerShell bằng `powershell -NoProfile -Command -` qua stdin. Ổ C: gần đầy, mọi thứ để ở `D:\RVQ`.

`D:\RVQ` chứa bản chạy của codec tích chập PyTorch, mã nguồn đồng bộ với `src/codec/` (xem `src/codec/README.md`): `model.py` (`EncodecSpeech`, kênh gốc C), `train.py` (L1 + mel đa thang + commitment, quantizer dropout n_q ∈ {1,2,4,8,16} ⇒ 0,5–8 kbps), `prep.py` (lọc FLAC hỏng ra `bad.txt`), `eval_snqr.py` (SNR/entropy trên `test-clean` → `results/snqr.csv`, wav mẫu), `plot.py`. Venv: `D:\RVQ\.venv` (Python 3.12, torch/torchaudio CUDA).

```powershell
# Toàn bộ: tải LibriSpeech test-clean + train-clean-100, train C = 16/32/64, đánh giá, vẽ. Log: D:\RVQ\run_all.log, runs\C*.log
ssh <máy chủ> "D:\RVQ\run_task.bat"            # STEPS=20000, chạy run.sh bằng bash của MSYS2
# Chỉ đánh giá lại các checkpoint đã có
ssh <máy chủ> "cd /d D:\RVQ & .venv\Scripts\python.exe -u eval_snqr.py --data data/LibriSpeech/test-clean --runs runs/C16 runs/C32 runs/C64 --out results"
```

Trạng thái 05/12: lỗi không học dạng sóng (do mel loss) đã sửa bằng huấn luyện hai giai đoạn chỉ L1 (v3/v4). Mô hình tốt nhất là C32_v5b (`run_v5b.bat`, 40k bước trên đủ train-clean-100): SNR 2,6 / 5,8 / 7,7 dB ở 0,5 / 2 / 8 kbps (`results/snqr_v5b.csv`), ViSQOL ≈ 2,15 ở 8 kbps. C32_v5 (100k bước, lr cố định) sụp về im lặng (`results/snqr_v5_100k.csv`). Wav 3 câu của mỗi mô hình ở `results/codec_wav/<tên>` để `src/eval/eval_baselines.m` đo ViSQOL.

## Quy ước

- Hình: tự vẽ (TikZ/PGFPlots) hoặc sinh từ kết quả tự chạy. Riêng đề tài này được dùng hình kiến trúc từ bài báo nếu ghi nguồn ngay dưới hình ("Nguồn: [ref], Hình x").
- Mỗi số liệu trong báo cáo phải truy được về một CSV trong `results/` do script trong repo sinh ra.
- Huấn luyện lớn chạy trên máy chủ GPU của nhóm (RTX 4060, qua Tailscale); máy cá nhân chỉ chạy thí nghiệm nhỏ.
