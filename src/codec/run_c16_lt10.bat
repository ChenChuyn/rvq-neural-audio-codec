@echo off
rem Train lại C16 với L1 miền thời gian mạnh (λt=10) rồi đánh giá 50 câu. Chạy bằng Task Scheduler để không chết khi SSH ngắt.
cd /d D:\RVQ
set PYTHONIOENCODING=utf-8
.venv\Scripts\python.exe -u train.py --data data/LibriSpeech/train-clean-100 --C 16 --steps 10000 --lt 10 --out runs/C16_lt10 > runs\C16_lt10.log 2>&1
.venv\Scripts\python.exe -u eval_snqr.py --data data/LibriSpeech/test-clean --runs runs/C16_lt10 --n_files 50 --out results_lt10 > results_lt10.log 2>&1
echo DONE >> runs\C16_lt10.log
