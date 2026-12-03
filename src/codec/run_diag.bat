@echo off
rem Chẩn đoán: E1 autoencoder không RVQ; E2 có RVQ, commitment trung bình theo tầng. Cả hai λt = 1, 3000 bước, đánh giá 50 câu.
cd /d D:\RVQ
set PYTHONIOENCODING=utf-8
.venv\Scripts\python.exe -u train.py --data data/LibriSpeech/train-clean-100 --C 16 --steps 3000 --lt 1 --no_rvq --out runs/E1_norvq > runs\E1_norvq.log 2>&1
.venv\Scripts\python.exe -u train.py --data data/LibriSpeech/train-clean-100 --C 16 --steps 3000 --lt 1 --cmt_mean --out runs/E2_cmtmean > runs\E2_cmtmean.log 2>&1
.venv\Scripts\python.exe -u eval_snqr.py --data data/LibriSpeech/test-clean --runs runs/E1_norvq runs/E2_cmtmean --n_files 50 --out results_diag > results_diag.log 2>&1
type runs\E1_norvq.log
type runs\E2_cmtmean.log
type results_diag.log
