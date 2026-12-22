@echo off
rem v5b: C32_v5 (tới 100k bước, lr cố định) phân kỳ từ ~56k và sụp về im lặng ở ~85k (runs\C32_v5.log).
rem Chạy lại từ C32_v4 (20k) trên đủ train-clean-100 nhưng dừng ở 40k, vùng loss còn giảm đều.
cd /d D:\RVQ
set PYTHONIOENCODING=utf-8
mkdir runs\C32_v5b 2>nul
if not exist runs\C32_v5b\model.pt copy /y runs\C32_v4\model.pt runs\C32_v5b\model.pt >nul
.venv\Scripts\python.exe -u train.py --data data\full/LibriSpeech/train-clean-100 --C 32 --steps 40000 --cmt_mean --lt 1 --lf 0 --workers 2 --out runs/C32_v5b >> runs\C32_v5b.log 2>&1
.venv\Scripts\python.exe -u eval_snqr.py --data data/LibriSpeech/test-clean --runs runs/C32_v5b --out results_v5b > results_v5b.log 2>&1
.venv\Scripts\python.exe -u demo_page.py --ckpt runs/C32_v5b/model.pt --in data/LibriSpeech/test-clean/2830/3980/2830-3980-0001.flac --out demo_v5b.html >> results_v5b.log 2>&1
