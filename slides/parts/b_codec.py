# build_slides.py nạp phần này ở cuối chương thực nghiệm.
with (ROOT / "results" / "diag_local.csv").open(encoding="utf-8") as f:
    b2 = {row["run"]: row for row in csv.DictReader(f)}
with (ROOT / "results" / "codec_fix_diag.csv").open(encoding="utf-8") as f:
    _e1 = next(r for r in csv.DictReader(f) if r["run"] == "E1_norvq")

s = content(
    "Phổ mel giữ nguyên khi dạng sóng bị đảo dấu",
    "Khi đảo dấu toàn bộ tín hiệu, từng hệ số STFT cũng đảo dấu. Bình phương độ lớn "
    "và năng lượng trong mọi dải mel giữ nguyên, dù sai số mẫu khác không. Thí nghiệm nhỏ trên CPU so sánh "
    "hai mạng C16 cùng khởi tạo, cùng lô dữ liệu và cùng số bước. L1 trong bảng là "
    "sai số của lô đầu và lô cuối. SNR lấy trung bình trên cùng năm câu thuộc tập "
    "dùng để huấn luyện. Khi bù, mỗi câu được dịch vòng rồi khớp hệ số khuếch đại "
    "có dấu. Thí nghiệm E1 trên GPU dùng tập dữ liệu và số bước khác nên chỉ so được xu hướng.",
)
text(s, 0.6, 1.05, 12.1, 0.85,
     ["Với đầu ra −x, mel loss bằng 0 còn sai số tuyệt đối tại mỗi mẫu là 2|x[t]|."], size=20)
text(s, 0.6, 2.0, 12.1, 0.45,
     ["C16 bỏ RVQ · 300 bước · SNR trung bình trên 5 câu dev-clean"], size=17, bold=True)

b2_rows = [["Hàm mất mát", "L1 bước 1 → 300", "SNR thô (dB)", "SNR sau bù (dB)"]]
for row in b2.values():
    l1 = (row["l1_first"] + " → " + row["l1_last"]).replace(".", ",")
    b2_rows.append(["L1 + mel" if row["lf"] == "1" else "Chỉ L1", l1,
                    row["snr_raw_db"].replace(".", ",").replace("-", "−"), row["snr_aligned_db"].replace(".", ",")])
table(s, 0.6, 2.6, 12.1, b2_rows, [2.9, 3.3, 2.8, 3.1], size=17, h_row=0.57)

text(s, 0.6, 4.55, 12.1, 0.55,
     ["SNR sau bù cho phép chỉnh cả độ trễ, dấu và biên độ của từng câu."], size=16)
text(s, 0.6, 5.05, 12.1, 0.55,
     [f"Trên GPU (E1, 3 000 bước, test-clean): L1 + mel cho SNR thô {_e1['snr_raw'].replace('-', '−').replace('.', ',')} dB."],
     size=17, bold=True)
b2_gain = float(b2["B2b"]["snr_raw_db"]) - float(b2["B2a"]["snr_raw_db"])
takeaway(s, f"Trên 5 câu này, bỏ mel giúp SNR thô tăng {f2(b2_gain)} dB. Cả hai cấu hình vẫn dưới 1 dB sau bù.",
         y=5.85, w=12.1)
source(s, "results/diag_local.csv (CPU, dev-clean) và results/codec_fix_diag.csv (E1, GPU)")
