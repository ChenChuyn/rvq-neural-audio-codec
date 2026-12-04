@echo off
rem Khởi động từ autoencoder F1_l1 (chỉ L1, không RVQ, 3000 bước, SNR 5,9 dB) rồi bật RVQ thêm 6000 bước.
rem Lý do: train từ đầu có RVQ với chỉ L1 (run_v2) sụp về im lặng. A: lt 1; B: lt 10 (L1 mạnh hơn commitment).
cd /d D:\RVQ
set PYTHONIOENCODING=utf-8
set D=data/LibriSpeech/train-clean-100
set T=data/LibriSpeech/test-clean
mkdir runs\C16_v3a runs\C16_v3b 2>nul
copy /y runs\F1_l1\model.pt runs\C16_v3a\model.pt >nul
copy /y runs\F1_l1\model.pt runs\C16_v3b\model.pt >nul
.venv\Scripts\python.exe -u train.py --data %D% --C 16 --steps 9000 --cmt_mean --lt 1 --lf 0 --out runs/C16_v3a > runs\C16_v3a.log 2>&1
.venv\Scripts\python.exe -u train.py --data %D% --C 16 --steps 9000 --cmt_mean --lt 10 --lf 0 --out runs/C16_v3b > runs\C16_v3b.log 2>&1
.venv\Scripts\python.exe -u eval_snqr.py --data %T% --runs runs/C16_v3a runs/C16_v3b --n_files 50 --out results_v3 > results_v3.log 2>&1
.venv\Scripts\python.exe -u delay_check.py --data %T% --runs runs/C16_v3a runs/C16_v3b > results_v3_delay.log 2>&1
type runs\C16_v3a.log
type runs\C16_v3b.log
type results_v3.log
type results_v3_delay.log
