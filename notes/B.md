# Báo cáo thực nghiệm của thành viên B

## B1 — Kiểm tra học thuộc một đoạn LibriSpeech trên CPU

Ngày 03/12/2026, chạy `src/codec/overfit_check.py` ở commit `90e87ed` để kiểm tra encoder–decoder C16 có học được dạng sóng của một đoạn thoại cố định sau 200 bước hay không. Giữ LSTM, bỏ qua RVQ, dùng loss L1, Adam với tốc độ học `3e-4` và seed PyTorch `0`.

### Dữ liệu và máy chạy

- LibriSpeech `dev-clean` có 2.703 tệp FLAC. Gói tải về có MD5 `42e2234ba48799c1f50f24a7926300a1`, khớp với danh sách của OpenSLR. [Gói dữ liệu](https://openslr.elda.org/resources/12/dev-clean.tar.gz) · [MD5](https://openslr.elda.org/resources/12/md5sum.txt)
- Script chọn tệp đầu tiên theo thứ tự đường dẫn, `1272/128104/1272-128104-0000.flac`. Đầu vào là 16.000 mẫu mono ở 16 kHz từ giây 1 đến giây 2, chuẩn hóa biên độ đỉnh về 0,9.
- Máy Codex Cloud chạy Debian GNU/Linux 13 (x86_64), CPU Intel Xeon Platinum 8573C. Hệ điều hành thấy 3 CPU logic, hạn mức container tương đương 2 vCPU và 8 GiB RAM. PyTorch chạy trên CPU với 2 luồng, CUDA không khả dụng.
- Python `3.12.14`, PyTorch và torchaudio `2.8.0+cpu`, SoundFile `0.14.0`, NumPy `2.3.5`.

### Lệnh và thời gian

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

### Kết quả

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

## B2 — Đổi hàm mất mát khi huấn luyện trên nhiều đoạn thoại

Ngày 04/12/2026, hai lần chạy trên máy CPU của B1 dùng cùng tập `dev-clean`, cùng trọng số khởi tạo và cùng thứ tự các lô (seed 0, một worker). Mỗi lô gồm 8 đoạn ngẫu nhiên dài 1 giây. Cả hai cấu hình dùng C16, giữ LSTM, bỏ qua RVQ và chạy Adam 300 bước với tốc độ học `3e-4`. Trọng số L1 bằng 1 trong cả hai lần. B2a thêm mel đa thang với trọng số 1, B2b đặt trọng số mel bằng 0.

### Cách tái lập

Chạy từ gốc repo trong môi trường Python của B1. Dùng hai thư mục checkpoint mới vì `train.py` tự tiếp tục khi đã có `model.pt`. Tùy chọn `--seed` cố định bộ sinh số ngẫu nhiên của Python và PyTorch. Script ghi L1 của từng lô ở bước 1, 200 và 300. Trường `nq` trong log là số được rút ngẫu nhiên trước nhánh `--no_rvq`. Với cờ này, decoder nhận trực tiếp đầu ra encoder, nên CSV ghi số tầng thực dùng bằng 0.

```bash
set -e
mkdir -p runs
export OMP_NUM_THREADS=2 MKL_NUM_THREADS=2 OPENBLAS_NUM_THREADS=1
TIMEFORMAT='%3R'
data=data/librispeech/LibriSpeech/dev-clean
for run in B2a B2b; do
    lf=1
    if [ "$run" = B2b ]; then lf=0; fi
    { time python -u src/codec/train.py --data "$data" --C 16 --bs 8 \
        --steps 300 --workers 1 --seed 0 --no_rvq --lt 1 --lf "$lf" \
        --out "runs/$run" > "runs/$run.log" 2>&1; } 2> "runs/$run.seconds"
done
{ time python -u src/codec/delay_check.py --data "$data" \
    --runs runs/B2a runs/B2b --n_files 5 > runs/B2-delay.csv; } 2> runs/B2-delay.seconds
python src/codec/summarize_b2.py
```

### Đo SNR trên 5 câu

`delay_check.py` chọn cùng năm câu từ tập dùng để huấn luyện, theo thứ tự đường dẫn. Các mã câu là `1272-128104-0000`, `2035-152373-0017`, `3000-15664-0021`, `5536-43358-0017` và `6345-93302-0011`. Đơn vị đánh giá là cả câu. SNR thô so trực tiếp với dạng sóng gốc. Với SNR sau bù, script chọn độ trễ theo đỉnh tương quan chéo tuyệt đối trong khoảng ±4.000 mẫu, dịch vòng đầu ra rồi khớp hệ số khuếch đại có dấu cho từng câu. Hai cột SNR đều là trung bình của năm giá trị dB.

### Kết quả và đối chiếu với máy chủ

| Cấu hình | L1 bước 1 | L1 bước 300 | SNR thô (dB) | SNR sau bù (dB) | Thời gian train (s) |
| --- | ---: | ---: | ---: | ---: | ---: |
| B2a · L1 + mel | 0,0942 | 0,0763 | −0,54 | 0,00 | 504,355 |
| B2b · Chỉ L1 | 0,0942 | 0,0566 | 0,61 | 0,68 | 513,206 |

Thời gian đo cả hai checkpoint bằng `delay_check.py` là 8,188 giây. CSV ghi thêm mel loss, độ trễ trung vị và tương quan trung bình. Các giá trị SNR được script làm tròn đến 0,01 dB. [Bảng số liệu B2](../results/diag_local.csv)

Cùng lô ở bước 300, B2b có L1 thấp hơn B2a. Bước 1 và bước 300 dùng hai lô khác nhau, nên độ giảm giữa hai mốc còn phụ thuộc vào các đoạn được lấy mẫu. Trên năm câu, B2a cho SNR thô âm (−0,54 dB), cùng chiều với thí nghiệm E1 của A (−2,4 dB). E1 chạy 3.000 bước trên `train-clean-100` rồi đo 50 câu `test-clean`, còn B2 chạy 300 bước và đo năm câu thuộc `dev-clean`. Hai kết quả chỉ dùng để đối chiếu xu hướng. [Kết quả E1 do A công bố](../TASKS.md) · [Lệnh chạy E1](../src/codec/run_diag.bat)

## B3 — Vì sao phổ mel có thể đúng khi dạng sóng sai?

Trong `MelLoss`, mỗi cửa sổ STFT biến một đoạn tín hiệu thành các hệ số phức. Bộ lọc mel cộng có trọng số các giá trị bình phương độ lớn của những hệ số này. Thông tin pha đã mất trước khi tính L1 và MSE giữa hai phổ mel. Một ví dụ đúng với mọi cửa sổ là đảo dấu toàn bộ đầu ra. Nếu ŷ = −x thì STFT(ŷ) = −STFT(x), nên mọi dải mel giữ nguyên năng lượng và mel loss bằng 0. Trong miền thời gian, sai số tuyệt đối tại mỗi mẫu lại bằng 2|x[t]|.

Với B2a, ngay cả khi cho phép sửa độ trễ, dấu và biên độ riêng cho từng câu, SNR trung bình chỉ đạt 0,00 dB sau làm tròn. Với B2b, SNR thô tăng 1,15 dB so với B2a và đạt 0,68 dB sau bù. Cả hai vẫn tái tạo dạng sóng kém trên năm câu này. Kết quả cùng với E1 của A cho thấy sai số lớn có thể xuất hiện ngay ở encoder–decoder khi bỏ RVQ. Phép so sánh một seed, năm câu chưa đủ để quy toàn bộ sai số cho pha hay suy rộng sang người nói mới. [Số liệu B2](../results/diag_local.csv) · [Slide thực nghiệm](../slides/parts/b_codec.py)
