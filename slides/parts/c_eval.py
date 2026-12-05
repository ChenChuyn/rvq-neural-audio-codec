# Slide phần Thành viên C: đánh giá, so sánh baseline và ablation. Được build_slides.py exec() trước slide "Đóng góp".
# Dùng sẵn các hàm: content(title, note), divider(num, title, sub, note), picture(s, path, x, y, w, h),
# text(s, x, y, w, h, lines, size=18), table(s, x, y, w, rows, col_w), takeaway(s, text), source(s, text).
# Số liệu đọc từ results/eval_baselines_mean.csv, eval_codec_mean.csv, ablation.csv (src/eval/*.m sinh ra).


def _rows(name):
    with open(ROOT / "results" / name, encoding="utf-8") as f:
        return list(csv.DictReader(f))


_EB = {(r["method"], int(float(r["kbps"]))): r for r in _rows("eval_baselines_mean.csv")}
_EC = {(r["method"], int(r["n_q"])): r for r in _rows("eval_codec_mean.csv")}
_AB = {(r["param"], float(r["value"]), int(r["n_q"])): r for r in _rows("ablation.csv")}
_AR = {(r["param"], float(r["value"])): r for r in _rows("ablation_runs.csv")}
_v = lambda r: f2(float(r["mean_visqol"]))
_s = lambda r: f1(float(r["mean_snr"]))

# --- Slide 1: ViSQOL theo bitrate ---
s = content("So sánh với codec kinh điển: chất lượng theo bitrate",
            "Mọi phương pháp được đo bằng cùng một hàm evaluate_codec trên 10 câu LibriSpeech test-clean, trong đó có 3 câu mà codec tích chập đã giải mã. "
            "Trục ngang là bitrate theo thang log. PCM cần khoảng 128 kbps để ViSQOL vượt 4, mu-law G.711 ở 128 kbps gần trong suốt, "
            "ADPCM tự cài đạt 4,2 ở 32 kbps và RVQ cổ điển trên dạng sóng đạt 3,1 ở 16 kbps nhờ khai thác tương quan giữa các mẫu. "
            "Codec tích chập cũ chỉ có ViSQOL 1,1 đến 1,8. Sau khi sửa huấn luyện, các bản C16 v4, C32 v4 và C32 v5b tăng đều theo bitrate, lên khoảng 2,1 đến 2,2 ở 8 kbps: "
            "đã vượt mọi mô hình cũ nhưng vẫn thấp hơn RVQ dạng sóng 16 kbps, vì trần autoencoder chỉ khoảng 8 dB.")
picture(s, RES / "eval_visqol_kbps.png", 0.3, 0.95, 7.6, 4.75)
table(s, 8.1, 1.05, 4.9, [
    ["Phương pháp", "kbps", "SNR (dB)", "ViSQOL"],
    ["Codec C16_v4, n_q=16", "8", _s(_EC[("C16_v4", 16)]), _v(_EC[("C16_v4", 16)])],
    ["Codec C32_v5b, n_q=16", "8", _s(_EC[("C32_v5b", 16)]), _v(_EC[("C32_v5b", 16)])],
    ["RVQ dạng sóng, n_q=1", "16", _s(_EB[("RVQ", 16)]), _v(_EB[("RVQ", 16)])],
    ["ADPCM 2 bit", "32", _s(_EB[("ADPCM", 32)]), _v(_EB[("ADPCM", 32)])],
    ["μ-law G.711", "128", _s(_EB[("mu-law", 128)]), _v(_EB[("mu-law", 128)])],
], [2.0, 0.7, 1.1, 1.1], size=12, h_row=0.5)
text(s, 8.1, 4.25, 4.9, 1.4, ["ViSQOL ≥ 4 cần: RVQ 48 kbps, ADPCM 32 kbps, PCM 128 kbps",
                              "Codec tích chập: chưa đạt 2,5 ở mọi bitrate"], size=13, bullet=True)
takeaway(s, f"8 kbps: codec cũ ViSQOL {_v(_EC[('C64', 16)])} → đã sửa {_v(_EC[('C16_v4', 16)])}–{_v(_EC[('C32_v4', 16)])}; RVQ dạng sóng 16 kbps: {_v(_EB[('RVQ', 16)])}")

# --- Slide 2: ablation ---
d0, d5 = _AB[("deadThreshold", 0.0, 1)], _AB[("deadThreshold", 0.05, 1)]
s = content("Ablation codec MLP thu nhỏ: D và ngưỡng hồi sinh mã chết",
            "Ablation trên codec MLP thu nhỏ, mỗi lần chỉ đổi một tham số so với cấu hình gốc D bằng 16, ngưỡng mã chết 0,05, chạy 3 epoch. "
            "Hình trái: D bằng 8 làm trần autoencoder tụt từ 13,8 xuống 8,3 dB nên SNR với 8 tầng chỉ còn 7,7 dB; tăng lên 32 gần như không thêm gì. "
            "Hình phải: ngưỡng mã chết hầu như không đổi SNR, nhưng không hồi sinh thì tầng đầu chỉ dùng khoảng 28 trên 256 từ mã, tức sổ mã bị sụp; "
            "ngưỡng quá cao 0,5 thì reset liên tục gần 900 lần và SNR 8 tầng giảm 0,5 dB. Đây cũng là nghi vấn ở codec tích chập.")
picture(s, RES / "ablation.png", 0.3, 0.95, 8.2, 3.7)
table(s, 8.7, 1.05, 4.3, [
    ["Cấu hình", "SNR n_q=8", "Perplexity tầng 1"],
    ["D = 8", f1(float(_AB[("D", 8.0, 8)]["snr"])), f1(float(_AB[("D", 8.0, 1)]["perplexity"]))],
    ["D = 16 (gốc)", f1(float(_AB[("D", 16.0, 8)]["snr"])), f1(float(_AB[("D", 16.0, 1)]["perplexity"]))],
    ["D = 32", f1(float(_AB[("D", 32.0, 8)]["snr"])), f1(float(_AB[("D", 32.0, 1)]["perplexity"]))],
    ["Ngưỡng 0", f1(float(_AB[("deadThreshold", 0.0, 8)]["snr"])), f1(float(d0["perplexity"]))],
    ["Ngưỡng 0,5", f1(float(_AB[("deadThreshold", 0.5, 8)]["snr"])), f1(float(_AB[("deadThreshold", 0.5, 1)]["perplexity"]))],
], [1.6, 1.2, 1.5], size=12, h_row=0.5)
text(s, 0.5, 4.75, 12.3, 1.1, [
    f"D quyết định trần autoencoder: D = 8 → không lượng tử chỉ {f1(float(_AR[('D', 8.0)]['snr_noquant']))} dB (D = 16: {f1(float(_AR[('D', 16.0)]['snr_noquant']))} dB)",
    f"Không hồi sinh mã chết: perplexity tầng 1 tụt {f1(float(d5['perplexity']))} → {f1(float(d0['perplexity']))} nhưng SNR gần như giữ nguyên"], size=14, bullet=True)
takeaway(s, "Tham số quan trọng nhất là D (−3,3 dB khi D = 8); ngưỡng mã chết chủ yếu đổi mức dùng sổ mã")
