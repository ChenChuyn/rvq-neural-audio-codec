# B1 — Kiểm tra học thuộc một đoạn LibriSpeech trên CPU

Ngày 03/12/2026, chạy `src/codec/overfit_check.py` ở commit `90e87ed` để kiểm tra encoder–decoder C16 có học được dạng sóng của một đoạn thoại cố định sau 200 bước hay không. Giữ LSTM, bỏ qua RVQ, dùng loss L1, Adam với tốc độ học `3e-4` và seed PyTorch `0`.

## Dữ liệu và máy chạy

- LibriSpeech `dev-clean` có 2.703 tệp FLAC. Gói tải về có MD5 `42e2234ba48799c1f50f24a7926300a1`, khớp với danh sách của OpenSLR. [Gói dữ liệu](https://openslr.elda.org/resources/12/dev-clean.tar.gz) · [MD5](https://openslr.elda.org/resources/12/md5sum.txt)
- Script chọn tệp đầu tiên theo thứ tự đường dẫn, `1272/128104/1272-128104-0000.flac`. Đầu vào là 16.000 mẫu mono ở 16 kHz từ giây 1 đến giây 2, chuẩn hóa biên độ đỉnh về 0,9.
- Máy Codex Cloud chạy Debian GNU/Linux 13 (x86_64), CPU Intel Xeon Platinum 8573C. Hệ điều hành thấy 3 CPU logic, hạn mức container tương đương 2 vCPU và 8 GiB RAM. PyTorch chạy trên CPU với 2 luồng, CUDA không khả dụng.
- Python `3.12.14`, PyTorch và torchaudio `2.8.0+cpu`, SoundFile `0.14.0`, NumPy `2.3.5`.

## Lệnh và thời gian

Chạy từ thư mục gốc của repo, sau khi kích hoạt môi trường Python đã cài các phiên bản trên.

```bash
mkdir -p runs
export OMP_NUM_THREADS=2 MKL_NUM_THREADS=2
TIMEFORMAT='%3R'
time python -u src/codec/overfit_check.py \
  --data data/librispeech/LibriSpeech/dev-clean --C 16 --steps 200 \
  > runs/B1.log 2>&1
```

Thời gian thực đo bằng `time` của Bash là **33,721 giây**, từ lúc gọi Python đến khi tiến trình kết thúc. Việc cài thư viện, tải và giải nén dữ liệu diễn ra trước phép đo.

## Kết quả

Các mốc do script in ra được chép từ `runs/B1.log` sang [results/B1.csv](../results/B1.csv).

| Bước | L1 | SNR (dB) | rms_y/rms_x |
| ---: | ---: | ---: | ---: |
| 1 | 0.1428 | -0.10 | 0.133 |
| 100 | 0.1125 | 1.50 | 0.524 |
| 200 | 0.0359 | 7.58 | 0.913 |

Dòng cuối của log gốc được giữ nguyên dưới đây.

```text
  200 L1=0.0359 SNR=  7.58 dB  rms_y/rms_x=0.913
```

Trên cùng đoạn thoại, L1 giảm từ 0,1428 xuống 0,0359 và SNR tăng 7,68 dB. Tỉ số độ lệch chuẩn đầu ra/đầu vào (script ghi là `rms_y/rms_x`) tăng từ 0,133 lên 0,913, cho thấy biên độ dao động của tín hiệu tái tạo tiến gần tín hiệu gốc. Ở bước 200, SNR đạt 7,58 dB, vẫn dưới mốc 10 dB nêu trong script. Phép đo này chỉ đánh giá khả năng học thuộc đoạn thoại đã chọn.
