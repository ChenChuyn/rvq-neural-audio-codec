@echo off
rem Tìm cấu hình cho autoencoder học được dạng sóng (không RVQ, C16, 3000 bước):
rem F1 chỉ L1; F2 chỉ L1, lr 1e-4; F3 L1 + 0,1 mel. Trước đó kiểm tra độ trễ của E1 (L1 + mel).
cd /d D:\RVQ
set PYTHONIOENCODING=utf-8
set D=data/LibriSpeech/train-clean-100
set T=data/LibriSpeech/test-clean
.venv\Scripts\python.exe -u delay_check.py --data %T% --runs runs/E1_norvq > results_fix_delay_E1.log 2>&1
.venv\Scripts\python.exe -u train.py --data %D% --C 16 --steps 3000 --no_rvq --lt 1 --lf 0 --out runs/F1_l1 > runs\F1_l1.log 2>&1
.venv\Scripts\python.exe -u train.py --data %D% --C 16 --steps 3000 --no_rvq --lt 1 --lf 0 --lr 1e-4 --out runs/F2_l1_lr1e4 > runs\F2_l1_lr1e4.log 2>&1
.venv\Scripts\python.exe -u train.py --data %D% --C 16 --steps 3000 --no_rvq --lt 1 --lf 0.1 --out runs/F3_mel01 > runs\F3_mel01.log 2>&1
.venv\Scripts\python.exe -u delay_check.py --data %T% --runs runs/F1_l1 runs/F2_l1_lr1e4 runs/F3_mel01 > results_fix_delay.log 2>&1
type results_fix_delay_E1.log
type runs\F1_l1.log
type runs\F2_l1_lr1e4.log
type runs\F3_mel01.log
type results_fix_delay.log
