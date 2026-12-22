# Demo trực tiếp: Codec âm thanh neural dùng RVQ

> Soạn bởi Antigravity (agy), Claude kiểm tra.

## 1. Mục đích

Script `demo_live.m` minh họa trực tiếp hệ thống nén – giải nén tiếng nói của bài tập lớn **Mã hóa âm thanh bằng mạng neural dùng lượng tử hóa vector dư (RVQ)** ngay trên MATLAB. Chương trình ghi âm trực tiếp từ micro (16 kHz, mono), mã hóa qua mô hình `C32_v5b` (~14,85 triệu tham số) thành chuỗi bit nhị phân thực tế, giải mã ngược lại dạng sóng, hiển thị phổ cùng bản đồ chỉ số RVQ, rồi phát lại bản gốc và bản giải mã để đánh giá trực tiếp bằng tai.

## 2. Chuẩn bị

- **Môi trường:** MATLAB R2025b, **Signal Processing Toolbox** (dùng cho `spectrogram`) và micro.
- **File trọng số:** đặt `codec_C32_v5b.mat` (~63 MB, không lưu trong git) vào `src/demo/`. File được sinh trên máy có checkpoint bằng `src/codec/export_matlab.py`:
  ```bash
  python src/codec/export_matlab.py --ckpt runs/C32_v5b/model.pt --wav <cau_mau_16kHz.wav> --out src/demo/codec_C32_v5b.mat
  ```
- **Bản port MATLAB thuần:** các hàm `codec_load`, `codec_encode`, `codec_decode` cài đặt trực tiếp toàn bộ encoder–RVQ–decoder bằng MATLAB thuần (không cần Python/PyTorch lúc chạy demo). Script `test_codec_port.m` dùng cặp dữ liệu tham chiếu trong file `.mat` để kiểm chứng đầu ra khớp với PyTorch.

## 3. Cách chạy

Trong Command Window của MATLAB:

```matlab
cd src/demo
demo_live            % hỏi số giây và số tầng
demo_live(3, 1)      % ghi 3 giây, 1 tầng = 0,5 kbps
demo_live(3, 16)     % ghi 3 giây, 16 tầng = 8 kbps
demo_live(0, 16)     % không ghi âm, dùng câu mẫu LibriSpeech (dự phòng)
```

Nhập số giây ghi âm (ví dụ `3`) và số tầng RVQ `nq` (`1..16`, nhấn Enter để lấy mặc định `16`), sau đó nói khi thấy thông báo `>>> Bắt đầu nói...`. Script in số bit, tỉ lệ nén, 200 bit đầu (lưu `bitstream.txt`, `goc.wav`, `giai_ma.wav`), tính SNR, vẽ dạng sóng/phổ/chỉ số RVQ, rồi phát lại lần lượt âm thanh gốc và âm thanh giải mã.

Với `fs = 16 kHz`, `hop = 320` mẫu (50 khung/s) và sổ mã `K = 1024` từ mã (10 bit/chỉ số), tốc độ bit là `nq × 0,5 kbps` (so với PCM gốc 16 bit là 256 kbps):

| Số tầng `nq` | Tốc độ bit | Tỉ lệ nén | SNR trên `test-clean` (`C32_v5b`) |
| :---: | :---: | :---: | :---: |
| 1 | 0,5 kbps | 512× | 2,6 dB |
| 2 | 1,0 kbps | 256× | 4,2 dB |
| 4 | 2,0 kbps | 128× | 5,8 dB |
| 8 | 4,0 kbps | 64× | 7,0 dB |
| 16 | 8,0 kbps | 32× | 7,7 dB (ViSQOL ≈ 2,15) |

## 4. Luồng xử lý trong demo

```text
Micro (16 kHz, PCM 256 kbps) -> Chuẩn hóa đỉnh (0,9)
  -> Encoder (CNN stride 2-4-5-8 + LSTM 2 tầng, hop 320 => 50 khung/s, D=128)
  -> RVQ (nq tầng x 1024 từ mã, 10 bit/chỉ số) -> Chuỗi bit nhị phân
  -> Bộ thu (tách 10 bit -> chỉ số) -> Tra sổ mã & cộng dồn z_q
  -> Decoder (LSTM + ConvTranspose stride 8-5-4-2) -> Loa & biểu đồ
```

## 5. Kịch bản nói khi demo (~2 phút)

- **Mở đầu (~20s):** PCM 16 kHz tốn 256 kbps; mạng neural trích đặc trưng 50 khung/s rồi lượng tử hóa nhiều tầng bằng RVQ để nén xuống 0,5–8 kbps chỉ với một mô hình duy nhất nhờ huấn luyện *quantizer dropout*.
- **Chạy lần 1 với `nq = 1` (0,5 kbps, nén 512×):** nói một câu ngắn ~3 giây, chỉ vào chuỗi bit và bản đồ chỉ số 1 hàng; cho giảng viên nghe bản gốc rồi bản giải mã — đã nghe ra ngữ điệu và nội dung chính nhưng còn méo.
- **Chạy lần 2 với `nq = 16` (8,0 kbps, nén 32×):** giữ nguyên mô hình, chỉ tăng số tầng truyền đi; cho giảng viên nghe lại để thấy độ rõ và tự nhiên tăng hẳn — đây chính là ý tưởng cốt lõi của RVQ (lượng tử nối tiếp phần dư để đổi tốc độ bit linh hoạt).
- **Chỉ nhanh biểu đồ:** cho thấy phổ tần số thấp (formant) bám khá sát bản gốc, tần số cao bị làm mượt, cùng ma trận chỉ số `nq × T` thực tế được truyền đi.
- **Giải thích thẳng thắn hạn chế:** trên `test-clean`, `C32_v5b` đạt SNR 2,6 / 5,8 / 7,7 dB (tại 0,5 / 2 / 8 kbps) và ViSQOL ≈ 2,15 ở 8 kbps. SNR dạng sóng thấp (~8 dB) vì mô hình nhỏ, chỉ huấn luyện bằng hàm mất mát L1 và không có bộ phân biệt GAN như EnCodec đầy đủ.
- **Kết ngắn:** bài tập lớn tập trung làm rõ cơ chế encoder–RVQ–decoder, quy trình huấn luyện đầu-cuối (EMA, STE, quantizer dropout) và triển khai suy luận trực tiếp trên MATLAB.

## 6. Xử lý sự cố

- **Micro hỏng/thu toàn nhiễu ngay lúc demo:** chạy `demo_live(0, 1)` rồi `demo_live(0, 16)` (câu mẫu: SNR 2,7 dB và 8,9 dB, đo bằng bản MATLAB).
- **Không có micro hoặc lỗi ghi âm:** `demo_live.m` tự động bắt lỗi và chuyển sang câu mẫu LibriSpeech nhúng sẵn trong `codec_C32_v5b.mat` (`ref.x`), phần mã hóa, giải mã, vẽ hình và phát lại vẫn chạy bình thường.
- **Thiếu file `.mat` hoặc lỗi `spectrogram`:** kiểm tra `codec_C32_v5b.mat` đã đặt đúng trong `src/demo/` và MATLAB đã cài Signal Processing Toolbox.
- **Chất lượng kém hơn số liệu báo cáo:** mô hình được huấn luyện trên giọng tiếng Anh phòng thu (`LibriSpeech`), nên giọng tiếng Việt qua micro laptop (có nhiễu nền, vang phòng) có thể cho SNR và độ tự nhiên thấp hơn kết quả trên `test-clean`; nên nói gần micro trong môi trường yên tĩnh.

