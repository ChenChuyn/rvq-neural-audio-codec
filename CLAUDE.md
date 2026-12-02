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
- `report/`: `main.tex` + `tomtat.tex`, `viettat.tex`, `chapters/ch{1..6}_*.tex`. Ch4/Ch5: phần thiết kế/giao thức do A viết, phần kết quả (`TODO(B)`, `TODO(C)`) do thành viên B/C điền. Mục "Quy trình huấn luyện từng bước" ở `ch2_train_steps.tex`. Số tham số và bitrate của codec tích chập (Bảng 4.1–4.2) sinh từ `src/codec/arch_numbers.py`. Hình TikZ nguồn ở `report/figures/src/`, gom trong `figs_all.tex`; `build.ps1` tách từng trang theo danh sách `names` — **thêm hình mới phải thêm tên vào cả `figs_all.tex` và danh sách trong `build.ps1` đúng thứ tự**. Tài liệu tham khảo: `refs.bib`, `refs_extra.bib`.
- `slides/build_slides.py`: dựng toàn bộ deck từ đầu bằng code (layout 13 = slide tiêu đề, 4 = nội dung), mỗi slide có ghi chú thuyết trình qua `notes()`. Sửa slide bằng cách sửa script, không sửa tay file .pptx. Slide của thành viên B/C nằm ở `slides/parts/*.py`, được `exec()` trước slide "Đóng góp" và dùng chung các hàm của script.
- `sources/`: tóm tắt tài liệu (`sources.md`, `lit_decoder_error.md`) và prompt đã giao cho agent khác.

## Quy ước

- Hình: tự vẽ (TikZ/PGFPlots) hoặc sinh từ kết quả tự chạy. Riêng đề tài này được dùng hình kiến trúc từ bài báo nếu ghi nguồn ngay dưới hình ("Nguồn: [ref], Hình x").
- Mỗi số liệu trong báo cáo phải truy được về một CSV trong `results/` do script trong repo sinh ra.
- Huấn luyện lớn chạy trên máy chủ GPU của nhóm (RTX 4060, qua Tailscale); máy cá nhân chỉ chạy thí nghiệm nhỏ.
