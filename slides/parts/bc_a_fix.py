# Slide phần A: tìm nguyên nhân codec tích chập không học dạng sóng, cách sửa (huấn luyện hai giai đoạn) và demo.
# Tên tệp "bc_" để được exec() sau b_codec.py (giải thích mel) và trước c_eval.py (so sánh), theo thứ tự sorted().
# Số liệu: results/codec_fix_diag.csv, snqr_lt10.csv, snqr.csv (mô hình cũ), snqr_v4_c16.csv (C16_v4), snqr_v5_100k.csv (C32_v4 rồi C32_v5 đã sụp), snqr_v5b.csv (C32_v5b);
# ba tệp sau cùng đo trên 200 câu test-clean.


def _snqr(name):
    p = ROOT / "results" / name
    if not p.exists():
        return {}
    with p.open(encoding="utf-8") as f:
        d = {}
        for r in csv.DictReader(f):  # giữ khối đầu nếu tệp có hai mô hình cùng C
            d.setdefault((int(r["C"]), int(r["n_q"])), r)
        return d


with (ROOT / "results" / "codec_fix_diag.csv").open(encoding="utf-8") as f:
    _FX = {r["run"]: r for r in csv.DictReader(f)}
_LT10, _V4C16, _V4C32, _V5B = _snqr("snqr_lt10.csv"), _snqr("snqr_v4_c16.csv"), _snqr("snqr_v5_100k.csv"), _snqr("snqr_v5b.csv")
_c = lambda v: f"{float(v) + 0.0:.2f}".replace("-0.00", "0.00").replace(".", ",").replace("-", "−")

# --- Slide 1: bỏ từng thành phần ---
s = content("Tìm nguyên nhân: bỏ từng thành phần của hàm mất mát",
            "Để tách lỗi của RVQ khỏi lỗi của mạng, nhóm huấn luyện C16 3 nghìn bước trên GPU, không có RVQ, mỗi lần đổi hàm mất mát. "
            "Có mel với trọng số ngang L1 thì đầu ra không tương quan với dạng sóng gốc, kể cả sau khi bù trễ. Bỏ mel thì tương quan lên 0,82 và SNR khoảng 6 dB chỉ sau 3 nghìn bước. "
            "Thêm lại mel dù chỉ 0,1 đã kéo SNR xuống một nửa. Còn tăng lambda t lên 10 khi train từ đầu có RVQ thì mô hình sụp về im lặng: SNR bằng 0, SI-SNR trừ 55 dB. "
            "Kết quả này khớp với thí nghiệm nhỏ trên CPU ở slide trước.")
rows = [["Lần chạy", "Hàm mất mát", "Tương quan", "SNR thô (dB)", "SNR sau bù (dB)"]]
for run, loss in [("E1_norvq", "L1 + mel (λ_t = λ_f = 1)"), ("F1_l1", "Chỉ L1"),
                  ("F2_l1_lr1e4", "Chỉ L1, lr = 10⁻⁴"), ("F3_mel01", "L1 + 0,1 · mel")]:
    r = _FX[run]
    rows.append([run.split("_")[0], loss, _c(r["corr_mean"]), _c(r["snr_raw"]), _c(r["snr_aligned"])])
table(s, 0.6, 1.05, 12.1, rows, [1.6, 4.1, 2.0, 2.2, 2.2], size=16, h_row=0.55)
text(s, 0.6, 4.0, 12.1, 1.3, [
    "C16 không RVQ, 3 000 bước trên train-clean-100, đo trên test-clean",
    f"λ_t = 10, train từ đầu có RVQ: SNR {_c(_LT10[(16, 8)]['snr'])} dB, SI-SNR {_c(_LT10[(16, 8)]['sisnr'])} dB → sụp về im lặng"],
     size=16, bullet=True)
takeaway(s, "Thủ phạm là số hạng mel (bất biến với pha); chỉ L1 thì mạng học được dạng sóng")
source(s, "results/codec_fix_diag.csv, results/snqr_lt10.csv")

# --- Slide 2: huấn luyện hai giai đoạn ---
s = content("Sửa: huấn luyện hai giai đoạn – SNR tăng đều theo bitrate",
            "Cách sửa: giai đoạn 1 học autoencoder chỉ với L1, không RVQ, 3 nghìn bước. Giai đoạn 2 bật RVQ với quantizer dropout, commitment lấy trung bình theo tầng như EnCodec, vẫn chỉ L1. "
            "Khởi động từ autoencoder đã học tránh được cực tiểu im lặng. Kết quả: SI-SNR từ khoảng trừ 30 dB lên dương, và lần đầu tiên SNR tăng đều khi thêm tầng RVQ, "
            "đúng dạng thêm bit thì thêm chất lượng. Ở C32_v5b sổ mã được dùng gần hết, khoảng 7,9 đến 9,4 bit trên 10 bit mỗi tầng.")
NQ = [0, 1, 2, 4, 8, 16]
rows = [["Mô hình (SNR, dB)", "n_q = 0"] + [f"{0.5 * q:g} kbps".replace(".", ",") for q in NQ[1:]]]
rows.append(["C16 cũ (mel, 10k bước)"] + [_c(SN[(16, q)]["snr"]) for q in NQ])
rows.append(["C16_v4 (2 giai đoạn, 30k)"] + [_c(_V4C16[(16, q)]["snr"]) for q in NQ])
rows.append(["C32_v4 (2 giai đoạn, 20k)"] + [_c(_V4C32[(32, q)]["snr"]) for q in NQ])
rows.append(["C32_v5b (đủ dữ liệu, 40k)"] + [_c(_V5B[(32, q)]["snr"]) for q in NQ])
table(s, 0.5, 1.05, 12.3, rows, [3.6, 1.45, 1.45, 1.45, 1.45, 1.45, 1.45], size=15, h_row=0.55)
best = _V5B
text(s, 0.6, 1.25 + 0.55 * len(rows), 12.1, 1.2, [
    f"SI-SNR ở 8 kbps: C16 cũ {_c(SN[(16, 16)]['sisnr'])} dB → C32_v5b {_c(best[(32, 16)]['sisnr'])} dB",
    f"Entropy chỉ số mỗi tầng (C32_v5b): {_c(best[(32, 1)]['entropy_bits'])}–{_c(max(float(best[(32, q)]['entropy_bits']) for q in range(1, 17)))} bit / 10 bit"],
     size=16, bullet=True)
takeaway(s, "Encoder–decoder đã học được dạng sóng; RVQ giờ quyết định chất lượng theo bitrate")
source(s, "results/snqr.csv, snqr_v4_c16.csv, snqr_v5_100k.csv, snqr_v5b.csv (200 câu test-clean); trần autoencoder = cột n_q = 0")

# --- Slide 2b: huấn luyện dài hơn trên đủ dữ liệu ---
_EC5 = {(r["method"], int(r["n_q"])): r for r in csv.DictReader((ROOT / "results" / "eval_codec_mean.csv").open(encoding="utf-8"))}
_vq = lambda m, q: _c(_EC5[(m, q)]["mean_visqol"])
s = content("Huấn luyện dài hơn: thêm dữ liệu giúp, tốc độ học cố định làm sụp",
            "Các lần chạy trước chỉ dùng 4 483 câu vì tải dở train-clean-100. Bản v5 dùng đủ khoảng 28 500 câu, tiếp tục C32_v4 tới 100 nghìn bước với tốc độ học cố định. "
            "Loss giảm tới khoảng 50 nghìn bước rồi dao động mạnh, và trước 100 nghìn bước mô hình sụp về im lặng, commitment loss về 10 mũ trừ 4: SNR 0 dB ở mọi n_q. "
            f"Chạy lại từ C32_v4 và dừng ở 40 nghìn bước, vùng loss còn giảm đều, cho mô hình tốt nhất: trần autoencoder lên {_c(_V5B[(32, 0)]['snr'])} dB, SI-SNR ở 8 kbps tăng {_c(float(_V5B[(32, 16)]['sisnr']) - float(_V4C32[(32, 16)]['sisnr']))} dB. "
            "Nhưng ViSQOL gần như không đổi, khoảng 2,2, chênh lệch nằm trong độ lệch chuẩn giữa các câu: chỉ dùng L1 thì cải thiện dạng sóng chứ không cải thiện cảm nhận.")
picture(s, ROOT / "report" / "figures" / "out" / "fig_codec_v5.png", 0.3, 1.1, 8.6, 3.15)
text(s, 9.0, 1.1, 4.0, 3.9, [
    "C32_v5 (lr cố định, 100k): sụp về im lặng, SNR ≈ 0 dB",
    f"C32_v5b (dừng ở 40k): SNR 8 kbps {_c(_V4C32[(32, 16)]['snr'])} → {_c(_V5B[(32, 16)]['snr'])} dB",
    f"Trần autoencoder {_c(_V4C32[(32, 0)]['snr'])} → {_c(_V5B[(32, 0)]['snr'])} dB",
    f"ViSQOL 8 kbps: {_vq('C32_v4', 16)} → {_vq('C32_v5b', 16)} (3 câu)"], size=14, bullet=True)
takeaway(s, "Giới hạn là trần autoencoder và hàm mất mát L1, không phải RVQ; cần lịch giảm lr + thành phần cảm nhận")
source(s, "results/train_C32_v5_100k.log, snqr_v5_100k.csv, snqr_v5b.csv, eval_codec_mean.csv")

# --- Slide 3: demo ---
s = content("Demo: âm gốc → chỉ số RVQ → âm giải mã",
            "Trang demo mở bằng trình duyệt, nghe trực tiếp khi thuyết trình. Phía phát: encoder biến 1 giây âm thanh thành 50 vector, "
            "mỗi tầng RVQ chọn từ mã gần nhất với phần dư và chỉ gửi chỉ số 10 bit. Phía thu chỉ cần tra sổ mã, cộng dồn các từ mã và chạy decoder. "
            "Trang demo hiển thị bảng chỉ số từng tầng ở dạng thập phân và nhị phân, chuỗi bit truyền đi ở 2 kbps, và âm giải mã ở 0,5 đến 8 kbps để so với âm gốc 256 kbps. "
            "Lưu ý: SNR của câu này cao hơn trung bình 200 câu, vì SNR từng câu dao động khá nhiều.")
with (ROOT / "results" / "demo" / "v5b" / "snr.csv").open(encoding="utf-8") as f:
    _DM = list(csv.DictReader(f))  # câu 2830-3980-0001 (3,94 s), C32_v5b, demo_page.py --dump
table(s, 0.6, 1.05, 7.2, [
    ["n_q", "kbps", "Bit cả câu", "Nén so với PCM", "SNR (dB)"],
    *[[r["n_q"], r["kbps"].replace(".", ","), f"{int(r['bits']):,}".replace(",", " "),
       f"{256 / float(r['kbps']):g}×", _c(r["snr"])] for r in _DM]], [0.9, 1.1, 1.8, 2.0, 1.4], size=16, h_row=0.55)
text(s, 8.1, 1.05, 4.8, 3.6, [
    "Phát: x → encoder → 50 vector/s",
    "Mỗi tầng: chỉ số 10 bit (K = 1024)",
    "Thu: tra sổ mã, cộng n_q từ mã → decoder",
    "Tệp: results/demo/demo_v5b.html (C32_v5b)",
    "Tạo lại: src/codec/demo_page.py"], size=16, bullet=True)
takeaway(s, "Bitrate = 50 khung/s × 10 bit × n_q; một mô hình phục vụ mọi bitrate nhờ quantizer dropout")
source(s, "results/demo/v5b/snr.csv; câu 2830-3980-0001 (test-clean, 3,94 s), mô hình C32_v5b")

# --- Slide 4: demo nhìn bằng hình ---
s = content("Demo: mạng mã hóa giữ được gì, mất gì",
            "Cùng câu demo. Hình trái là đoạn 40 mili giây: ở 0,5 kbps đầu ra đã đúng chu kỳ cao độ nhưng biên độ chỉ một nửa; ở 2 kbps hình dạng từng chu kỳ đã khớp; "
            "ở 8 kbps gần như trùng đường gốc. Hình phải là phổ: các hài dưới 2 kHz được giữ và rõ dần khi tăng bitrate, "
            "nhưng phần trên 3 kHz, gồm các âm xát, gần như mất hết kể cả ở 8 kbps. Đó là hiệu ứng làm mượt của decoder tối ưu sai số bình phương, "
            "và là lý do âm nghe nghẹt, ViSQOL chỉ khoảng 2,2. Các vạch ngang ở bội 2 kHz nhiều khả năng là nhiễu bàn cờ của tích chập chuyển vị.")
picture(s, RES / "demo_wave.png", 0.3, 1.0, 6.3, 3.15)
picture(s, RES / "demo_spec.png", 6.75, 1.0, 6.3, 3.53)
takeaway(s, "Dạng sóng tần thấp đã đúng; cao tần bị làm mượt → cần mel loss + discriminator như EnCodec")
source(s, "results/figures/demo_wave.png, demo_spec.png (src/codec/plot_demo.m)")
