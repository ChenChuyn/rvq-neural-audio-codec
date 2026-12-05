# Biên dịch báo cáo tại máy (TinyTeX). Chạy trong thư mục report:  .\build.ps1   hoặc  .\build.ps1 -SkipFigures
param([switch]$SkipFigures)
# Không dùng 'Stop': latexmk ghi thông báo bình thường ra stderr; kiểm tra bằng LASTEXITCODE
$ErrorActionPreference = 'Continue'
Set-Location $PSScriptRoot

if (-not $SkipFigures) {
    # 1) Biên dịch toàn bộ hình TikZ/PGFPlots (mỗi hình một trang)
    pdflatex -interaction=nonstopmode -halt-on-error -jobname=figs_all figures/src/figs_all.tex | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Lỗi biên dịch hình: xem figs_all.log' }
    Move-Item -Force figs_all.pdf figures/out/figs_all.pdf
    # 2) Tách từng trang thành figures/out/<tên>.pdf và .png (thứ tự phải khớp figs_all.tex)
    python -c @'
import pymupdf
names=['fig_rvq_block','fig_codec_arch','fig_ste','fig_rd_curve','fig_vq_vs_rvq','fig_sqnr_bits','fig_rvq_stage_gain','fig_dilation','fig_downsample','fig_error_prop','fig_train_loop','fig_codec_loss','fig_codec_nq','fig_codec_v5']
src=pymupdf.open('figures/out/figs_all.pdf')
assert src.page_count==len(names), f'{src.page_count} trang, {len(names)} tên'
for i,n in enumerate(names):
    d=pymupdf.open(); d.insert_pdf(src,from_page=i,to_page=i); d.save(f'figures/out/{n}.pdf')
    src[i].get_pixmap(dpi=220).save(f'figures/out/{n}.png')
print('Tách', len(names), 'hình')
'@
    if ($LASTEXITCODE -ne 0) { throw 'Lỗi tách hình' }
}

# 3) Biên dịch báo cáo (latexmk tự chạy bibtex và lặp đủ số lượt)
latexmk -pdf -interaction=nonstopmode -halt-on-error main.tex
if ($LASTEXITCODE -ne 0) { throw 'Lỗi biên dịch báo cáo: xem main.log' }
Write-Host 'Xong: main.pdf'
