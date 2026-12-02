"""Dựng slide báo cáo tiến độ trên template HUST (python-pptx), kèm ghi chú thuyết trình cho từng slide.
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


# ======================= MỞ ĐẦU =======================
s = prs.slides.add_slide(L_TITLE)
s.shapes.title.text = "MÃ HÓA ÂM THANH BẰNG MẠNG NEURAL\nSỬ DỤNG LƯỢNG TỬ HÓA VECTOR DƯ (RVQ)"
_runs(s.shapes.title.text_frame, 34, WHITE, True)
text(s, 1.1, 4.6, 11.1, 2.0, ["Báo cáo tiến độ – Bài tập lớn",
                              "Học phần: [Tên học phần]   |   GVHD: [Họ tên giảng viên]",
                              "Sinh viên: [Họ tên – MSSV]   |   Hà Nội, 02/12/2026"], size=19, color=WHITE)
notes(s, "Chào thầy/cô và các bạn. Nhóm em trình bày tiến độ đề tài mã hóa âm thanh bằng mạng neural dùng lượng tử hóa vector dư, viết tắt RVQ. "
         "Hôm nay em tập trung vào phần lý thuyết và kết quả kiểm chứng ban đầu trên MATLAB; phần huấn luyện codec neural sẽ hoàn thành tuần sau.")

s = content("Nội dung trình bày",
            "Bài trình bày gồm năm phần. Phần 1 nêu bài toán. Phần 2 là nền tảng lượng tử hóa vector và RVQ. "
            "Phần 3 đi vào từng khối của codec neural và giải thích tín hiệu biến đổi thế nào qua mỗi khối. "
            "Phần 4 là các kỹ thuật để huấn luyện được RVQ trong mạng neural. Phần 5 là kết quả đã chạy trên MATLAB và kế hoạch.")
items = [("1", "Bài toán", "Nén giọng nói 0,5–4 kbps"),
         ("2", "Lượng tử hóa vector & RVQ", "Voronoi, k-means, phần dư"),
         ("3", "Codec neural: từng khối", "Encoder – RVQ – Decoder"),
         ("4", "Huấn luyện RVQ", "STE, EMA, quantizer dropout"),
         ("5", "Kết quả & kế hoạch", "SQNR theo số bit, tiến độ")]
for k, (num, t1, t2) in enumerate(items):
    y = 1.15 + k * 1.0
    circ = s.shapes.add_shape(MSO_SHAPE.OVAL, Inches(1.0), Inches(y), Inches(0.7), Inches(0.7))
    circ.fill.solid(); circ.fill.fore_color.rgb = RED; circ.line.fill.background()
    circ.text_frame.text = num; _runs(circ.text_frame, 22, WHITE, True)
    circ.text_frame.paragraphs[0].alignment = PP_ALIGN.CENTER
    text(s, 2.0, y - 0.02, 5.5, 0.45, [t1], size=22, bold=True)
    text(s, 2.0, y + 0.38, 5.5, 0.4, [t2], size=15, color=GRAY)

divider(1, "Bài toán", "Vì sao cần codec neural ở bitrate rất thấp?",
        "Phần 1: bài toán và động cơ.")

s = content("Giọng nói 16 kHz cần 256 kbps – mục tiêu: 0,5–4 kbps",
            "PCM 16 bit ở 16 kHz cần 256 kilobit mỗi giây. Các codec truyền thống như Opus chỉ hoạt động tốt từ khoảng 6 kbps trở lên. "
            "Codec neural như SoundStream đạt chất lượng tốt ở 3 kbps. Mục tiêu đề tài là dải 0,5 đến 4 kbps, tức nén 64 đến 512 lần. "
            "Ngoài nén, chỉ số RVQ còn là 'token' cho các mô hình ngôn ngữ âm thanh như AudioLM, VALL-E.")
bars = [("PCM 16 bit", 256), ("ADPCM G.726", 32), ("Opus (tối thiểu)", 6), ("SoundStream", 3), ("Đề tài: 8 tầng", 4), ("Đề tài: 1 tầng", 0.5)]
import math
for k, (lab, kb) in enumerate(bars):
    y = 1.2 + k * 0.72
    wbar = 0.6 + 7.4 * math.log10(kb * 2) / math.log10(512)
    text(s, 0.4, y, 2.9, 0.5, [lab], size=16, align=PP_ALIGN.RIGHT, bold=lab.startswith("Đề tài"))
    b = s.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(3.45), Inches(y + 0.05), Inches(wbar), Inches(0.45))
    b.fill.solid(); b.fill.fore_color.rgb = RED if lab.startswith("Đề tài") else RGBColor(0xB8, 0xB8, 0xB8); b.line.fill.background()
    text(s, 3.55 + wbar, y, 1.6, 0.5, [f"{kb:g} kbps"], size=16, bold=True)
text(s, 3.45, 5.55, 8.0, 0.35, ["thang log"], size=11, color=GRAY)
takeaway(s, "Nén 64–512 lần so với PCM mà vẫn nghe rõ lời → cần học biểu diễn + lượng tử hóa vector")

# ======================= PHẦN 2 =======================
divider(2, "Lượng tử hóa vector & RVQ", "Từ PCM đến lượng tử hóa vector dư",
        "Phần 2: nền tảng lượng tử hóa vector.")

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
takeaway(s, "VQ khai thác tương quan giữa các mẫu – điều PCM (từng mẫu riêng lẻ) không làm được", w=6.7)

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

# ======================= PHẦN 3 =======================
divider(3, "Codec neural: từng khối hoạt động thế nào", "Encoder → RVQ → Decoder",
        "Phần 3: đi vào bên trong codec neural.")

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

s = content("Encoder: một khung 20 ms (320 mẫu) → một vector 64 chiều",
            "Theo dõi một khung 20 mi-li-giây qua encoder: 320 mẫu, 1 kênh. Mỗi tích chập stride giảm thời gian: chia 2, chia 4, chia 5, chia 8, còn 1 bước thời gian; số kênh tăng lên 512. "
            "Cuối cùng chiếu xuống 64 chiều. Như vậy trước khi lượng tử, 320 số đã được nén thành 64 số. Bước này quyết định trần chất lượng của codec.")
picture(s, OUTF / "fig_downsample.png", 1.2, 0.95, 10.8, 4.85)
takeaway(s, "16 000 mẫu/s → 50 vector/s;  320 số → 64 số trước khi lượng tử")

s = content("RVQ trên giọng nói thật: năng lượng phần dư giảm qua từng tầng",
            "Đây là kết quả em chạy RVQ trên một câu nói thật. Hàng trên là tín hiệu gốc, các hàng dưới là phần dư sau tầng 1, 2, 4, cùng thang biên độ nên thấy rõ phần dư nhỏ dần. "
            "Bên phải là phổ: ngay sau tầng 1, phần dư đã trải gần đều trên mọi tần số, giống nhiễu trắng, chỉ tập trung ở đoạn có tiếng nói. Năng lượng giảm từ âm 15 xuống âm 30 dB sau 4 tầng. Phần dư không còn cấu trúc nên các tầng sau khó khai thác, giải thích vì sao lợi ích mỗi tầng giảm dần.")
picture(s, RES / "viz_rvq_speech.png", 0.9, 0.92, 11.4, 4.95)
takeaway(s, "Phần dư: −15,4 → −21,4 → −29,8 dB, phổ phẳng như nhiễu trắng → tầng sau khó khai thác")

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

# ======================= PHẦN 4 =======================
divider(4, "Huấn luyện RVQ trong mạng neural", "Làm sao lan truyền ngược qua argmin? Làm sao giữ codebook 'sống'?",
        "Phần 4: các kỹ thuật huấn luyện.")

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

s = content("Hàm mất mát và cách đánh giá",
            "Hàm mất mát gồm: L1 trên dạng sóng, STFT đa độ phân giải để giữ đúng phổ, mel để gần với cảm nhận tai người, và commitment. "
            "GAN là hướng mở rộng. Đánh giá bằng SNR, ViSQOL cho chất lượng cảm nhận, và entropy, perplexity cho tình trạng codebook.")
text(s, 0.5, 1.05, 12.3, 0.8, ["L = λ_t·L1(x, x̂) + λ_f·MR-STFT + λ_m·Mel + β·commitment"], size=20, bold=True, align=PP_ALIGN.CENTER)
table(s, 0.8, 2.0, 10.2, [
    ["Chỉ số", "Đo cái gì", "Dùng để"],
    ["SNR, segSNR", "Độ khớp dạng sóng", "So với PCM, baseline"],
    ["ViSQOL (MOS-LQO)", "Chất lượng cảm nhận (1–5)", "Chọn mô hình, dừng huấn luyện"],
    ["Entropy chỉ số", "Bit thực sự cần nếu mã hóa entropy", "Bitrate thực tế"],
    ["Perplexity 2^H", "Số từ mã được dùng hiệu quả", "Phát hiện sụp đổ codebook"],
], [2.6, 4.0, 3.6], size=15, h_row=0.55)
takeaway(s, "Codec tối ưu phổ/mel chứ không bám pha → ViSQOL quan trọng hơn SNR ở bitrate thấp")

# ---------- Quy trình huấn luyện từng bước (số liệu đọc từ results/train_*.csv) ----------
import csv
EQ = ROOT / "slides" / "eqs"
def _csv(name):
    with open(ROOT / "results" / name, encoding="utf-8") as f:
        return [{k: float(v) for k, v in r.items()} for r in csv.DictReader(f)]
TLOG, TEP, TONE = _csv("train_log.csv"), _csv("train_epoch_snr.csv"), _csv("train_onestep.csv")
f1 = lambda v: f"{v:.1f}".replace(".", ",")
f2 = lambda v: f"{v:.2f}".replace(".", ",")

s = content("Một iteration huấn luyện = 8 bước",
            "Đây là toàn bộ vòng lặp huấn luyện, số trong vòng tròn là thứ tự bước. Nét liền là lan truyền xuôi: lô khung đi qua encoder, RVQ, decoder rồi tính loss. "
            "Nét đứt đỏ là lan truyền ngược: gradient đi từ loss về decoder, nhảy qua argmin nhờ STE, về encoder, rồi Adam cập nhật trọng số. "
            "Nét chấm xanh là sổ mã: nó không học bằng gradient mà bằng trung bình trượt EMA của các phần dư được gán. Quantizer dropout chọn số tầng cho từng khung.")
picture(s, OUTF / "fig_train_loop.png", 0.4, 0.95, 12.5, 4.9)
takeaway(s, "Hai cơ chế học song song: gradient (Adam) cho encoder/decoder, EMA cho sổ mã")

s = content("Bước 0–2: chuẩn hóa, khởi tạo, lan truyền xuôi",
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
s = content("Bước 3–4: hàm mất mát và lan truyền ngược qua STE",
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

s = content("Bước 5–7: Adam, sổ mã EMA, quantizer dropout",
            "Bước 5: Adam giữ trung bình trượt của gradient và bình phương gradient, chia cho căn bậc hai nên mỗi trọng số dịch cỡ eta bất kể gradient lớn hay nhỏ. "
            "Bước 6: mỗi từ mã là trung bình trượt của các phần dư được gán cho nó; từ mã gần như không ai chọn thì được gán lại bằng một phần dư ngẫu nhiên. "
            "Hình trái là perplexity, số từ mã dùng hiệu quả, của các tầng; hình phải là số từ mã được hồi sinh mỗi epoch. Điểm đáng chú ý: trong epoch đầu tầng 1 bị sụp đổ, chỉ khoảng 10 từ mã được dùng. Khoảng iteration 300, số đếm EMA của các từ mã bị bỏ rơi giảm dưới ngưỡng, 168 từ mã được hồi sinh và perplexity tầng 1 nhảy lên khoảng 160. Bước 7: mỗi khung bốc ngẫu nhiên số tầng từ 1 đến 8.")
picture(s, EQ / "eq6.png", 0.5, 0.95, 8.0, 0.8)
picture(s, EQ / "eq7.png", 0.5, 1.8, 8.0, 0.6)
text(s, 8.7, 0.95, 4.3, 1.6, ["η = 10⁻³, β₁ = 0,9, β₂ = 0,999", "γ = 0,99; hồi sinh khi N_k < 0,05", "n_q ~ U{1..8} cho từng khung"], size=15, bullet=True)
picture(s, RES / "train_codebook.png", 0.6, 2.55, 12.0, 3.3)
takeaway(s, "Tầng 1 sụp đổ ở epoch đầu (~10 từ mã) → hồi sinh mã chết kéo lên ~160")

e0, eN = TEP[0], TEP[-1]
s = content("Kết quả: loss giảm, SNR test tăng ở mọi bitrate",
            f"Hình trái: loss tái tạo theo từng lô và trung bình trượt, cùng commitment và chuẩn gradient. Hình phải: SNR trên người nói chưa gặp sau mỗi epoch. "
            f"Epoch 0 là ngay sau khởi tạo k-means. Sau {int(eN['epoch'])} epoch, 8 tầng đạt {f1(eN['snr_nq8'])} dB, 1 tầng đạt {f1(eN['snr_nq1'])} dB; "
            f"đường đứt là trần khi bỏ lượng tử, {f1(eN['snr_noquant'])} dB. Nhờ quantizer dropout, một mô hình phục vụ mọi số tầng.")
picture(s, RES / "train_loss.png", 0.3, 0.95, 7.2, 4.8)
picture(s, RES / "train_snr_epochs.png", 7.5, 1.1, 5.6, 4.3)
takeaway(s, f"SNR test 8 tầng (16 kbps): {f1(e0['snr_nq8'])} dB sau khởi tạo → {f1(eN['snr_nq8'])} dB sau {int(eN['epoch'])} epoch")

s = content("Nhìn bằng mắt: dạng sóng tái tạo qua các iteration",
            "Cùng một đoạn thoại 0,2 giây của người nói chưa gặp: xám là gốc, đỏ là tái tạo với đủ 8 tầng. "
            "Ở iteration 0 mạng chưa học nên đầu ra là nhiễu lớn, SNR âm. Sau 20 iteration đã có hình dạng chung nhưng còn nhiều nhiễu tần số cao; sau 200 iteration nhiễu cao tần gần hết. Cuối huấn luyện bám tốt phần lớn đoạn, sai số còn lại tập trung ở đoạn 30 đến 55 mili giây, nơi tín hiệu có thành phần tần số thấp lớn. SNR của đoạn ghi ở góc phải.")
picture(s, RES / "train_waveforms.png", 1.2, 0.95, 10.8, 5.0)
takeaway(s, "Nhiễu → hình dạng chung → bám sát; sai số còn lại nằm ở thành phần tần số thấp")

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

# ======================= PHẦN 5 =======================
divider(5, "Kết quả bước đầu & kế hoạch", "RVQ cổ điển trên LibriSpeech, cài đặt bằng MATLAB",
        "Phần 5: kết quả em đã chạy và kế hoạch tiếp theo.")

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

s = content("Nghe/nhìn: phổ tái tạo với 1, 2, 4, 8 tầng",
            "Phổ của câu tái tạo với 1, 2, 4, 8 tầng. Một tầng: nhiễu lượng tử phủ khắp dải tần, nhất là vùng cao. Càng nhiều tầng, vùng nhiễu càng mờ, cấu trúc hài âm hiện rõ. "
            "File nghe thử nằm trong thư mục results/audio.")
picture(s, RES / "viz_rvq_reconstruction_spec.png", 0.3, 1.1, 12.7, 4.4)
takeaway(s, "Tầng thêm vào chủ yếu 'làm sạch' nhiễu lượng tử ở vùng năng lượng thấp")

s = content("SQNR phụ thuộc số bit thế nào? PCM so với VQ/RVQ",
            "Câu hỏi: với PCM, mỗi bit thêm 6 dB. Với VQ/RVQ thì sao? Đại lượng tương đương là R = M log2 K / D bit trên mỗi mẫu. "
            "Đường đen là PCM, khớp lý thuyết. Cùng 1 bit/mẫu, VQ D=8 hơn PCM khoảng 27 dB nhờ khai thác tương quan. "
            "Nhưng mỗi tầng RVQ cho ít hơn 6 dB và giảm dần, nên ở 8 bit/mẫu PCM gần đuổi kịp. Kết luận: RVQ mạnh nhất ở bitrate thấp, đúng vùng codec neural dùng.")
picture(s, OUTF / "fig_sqnr_bits.png", 0.3, 0.95, 7.2, 5.0)
picture(s, OUTF / "fig_rvq_stage_gain.png", 7.6, 1.0, 5.3, 3.3)
text(s, 7.7, 4.35, 5.2, 1.5, ["SQNR ≈ 6,02·R + G_VQ + C", "R = M·log₂K / D (bit/mẫu)"], size=16, bold=True)
takeaway(s, "1 bit/mẫu: PCM −13,9 dB vs VQ 13,7 dB;  mỗi tầng RVQ: 5,96 → 1,15 dB")

# Phần của từng thành viên: mỗi file slides/parts/*.py chạy theo thứ tự tên, dùng chung các hàm ở trên.
for part in sorted((ROOT / "slides" / "parts").glob("*.py")):
    exec(part.read_text(encoding="utf-8"))

s = content("Đóng góp của đề tài",
            "Tóm tắt đóng góp. Đã xong: hệ thống hóa lý thuyết, cài RVQ cổ điển trên MATLAB và kiểm chứng, và phân tích SQNR theo số bit, phần này các bài báo codec không trình bày. "
            "Đang làm: codec neural RVQ hoàn chỉnh trên MATLAB, vì MathWorks chưa có ví dụ chính thức. Sẽ làm: đánh giá ViSQOL, sức khỏe codebook và ablation để chọn thông số.")
table(s, 0.6, 1.05, 12.1, [
    ["", "Đóng góp", "Bằng chứng", "Trạng thái"],
    ["1", "Hệ thống hóa PCM → VQ → RVQ → codec neural", "Chương 2 báo cáo, 25 nguồn", "Xong"],
    ["2", "RVQ cổ điển trên MATLAB + kiểm chứng lý thuyết", "SNR 13,4 → 34,8 dB; unit test 3/3", "Xong"],
    ["3", "Phân tích SQNR theo số bit (VQ/RVQ vs PCM)", "VQ lợi ≈ 27 dB; tầng RVQ < 6 dB", "Xong"],
    ["4", "Codec neural RVQ hoàn chỉnh trên MATLAB (0,5–4 kbps)", "Encoder/decoder + RVQ huấn luyện được", "Đang làm"],
    ["5", "Đánh giá ViSQOL, perplexity, ablation thông số", "Bảng ablation D, β, dropout", "Tuần sau"],
], [0.5, 5.4, 4.2, 2.0], size=14, h_row=0.65)
takeaway(s, "Mục tiêu: cài đặt đúng + giải thích được, không nhằm vượt SoundStream/EnCodec", y=5.5)

s = content("Kế hoạch đến 09/12",
            "Kế hoạch: tuần này cài encoder, decoder và lớp RVQ huấn luyện được, chạy autoencoder không lượng tử để lấy mốc trần chất lượng. "
            "Sau đó huấn luyện trên máy chủ GPU RTX 4060, đánh giá và làm ablation, nếu còn thời gian thì thử GAN.")
table(s, 0.6, 1.05, 12.0, [
    ["Thời gian", "Công việc", "Phụ trách", "Trạng thái"],
    ["02/12", "Lý thuyết + RVQ cổ điển + phân tích SQNR", "A", "Xong"],
    ["02/12", "Huấn luyện đầu–cuối codec thu nhỏ, log từng bước", "A", "Xong"],
    ["03–06/12", "Codec tích chập đầy đủ, huấn luyện GPU", "B", "Đang làm"],
    ["03–06/12", "Bộ đánh giá ViSQOL/entropy, baseline, ablation", "C", "Đang làm"],
    ["06–07/12", "Đánh giá codec đầy đủ, so sánh baseline", "B, C", "Kế hoạch"],
    ["07–08/12", "Thử GAN (tùy chọn), hoàn thiện báo cáo & slide", "A, B, C", "Kế hoạch"],
    ["09/12", "Nộp báo cáo cuối", "", ""],
], [1.7, 6.6, 1.7, 2.0], size=15, h_row=0.55)

s = prs.slides.add_slide(L_TITLE)
s.shapes.title.text = "XIN CẢM ƠN!"
_runs(s.shapes.title.text_frame, 48, WHITE, True)
text(s, 1.1, 4.6, 11.1, 1.0, ["Hỏi – đáp"], size=24, color=WHITE)
notes(s, "Em xin cảm ơn thầy/cô và các bạn đã lắng nghe. Em sẵn sàng trả lời câu hỏi.")

prs.save(OUT)
print("saved", OUT, len(prs.slides), "slides")
