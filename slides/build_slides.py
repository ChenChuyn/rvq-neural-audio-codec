"""Dựng bộ slide bảo vệ trên template HUST (python-pptx), kèm ghi chú thuyết trình cho từng slide.
Chạy: python slides/build_slides.py (từ D:\\HTVT).
Hình: tự vẽ (TikZ/MATLAB) hoặc lấy từ bài báo gốc có ghi nguồn ngay dưới hình."""
from pathlib import Path
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE

ROOT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / "hust_powerpoint_template_part01.pptx"
OUT = ROOT / "slides" / "RVQ_bao_cao_tien_do_v3.pptx"
FIG = ROOT / "report" / "figures"
OUTF = FIG / "out"
PAP = FIG / "papers"
RES = ROOT / "results" / "figures"
RED = RGBColor(0xC8, 0x10, 0x2E)
DARK = RGBColor(0x26, 0x26, 0x26)
GRAY = RGBColor(0x6E, 0x6E, 0x6E)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
LIGHT = RGBColor(0xFB, 0xEE, 0xF0)

prs = Presentation(TEMPLATE)
sldIdLst = prs.slides._sldIdLst
for sldId in list(sldIdLst):            # bỏ slide mẫu, giữ layout nền HUST
    prs.part.drop_rel(sldId.rId)
    sldIdLst.remove(sldId)
L_TITLE = prs.slide_layouts[13]          # nền đỏ + tiêu đề
L_CONTENT = prs.slide_layouts[4]         # nền trắng, thanh đỏ chân trang
counter = {"n": 0}


def _runs(tf, size, color=DARK, bold=None):
    for p in tf.paragraphs:
        for r in p.runs:
            r.font.size = Pt(size)
            r.font.color.rgb = color
            if bold is not None:
                r.font.bold = bold


def text(slide, x, y, w, h, lines, size=18, color=DARK, bold=False, align=PP_ALIGN.LEFT, bullet=False, anchor=None):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    if anchor:
        tf.vertical_anchor = anchor
    for i, line in enumerate(lines):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        lvl, s = (line if isinstance(line, tuple) else (0, line))
        p.text = (("▪ " if lvl == 0 else "– ") if bullet else "") + s
        p.alignment = align
        p.space_after = Pt(8)
        for r in p.runs:
            r.font.size = Pt(size - 2 * lvl)
            r.font.color.rgb = color
            r.font.bold = bold
    return tb


def picture(slide, path, x, y, w, h):
    pic = slide.shapes.add_picture(str(path), Inches(x), Inches(y))
    r = min(Inches(w) / pic.width, Inches(h) / pic.height)
    pic.width, pic.height = int(pic.width * r), int(pic.height * r)
    pic.left = Inches(x) + (Inches(w) - pic.width) // 2
    pic.top = Inches(y) + (Inches(h) - pic.height) // 2
    return pic


def source(slide, s, y=6.55):
    text(slide, 0.5, y, 10.0, 0.3, ["Nguồn: " + s], size=11, color=GRAY)


def takeaway(slide, s, y=5.95, x=0.5, w=10.3):
    box = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(0.55))
    box.fill.solid(); box.fill.fore_color.rgb = LIGHT
    box.line.color.rgb = RED; box.line.width = Pt(1)
    bar = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(x), Inches(y), Inches(0.09), Inches(0.55))
    bar.fill.solid(); bar.fill.fore_color.rgb = RED; bar.line.fill.background()
    tf = box.text_frame; tf.margin_left = Inches(0.25); tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    tf.text = s
    _runs(tf, 16, DARK, True)


def notes(slide, s):
    slide.notes_slide.notes_text_frame.text = s


def content(title, note):
    s = prs.slides.add_slide(L_CONTENT)
    s.shapes.title.text = title
    _runs(s.shapes.title.text_frame, 26, RED, True)
    for ph in list(s.placeholders):
        if ph.placeholder_format.idx != 0:
            ph._element.getparent().remove(ph._element)
    counter["n"] += 1
    text(s, 12.2, 7.05, 0.8, 0.3, [str(len(prs.slides))], size=11, color=WHITE, align=PP_ALIGN.RIGHT)
    notes(s, note)
    return s


def divider(num, title, sub, note):
    s = prs.slides.add_slide(L_TITLE)
    s.shapes.title.text = f"{num}. {title}"
    _runs(s.shapes.title.text_frame, 40, WHITE, True)
    text(s, 1.1, 4.5, 11.0, 1.2, [sub], size=20, color=WHITE)
    notes(s, note)
    return s


def table(slide, x, y, w, rows, col_w, size=14, h_row=0.42):
    tbl = slide.shapes.add_table(len(rows), len(rows[0]), Inches(x), Inches(y), Inches(w), Inches(h_row * len(rows))).table
    for j, cw in enumerate(col_w):
        tbl.columns[j].width = Inches(cw)
    for i, row in enumerate(rows):
        for j, val in enumerate(row):
            c = tbl.cell(i, j); c.text = str(val); c.vertical_anchor = MSO_ANCHOR.MIDDLE
            for p in c.text_frame.paragraphs:
                for r in p.runs:
                    r.font.size = Pt(size); r.font.bold = (i == 0)
                    r.font.color.rgb = WHITE if i == 0 else DARK
            c.fill.solid()
            c.fill.fore_color.rgb = RED if i == 0 else (RGBColor(0xF6, 0xF6, 0xF6) if i % 2 else WHITE)
    return tbl


import csv
EQ = ROOT / "slides" / "eqs"
def _csv(name):
    with open(ROOT / "results" / name, encoding="utf-8") as f:
        return [{k: float(v) for k, v in r.items()} for r in csv.DictReader(f)]
TLOG, TEP, TONE = _csv("train_log.csv"), _csv("train_epoch_snr.csv"), _csv("train_onestep.csv")
f1 = lambda v: f"{v:.1f}".replace(".", ",")
f2 = lambda v: f"{v:.2f}".replace(".", ",")

SN = {(int(r["C"]), int(r["n_q"])): r for r in _csv("snqr.csv")}
with open(ROOT / "results" / "codec_visqol_mean.csv", encoding="utf-8") as f:
    VQ = {r["method"] + ("" if r["n_q"] == "NaN" else "_" + r["n_q"]): float(r["mean_moslqo"]) for r in csv.DictReader(f)}
EQX, EQW = 0.5, 12.3   # dải công thức ở đầu slide


def eq(s, i, y=1.0, h=1.0):
    picture(s, EQ / f"eqc{i}.png", EQX, y, EQW, h)


s = prs.slides.add_slide(L_TITLE)
s.shapes.title.text = "MÃ HÓA ÂM THANH BẰNG MẠNG NEURAL\nSỬ DỤNG LƯỢNG TỬ HÓA VECTOR DƯ (RVQ)"
_runs(s.shapes.title.text_frame, 34, WHITE, True)
text(s, 1.1, 4.35, 11.1, 2.5, ["Bài tập lớn học phần Hệ thống viễn thông – Mã lớp 173865",
                              "GVHD: PGS. TS. Phạm Thành Chuyên",
                              "Sinh viên: Nguyễn Hồng Phúc (20233581) – Nguyễn Phú Cường (20233293) – Trần Thành Đạt (20233312)",
                              "Hà Nội, 12/2026"], size=16, color=WHITE)
notes(s, "Em kính chào thầy cô và các bạn. Nhóm em gồm Nguyễn Hồng Phúc, Nguyễn Phú Cường và Trần Thành Đạt, dưới sự hướng dẫn của thầy Phạm Thành Chuyên, trình bày đề tài mã hóa âm thanh bằng mạng neural dùng lượng tử hóa vector dư, viết tắt RVQ. "
         "Bài trình bày đi theo thứ tự: kiến trúc hệ thống, encoder và decoder học như thế nào, nguyên lý và cách xây dựng RVQ, kết quả thực nghiệm, và cuối cùng là đóng góp, kết luận và hướng phát triển.")

s = content("Nội dung trình bày",
            "Bài trình bày gồm sáu phần, đi theo đúng thứ tự xây dựng hệ thống. Trước hết là bài toán và kiến trúc tổng thể. Sau đó là cách encoder và decoder học: sai số tính thế nào, mạng cập nhật thế nào. Tiếp theo mới mở hộp RVQ ở giữa: nguyên lý, cách xây dựng và căn cứ chọn tham số. Cuối cùng là kết quả thực nghiệm, đóng góp và kết luận.")
items = [("1", "Bài toán", "Nén giọng nói 0,5–8 kbps"),
         ("2", "Kiến trúc hệ thống", "Encoder → RVQ → Decoder, tín hiệu qua từng khối"),
         ("3", "Encoder & decoder học thế nào", "Sai số, lan truyền ngược, Adam – kèm công thức"),
         ("4", "Lượng tử hóa vector dư (RVQ)", "Nguyên lý, xây dựng sổ mã, chọn K, D, n_q"),
         ("5", "Thực nghiệm và kết quả", "RVQ cổ điển, codec thu nhỏ, codec tích chập GPU"),
         ("6", "Đóng góp và kết luận", "Kết quả chính, hạn chế, hướng phát triển")]
for k, (num, t1, t2) in enumerate(items):
    y = 1.15 + k * 1.0
    circ = s.shapes.add_shape(MSO_SHAPE.OVAL, Inches(1.0), Inches(y), Inches(0.7), Inches(0.7))
    circ.fill.solid(); circ.fill.fore_color.rgb = RED; circ.line.fill.background()
    circ.text_frame.text = num; _runs(circ.text_frame, 22, WHITE, True)
    circ.text_frame.paragraphs[0].alignment = PP_ALIGN.CENTER
    text(s, 2.0, y - 0.02, 5.5, 0.45, [t1], size=22, bold=True)
    text(s, 2.0, y + 0.38, 5.5, 0.4, [t2], size=15, color=GRAY)

divider(1, "Bài toán", "Vì sao cần codec neural ở bitrate rất thấp?",
        "Phần 1: bài toán và mục tiêu.")

s = content("Giọng nói 16 kHz cần 256 kbps – mục tiêu: 0,5–8 kbps",
            "PCM 16 bit ở 16 kHz cần 256 kilobit mỗi giây. Các codec truyền thống như Opus chỉ hoạt động tốt từ khoảng 6 kbps trở lên. "
            "Codec neural như SoundStream đạt chất lượng tốt ở 3 kbps. Mục tiêu đề tài là dải 0,5 đến 8 kbps, tức nén 32 đến 512 lần. "
            "Ngoài nén, chỉ số RVQ còn là 'token' cho các mô hình ngôn ngữ âm thanh như AudioLM, VALL-E.")
bars = [("PCM 16 bit", 256), ("ADPCM G.726", 32), ("Opus (tối thiểu)", 6), ("SoundStream", 3), ("Đề tài: 16 tầng", 8), ("Đề tài: 1 tầng", 0.5)]
import math
for k, (lab, kb) in enumerate(bars):
    y = 1.2 + k * 0.72
    wbar = 0.6 + 7.4 * math.log10(kb * 2) / math.log10(512)
    text(s, 0.4, y, 2.9, 0.5, [lab], size=16, align=PP_ALIGN.RIGHT, bold=lab.startswith("Đề tài"))
    b = s.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(3.45), Inches(y + 0.05), Inches(wbar), Inches(0.45))
    b.fill.solid(); b.fill.fore_color.rgb = RED if lab.startswith("Đề tài") else RGBColor(0xB8, 0xB8, 0xB8); b.line.fill.background()
    text(s, 3.55 + wbar, y, 1.6, 0.5, [f"{kb:g} kbps".replace(".", ",")], size=16, bold=True)
text(s, 3.45, 5.55, 8.0, 0.35, ["thang log"], size=11, color=GRAY)
takeaway(s, "Nén 32–512 lần so với PCM mà vẫn nghe rõ lời → cần học biểu diễn + lượng tử hóa vector")

divider(2, "Kiến trúc hệ thống codec", "Encoder → RVQ → Decoder: tín hiệu biến đổi thế nào qua từng khối",
        "Phần 2: toàn cảnh hệ thống trước, rồi đi vào từng khối và codec cụ thể của nhóm.")

s = content("Toàn cảnh SoundStream: huấn luyện chung, triển khai tách phát/thu",
            "Đây là sơ đồ gốc của SoundStream. Bên trái là lúc huấn luyện: encoder, RVQ và decoder học cùng nhau; số tầng Nq được chọn ngẫu nhiên, các tầng Q5, Q6 mờ đi nghĩa là bị bỏ trong lần đó. "
            "Discriminator chỉ dùng khi huấn luyện để âm thanh nghe tự nhiên hơn. Bên phải là lúc dùng: máy phát chạy encoder và RVQ, chỉ gửi dòng bit; máy thu chạy decoder.")
picture(s, PAP / "soundstream_fig2.png", 0.4, 1.0, 12.5, 4.7)
source(s, "Zeghidour et al., “SoundStream: An End-to-End Neural Audio Codec”, IEEE/ACM TASLP 2022 (arXiv:2107.03312), Fig. 2", y=5.75)
takeaway(s, "Chỉ dòng bit (chỉ số RVQ) được truyền đi; discriminator chỉ dùng lúc huấn luyện", y=6.15)

s = content("Bên trong encoder/decoder: khối Residual + tích chập có stride",
            "Hình gốc chi tiết của SoundStream. Encoder gồm 4 EncoderBlock; mỗi block có 3 ResidualUnit với dilation 1, 3, 9 rồi một tích chập stride S để giảm thời gian và tăng gấp đôi kênh. "
            "ResidualUnit ở giữa: tích chập k=7 giãn, tích chập 1x1, cộng với đầu vào. Decoder đối xứng: tích chập chuyển vị để tăng mẫu, rồi 3 ResidualUnit. "
            "Đề tài dùng cấu hình tương tự nhưng ở 16 kHz.")
picture(s, PAP / "soundstream_fig3.png", 0.5, 0.95, 12.3, 4.8)
source(s, "Zeghidour et al., SoundStream (arXiv:2107.03312), Fig. 3", y=5.78)
takeaway(s, "Encoder: thời gian ↓ 320 lần, kênh ↑  –  Decoder: làm ngược lại", y=6.15)

s = content("Khối Residual: tích chập giãn nhìn xa mà không thêm trọng số",
            "Tại sao dùng dilation 1, 3, 9? Mỗi lớp chỉ có 3 trọng số trong hình minh họa, nhưng vì lấy mẫu cách quãng, ba lớp chồng lên nhau làm một đầu ra phụ thuộc 27 mẫu đầu vào. "
            "Với nhân 7 như SoundStream là 79 mẫu. Kết nối tắt cộng đầu vào vào đầu ra giúp gradient truyền ổn định: mỗi khối chỉ cần học phần hiệu chỉnh.")
picture(s, OUTF / "fig_dilation.png", 0.4, 1.1, 12.5, 4.0)
text(s, 0.6, 5.1, 12.0, 0.6, ["y = h + Conv₁ₓ₁( ELU( Conv_{k=7, d}( ELU(h) ) ) )     trường tiếp nhận = 1 + (k−1)(1+3+9)"], size=17, color=DARK, align=PP_ALIGN.CENTER)
takeaway(s, "Ngữ cảnh rộng (pitch, formant) với ít tham số; kết nối tắt giữ gradient ổn định")

s = content("Ví dụ SoundStream: một khung 20 ms (320 mẫu) → một vector 64 chiều",
            "Theo dõi một khung 20 mi-li-giây qua encoder: 320 mẫu, 1 kênh. Mỗi tích chập stride giảm thời gian: chia 2, chia 4, chia 5, chia 8, còn 1 bước thời gian; số kênh tăng lên 512. "
            "Cuối cùng chiếu xuống 64 chiều. Như vậy trước khi lượng tử, 320 số đã được nén thành 64 số. Bước này quyết định trần chất lượng của codec.")
picture(s, OUTF / "fig_downsample.png", 1.2, 0.95, 10.8, 4.85)
takeaway(s, "16 000 mẫu/s → 50 vector/s;  320 số → 64 số trước khi lượng tử")

s = content("Codec của nhóm – encoder: tích chập có bước giảm 320 lần tốc độ khung",
            "Công thức trên là tích chập 1D: mỗi đầu ra là tổng có trọng số của k mẫu đầu vào cách nhau d, bắt đầu tại s nhân t. Bước s lớn hơn 1 thì chiều thời gian co lại s lần. "
            "Bốn khối với bước 2, 4, 5, 8 nhân lại thành 320, nên 16 nghìn mẫu mỗi giây còn 50 vector mỗi giây. Mỗi khối có một khối dư: nhánh chính gồm ELU, tích chập nhân 3 rồi nhân 1, cộng với nhánh tắt nhân 1. "
            "ELU giống ReLU ở phía dương nhưng mượt ở phía âm nên gradient không bị chết.")
eq(s, 4, y=0.95, h=1.05)
eq(s, 5, y=2.05, h=1.0)
table(s, 0.6, 3.15, 7.2, [["Khối", "Kênh (C=32)", "Khung/s"],
                         ["Conv k=7", "32", "16 000"],
                         ["Khối dư + Conv bước 2", "64", "8 000"],
                         ["Khối dư + Conv bước 4", "128", "2 000"],
                         ["Khối dư + Conv bước 5", "256", "400"],
                         ["Khối dư + Conv bước 8", "512", "50"]], [3.6, 1.8, 1.8], size=13, h_row=0.4)
text(s, 8.1, 3.15, 4.8, 2.8, ["2·4·5·8 = 320 mẫu/vector", "Mỗi lần giảm mẫu: kênh × 2", "Trường tiếp nhận tích chập: 2 718 mẫu ≈ 170 ms"], size=16, bullet=True)
takeaway(s, "16 000 mẫu/s → 50 vector/s: mỗi vector đại diện 20 ms âm thanh")

s = content("Codec của nhóm – LSTM: nhớ ngữ cảnh dài hơn trường tiếp nhận tích chập",
            "Sau bốn khối tích chập, chuỗi 50 vector mỗi giây đi qua LSTM hai lớp. Ba cổng i, f, o là hàm sigmoid, quyết định ghi bao nhiêu thông tin mới, quên bao nhiêu thông tin cũ trong ô nhớ c, và xuất bao nhiêu ra h. "
            "Nhờ ô nhớ, mỗi vector latent phụ thuộc toàn bộ quá khứ của câu, không chỉ 170 mili giây của tích chập. Đầu ra cộng thêm đầu vào, tức nối tắt, nên LSTM chỉ cần học phần hiệu chỉnh. "
            "LSTM là khối nặng nhất: khoảng 4,2 triệu tham số ở C bằng 32.")
eq(s, 6, h=1.45)
text(s, 0.6, 2.7, 12.0, 3.2, ["σ: sigmoid ∈ (0,1) – cổng vào i, quên f, ra o;  ⊙: nhân từng phần tử",
                             "c_t: ô nhớ, mang thông tin qua nhiều khung;  h_t: trạng thái ẩn",
                             "Nối tắt u_t + h_t: LSTM chỉ học phần hiệu chỉnh",
                             "Nặng nhất mạng: 16·(16C)² tham số ≈ 4,2 M ở C = 32 (57 % encoder)"], size=18, bullet=True)
takeaway(s, "LSTM cho latent ngữ cảnh cả câu – nhưng chỉ được huấn luyện trên đoạn 1 s")

s = content("Codec của nhóm – decoder: tích chập chuyển vị dựng lại 16 000 mẫu/s",
            "Decoder đối xứng với encoder. Tích chập chuyển vị làm ngược tích chập có bước: mỗi mẫu vào được rải ra s mẫu ra, nhân với bộ lọc, các phần chồng lấn được cộng lại. "
            "Điều kiện s chia hết t trừ j trong công thức nghĩa là chỉ những vị trí trùng lưới mới nhận đóng góp. Bốn khối bước 8, 5, 4, 2 đưa 50 khung mỗi giây trở lại 16 nghìn mẫu mỗi giây.")
eq(s, 8, h=1.6)
text(s, 0.6, 2.8, 12.0, 3.3, ["Ngược encoder: tích chập vào → LSTM → 4 × (ConvT bước s → khối dư) → Conv ra 1 kênh",
                             "Bước 8, 5, 4, 2: 50 → 400 → 2 000 → 8 000 → 16 000 khung/s",
                             "Nhân 2s, chồng lấn giữa các mẫu vào → đầu ra liền mạch",
                             "Decoder có số tham số gần bằng encoder (≈ 7,4 M ở C = 32)"], size=18, bullet=True)
takeaway(s, "Decoder là ánh xạ ngược: ẑ (50 × 128) → x̂ (16 000 mẫu)")

s = content("SoundStream – EnCodec – DAC: cùng khung, khác cách giữ codebook",
            "Kiến trúc EnCodec, hình gốc: tương tự SoundStream nhưng thêm LSTM, một Transformer nhỏ để nén entropy chỉ số, và discriminator trên STFT phức. "
            "Bảng bên phải so sánh nhanh ba codec. Cả ba đều dùng codebook 1024 từ mã; khác nhau chủ yếu ở cách giữ codebook không sụp đổ và loại discriminator.")
picture(s, PAP / "encodec_fig1.png", 0.3, 1.0, 6.9, 3.6)
source(s, "Défossez et al., “High Fidelity Neural Audio Compression” (EnCodec), TMLR 2023 (arXiv:2210.13438), Fig. 1", y=4.7)
table(s, 7.4, 1.0, 5.5, [
    ["", "SoundStream", "EnCodec", "DAC"],
    ["Năm", "2021", "2022", "2023"],
    ["Khung", "75 Hz", "75 Hz", "≈ 86 Hz"],
    ["Codebook", "≤24×1024", "≤32×1024", "9×1024"],
    ["Bitrate", "3–18 kbps", "1,5–24 kbps", "≈ 8 kbps"],
    ["Giữ codebook", "EMA", "EMA", "L2 + d=8"],
], [1.45, 1.35, 1.35, 1.35], size=12, h_row=0.5)
takeaway(s, "Đề tài theo hướng SoundStream/EnCodec: EMA + k-means init + thay mã chết", y=5.2)

divider(3, "Encoder và decoder học như thế nào", "Sai số được tính thế nào – mạng được cập nhật thế nào",
        "Phần 3: một iteration huấn luyện, sai số được đo thế nào và trọng số được cập nhật thế nào. Bộ lượng tử coi như hộp đen, phần 4 mở nó ra.")

s = content("Một iteration: xuôi qua mạng, ngược bằng gradient, sổ mã bằng EMA",
            "Toàn cảnh một iteration. Một đoạn thoại 1 giây, 16 nghìn mẫu, đi qua encoder thành latent 128 chiều ở 50 khung mỗi giây. RVQ thay mỗi vector latent bằng tổng n_q từ mã, "
            "decoder dựng lại dạng sóng, rồi tính loss. Có hai cơ chế học chạy song song: trọng số encoder và decoder học bằng gradient với Adam, còn sổ mã học bằng trung bình trượt EMA, không dùng gradient. "
            "Bước 2, lan truyền xuôi, chính là chuỗi mũi tên từ trái sang phải trong hình. Các slide sau đi lần lượt từng bước còn lại.")
eq(s, 1, h=0.75)
picture(s, OUTF / "fig_train_loop.png", 1.5, 1.85, 10.3, 4.0)
takeaway(s, "θ, φ học bằng Adam (gradient) — sổ mã e_{m,k} học bằng EMA (không gradient)")

s = content("Bước 0 – Dữ liệu: đoạn 1 s, chuẩn hóa đỉnh, khuếch đại ngẫu nhiên",
            "Mỗi lô gồm 32 đoạn, mỗi đoạn cắt ở vị trí ngẫu nhiên t0 trong một câu LibriSpeech. Đoạn được chia cho giá trị đỉnh của cả câu rồi nhân hệ số g ngẫu nhiên từ 0,3 đến 0,95. "
            "Mục đích: mô hình gặp đủ mọi mức âm, nên không phụ thuộc người nói to hay nhỏ. Không có cửa sổ hay tiền xử lý nào khác: mạng nhận thẳng dạng sóng.")
eq(s, 2, h=1.0)
text(s, 0.6, 2.25, 12.0, 3.6, ["L = 16 000 mẫu = 1 s ở 16 kHz;  lô B = 32 đoạn",
                             "Chia cho max|s| của cả câu → biên độ đỉnh ≤ 1",
                             "g ~ U(0,3; 0,95): mô hình gặp mọi mức âm → không phụ thuộc độ to",
                             "Huấn luyện: train-clean-100 (4 483 câu ở các bản đầu, đủ ≈ 28 500 câu ở C32_v5b); đánh giá: test-clean (người nói khác)"],
     size=18, bullet=True)
takeaway(s, "Mạng học trực tiếp trên dạng sóng – không có đặc trưng thủ công nào")

s = content("Bước 1 – Khởi tạo: chuẩn hóa trọng số và sổ mã k-means",
            "Mỗi bộ lọc tích chập được viết thành độ lớn g nhân hướng v chia chuẩn của v, gọi là weight normalization. Ban đầu v lấy đều trong khoảng cộng trừ 1 chia căn số đầu vào, mặc định của PyTorch, và g bằng chuẩn của v. "
            "Sổ mã không khởi tạo ngẫu nhiên: ở lô đầu tiên, mỗi tầng chạy 10 vòng k-means trên chính các phần dư nó nhận, nên ngay từ đầu mọi từ mã đã nằm trong vùng có dữ liệu và không có mã chết.")
eq(s, 3, h=1.15)
text(s, 0.6, 2.4, 12.0, 3.5, ["Weight norm: tách độ lớn g_c và hướng v_c của từng bộ lọc → học ổn định hơn",
                             "n_in = C_in · k: số đầu vào của một bộ lọc",
                             "Sổ mã tầng m: k-means 10 vòng trên phần dư r_{m−1} của lô đầu tiên",
                             "16 tầng × 1024 từ mã × 128 chiều ≈ 2,1 triệu số (8 MB)"], size=18, bullet=True)
takeaway(s, "Khởi tạo k-means: iteration 1 đã không có từ mã chết")

s = content("Đánh giá bằng chỉ số độc lập với hàm mất mát: dạng sóng, cảm nhận, sổ mã",
            "Trước khi đi vào hàm mất mát, nhóm thống nhất cách đánh giá. Hàm mất mát là thứ mạng tối ưu, còn chất lượng được đo bằng các chỉ số độc lập. "
            "SNR và segSNR đo độ khớp dạng sóng; SI-SNR bỏ qua hệ số khuếch đại nên cho biết đầu ra có tương quan với dạng sóng gốc hay không. ViSQOL ước lượng điểm MOS từ 1 đến 5 cho chất lượng cảm nhận. "
            "Entropy và perplexity của chỉ số cho biết sổ mã được dùng bao nhiêu. Mọi phương pháp đều đi qua cùng một hàm đo, trên người nói chưa gặp khi huấn luyện.")
table(s, 0.6, 1.1, 12.1, [
    ["Chỉ số", "Đo cái gì", "Dùng để"],
    ["SNR, segSNR", "Độ khớp dạng sóng (toàn câu / từng khung 20 ms)", "So với PCM, ADPCM, RVQ dạng sóng"],
    ["SI-SNR", "SNR sau khi bỏ hệ số khuếch đại", "Phát hiện đầu ra sai pha, không tương quan"],
    ["ViSQOL (MOS-LQO)", "Chất lượng cảm nhận, thang 1–5", "So sánh chất lượng nghe giữa các codec"],
    ["Entropy chỉ số H", "Số bit thực sự cần nếu mã hóa entropy", "Bitrate hiệu dụng"],
    ["Perplexity 2^H", "Số từ mã được dùng hiệu quả", "Phát hiện sụp đổ sổ mã"],
], [2.6, 5.0, 4.5], size=15, h_row=0.6)
takeaway(s, "SNR có thể thấp trong khi âm vẫn nghe được → báo cáo đồng thời SNR, SI-SNR và ViSQOL")

s = content("Bước 3 – Hàm mất mát: dạng sóng + phổ mel đa thang + commitment",
            "Loss có ba phần. Một: sai số tuyệt đối trên dạng sóng, trọng số lambda t. Hai: sai số trên phổ mel ở 7 độ phân giải, cửa sổ từ 32 đến 2048 mẫu, tức 2 đến 128 mili giây, mỗi thang lấy cả L1 và L2; phần này so độ lớn phổ nên nắm được âm sắc. "
            "Ba: commitment kéo latent về phía từ mã đã chọn; sg là dừng gradient. Cấu hình ban đầu dùng trọng số mặc định của EnCodec: lambda t bằng 0,1, lambda f bằng 1. "
            "Lưu ý quan trọng cho phần kết quả: phổ mel bỏ qua pha, nên nếu chỉ có số hạng mel thì nhiều dạng sóng khác nhau cho cùng một loss. Phần 5 sẽ cho thấy chính điều này làm mạng không học được dạng sóng, và cách sửa là huấn luyện hai giai đoạn chỉ với L1.")
eq(s, 9, h=1.9)
text(s, 0.6, 3.1, 12.0, 3.3, ["S_i: phổ mel 64 băng, cửa sổ 2^i mẫu (i = 5…11 → 2 ms … 128 ms), bước 2^i/4",
                             "Ban đầu λ_t = 0,1, λ_f = 1 (mặc định EnCodec, vốn đi kèm GAN – ở đây bỏ GAN)",
                             "sg(·): dừng gradient – commitment chỉ kéo encoder, không kéo sổ mã",
                             "Phổ mel không chứa pha → số hạng dạng sóng là thứ duy nhất ràng buộc pha"], size=17, bullet=True)
takeaway(s, "Mel nắm âm sắc, L1 nắm dạng sóng – λ_t quyết định mạng có học pha hay không")

s = content("Bước 4 – Lan truyền ngược: STE qua argmin, gradient qua weight norm",
            "Gradient đi từ loss qua decoder bằng quy tắc dây chuyền. Đến RVQ thì argmin không có đạo hàm, nên dùng bộ ước lượng truyền thẳng: lúc xuôi dùng z mũ, lúc ngược coi như z mũ bằng z, gradient được chép nguyên về encoder, "
            "cộng thêm số hạng đỏ từ commitment kéo z về các từ mã. Với weight norm, gradient theo hướng v chỉ giữ thành phần vuông góc với chính w, còn độ lớn g học riêng, nên bước cập nhật không bị phóng to khi trọng số lớn.")
eq(s, 10, y=0.95, h=1.05)
eq(s, 11, y=2.05, h=1.05)
text(s, 0.6, 3.25, 12.0, 2.6, ["argmin có đạo hàm 0 hầu khắp nơi → STE: xuôi dùng ẑ, ngược coi ẑ ≡ z",
                             "Số hạng đỏ: mỗi tầng kéo z về từ mã của nó, N_z = B·T·D",
                             "Weight norm: hướng v_c chỉ nhận gradient vuông góc với w_c; độ lớn g_c học riêng",
                             "Qua LSTM: lan truyền ngược theo thời gian trên 50 khung của đoạn"], size=17, bullet=True)
takeaway(s, "STE nối gradient qua phép lượng tử – không có nó encoder không học được")

s = content("Bước 5 – Adam: mỗi tham số một bước cỡ η, bất kể độ lớn gradient",
            "Adam giữ trung bình trượt của gradient m và của bình phương gradient v, hiệu chỉnh độ lệch ở các bước đầu, rồi chia m cho căn v. "
            "Kết quả là mỗi tham số dịch một bước cỡ eta, dù gradient của nó lớn hay nhỏ. Nhóm dùng eta 3 nhân 10 mũ trừ 4, beta 1 bằng 0,5, beta 2 bằng 0,9, là giá trị của EnCodec. "
            "Beta 1 nhỏ nghĩa là động lượng ngắn, vốn hợp với huấn luyện đối kháng.")
eq(s, 12, h=1.2)
text(s, 0.6, 2.45, 12.0, 3.5, ["η = 3·10⁻⁴, β₁ = 0,5, β₂ = 0,9 (EnCodec), ε = 10⁻⁸",
                             "m_t/(1−β₁ᵗ): bù việc m, v khởi tạo bằng 0",
                             "Cập nhật θ (encoder) và φ (decoder) – sổ mã KHÔNG qua Adam",
                             "C16: 0,15 s/bước, 2,3 GB; C32: 0,23 s, 3,9 GB; C64: 1,17 s, 7,4 GB (RTX 4060)"], size=18, bullet=True)
takeaway(s, "Adam chuẩn hóa bước theo từng tham số → không cần chỉnh tốc độ học từng lớp")

divider(4, "Lượng tử hóa vector dư (RVQ)", "Nguyên lý – xây dựng sổ mã – chọn số tầng, kích thước sổ mã, chiều vector",
        "Phần 4: nguyên lý VQ và RVQ, cách xây dựng và huấn luyện sổ mã, sai số lượng tử ảnh hưởng đầu ra thế nào, và căn cứ chọn tham số.")

s = content("VQ thay cả vector bằng từ mã gần nhất – chỉ gửi chỉ số",
            "Lượng tử hóa vector nhóm D mẫu thành một vector, so với K từ mã và chỉ gửi chỉ số của từ mã gần nhất, tốn log2 K bit. "
            "Mỗi từ mã sở hữu một vùng gọi là ô Voronoi: mọi điểm trong ô được thay bằng từ mã đó. "
            "Hai điều kiện tối ưu: điểm thuộc từ mã gần nhất, và từ mã nằm ở trọng tâm ô của nó. Hình bên phải là kết quả em chạy với 8 từ mã.")
picture(s, FIG / "vq_voronoi_2d.png", 7.4, 0.95, 5.3, 4.9)
text(s, 0.5, 1.1, 6.7, 4.6, [
    "Mã hóa: k* = argmin ‖z − e_k‖²",
    "Giải mã: tra bảng ẑ = e_k*",
    "Tốc độ: R = log₂K / D  bit/mẫu",
    "Ô Voronoi V_k: vùng gần e_k nhất",
    "Tối ưu khi: gán láng giềng gần nhất + từ mã ở trọng tâm ô",
], size=19, bullet=True)
takeaway(s, "VQ khai thác tương quan giữa các mẫu – PCM thì không", w=6.7)

s = content("k-means: lặp 'gán cụm → dời về trọng tâm' đến khi hội tụ",
            "Thuật toán Lloyd hay k-means học codebook. Hình (a) khởi tạo bằng k-means++: chọn điểm xa nhau. "
            "(b) gán mỗi điểm cho từ mã gần nhất, tạo các ô Voronoi. (c) dời từ mã về trọng tâm cụm, mũi tên là bước dịch chuyển. "
            "(d) sau vài vòng hội tụ, MSE giảm ở mỗi bước. Trong codec neural, cập nhật EMA chính là phiên bản trực tuyến của bước (c).")
picture(s, RES / "viz_kmeans_steps.png", 0.3, 1.0, 12.7, 4.7)
takeaway(s, "MSE không bao giờ tăng qua mỗi vòng → hội tụ về cực tiểu cục bộ (khởi tạo tốt rất quan trọng)")

s = content("VQ một tầng không khả thi ở bitrate cao: cần 2¹⁶⁰ từ mã",
            "Vấn đề của VQ một tầng: muốn 8 kbps ở 50 khung mỗi giây thì mỗi khung cần 160 bit, tức codebook 2 mũ 160 từ mã, không thể lưu hay tìm kiếm. "
            "RVQ giải quyết bằng cách chia thành M tầng nhỏ: 16 tầng, mỗi tầng 1024 từ mã cũng cho 160 bit nhưng chỉ cần lưu 16 nghìn từ mã.")
for k, (big, lab, col) in enumerate([("2¹⁶⁰ ≈ 10⁴⁸", "từ mã – VQ một tầng\n(8 kbps, 160 bit/khung)", RGBColor(0x99, 0x99, 0x99)),
                                     ("16 × 1024", "từ mã – RVQ 16 tầng\n(cùng 160 bit/khung)", RED)]):
    x = 0.9 + k * 6.2
    text(s, x, 1.5, 5.4, 1.2, [big], size=48, bold=True, color=col, align=PP_ALIGN.CENTER)
    text(s, x, 2.9, 5.4, 1.0, lab.split("\n"), size=18, color=DARK, align=PP_ALIGN.CENTER)
text(s, 0.9, 4.2, 11.6, 1.2, ["Số phép so sánh mỗi khung: VQ = 2ᴮ   →   RVQ = M·K  (tăng tuyến tính thay vì hàm mũ)"], size=19, align=PP_ALIGN.CENTER)
takeaway(s, "RVQ: tổng bit = M·log₂K, chi phí = M·K  →  tách 'độ chính xác' khỏi 'kích thước codebook'")

s = content("RVQ: mỗi tầng lượng tử phần dư mà tầng trước để lại",
            "Sơ đồ RVQ: tầng 1 lượng tử vector z, được q1. Phần còn thiếu r1 = z trừ q1 đưa sang tầng 2, cứ thế đến tầng M. "
            "Bên phát chỉ gửi M chỉ số. Bên thu tra M codebook và cộng lại. Vì là tổng, bỏ bớt các tầng cuối vẫn giải mã được, chỉ kém chính xác hơn: đó là tính co giãn bitrate.")
picture(s, OUTF / "fig_rvq_block.png", 0.6, 0.95, 12.0, 4.85)
takeaway(s, "Sai số tổng = phần dư tầng cuối r_M  →  thêm tầng là thêm độ chính xác")

s = content("RVQ 3 tầng trên dữ liệu 2D: phần dư co lại sau mỗi tầng",
            "Đây là RVQ 3 tầng, mỗi tầng chỉ 4 từ mã. (a) tầng 1 bắt cấu trúc thô: 4 cụm lớn. (b) phần dư sau tầng 1 tụ quanh gốc, tầng 2 lượng tử tiếp. "
            "(c) phần dư sau tầng 2 còn nhỏ hơn. (d) sau 3 tầng chỉ với 6 bit, điểm tái tạo đã phủ khá sát dữ liệu, MSE giảm từ 0,53 xuống 0,066.")
picture(s, FIG / "rvq_2d_stages.png", 0.3, 1.0, 12.7, 4.6)
takeaway(s, "MSE: 0,53 → 0,18 → 0,066  (mỗi tầng chỉ 4 từ mã = 2 bit)")

s = content("RVQ trong codec: thay latent bằng tổng n_q từ mã, gửi chỉ số",
            "Mỗi vector latent 128 chiều được lượng tử từng tầng: tầng m tìm từ mã gần phần dư nhất, trừ nó đi, phần còn lại sang tầng sau. Latent lượng tử là tổng các từ mã đã chọn. "
            "Bên phát chỉ gửi chỉ số k_m, mỗi chỉ số 10 bit vì K bằng 1024. 50 vector mỗi giây nhân 10 bit là 500 bit mỗi giây cho mỗi tầng, nên 16 tầng là 8 kbps. "
            "Đây chính là RVQ ở các slide trước, chỉ khác là áp lên latent thay vì dạng sóng.")
eq(s, 7, h=1.1)
table(s, 0.6, 2.4, 6.6, [["n_q", "1", "2", "4", "8", "16"], ["kbps", "0,5", "1", "2", "4", "8"], ["bit/mẫu", "0,031", "0,063", "0,125", "0,25", "0,5"]],
      [1.4, 1.0, 1.0, 1.0, 1.0, 1.2], size=15, h_row=0.5)
text(s, 7.6, 2.4, 5.3, 3.5, ["Bên phát: chỉ gửi k_1 … k_{n_q}", "Bên thu: tra sổ mã, cộng dồn → ẑ", "So với PCM 16 bit: 256 kbps → 0,5–8 kbps"], size=17, bullet=True)
takeaway(s, "Mỗi tầng 500 bit/s – bitrate chọn lúc suy luận bằng số tầng n_q")

s = content("Straight-Through: xuôi dùng ẑ, ngược sao chép gradient",
            "Phép chọn từ mã gần nhất là argmin, đạo hàm bằng 0 hầu khắp nơi nên encoder không học được. "
            "STE viết ẑ_STE = z + sg(ẑ − z): lượt xuôi ra đúng ẑ, lượt ngược đạo hàm bằng 1 nên gradient đi thẳng về encoder. "
            "Codebook không nhận gradient này nên cần thêm loss codebook hoặc EMA, và commitment loss giữ encoder bám codebook.")
picture(s, OUTF / "fig_ste.png", 0.5, 1.0, 7.4, 3.6)
text(s, 8.1, 1.1, 4.8, 4.5, [
    "ẑ_STE = z + sg(ẑ − z)",
    "Commitment: β‖r − sg(q)‖², β = 0,25",
    "Codebook: ‖sg(r) − q‖²  hoặc EMA",
], size=17, bullet=True)
takeaway(s, "Không có STE, encoder không nhận được gradient nào qua khối RVQ")

s = content("Bước 6 – Sổ mã EMA: từ mã = trung bình trượt các phần dư được gán",
            "Sổ mã không học bằng gradient. Sau mỗi lô, từ mã k của mỗi tầng cập nhật số đếm N và tổng m của các phần dư được gán cho nó bằng trung bình trượt với gamma 0,99, rồi từ mã bằng tổng chia số đếm, có làm trơn Laplace. "
            "Đây chính là bước cập nhật trọng tâm của k-means nhưng làm dần dần qua các lô. Từ mã nào có số đếm dưới 2, tức gần như không còn ai chọn, bị coi là chết và được thay bằng một phần dư ngẫu nhiên trong lô.")
eq(s, 13, h=0.95)
text(s, 0.6, 2.2, 12.0, 3.6, ["n_k: số phần dư của lô gán cho từ mã k;  B_k: tập các phần dư đó",
                             "γ = 0,99: nhớ khoảng 100 lô gần nhất;  Ñ_k: số đếm làm trơn Laplace",
                             "= bước cập nhật trọng tâm của k-means, làm dần qua từng lô",
                             "Mã chết (N_k < 2) → thay bằng phần dư ngẫu nhiên → chống sụp đổ sổ mã"], size=18, bullet=True)
takeaway(s, "Sổ mã bám theo latent mà không cần gradient; mã chết được hồi sinh tự động")

s = content("EMA + thay từ mã chết: codebook tự dời về dữ liệu",
            "Mô phỏng 2D: 4 từ mã khởi tạo xấu ở một góc. Mỗi bước, EMA cập nhật từ mã bằng trung bình trượt của các điểm được gán, giống bước trọng tâm của k-means nhưng làm từng batch. "
            "Đồ thị phải: lúc đầu chỉ EMA thì hai từ mã bị kẹt ở góc, không được gán điểm nào, méo đứng yên khoảng 5,7. Ở khoảng bước 29, cơ chế thay từ mã chết đưa chúng tới một điểm dữ liệu ngẫu nhiên, đánh dấu ngôi sao, và méo giảm mạnh xuống dưới 1, đủ 4 từ mã được dùng.")
picture(s, RES / "viz_ema_update.png", 0.3, 1.0, 12.7, 4.6)
takeaway(s, "Chỉ EMA: 2 từ mã kẹt, méo đứng yên; thay mã chết → méo giảm từ 5,7 xuống < 1")

s = content("Codebook sụp đổ là vấn đề thật: DAC đo entropy từng tầng",
            "Hình từ bài báo DAC: entropy của chỉ số từng codebook; 10 bit nghĩa là dùng đều cả 1024 từ mã. EnCodec, đường xanh lá, giảm dần ở các tầng sâu, tức nhiều từ mã bị bỏ phí. "
            "DAC dùng mã chiều thấp và chuẩn hóa L2 nên giữ gần 10 bit ở mọi tầng. Bên phải là kết quả em đo trên RVQ dạng sóng: tầng 1 chỉ dùng hiệu quả khoảng 31 trên 256 từ mã vì phần lớn khung là im lặng; các tầng sau phần dư giống nhiễu nên dùng đều hơn, tới 118 trên 256.")
picture(s, PAP / "dac_fig1.png", 0.4, 1.0, 5.6, 4.3)
picture(s, RES / "viz_codebook_usage.png", 6.2, 1.2, 6.8, 3.9)
source(s, "Kumar et al., “High-Fidelity Audio Compression with Improved RVQGAN” (DAC), NeurIPS 2023 (arXiv:2306.06546), Fig. 1 (hình trái)", y=5.4)
takeaway(s, "Perplexity 2^H cho biết số từ mã dùng hiệu quả: đo được 31,5 / 57,8 / 118 trên 256 (tầng 1/4/8)")

s = content("Quantizer dropout: một mô hình cho mọi bitrate",
            "Mỗi mẫu trong batch chọn ngẫu nhiên số tầng nq từ 1 đến 8; hình trái: ô đỏ là tầng được dùng. Tầng 1 luôn được huấn luyện, tầng 8 chỉ khoảng 1 phần 8 thời gian, "
            "nên mạng dồn thông tin quan trọng vào các tầng đầu. Hình phải từ bài DAC: không dropout thì bitrate thấp rất tệ; xác suất 0,5 cân bằng tốt nhất.")
picture(s, RES / "viz_quantizer_dropout.png", 0.4, 1.0, 6.6, 4.4)
picture(s, PAP / "dac_fig2.png", 7.3, 1.0, 5.5, 4.4)
source(s, "Kumar et al., DAC (arXiv:2306.06546), Fig. 2 (hình phải)", y=5.45)
takeaway(s, "Cắt bớt tầng lúc dùng = giảm bitrate mà không cần huấn luyện lại")

s = content("Bước 7 – Quantizer dropout bằng công thức: tầng m được học bao nhiêu lần",
            "Mỗi lô bốc ngẫu nhiên số tầng n_q trong tập 1, 2, 4, 8, 16 và chỉ dùng chừng ấy tầng. Vì vậy tầng 1 được học ở mọi lô, tầng 2 ở bốn phần năm số lô, tầng 9 đến 16 chỉ ở một phần năm. "
            "Hệ quả: các tầng đầu phải tự mang nhiều thông tin nhất, và khi suy luận có thể cắt ở bất kỳ n_q nào mà không cần huấn luyện lại. Một mô hình phục vụ từ 0,5 đến 8 kbps.")
eq(s, 14, h=0.6)
table(s, 0.6, 1.9, 7.6, [["Tầng m", "1", "2", "3–4", "5–8", "9–16"], ["Tỉ lệ lô được học", "5/5", "4/5", "3/5", "2/5", "1/5"]],
      [2.6, 1.0, 1.0, 1.0, 1.0, 1.0], size=15, h_row=0.5)
text(s, 0.6, 3.1, 12.0, 2.6, ["Tầng đầu học nhiều nhất → mang phần thô, tầng sau tinh chỉnh",
                             "Suy luận: chọn n_q tùy băng thông, cùng một bộ trọng số",
                             "Bước 8 (đánh giá): đo ở mọi n_q = 0 … 16; n_q = 0 = bỏ lượng tử → trần của riêng mạng"], size=18, bullet=True)
takeaway(s, "Bitrate co giãn 0,5–8 kbps mà chỉ cần huấn luyện một lần")

s = content("Sai số RVQ đi vào decoder như nhiễu đầu vào",
            "Sai số của RVQ là phần dư cuối r_M. Decoder nhận z mũ bằng z trừ r_M. Khai triển bậc một: lỗi đầu ra bằng lỗi của autoencoder cộng Jacobian của decoder nhân r_M. "
            "Nghĩa là decoder có thể khuếch đại hoặc bỏ qua sai số tùy hướng. Quan trọng: decoder được huấn luyện trên z mũ, nên học dự đoán âm thanh trung bình ứng với mỗi ô lượng tử; "
            "ở bitrate thấp điều này làm âm bị mượt, đục, nên các codec lớn thêm GAN.")
picture(s, OUTF / "fig_error_prop.png", 0.5, 0.95, 7.6, 4.6)
text(s, 8.3, 1.1, 4.6, 4.6, [
    "Hướng của r_M quan trọng: J_G khuếch đại hướng 'nhạy'",
    "Một khung lỗi lan ra 320 mẫu → méo theo khung",
    "Decoder học G(ẑ) ≈ E[x | ẑ] → tự bù lỗi nhưng làm mượt",
    "1/SNR_ra ≈ 1/SNR_AE + 1/SNR_q",
], size=16, bullet=True)
takeaway(s, "Huấn luyện decoder trên ẑ (STE + dropout) giúp chịu lỗi; GAN chống làm mượt")

s = content("Thí nghiệm codec thu nhỏ: lỗi AE và lỗi lượng tử cộng năng lượng",
            "Em dựng một codec neural thu nhỏ: khung 64 mẫu, latent 16 chiều, RVQ 8 tầng, mỗi tầng 2 kbps. Trần autoencoder là 16,3 dB. "
            "Đường chấm đỏ là dự đoán từ công thức 1/SNR ra = 1/SNR AE + 1/SNR q: sai lệch không quá 0,03 dB. "
            "Đầu ra bão hòa dưới trần: ở 8 tầng SQNR trong không gian ẩn 18,6 dB nhưng đầu ra chỉ 12,4 dB.")
picture(s, RES / "dec_snr_vs_nq.png", 0.4, 0.95, 7.4, 4.9)
text(s, 8.0, 1.1, 4.9, 4.6, ["1/SNR_ra ≈ 1/SNR_AE + 1/SNR_q", "Dự đoán lệch ≤ 0,03 dB, |ρ| ≤ 0,012",
                              "Decoder chuyên 1 tầng: +0,11 dB ở 1 tầng, −1,03 dB ở 8 tầng"], size=16, bullet=True)
takeaway(s, "Thêm tầng khi SNR_q đã vượt trần autoencoder là lãng phí bit")

s = content("Decoder khuếch đại sai số ≈ 6 dB, theo hướng của Jacobian",
            "Năng lượng lỗi đầu ra gấp khoảng 4 lần, tức 6,1 dB, năng lượng sai số r, gần như không đổi theo số tầng. Công thức vết của ma trận độ nhạy J mũ T J dự đoán 6,13 dB, khớp. "
            "Decoder nhạy theo hướng mạnh nhất gấp 9 lần hướng yếu nhất, nhưng sai số RVQ trải đều mọi hướng vì RVQ không biết decoder. "
            "Bên phải: thay sai số RVQ bằng nhiễu Gauss cùng công suất thì ở 1 tầng đầu ra kém thêm 0,8 đến 1,1 dB, từ 4 tầng thì như nhau.")
picture(s, RES / "dec_sensitivity.png", 0.3, 1.0, 7.3, 3.4)
picture(s, RES / "dec_noise_type.png", 7.7, 1.0, 5.3, 3.6)
text(s, 0.5, 4.5, 12.3, 1.3, ["D_q,ra ≈ E[rᵀ JᵀJ r] = tr(M̄ Σ_r)   (ma trận độ nhạy – Gardner & Rao 1995)"], size=17, bold=True, align=PP_ALIGN.CENTER)
takeaway(s, "Ở bitrate thấp sai số RVQ không phải nhiễu Gauss → huấn luyện bằng nhiễu thay thế là chưa đúng")

s = content("Decoder MMSE làm mượt: đầu ra yếu đi và mất tần số cao",
            "Decoder tối ưu MSE dự đoán trung bình có điều kiện, nên theo nguyên lý trực giao, năng lượng đầu ra hụt đúng bằng năng lượng lỗi: tỉ số 1 trừ 1 trên SNR. "
            "Đo được: hụt 2,1 dB ở 1 tầng, 0,35 dB ở 8 tầng, cùng xu hướng dự đoán. Phổ bên phải: phần mất chủ yếu ở 3 đến 5 kHz, thấp hơn gốc 15 đến 18 dB, đó là âm đục. "
            "Lý thuyết méo–cảm nhận: decoder cho âm chân thực tốn đúng gấp đôi MSE, khoảng 3 dB, đó là lý do các codec dùng GAN.")
picture(s, RES / "dec_energy.png", 0.3, 1.0, 6.3, 4.3)
picture(s, RES / "dec_psd.png", 6.7, 1.0, 6.3, 4.3)
takeaway(s, "E‖x̂‖²/E‖x‖² = 1 − 1/SNR;  âm chân thực tốn 2× MSE (≈ 3 dB) – Blau & Michaeli, Yan et al.")

s = content("Chọn từ mã theo sai số đầu ra (analysis-by-synthesis) tốt hơn",
            "RVQ chọn từ mã gần nhất trong không gian ẩn, nhưng cái cần là sai số ở đầu ra. Giống CELP, em thử từng từ mã qua decoder và chọn cái cho đầu ra tốt nhất. "
            "Kết quả: SQNR ẩn giảm tới 7 dB nhưng SNR đầu ra tăng 1 đến 1,6 dB ở 1 đến 3 tầng. Cái giá là chạy decoder 256 lần mỗi tầng.")
picture(s, RES / "dec_abs.png", 0.4, 1.0, 12.5, 4.7)
takeaway(s, "SNR ra +1,05 → +1,6 dB ở bitrate thấp; tiêu chí 'gần nhất trong latent' ≠ chất lượng đầu ra")

s = content("RVQ trên giọng nói: thêm tầng → méo giảm, nhưng lợi ích giảm dần",
            "Thí nghiệm: LibriSpeech, chia theo người nói, 32 người huấn luyện, 8 người kiểm thử. RVQ trực tiếp trên dạng sóng, khung 8 mẫu, 256 từ mã mỗi tầng. "
            "SNR tăng từ 13,4 lên 34,8 dB, ViSQOL từ 2,9 lên 4,7. Nhưng tầng 2 thêm 5,8 dB còn tầng 8 chỉ thêm 1,2 dB.")
picture(s, OUTF / "fig_rd_curve.png", 0.4, 1.0, 6.5, 4.6)
table(s, 7.2, 1.2, 5.6, [
    ["Số tầng", "kbps", "SNR (dB)", "ViSQOL"],
    ["1", "16", "13,4", "2,91"],
    ["2", "32", "19,2", "3,50"],
    ["4", "64", "26,9", "4,14"],
    ["8", "128", "34,8", "4,72"],
], [1.3, 1.2, 1.6, 1.5], size=16, h_row=0.55)
takeaway(s, "Entropy chỉ số ≈ 72% bitrate danh định → mã hóa entropy tiết kiệm thêm ~28%")

s = content("SQNR phụ thuộc số bit thế nào? PCM so với VQ/RVQ",
            "Câu hỏi: với PCM, mỗi bit thêm 6 dB. Với VQ/RVQ thì sao? Đại lượng tương đương là R = M log2 K / D bit trên mỗi mẫu. "
            "Đường đen là PCM, khớp lý thuyết. Cùng 1 bit/mẫu, VQ D=8 hơn PCM khoảng 27 dB nhờ khai thác tương quan. "
            "Nhưng mỗi tầng RVQ cho ít hơn 6 dB và giảm dần, nên ở 8 bit/mẫu PCM gần đuổi kịp. Kết luận: RVQ mạnh nhất ở bitrate thấp, đúng vùng codec neural dùng.")
picture(s, OUTF / "fig_sqnr_bits.png", 0.3, 0.95, 7.2, 5.0)
picture(s, OUTF / "fig_rvq_stage_gain.png", 7.6, 1.0, 5.3, 3.3)
text(s, 7.7, 4.35, 5.2, 1.5, ["SQNR ≈ 6,02·R + G_VQ + C", "R = M·log₂K / D (bit/mẫu)"], size=16, bold=True)
takeaway(s, "1 bit/mẫu: PCM −13,9 dB vs VQ 13,7 dB;  mỗi tầng RVQ: 5,96 → 1,15 dB")

B5 = {(int(r["C"]), int(r["n_q"])): r for r in _csv("snqr_v5b.csv")}   # C32_v5b, 200 câu test-clean
_H5 = [B5[(32, q)]["entropy_bits"] for q in range(1, 17)]
s = content("Căn cứ chọn K, D và n_q cho codec của nhóm",
            "Tổng hợp căn cứ chọn tham số. Ba tham số bị ràng buộc bởi ngân sách bitrate: số khung mỗi giây nhân số tầng nhân log2 K. "
            "K bằng 1024 cho 10 bit mỗi tầng; một tầng lớn tốt hơn nhiều tầng nhỏ cùng số bit nhưng chi phí tìm kiếm tăng theo hàm mũ, nên chọn K lớn nhất còn tìm được bằng một phép nhân ma trận, rồi tăng bitrate bằng số tầng. "
            f"Ở mô hình tốt nhất C32_v5b, entropy chỉ số mỗi tầng {f1(min(_H5))} đến {f1(max(_H5))} bit trên 10, tức sổ mã được dùng gần hết. "
            f"D bằng 128: nếu các chiều độc lập thì mỗi tầng chỉ được khoảng 0,47 dB, nhưng tầng đầu đã cho SQNR latent {f1(B5[(32, 1)]['sqnr_z'])} dB, vì latent có số chiều nội tại thấp. "
            f"n_q: độ lợi mỗi tầng giảm dần; ở 16 tầng SNR {f2(B5[(32, 16)]['snr'])} dB chỉ còn cách trần autoencoder {f2(B5[(32, 0)]['snr'])} dB, nên thêm tầng nữa gần như không có ích.")
picture(s, EQ / "eqc7.png", 0.5, 0.95, 12.3, 0.75)
table(s, 0.5, 1.85, 12.3, [
    ["Tham số", "Giá trị", "Căn cứ"],
    ["Bước encoder S", "320", "50 khung/s → mỗi tầng chỉ tốn 50·log₂K bit/s"],
    ["Sổ mã K", "1024", f"VQ 1 tầng 10 bit: 16,1 dB vs RVQ 5×K=4: 11,1 dB nhưng đắt 51×; C32_v5b dùng {f1(min(_H5))}–{f1(max(_H5))} bit/10"],
    ["Chiều vector D", "128", f"Không chặn trần AE; latent ít chiều nội tại → tầng 1 cho SQNR latent {f1(B5[(32, 1)]['sqnr_z'])} dB (lý tưởng 0,47 dB)"],
    ["Số tầng n_q", "1, 2, 4, 8, 16", f"0,5–8 kbps; SQNR latent {f1(B5[(32, 1)]['sqnr_z'])} → {f1(B5[(32, 8)]['sqnr_z'])} → {f1(B5[(32, 16)]['sqnr_z'])} dB; SNR 16 tầng {f2(B5[(32, 16)]['snr'])} / trần {f2(B5[(32, 0)]['snr'])} dB"],
], [2.3, 1.7, 8.3], size=14, h_row=0.62)
takeaway(s, "Thêm tầng chỉ có ích khi SNR lượng tử còn thấp hơn trần autoencoder")


divider(5, "Thực nghiệm và kết quả", "RVQ cổ điển → codec thu nhỏ → codec tích chập trên GPU",
        "Phần 5: kết quả tự chạy, đi từ đơn giản tới đầy đủ.")

s = content("RVQ trên giọng nói thật: năng lượng phần dư giảm qua từng tầng",
            "Đây là kết quả em chạy RVQ trên một câu nói thật. Hàng trên là tín hiệu gốc, các hàng dưới là phần dư sau tầng 1, 2, 4, cùng thang biên độ nên thấy rõ phần dư nhỏ dần. "
            "Bên phải là phổ: ngay sau tầng 1, phần dư đã trải gần đều trên mọi tần số, giống nhiễu trắng, chỉ tập trung ở đoạn có tiếng nói. Năng lượng giảm từ âm 15 xuống âm 30 dB sau 4 tầng. Phần dư không còn cấu trúc nên các tầng sau khó khai thác, giải thích vì sao lợi ích mỗi tầng giảm dần.")
picture(s, RES / "viz_rvq_speech.png", 0.9, 0.92, 11.4, 4.95)
takeaway(s, "Phần dư: −15,4 → −21,4 → −29,8 dB, phổ phẳng như nhiễu trắng → tầng sau khó khai thác")

s = content("Nghe/nhìn: phổ tái tạo với 1, 2, 4, 8 tầng",
            "Phổ của câu tái tạo với 1, 2, 4, 8 tầng. Một tầng: nhiễu lượng tử phủ khắp dải tần, nhất là vùng cao. Càng nhiều tầng, vùng nhiễu càng mờ, cấu trúc hài âm hiện rõ. "
            "File nghe thử nằm trong thư mục results/audio.")
picture(s, RES / "viz_rvq_reconstruction_spec.png", 0.3, 1.1, 12.7, 4.4)
takeaway(s, "Tầng thêm vào chủ yếu 'làm sạch' nhiễu lượng tử ở vùng năng lượng thấp")

s = content("Codec thu nhỏ, bước 0–2: chuẩn hóa, khởi tạo, lan truyền xuôi",
            "Bước 0: cắt khung 64 mẫu, chia cho một hệ số RMS chung để loss ban đầu cỡ 1. "
            "Bước 1: trọng số khởi tạo He, phương sai 2 chia số đầu vào để tín hiệu không tắt dần qua lớp; sổ mã khởi tạo bằng k-means trên latent của encoder chưa học. "
            "Bước 2: encoder ra z, RVQ chọn từ mã gần nhất từng tầng bằng một phép nhân ma trận. Hình phải: latent (xám) và từ mã tầng 1 (đỏ) chiếu lên 2 thành phần chính, ngay sau khởi tạo và cuối huấn luyện.")
picture(s, EQ / "eq1.png", 0.4, 0.95, 7.4, 0.65)
picture(s, EQ / "eq2.png", 0.4, 1.7, 7.4, 0.7)
text(s, 8.0, 0.95, 5.0, 1.6, ["Khung 64 mẫu → z ∈ ℝ¹⁶ → RVQ 8 × 256",
                             "Sổ mã khởi tạo bằng k-means trên latent của encoder chưa học",
                             "Bỏ ‖r‖²: tìm từ mã = 1 phép nhân ma trận"], size=14, bullet=True)
picture(s, RES / "train_latent_codebook.png", 0.4, 2.55, 12.5, 3.3)
takeaway(s, "Khởi tạo tốt = sổ mã nằm sẵn trong đám mây latent ở iteration 0")

r0 = TLOG[0]
s = content("Codec thu nhỏ, bước 3–4: số đo thật của loss và gradient qua STE",
            "Loss gồm sai số tái tạo và commitment với beta 0,25. Lan truyền ngược dùng quy tắc dây chuyền: delta ở đầu ra là 2 chia BL nhân sai số, "
            "qua mỗi lớp nhân với W chuyển vị và đạo hàm LeakyReLU. Tại RVQ, argmin có đạo hàm bằng 0 nên STE chép nguyên gradient từ z mũ về z, cộng thêm số hạng commitment kéo z về từ mã. "
            "Bảng là số thật của iteration đầu tiên: chuẩn phần dư giảm qua từng tầng, và chúng em kiểm tra bằng số rằng gradient theo z đúng bằng gradient theo z mũ.")
picture(s, EQ / "eq3.png", 0.5, 0.95, 7.4, 0.85)
picture(s, EQ / "eq4.png", 0.5, 1.9, 7.4, 0.75)
picture(s, EQ / "eq5.png", 0.5, 2.75, 7.4, 0.6)
text(s, 0.5, 3.55, 7.4, 1.9, [f"Iteration 1: L_rec = {f2(r0['L_rec'])}, L_cmt = {f2(r0['L_commit'])}",
                              f"‖∇L‖ encoder = {f1(r0['gnorm_E'])}, decoder = {f1(r0['gnorm_G'])}",
                              "Kiểm tra STE bằng số: ∂L/∂z và ∂L/∂ẑ lệch tương đối < 10⁻⁶"], size=16, bullet=True)
rows = [["Tầng m", "Từ mã k_m", "‖r_m‖"]] + [[str(int(r["stage"])), "–" if r["code"] != r["code"] else str(int(r["code"])), f2(r["residual_norm"])] for r in TONE]
table(s, 8.3, 0.95, 4.4, rows, [1.3, 1.6, 1.5], size=12, h_row=0.42)
takeaway(s, "argmin không khả vi → STE: xuôi dùng ẑ, ngược coi như ẑ = z")

s = content("Codec thu nhỏ, bước 5–7: sổ mã sụp đổ rồi được hồi sinh",
            "Bước 5: Adam giữ trung bình trượt của gradient và bình phương gradient, chia cho căn bậc hai nên mỗi trọng số dịch cỡ eta bất kể gradient lớn hay nhỏ. "
            "Bước 6: mỗi từ mã là trung bình trượt của các phần dư được gán cho nó; từ mã gần như không ai chọn thì được gán lại bằng một phần dư ngẫu nhiên. "
            "Hình trái là perplexity, số từ mã dùng hiệu quả, của các tầng; hình phải là số từ mã được hồi sinh mỗi epoch. Điểm đáng chú ý: trong epoch đầu tầng 1 bị sụp đổ, chỉ khoảng 10 từ mã được dùng. Khoảng iteration 300, số đếm EMA của các từ mã bị bỏ rơi giảm dưới ngưỡng, 168 từ mã được hồi sinh và perplexity tầng 1 nhảy lên khoảng 160. Bước 7: mỗi khung bốc ngẫu nhiên số tầng từ 1 đến 8.")
picture(s, EQ / "eq6.png", 0.5, 0.95, 8.0, 0.8)
picture(s, EQ / "eq7.png", 0.5, 1.8, 8.0, 0.6)
text(s, 8.7, 0.95, 4.3, 1.6, ["η = 10⁻³, β₁ = 0,9, β₂ = 0,999", "γ = 0,99; hồi sinh khi N_k < 0,05", "n_q ~ U{1..8} cho từng khung"], size=15, bullet=True)
picture(s, RES / "train_codebook.png", 0.6, 2.55, 12.0, 3.3)
takeaway(s, "Tầng 1 sụp đổ ở epoch đầu (~10 từ mã) → hồi sinh mã chết kéo lên ~160")

e0, eN = TEP[0], TEP[-1]
s = content("Codec thu nhỏ: loss giảm, SNR test tăng ở mọi bitrate",
            f"Hình trái: loss tái tạo theo từng lô và trung bình trượt, cùng commitment và chuẩn gradient. Hình phải: SNR trên người nói chưa gặp sau mỗi epoch. "
            f"Epoch 0 là ngay sau khởi tạo k-means. Sau {int(eN['epoch'])} epoch, 8 tầng đạt {f1(eN['snr_nq8'])} dB, 1 tầng đạt {f1(eN['snr_nq1'])} dB; "
            f"đường đứt là trần khi bỏ lượng tử, {f1(eN['snr_noquant'])} dB. Nhờ quantizer dropout, một mô hình phục vụ mọi số tầng.")
picture(s, RES / "train_loss.png", 0.3, 0.95, 7.2, 4.8)
picture(s, RES / "train_snr_epochs.png", 7.5, 1.1, 5.6, 4.3)
takeaway(s, f"SNR test 8 tầng (16 kbps): {f1(e0['snr_nq8'])} dB sau khởi tạo → {f1(eN['snr_nq8'])} dB sau {int(eN['epoch'])} epoch")

s = content("Codec thu nhỏ: dạng sóng tái tạo qua các iteration",
            "Cùng một đoạn thoại 0,2 giây của người nói chưa gặp: xám là gốc, đỏ là tái tạo với đủ 8 tầng. "
            "Ở iteration 0 mạng chưa học nên đầu ra là nhiễu lớn, SNR âm. Sau 20 iteration đã có hình dạng chung nhưng còn nhiều nhiễu tần số cao; sau 200 iteration nhiễu cao tần gần hết. Cuối huấn luyện bám tốt phần lớn đoạn, sai số còn lại tập trung ở đoạn 30 đến 55 mili giây, nơi tín hiệu có thành phần tần số thấp lớn. SNR của đoạn ghi ở góc phải.")
picture(s, RES / "train_waveforms.png", 1.2, 0.95, 10.8, 5.0)
takeaway(s, "Nhiễu → hình dạng chung → bám sát; sai số còn lại nằm ở thành phần tần số thấp")

s = content("Codec tích chập ban đầu: mel giảm rồi đi ngang, L1 dạng sóng không giảm",
            "Bây giờ đến codec tích chập, huấn luyện trên GPU với cấu hình ban đầu theo EnCodec: lambda t bằng 0,1, có mel, không GAN. Ba thành phần loss của ba cỡ mô hình. Mel loss giảm nhanh trong 5 nghìn bước đầu rồi đi ngang, nghĩa là mạng đã học được đường bao phổ. "
            "Nhưng L1 trên dạng sóng đứng yên quanh 0,08 suốt 20 nghìn bước: đầu ra không tiến gần dạng sóng gốc. Với lambda t bằng 0,1, số hạng này chưa tới 1 phần trăm tổng loss nên gần như không có tác dụng. "
            "Commitment tăng dần về cuối, latent đang trôi nhanh hơn sổ mã kịp theo.")
picture(s, OUTF / "fig_codec_loss.png", 0.4, 1.0, 12.5, 4.6)
takeaway(s, "Mạng học được đường bao phổ (mel) nhưng không học dạng sóng (L1 đứng yên ≈ 0,08)")

s = content("Codec tích chập ban đầu: RVQ chính xác, nhưng encoder–decoder là nút thắt",
            f"Trái: SQNR trong không gian ẩn tăng đều theo số tầng, ví dụ C32 từ {f1(SN[(32, 1)]['sqnr_z'])} lên {f1(SN[(32, 16)]['sqnr_z'])} dB: RVQ làm đúng việc. "
            f"Giữa: entropy chỉ số, sổ mã không sụp đổ hoàn toàn. Phải: ViSQOL. Kể cả khi bỏ hẳn lượng tử, ViSQOL chỉ {f2(VQ['C32_0'])} đến {f2(VQ['C64_0'])}, "
            f"thấp hơn cả câu gốc cộng nhiễu trắng 10 dB ({f2(VQ['noise10dB'])}). SNR dạng sóng âm, khoảng trừ 2,5 dB. Vì trần của mạng đã thấp, thêm tầng RVQ không cải thiện gì.")
picture(s, OUTF / "fig_codec_nq.png", 0.4, 1.0, 12.5, 4.6)
takeaway(s, f"n_q = 0 (không lượng tử): ViSQOL {f2(VQ['C32_0'])}–{f2(VQ['C64_0'])} < nhiễu 10 dB ({f2(VQ['noise10dB'])}) → lỗi ở encoder–decoder, không ở RVQ")

s = content("Chẩn đoán: số hạng mel bất biến với pha, không còn gì ràng buộc dạng sóng",
            "Tổng hợp nguyên nhân. Phổ mel không chứa pha, nên mọi tín hiệu cùng phổ mel đều có cùng loss. EnCodec dùng lambda t bằng 0,1 vì đã có bộ phân biệt và feature matching ép đầu ra nghe tự nhiên. "
            "Nhóm bỏ GAN mà giữ nguyên trọng số, nên gần như không còn gì ràng buộc dạng sóng. Thêm vào đó là huấn luyện ngắn, 10 đến 20 nghìn bước trên 4 nghìn rưỡi câu, và LSTM học trên đoạn 1 giây nhưng phải chạy trên cả câu dài. "
            "Các slide sau kiểm chứng giả thuyết này: trước hết bằng một ví dụ giải tích và thí nghiệm nhỏ trên CPU, sau đó bằng thí nghiệm bỏ từng thành phần trên GPU.")
table(s, 0.6, 1.05, 12.1, [["Triệu chứng", "Số đo", "Giải thích"],
                           ["Năng lượng đúng, dạng sóng sai", "RMS ra ≈ RMS vào; tương quan ≈ 0", "Mel chỉ so độ lớn phổ, bỏ qua pha"],
                           ["L_time không giảm", "≈ 0,08 từ bước 200 → 20 000", "λ_t = 0,1 → < 1 % tổng loss"],
                           ["Thêm tầng không đổi chất lượng", "SQNR latent 35–53 dB", "Lỗi mạng ≫ lỗi lượng tử"],
                           ["L_cmt tăng về cuối", "0,03 → 0,5–1,3", "Encoder chưa hội tụ"]],
      [3.6, 4.0, 4.5], size=14, h_row=0.6)
takeaway(s, "Giả thuyết được kiểm chứng bằng thí nghiệm bỏ từng thành phần (CPU: dev-clean; GPU: test-clean)", y=5.0)

# Slide bổ sung ở slides/parts/*.py chạy theo thứ tự tên, dùng chung các hàm ở trên.
for part in sorted((ROOT / "slides" / "parts").glob("*.py")):
    exec(part.read_text(encoding="utf-8"))

divider(6, "Đóng góp và kết luận", "Những gì nhóm đã làm, kết quả chính và hướng phát triển",
        "Phần 6: các đóng góp, kết luận và hướng phát triển của đề tài.")

with open(ROOT / "results" / "eval_codec_mean.csv", encoding="utf-8") as f:
    ECM = {(r["method"], int(r["n_q"])): float(r["mean_visqol"]) for r in csv.DictReader(f)}
with open(ROOT / "results" / "eval_baselines_mean.csv", encoding="utf-8") as f:
    EBM = {(r["method"], int(float(r["kbps"]))): float(r["mean_visqol"]) for r in csv.DictReader(f)}
RD = _csv("rvq_rate_distortion.csv")

s = content("Đóng góp của đề tài",
            "Đề tài không nhằm vượt SoundStream hay EnCodec, mà nhằm cài đặt đúng và giải thích được từng khối của một codec RVQ. Bảy đóng góp đi theo thứ tự của báo cáo. "
            "Một: mô tả hệ thống đến từng tensor, có bảng số tham số sinh từ mã nguồn. Hai: quy trình học viết thành 8 bước có đủ công thức. "
            "Ba: RVQ từ nguyên lý tới cài đặt có kiểm thử, phân tích SQNR theo số bit và bộ tiêu chí chọn K, D, n_q. Bốn: mô hình sai số RVQ lan qua decoder, kiểm chứng bằng số đo. "
            "Năm: quan sát huấn luyện đầu–cuối ở mức từng iteration. Sáu: codec tích chập trên GPU, chẩn đoán được lỗi và sửa bằng huấn luyện hai giai đoạn. "
            "Bảy: toàn bộ mã nguồn và số liệu tái lập được; mọi con số trong bài đều sinh từ script của nhóm.")
table(s, 0.6, 1.05, 12.1, [
    ["", "Đóng góp", "Bằng chứng", "Chương"],
    ["1", "Mô tả hệ thống encoder – RVQ – decoder đến từng tensor", "Bảng tham số 3,9 / 14,9 / 57,5 triệu, sinh từ mã nguồn", "2"],
    ["2", "Quy trình học viết thành 8 bước có công thức", "L1, mel, STE, Adam, EMA, quantizer dropout", "3"],
    ["3", "RVQ: nguyên lý → cài đặt → tiêu chí chọn K, D, n_q", "1 bit/mẫu: VQ hơn PCM ≈ 27 dB; mỗi tầng RVQ < 6 dB", "4"],
    ["4", "Mô hình + số đo sai số RVQ lan qua decoder", "7/8 dự đoán khớp; decoder khuếch đại ≈ 6,1 dB", "4, 5"],
    ["5", "Quan sát huấn luyện đầu–cuối từng iteration", f"{f1(TEP[-1]['snr_nq8'])} dB ở 16 kbps; sổ mã sụp đổ rồi hồi sinh", "3, 5"],
    ["6", "Codec tích chập trên GPU: chẩn đoán và sửa lỗi", f"Lỗi do mel; hai giai đoạn: SNR {f1(B5[(32, 1)]['snr'])} → {f1(B5[(32, 16)]['snr'])} dB (0,5 → 8 kbps)", "5"],
    ["7", "Mã nguồn và số liệu tái lập được", "Mỗi hình, bảng sinh từ một CSV trong kho", "–"],
], [0.5, 5.3, 5.3, 1.0], size=13, h_row=0.56)
takeaway(s, "Mục tiêu: cài đặt đúng + giải thích được, không nhằm vượt SoundStream/EnCodec", y=5.75)

s = content("Kết luận: RVQ làm đúng việc; chất lượng bị chặn bởi trần autoencoder",
            f"Tóm lại bốn kết quả chính. Một: RVQ cổ điển trên dạng sóng đúng lý thuyết, SNR tăng từ {f1(RD[0]['snr_db'])} lên {f1(RD[-1]['snr_db'])} dB khi đi từ 1 lên 8 tầng, nhưng độ lợi mỗi tầng giảm dần. "
            "Hai: sai số RVQ đi qua decoder đúng như mô hình: hai nguồn lỗi cộng năng lượng, decoder khuếch đại sai số khoảng 6 dB. "
            "Ba: với codec tích chập, nhóm tìm ra nguyên nhân mạng không học dạng sóng là số hạng mel bất biến với pha, và sửa bằng huấn luyện hai giai đoạn chỉ với L1. "
            f"Bốn: mô hình tốt nhất C32_v5b đạt SNR {f1(B5[(32, 1)]['snr'])}, {f1(B5[(32, 4)]['snr'])} và {f1(B5[(32, 16)]['snr'])} dB ở 0,5, 2 và 8 kbps trên 200 câu test-clean, chỉ cách trần autoencoder 0,2 dB ở 16 tầng. "
            f"Giới hạn lớn nhất là chất lượng cảm nhận: ViSQOL ở 8 kbps chỉ {f2(ECM[('C32_v5b', 16)])}, thấp hơn RVQ dạng sóng ở 16 kbps ({f2(EBM[('RVQ', 16)])}).")
text(s, 0.6, 1.2, 12.1, 4.4, [
    f"RVQ cổ điển: SNR {f1(RD[0]['snr_db'])} → {f1(RD[-1]['snr_db'])} dB (1 → 8 tầng); độ lợi mỗi tầng giảm 5,8 → 1,2 dB",
    "Sai số RVQ qua decoder: 1/SNR_ra ≈ 1/SNR_AE + 1/SNR_q; decoder khuếch đại ≈ 6,1 dB",
    "Codec tích chập: lỗi do mel bất biến với pha → sửa bằng huấn luyện hai giai đoạn chỉ L1",
    f"C32_v5b: SNR {f1(B5[(32, 1)]['snr'])} / {f1(B5[(32, 4)]['snr'])} / {f1(B5[(32, 16)]['snr'])} dB ở 0,5 / 2 / 8 kbps; trần autoencoder {f1(B5[(32, 0)]['snr'])} dB",
    f"Hạn chế: ViSQOL 8 kbps {f2(ECM[('C32_v5b', 16)])} < RVQ dạng sóng 16 kbps {f2(EBM[('RVQ', 16)])}; âm nghẹt, mất cao tần"],
     size=22, bullet=True)
takeaway(s, "Muốn tăng chất lượng phải nâng trần encoder–decoder, không phải thêm tầng RVQ", y=5.75)

s = content("Hạn chế và hướng phát triển",
            "Mỗi hạn chế đi kèm một hướng xử lý cụ thể. Chất lượng cảm nhận thấp vì decoder tối ưu sai số bình phương nên làm mượt, mất cao tần: hướng xử lý là thêm discriminator và feature matching như EnCodec, và khi decoder đã bám pha nhờ giai đoạn L1 thì có thể bật lại mel với trọng số nhỏ. "
            "Huấn luyện dài với tốc độ học cố định bị sụp: cần lịch giảm tốc độ học và giữ checkpoint tốt nhất theo tập kiểm định. "
            "Sổ mã của codec thu nhỏ còn dùng chưa hết: có thể dùng mã chuẩn hóa L2 chiều thấp kiểu DAC hoặc FSQ. "
            "Chỉ số chưa được mã hóa entropy, và RVQ chọn từ mã gần nhất trong latent chứ không phải tốt nhất ở đầu ra; trên codec thu nhỏ, chọn theo sai số đầu ra đã cho thêm 0,35 đến 1,6 dB.")
table(s, 0.6, 1.05, 12.1, [
    ["Hạn chế", "Hướng phát triển"],
    ["ViSQOL ≈ 2,2: decoder MSE làm mượt, mất cao tần", "Discriminator đa thang + feature matching; bật lại mel trọng số nhỏ"],
    ["Tốc độ học cố định: C32_v5 sụp ở 100k bước", "Lịch giảm tốc độ học (cosine), giữ checkpoint tốt nhất"],
    ["Sổ mã codec thu nhỏ chỉ dùng ≈ 50/256 từ mã", "Mã chuẩn hóa L2 chiều thấp (DAC) hoặc FSQ"],
    ["Chưa mã hóa entropy chuỗi chỉ số", "Huffman hoặc mô hình ngôn ngữ nhỏ trên chỉ số"],
    ["Chọn từ mã gần nhất trong latent", "Chọn theo sai số đầu ra: +0,35–1,6 dB (codec thu nhỏ)"],
], [5.6, 6.5], size=15, h_row=0.62)
takeaway(s, "Bước tiếp theo quan trọng nhất: thêm thành phần cảm nhận (GAN) trên nền huấn luyện hai giai đoạn", y=5.4)

s = prs.slides.add_slide(L_TITLE)
s.shapes.title.text = "XIN CẢM ƠN!"
_runs(s.shapes.title.text_frame, 48, WHITE, True)
text(s, 1.1, 4.6, 11.1, 1.0, ["Hỏi – đáp"], size=24, color=WHITE)
notes(s, "Em xin cảm ơn thầy cô và các bạn đã lắng nghe. Nhóm em xin sẵn sàng trả lời câu hỏi.")

prs.save(OUT)
print("saved", OUT, len(prs.slides), "slides")
