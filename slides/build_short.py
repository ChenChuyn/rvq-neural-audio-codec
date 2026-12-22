"""Dựng 9 slide tóm tắt kết quả RVQ theo template HUST, kèm ghi chú tiếng Việt.

Chạy từ bất kỳ thư mục nào: python <gốc repo>/slides/build_short.py.
Hình đọc từ paper/figures/*.png; thiếu hình chỉ cảnh báo, vẫn xuất được deck.
Các hàm trình bày được sao chép và điều chỉnh từ slides/build_slides.py.
"""

import csv
from pathlib import Path

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.util import Inches, Pt

ROOT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / "hust_powerpoint_template_part01.pptx"
OUT = ROOT / "slides" / "RVQ_tom_tat.pptx"
FIG = ROOT / "paper" / "figures"
RED = RGBColor(0xC8, 0x10, 0x2E)
DARK = RGBColor(0x26, 0x26, 0x26)
GRAY = RGBColor(0x6E, 0x6E, 0x6E)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
LIGHT = RGBColor(0xFB, 0xEE, 0xF0)


def _runs(tf, size, color=DARK, bold=None):
    for paragraph in tf.paragraphs:
        for run in paragraph.runs:
            run.font.name = "Arial"
            run.font.size = Pt(size)
            run.font.color.rgb = color
            if bold is not None:
                run.font.bold = bold


def text(slide, x, y, w, h, lines, size=18, color=DARK, bold=False,
         align=PP_ALIGN.LEFT, bullet=False, anchor=None):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    if anchor is not None:
        tf.vertical_anchor = anchor
    for i, line in enumerate(lines):
        paragraph = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        level, value = line if isinstance(line, tuple) else (0, line)
        prefix = ("▪ " if level == 0 else "– ") if bullet else ""
        paragraph.text = prefix + value
        paragraph.alignment = align
        paragraph.space_after = Pt(8)
        for run in paragraph.runs:
            run.font.name = "Arial"
            run.font.size = Pt(size - 2 * level)
            run.font.color.rgb = color
            run.font.bold = bold
    return tb


def picture(slide, path, x, y, w, h):
    if not path.is_file():
        print(f"CẢNH BÁO: thiếu PNG {path}; bỏ qua hình trên slide này.")
        return None
    pic = slide.shapes.add_picture(str(path), Inches(x), Inches(y))
    ratio = min(Inches(w) / pic.width, Inches(h) / pic.height)
    pic.width, pic.height = int(pic.width * ratio), int(pic.height * ratio)
    pic.left = Inches(x) + (Inches(w) - pic.width) // 2
    pic.top = Inches(y) + (Inches(h) - pic.height) // 2
    return pic


def table(slide, x, y, w, rows, col_w, size=14, h_row=0.50):
    tbl = slide.shapes.add_table(
        len(rows), len(rows[0]), Inches(x), Inches(y), Inches(w),
        Inches(h_row * len(rows)),
    ).table
    for j, width in enumerate(col_w):
        tbl.columns[j].width = Inches(width)
    for i, row in enumerate(rows):
        for j, value in enumerate(row):
            cell = tbl.cell(i, j)
            cell.text = str(value)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            cell.margin_left = Inches(0.06)
            cell.margin_right = Inches(0.06)
            _runs(cell.text_frame, size, WHITE if i == 0 else DARK, i == 0)
            cell.fill.solid()
            cell.fill.fore_color.rgb = (
                RED if i == 0 else RGBColor(0xF6, 0xF6, 0xF6) if i % 2 else WHITE
            )
    return tbl


def takeaway(slide, value, y=6.20, x=0.5, w=12.3):
    box = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(0.58),
    )
    box.fill.solid()
    box.fill.fore_color.rgb = LIGHT
    box.line.color.rgb = RED
    box.line.width = Pt(1)
    bar = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(x), Inches(y), Inches(0.09), Inches(0.58),
    )
    bar.fill.solid()
    bar.fill.fore_color.rgb = RED
    bar.line.fill.background()
    tf = box.text_frame
    tf.margin_left = Inches(0.25)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    tf.word_wrap = True
    tf.text = value
    _runs(tf, 16, DARK, True)


def notes(slide, value):
    slide.notes_slide.notes_text_frame.text = value


def content(prs, title, note):
    slide = prs.slides.add_slide(prs.slide_layouts[4])
    slide.shapes.title.text = title
    _runs(slide.shapes.title.text_frame, 26, RED, True)
    for placeholder in list(slide.placeholders):
        if placeholder.placeholder_format.idx != 0:
            placeholder._element.getparent().remove(placeholder._element)
    number = text(slide, 12.2, 7.05, 0.8, 0.3, [str(len(prs.slides))],
                  size=11, color=WHITE, align=PP_ALIGN.RIGHT)
    number.text_frame.margin_top = 0
    number.text_frame.margin_bottom = 0
    number.text_frame.paragraphs[0].space_after = Pt(0)
    notes(slide, note)
    return slide


def csv_rows(name):
    with (ROOT / "results" / name).open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def vn(value, digits=1):
    return f"{float(value):.{digits}f}".replace(".", ",")


def main():
    prs = Presentation(TEMPLATE)
    # Bỏ slide mẫu, giữ nguyên master và layout HUST: 13 tiêu đề, 4 nội dung.
    slide_ids = prs.slides._sldIdLst
    for slide_id in list(slide_ids):
        prs.part.drop_rel(slide_id.rId)
        slide_ids.remove(slide_id)

    codec_eval = {
        int(row["n_q"]): row for row in csv_rows("eval_codec_mean.csv")
        if row["method"] == "C32_v5b"
    }
    codec_snr = {int(row["n_q"]): row for row in csv_rows("snqr_v5b.csv")}
    pcm_1 = next(row for row in csv_rows("sqnr_pcm.csv") if float(row["R"]) == 1)
    vq_1 = next(row for row in csv_rows("sqnr_vq_D8.csv") if float(row["R"]) == 1)
    rvq_1 = next(row for row in csv_rows("sqnr_rvq_D8_K256.csv") if float(row["R"]) == 1)
    sqnr_gains = [float(row["sqnr"]) - float(pcm_1["sqnr"]) for row in (vq_1, rvq_1)]
    if abs(sqnr_gains[0] - sqnr_gains[1]) > 0.05:
        raise ValueError("Chênh lệch SQNR VQ/PCM và RVQ/PCM không khớp ở 1 bit/mẫu.")
    ae_snr = vn(codec_snr[0]["snr"], 2)
    rvq_snr = vn(codec_snr[16]["snr"], 2)
    entropy_rows = [row for nq, row in codec_snr.items() if nq > 0]
    entropy = sum(float(row["entropy_bits"]) for row in entropy_rows) / len(entropy_rows)
    ablation = csv_rows("ablation.csv")
    ablation_end = {
        (row["param"], float(row["value"])): row
        for row in ablation if int(row["n_q"]) == 8
    }
    comparison = csv_rows("vq_vs_rvq.csv")
    comparison_10 = next(row for row in comparison if float(row["bits"]) == 10)
    for nq in (1, 4, 16):
        if float(codec_eval[nq]["kbps"]) != 0.5 * nq:
            raise ValueError(f"Bitrate C32_v5b không khớp n_q={nq} trong CSV.")

    slide = prs.slides.add_slide(prs.slide_layouts[13])
    slide.shapes.title.text = (
        "MÃ HÓA ÂM THANH BẰNG MẠNG NEURAL\n"
        "SỬ DỤNG LƯỢNG TỬ HÓA VECTOR DƯ (RVQ)"
    )
    _runs(slide.shapes.title.text_frame, 34, WHITE, True)
    text(slide, 1.1, 4.35, 11.1, 2.5, [
        "Bài tập lớn học phần Hệ thống viễn thông – Mã lớp 173865",
        "GVHD: PGS. TS. Phạm Thành Chuyên",
        "Sinh viên: Nguyễn Hồng Phúc (20233581) – Nguyễn Phú Cường (20233293) – Trần Thành Đạt (20233312)",
        "Hà Nội, 12/2026",
    ], size=16, color=WHITE)
    notes(slide,
          "Em kính chào thầy và các bạn. Nhóm em gồm Nguyễn Hồng Phúc, Nguyễn Phú Cường "
          "và Trần Thành Đạt, dưới sự hướng dẫn của thầy Phạm Thành Chuyên. Trong chín slide, "
          "nhóm tập trung vào kết quả và ý nghĩa: một codec hỗ trợ nhiều bitrate, nguyên lý RVQ, "
          "bài học sửa huấn luyện, chất lượng đo được và demo MATLAB. Các hình đều có mã dựng lại.")

    slide = content(prs, "Bài toán: từ PCM 256 kbps xuống 0,5–8 kbps",
                    "Âm thanh mono 16 kHz, mỗi mẫu PCM 16 bit cần 256 kbps. Mục tiêu là "
                    "nén 32 đến 512 lần với một mô hình duy nhất. Encoder đưa tín hiệu về "
                    "50 khung mỗi giây. Mỗi tầng RVQ gửi một chỉ số 10 bit mỗi khung, tức "
                    "0,5 kbps. Chọn số tầng khi suy luận để đổi bitrate, không cần học lại. "
                    "Các con số là tải hữu ích, chưa cộng tiêu đề gói, mã sửa lỗi và chi phí truyền dẫn.")
    text(slide, 0.65, 1.20, 5.70, 3.8, [
        "Giọng nói mono: 16 kHz × 16 bit = 256 kbps.",
        "Mục tiêu: một mô hình dùng được ở nhiều bitrate.",
        "Chỉ đổi số tầng RVQ N = 1…16 khi mã hóa.",
    ], size=23, bullet=True)
    table(slide, 6.80, 1.45, 5.8, [
        ["Số tầng", "Bitrate", "Tỷ lệ nén"],
        ["1", "0,5 kbps", "512 lần"],
        ["4", "2 kbps", "128 lần"],
        ["16", "8 kbps", "32 lần"],
    ], [1.4, 2.1, 2.3], size=20, h_row=0.72)
    text(slide, 6.85, 4.60, 5.65, 0.90,
         ["50 khung/s × 10 bit/chỉ số × N", "= N × 0,5 kbps (chưa tính đóng gói)"],
         size=18, color=GRAY)
    takeaway(slide, "Ý nghĩa: thích ứng băng thông bằng cách đổi số tầng, dùng chung encoder và decoder.")

    slide = content(prs, "Hệ thống: học biểu diễn, truyền chỉ số, dựng lại âm thanh",
                    "Theo dõi từ micro tới âm thanh tái tạo. CNN giảm thời gian theo stride "
                    "2, 4, 5, 8 và LSTM tạo latent 128 chiều ở 50 khung mỗi giây. RVQ lượng tử "
                    "latent thành N chỉ số, mỗi chỉ số thuộc 1024 từ mã nên cần đúng 10 bit. "
                    "Qua kênh, bộ thu tra các sổ mã giống bộ phát, cộng các từ mã rồi chạy decoder. "
                    "Sổ mã và trọng số được chia sẻ sẵn; sơ đồ này không mô phỏng lỗi kênh.")
    picture(slide, FIG / "fig1_system.png", 0.45, 1.10, 12.4, 3.8)
    text(slide, 0.70, 5.00, 11.9, 0.9, [
        "50 khung/s, D = 128; RVQ: N tầng × 1024 từ mã.",
        "Bộ thu dùng chung trọng số và sổ mã; dữ liệu truyền là các chỉ số 10 bit.",
    ], size=19)
    takeaway(slide, "Encoder giảm tốc độ khung là điều kiện để RVQ đạt bitrate dưới 8 kbps.")

    slide = content(prs, "RVQ: sửa phần dư từng tầng, giảm mạnh sổ mã",
                    "Hình trên minh họa mỗi tầng lượng tử hóa phần dư của các tầng trước. "
                    "Bộ giải mã chỉ cộng các từ mã đã nhận, vì vậy tăng số tầng cải thiện độ chính xác. "
                    "Hình dưới đo trên dạng sóng, cùng số bit mỗi vector: VQ giữ chất lượng cao hơn "
                    "nhưng số từ mã tăng theo hàm mũ. Với K bằng 4, B bằng 2 N, RVQ lưu "
                    "4 N từ mã thay vì 2 mũ B của VQ. Tại 10 bit/vector, RVQ lưu 20 so với "
                    "1024 từ mã, giảm khoảng 51 lần, nhưng SNR thấp hơn gần 5 dB. "
                    f"Ở 1 bit mỗi mẫu, VQ và RVQ cùng D bằng 8 hơn PCM khoảng {vn(sqnr_gains[0])} dB. "
                    "Kết quả thể hiện đánh đổi bộ nhớ và chất lượng, không phải hai cách luôn tương đương.")
    picture(slide, FIG / "fig2_rvq_2d.png", 0.35, 1.12, 3.95, 4.70)
    picture(slide, FIG / "fig4_vq_vs_rvq.png", 4.45, 1.12, 3.95, 4.70)
    text(slide, 8.65, 1.22, 4.15, 4.60, [
        "Mỗi tầng mã hóa phần sai còn lại; cộng từ mã để tái tạo.",
        "VQ: 2ᴮ từ mã; RVQ: N × K từ mã, với B = N log₂K.",
        f"10 bit/vector: {int(float(comparison_10['vq_cost']))} → "
        f"{int(float(comparison_10['rvq_cost']))} từ mã.",
        f"SNR VQ/RVQ: {vn(comparison_10['vq_snr_db'])} / "
        f"{vn(comparison_10['rvq_snr_db'])} dB.",
        f"RVQ/VQ hơn PCM ~{vn(sqnr_gains[0])} dB ở 1 bit/mẫu (D = 8; RVQ K = 256).",
    ], size=16, bullet=True)
    takeaway(slide, "RVQ tránh tăng sổ mã theo hàm mũ; ví dụ 10 bit/vector đổi gần 5 dB lấy bộ nhớ nhỏ hơn 51 lần.")

    slide = content(prs, "Bài học huấn luyện: ràng buộc dạng sóng bằng L1",
                    "Cấu hình đầu tiên tối ưu L1 cộng mel loss nhưng dạng sóng không học được. "
                    "Phổ biên độ mel không ràng buộc trực tiếp pha nên giảm mel loss chưa bảo đảm "
                    "SNR dạng sóng tốt. Chẩn đoán bỏ RVQ vẫn lỗi cho thấy cần sửa encoder và decoder. "
                    "Nhóm chuyển sang hai giai đoạn chỉ dùng L1: học autoencoder không RVQ trước, "
                    "sau đó bật RVQ và tinh chỉnh toàn hệ thống. Hình này so sánh các cấu hình sau sửa, "
                    f"không phải đường mất mát theo bước. Mô hình tốt nhất cho SNR {rvq_snr} dB "
                    f"ở 8 kbps trên 200 câu, gần mức autoencoder {ae_snr} dB. "
                    "Xin chú ý các hình thoi ở vị trí không tầng: đó là mức tham chiếu khi bỏ lượng tử. "
                    "Khoảng cách còn nhỏ cho thấy encoder và decoder đang giới hạn chất lượng, "
                    "nên chỉ tăng số tầng sẽ không cải thiện nhiều.")
    picture(slide, FIG / "fig5_codec_training.png", 0.45, 1.12, 4.05, 4.75)
    text(slide, 4.90, 1.20, 7.85, 3.45, [
        "Lỗi ban đầu: mel loss giảm nhưng pha và dạng sóng chưa đúng.",
        "Giai đoạn 1: học AE bằng L1, chưa lượng tử.",
        "Giai đoạn 2: bật RVQ, tinh chỉnh bằng L1; C32_v5b dừng ở 40k bước.",
    ], size=20, bullet=True)
    text(slide, 4.90, 4.90, 7.85, 1.05,
         [f"Điểm AE là trần không lượng tử. C32_v5b tại 8 kbps: SNR {rvq_snr} dB; AE: {ae_snr} dB."],
         size=18)
    takeaway(slide, "Chất lượng bị giới hạn chủ yếu bởi encoder–decoder; thêm tầng RVQ sớm đạt bão hòa.")

    summary_rows = [["kbps", "SNR\n200 câu", "SNR\n3 câu", "ViSQOL\n3 câu"]]
    for nq in (1, 4, 16):
        summary_rows.append([
            vn(codec_eval[nq]["kbps"], 2), vn(codec_snr[nq]["snr"], 2),
            vn(codec_eval[nq]["mean_snr"], 2), vn(codec_eval[nq]["mean_visqol"], 2),
        ])
    slide = content(prs, "Bitrate–chất lượng: đạt dải nén, chất lượng còn hạn chế",
                    "Ở đây, đường màu đỏ là codec của nhóm trên ba câu, còn các phương pháp "
                    "tham chiếu được đo trên mười câu. Mời thầy và các bạn xem hai cột SNR "
                    "trong bảng: cột 200 câu phản ánh tập rộng hơn, cột ba câu đi cùng phép đo "
                    f"ViSQOL. Tại 8 kbps, SNR tương ứng là {rvq_snr} và "
                    f"{vn(codec_eval[16]['mean_snr'], 2)} dB; ViSQOL đạt "
                    f"{vn(codec_eval[16]['mean_visqol'], 2)}. "
                    "Hai cột SNR khác nhau vì tập đo và giao thức đo khác nhau, không được ghép "
                    "thành cùng một kết quả. Các baseline nằm ở bitrate cao hơn; dữ liệu hiện có "
                    "chưa đủ kết luận neural vượt baseline khi cùng bitrate và cùng tập đo. "
                    "Điểm luật μ chỉ có một bitrate nên được vẽ riêng. PCM 256 kbps khôi phục "
                    "đúng mẫu gốc, vì vậy SNR vô hạn được ghi chú riêng trên đồ thị.")
    picture(slide, FIG / "fig6_rate_quality.png", 0.40, 1.15, 7.85, 4.15)
    table(slide, 8.55, 1.45, 4.25, summary_rows, [0.80, 1.15, 1.10, 1.20],
          size=13, h_row=0.62)
    text(slide, 8.55, 4.20, 4.25, 1.05, [
        "SNR: dB; ViSQOL: MOS-LQO.",
        "Hai tập đo được giữ riêng trong bảng.",
    ], size=13, color=GRAY)
    text(slide, 0.70, 5.48, 11.9, 0.50,
         ["Đồ thị: codec 3 câu, baseline 10 câu test-clean. Chưa so sánh đầy đủ cùng tập đo."],
         size=13, color=GRAY)
    takeaway(slide, "Đạt 0,5–8 kbps; ViSQOL tăng theo bitrate nhưng chỉ đạt khoảng 2,15 ở 8 kbps trên 3 câu.")

    slide = content(prs, "Demo MATLAB: đoạn tham chiếu 2 s → bit → tái tạo",
                    "Mời thầy và các bạn xem một đoạn LibriSpeech dài đúng hai giây. "
                    "Ba hàng lần lượt là tín hiệu gốc, bản nén ở 0,5 kbps và bản nén ở 8 kbps; "
                    "dạng sóng và phổ được đặt cùng thang để dễ đối chiếu. SNR của riêng đoạn này "
                    "là 2,71 và 8,90 dB, khác với trung bình nhiều câu ở slide trước. "
                    "Khi tăng bitrate, dạng sóng gần bản gốc hơn, nhưng năng lượng trên 3 kHz "
                    "vẫn bị mất rõ. Mất chi tiết cao tần là một dấu hiệu giúp giải thích vì sao "
                    "ViSQOL còn thấp dù SNR tăng. Tiếp theo, nhóm có thể ghi âm hai giây, "
                    "đóng gói các chỉ số thành bit rồi giải mã và phát lại bằng MATLAB. "
                    "Nếu không có micro, nhóm dùng đoạn tham chiếu sẵn. Đây là xử lý từng đoạn; "
                    "thời gian xử lý cần đo trên máy trình bày trước khi kết luận về thời gian thực.")
    picture(slide, FIG / "fig7_demo.png", 0.45, 1.05, 7.20, 5.0)
    text(slide, 7.95, 1.20, 4.85, 3.60, [
        "Đoạn tham chiếu 2 s; suy luận bằng MATLAB.",
        "0,5 / 8 kbps: SNR 2,71 / 8,90 dB.",
        "Chỉ số → 10 bit/chỉ số → tra sổ mã → giải mã.",
        "Mất dải trên 3 kHz: một nguyên nhân ViSQOL còn thấp.",
    ], size=17, bullet=True)
    text(slide, 8.00, 4.95, 4.75, 1.05, [
        "Từ gốc repo trong MATLAB:",
        "addpath('src/demo'); demo_live(2,16)",
        "Không micro: demo_live(0,16)",
    ], size=14, color=GRAY)
    takeaway(slide, "Demo kiểm tra chuỗi ghi âm–bit–giải mã; thời gian xử lý cần đo trực tiếp trên máy trình bày.")

    slide = content(prs, "Ablation: chiều latent, ngưỡng mã chết và entropy chỉ số",
                    "Ở phần này, nhóm thay từng tham số trên một codec MLP thu nhỏ, "
                    "giữ các cấu hình còn lại như nhau. Đây là thí nghiệm riêng, không phải "
                    "mô hình tích chập của phần demo. Ở tám tầng, tăng chiều latent từ 8 lên 16 "
                    f"đưa SNR từ {vn(ablation_end['D', 8]['snr'], 2)} lên "
                    f"{vn(ablation_end['D', 16]['snr'], 2)} dB; tăng tiếp lên 32 chỉ đạt "
                    f"{vn(ablation_end['D', 32]['snr'], 2)} dB. Ngưỡng thay mã chết 0,5 "
                    "cho SNR thấp hơn các ngưỡng nhỏ trong phép thử này. Kết quả gợi ý rằng "
                    "tăng chiều latent và thay mã thường xuyên không tự động cải thiện chất lượng. "
                    f"Riêng mô hình tích chập C32_v5b, entropy chỉ số trung bình 16 tầng là {vn(entropy)} "
                    "bit trên mỗi chỉ số so với 10 bit đóng gói cố định. Đây là mức thống kê "
                    "chưa biến thành bitrate thực vì hệ thống chưa dùng bộ mã entropy.")
    picture(slide, FIG / "fig8_ablation.png", 0.45, 1.10, 4.10, 4.95)
    text(slide, 4.95, 1.20, 7.80, 2.80, [
        "Codec MLP thu nhỏ, N = 8:",
        "D = 8 / 16 / 32 → SNR " + " / ".join(
            vn(ablation_end["D", dim]["snr"], 2) for dim in (8, 16, 32)
        ) + " dB.",
        "Ngưỡng 0 / 0,05 / 0,5 → SNR " + " / ".join(
            vn(ablation_end["deadThreshold", value]["snr"], 2) for value in (0, 0.05, 0.5)
        ) + " dB.",
    ], size=20, bullet=True)
    text(slide, 4.95, 4.25, 7.80, 1.55, [
        f"C32_v5b: entropy trung bình 16 tầng ≈ {vn(entropy)} bit/chỉ số, so với 10 bit cố định.",
        "Có dư địa nén entropy; bitrate hiện tại vẫn dùng 10 bit/chỉ số.",
    ], size=19)
    takeaway(slide, "Ablation MLP: D = 16 gần D = 32; entropy C32_v5b gợi ý hướng giảm chi phí truyền chỉ số.")

    slide = content(prs, "Kết luận: nền tảng codec nhiều bitrate, còn dư địa cải thiện",
                    "Ba kết quả chính là hoàn thiện chuỗi neural codec nhiều bitrate, định lượng "
                    "đánh đổi của RVQ và sửa được cấu hình huấn luyện dạng sóng. Ý nghĩa của RVQ "
                    "là chia sẻ một mô hình và điều khiển bitrate bằng số tầng; encoder giảm tốc độ khung "
                    "mới làm được bitrate rất thấp. Hạn chế là ViSQOL còn thấp, chỉ ba câu cho đánh giá "
                    "cảm nhận, các tập trung bình baseline và codec chưa trùng hoàn toàn, chưa có thử nghe "
                    "chủ quan hay kiểm chứng streaming. Hướng tiếp theo là phối hợp loss dạng sóng và mel "
                    "với discriminator GAN để bổ sung ràng buộc cảm nhận, tiếp tục kiểm soát pha và trễ; "
                    "không kỳ vọng mel biên độ tự giải quyết pha. Sau đó thử mô hình lớn hơn, huấn luyện "
                    "ổn định và đánh giá cùng tập/cùng bitrate trên nhiều người nói.")
    text(slide, 0.70, 1.10, 5.70, 0.50, ["KẾT QUẢ VÀ Ý NGHĨA"],
         size=22, color=RED, bold=True)
    text(slide, 0.70, 1.83, 5.70, 3.80, [
        "Một mô hình: 0,5–8 kbps, nén 32–512 lần so với PCM.",
        "RVQ: sổ mã nhỏ, đổi bitrate linh hoạt theo số tầng.",
        "Sửa huấn luyện hai giai đoạn L1; có mã tái dựng hình và demo MATLAB.",
    ], size=20, bullet=True)
    text(slide, 6.95, 1.10, 5.70, 0.50, ["HẠN CHẾ VÀ HƯỚNG PHÁT TRIỂN"],
         size=22, color=RED, bold=True)
    text(slide, 6.95, 1.83, 5.70, 3.95, [
        "Chất lượng cảm nhận còn thấp; ViSQOL mới đo 3 câu, chưa kiểm chứng streaming.",
        "Phối hợp L1 + mel + GAN, kiểm soát pha và trễ.",
        "Mô hình lớn hơn; đánh giá cùng tập, cùng bitrate và bổ sung thử nghe.",
    ], size=20, bullet=True)
    takeaway(slide, "Ý nghĩa: đã có chuỗi codec tái lập được để nghiên cứu tiếp chất lượng ở bitrate rất thấp.")

    assert len(prs.slides) == 9, "Deck phải có đúng 9 slide, dưới 10 slide."
    assert all(slide.notes_slide.notes_text_frame.text.strip() for slide in prs.slides)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    prs.save(OUT)
    print(f"Đã lưu {len(prs.slides)} slide có ghi chú: {OUT}")


if __name__ == "__main__":
    main()
