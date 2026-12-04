@echo off
rem v5: train nặng hơn. (1) đủ dữ liệu train-clean-100 (~28 500 câu; trước đây tải dở chỉ có 4 483);
rem (2) C32, công thức hai giai đoạn của v3/v4, tiếp từ C32_v4 (bước 20k) tới 100k bước (~0,2 s/bước ⇒ ~4,5 giờ).
rem Cắt sớm nếu chậm: ghi số bước vào runs\C32_v5\max_steps (train.py đọc khi khởi động lại), checkpoint mỗi 5k bước.
cd /d D:\RVQ
set PYTHONIOENCODING=utf-8
set FULL=data\full
if not exist %FULL%\LibriSpeech\train-clean-100 (
  mkdir %FULL% 2>nul
  curl -sSfL --retry 5 -C - https://openslr.magicdatatech.com/resources/12/train-clean-100.tar.gz -o %FULL%\train-clean-100.tar.gz || curl -sSfL --retry 5 -C - https://openslr.trmal.net/resources/12/train-clean-100.tar.gz -o %FULL%\train-clean-100.tar.gz
  tar xzf %FULL%\train-clean-100.tar.gz -C %FULL%
)
mkdir runs\C32_v5 2>nul
if not exist runs\C32_v5\model.pt copy /y runs\C32_v4\model.pt runs\C32_v5\model.pt >nul
.venv\Scripts\python.exe -u train.py --data %FULL%/LibriSpeech/train-clean-100 --C 32 --steps 100000 --cmt_mean --lt 1 --lf 0 --workers 2 --out runs/C32_v5 >> runs\C32_v5.log 2>&1
.venv\Scripts\python.exe -u eval_snqr.py --data data/LibriSpeech/test-clean --runs runs/C32_v4 runs/C32_v5 --out results_v5 > results_v5.log 2>&1
.venv\Scripts\python.exe -u demo_page.py --ckpt runs/C32_v5/model.pt --in data/LibriSpeech/test-clean/2830/3980/2830-3980-0001.flac --out demo_v5.html >> results_v5.log 2>&1
