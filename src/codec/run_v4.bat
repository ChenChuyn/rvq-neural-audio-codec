@echo off
rem Train tiếp cấu hình tốt nhất của v3 (C16_v3a: khởi động từ autoencoder chỉ L1, rồi bật RVQ, --cmt_mean --lt 1 --lf 0).
rem C16_v4: tiếp từ C16_v3a (bước 9000) tới 30000. C32_v4: cùng công thức cho C = 32 (3000 bước không RVQ, rồi RVQ tới 20000).
cd /d D:\RVQ
set PYTHONIOENCODING=utf-8
set D=data/LibriSpeech/train-clean-100
set T=data/LibriSpeech/test-clean
mkdir runs\C16_v4 runs\C32_v4 2>nul
if not exist runs\C16_v4\model.pt copy /y runs\C16_v3a\model.pt runs\C16_v4\model.pt >nul
.venv\Scripts\python.exe -u train.py --data %D% --C 16 --steps 30000 --cmt_mean --lt 1 --lf 0 --workers 2 --out runs/C16_v4 > runs\C16_v4.log 2>&1
.venv\Scripts\python.exe -u train.py --data %D% --C 32 --steps 3000 --no_rvq --lt 1 --lf 0 --workers 2 --out runs/C32_v4 > runs\C32_v4_ae.log 2>&1
.venv\Scripts\python.exe -u train.py --data %D% --C 32 --steps 20000 --cmt_mean --lt 1 --lf 0 --workers 2 --out runs/C32_v4 > runs\C32_v4.log 2>&1
.venv\Scripts\python.exe -u eval_snqr.py --data %T% --runs runs/C16_v4 runs/C32_v4 --n_files 50 --out results_v4 > results_v4.log 2>&1
