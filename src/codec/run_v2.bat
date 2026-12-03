@echo off
rem Train lại sau khi sửa cấu hình loss. Cờ loss truyền qua tham số, ví dụ: run_v2.bat --lt 1 --lf 0
rem Ngân sách thời gian (RTX 4060): C16 20k bước ~50 phút, C32 10k bước ~63 phút, đánh giá ~10 phút.
cd /d D:\RVQ
set PYTHONIOENCODING=utf-8
set D=data/LibriSpeech/train-clean-100
set T=data/LibriSpeech/test-clean
echo %* > runs\v2_flags.txt
.venv\Scripts\python.exe -u train.py --data %D% --C 16 --steps 20000 --cmt_mean %* --out runs/C16_v2 > runs\C16_v2.log 2>&1
.venv\Scripts\python.exe -u train.py --data %D% --C 32 --steps 10000 --cmt_mean %* --out runs/C32_v2 > runs\C32_v2.log 2>&1
.venv\Scripts\python.exe -u eval_snqr.py --data %T% --runs runs/C16_v2 runs/C32_v2 --n_files 50 --out results_v2 > results_v2.log 2>&1
.venv\Scripts\python.exe -u delay_check.py --data %T% --runs runs/C16_v2 runs/C32_v2 > results_v2_delay.log 2>&1
type results_v2.log
type results_v2_delay.log
