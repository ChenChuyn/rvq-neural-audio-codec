# Codec tích chập (PyTorch) – hướng dẫn chạy

Codec kiểu EnCodec rút gọn cho thoại 16 kHz: encoder SEANet (tích chập + LSTM) → RVQ 16 tầng × 1024 mã (EMA, khởi tạo k-means, thay mã chết) → decoder đối xứng. 50 vector/s, mỗi tầng 10 bit ⇒ 0,5 kbps/tầng, một mô hình phục vụ 0,5–8 kbps nhờ quantizer dropout. Báo cáo: Chương 4.

| File | Việc |
|---|---|
| `model.py` | Kiến trúc `EncodecSpeech(C, D=128, n_q=16, K=1024)`; `python model.py` tự kiểm tra hình dạng và bitrate |
| `train.py` | Huấn luyện: đoạn 1 s ngẫu nhiên, loss 0,1·L1 + mel đa thang + commitment, Adam 3e-4, lô 32; lưu `runs/C*/model.pt` mỗi 5000 bước, tự resume |
| `prep.py` | Một lần trước khi train: liệt kê FLAC hỏng vào `bad.txt`, đo tốc độ/bộ nhớ GPU theo C (đường dẫn `D:/RVQ` cứng) |
| `eval_snqr.py` | SNR, SI-SNR, mel-L1, SQNR latent, entropy sổ mã theo n_q = 0..16 → `results/snqr.csv` + wav mẫu |
| `demo_codec.py` | Nén/giải nén một file wav bất kỳ ở n_q chọn trước |
| `arch_numbers.py` | Số tham số từng khối, trường tiếp nhận → `results/codec_arch.csv` (Bảng 4.1) |
| `log_to_csv.py` | Log huấn luyện → `results/codec_log.csv` (hình loss Ch. 4) |
| `run.sh`, `run_task.bat` | Toàn bộ quy trình trên máy chủ (tải dữ liệu, train 3 cỡ, đánh giá) |

## 1. Cài đặt

Cần GPU NVIDIA (đã chạy trên RTX 4060 8 GB). CPU chạy được `demo_codec.py` và `eval_snqr.py` (chậm), không nên train.

```powershell
python -m venv .venv
.venv\Scripts\pip install torch torchaudio --index-url https://download.pytorch.org/whl/cu124
.venv\Scripts\pip install soundfile numpy pandas matplotlib
cd src/codec; ..\..\.venv\Scripts\python model.py     # in "ok params=..." là đúng
```

## 2. Dữ liệu

LibriSpeech từ <https://www.openslr.org/12>: `train-clean-100` (6,3 GB) để train, `test-clean` để đánh giá, giải nén vào `data/LibriSpeech/`. `run.sh` tự tải (thử lần lượt các mirror).

## 3. Huấn luyện

```powershell
python -u train.py --data data/LibriSpeech/train-clean-100 --C 32 --steps 10000 --out runs/C32 > runs/C32.log
```

`--C` là số kênh gốc (16, 32 hoặc 64; tham số tăng ~4 lần mỗi lần nhân đôi C). Đo trên RTX 4060, lô 32: C16 0,15 s/bước, 2,3 GB; C32 0,23 s/bước, 3,9 GB; C64 1,17 s/bước, 7,4 GB (sát giới hạn 8 GB). Ngắt giữa chừng thì chạy lại đúng lệnh, script resume từ `model.pt`. Muốn dừng sớm một cỡ đang chạy: ghi số bước vào `runs/C*/max_steps`.

## 4. Đánh giá và đưa số liệu vào báo cáo

```powershell
python -u eval_snqr.py --data data/LibriSpeech/test-clean --runs runs/C16 runs/C32 runs/C64 --out results
python log_to_csv.py runs/C16.log runs/C32.log runs/C64.log --out results/codec_log.csv
python arch_numbers.py --out results
```

Chép `snqr.csv`, `codec_log.csv`, `codec_arch.csv` vào `results/` của repo rồi sang `report/data/` (PGFPlots đọc từ đó), sau đó `cd report; .\build.ps1`.

## 5. Dùng mô hình đã huấn luyện

```powershell
python demo_codec.py --ckpt runs/C32/model.pt --in cau_noi.wav --nq 4 --out ra_2kbps.wav
```

File vào phải 16 kHz (kênh đầu tiên được dùng). `--nq` từ 1 (0,5 kbps) đến 16 (8 kbps). Checkpoint không có trong git (lớn); lấy từ `D:\RVQ\runs\C*\model.pt` trên máy chủ của nhóm.
