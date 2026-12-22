"""Trang HTML demo mã hóa: âm thanh gốc, chuỗi bit RVQ, âm thanh giải mã ở nhiều bitrate.
python demo_page.py --ckpt runs/C16_v3a/model.pt --in data/LibriSpeech/test-clean/.../x.flac --out demo.html
File HTML tự chứa (wav nhúng base64), mở trực tiếp bằng trình duyệt."""
import argparse, base64, io, html
import numpy as np
import soundfile as sf
import torch
from model import EncodecSpeech

NQS = [1, 2, 4, 8, 16]


def wav_b64(y):
    b = io.BytesIO(); sf.write(b, y, 16000, format="WAV", subtype="PCM_16")
    return base64.b64encode(b.getvalue()).decode()


def svg_wave(y, color):
    n = 600; seg = np.array_split(y, n)
    hi = [s.max() for s in seg]; lo = [s.min() for s in seg]
    pts = " ".join(f"{i},{40 - 38 * v:.1f}" for i, v in enumerate(hi)) + " " + \
          " ".join(f"{i},{40 - 38 * v:.1f}" for i, v in reversed(list(enumerate(lo))))
    return f'<svg viewBox="0 0 {n} 80" preserveAspectRatio="none"><polygon points="{pts}" fill="{color}"/></svg>'


@torch.no_grad()
def main():
    p = argparse.ArgumentParser()
    p.add_argument("--ckpt", required=True)
    p.add_argument("--in", dest="inp", required=True)
    p.add_argument("--sec", type=float, default=4.0, help="cắt đoạn đầu dài bao nhiêu giây")
    p.add_argument("--out", default="demo.html")
    p.add_argument("--dump", help="thư mục ghi ref.wav, nq*.wav, idx.csv, snr.csv để vẽ hình báo cáo")
    a = p.parse_args()
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    s = torch.load(a.ckpt, map_location=dev, weights_only=True)
    m = EncodecSpeech(C=s["C"], n_q=s["n_q"]).to(dev).eval()
    m.load_state_dict(s["model"])
    x, sr = sf.read(a.inp, dtype="float32", always_2d=True)
    assert sr == 16000, f"cần 16 kHz, file có {sr} Hz"
    x = x[: int(a.sec * sr), 0]
    x = x / max(np.abs(x).max(), 1e-4) * 0.9  # cùng chuẩn hóa đỉnh như lúc train/eval
    xt = torch.from_numpy(x).to(dev)[None, None]
    # bộ phát: encoder + RVQ tham lam -> chỉ số (16 tầng × số khung), mỗi chỉ số log2(K) bit
    z = m.enc(xt)
    res, idx = z.permute(0, 2, 1).reshape(-1, z.shape[1]), []
    for vq in m.rvq.layers:
        i = vq.encode(res); idx.append(i); res = res - vq.embed[i]
    K = m.rvq.layers[0].embed.shape[0]; bits = int(np.log2(K)); T = len(idx[0])
    rows = []
    for nq in NQS:  # bộ thu: chỉ dùng nq tầng đầu
        zq = sum(vq.embed[i] for vq, i in zip(m.rvq.layers[:nq], idx[:nq]))
        y = m.dec(zq.reshape(1, T, -1).permute(0, 2, 1))[..., : len(x)].flatten().cpu().numpy()
        snr = 10 * np.log10((x ** 2).sum() / ((x - y) ** 2).sum())
        rows.append((nq, m.kbps(nq), nq * T * bits, snr, y))
    I = torch.stack(idx).cpu().numpy()  # (16, T)
    if a.dump:
        import os
        os.makedirs(a.dump, exist_ok=True)
        sf.write(os.path.join(a.dump, "ref.wav"), x, 16000, subtype="FLOAT")
        for nq, _, _, _, y in rows:
            sf.write(os.path.join(a.dump, f"nq{nq}.wav"), y, 16000, subtype="FLOAT")
        np.savetxt(os.path.join(a.dump, "idx.csv"), I, fmt="%d", delimiter=",")  # hàng = tầng, cột = khung
        with open(os.path.join(a.dump, "snr.csv"), "w") as f:
            f.write("n_q,kbps,bits,snr\n" + "".join(f"{r[0]},{r[1]:g},{r[2]},{r[3]:.4f}\n" for r in rows))

    nshow = 12
    code_rows = "".join(
        f"<tr><th>tầng {q + 1}</th>" + "".join(f"<td>{I[q, t]}<br><code>{I[q, t]:0{bits}b}</code></td>" for t in range(nshow))
        + "<td>…</td></tr>" for q in range(I.shape[0]))
    bitstream = "".join(f"{I[q, t]:0{bits}b}" for t in range(T) for q in range(4))  # 2 kbps: 4 tầng mỗi khung
    dec_rows = "".join(
        f"<div class='card'><h3>n<sub>q</sub> = {nq} &nbsp;·&nbsp; {kb:.1f} kbps &nbsp;·&nbsp; {nb:,} bit "
        f"&nbsp;·&nbsp; SNR {snr:.2f} dB</h3>{svg_wave(y, '#c2410c')}"
        f"<audio controls src='data:audio/wav;base64,{wav_b64(y)}'></audio></div>" for nq, kb, nb, snr, y in rows)
    pcm_kbps = 16 * 16  # PCM 16 bit, 16 kHz
    page = f"""<!DOCTYPE html><html lang="vi"><head><meta charset="utf-8"><title>Demo codec RVQ</title><style>
body{{font-family:system-ui,sans-serif;max-width:1000px;margin:24px auto;padding:0 16px;color:#1f2937}}
.card{{border:1px solid #e5e7eb;border-radius:8px;padding:12px 16px;margin:12px 0}}
h3{{margin:0 0 8px;font-size:15px;font-weight:600}} svg{{width:100%;height:80px;display:block}} audio{{width:100%;margin-top:6px}}
table{{border-collapse:collapse;font-size:12px}} td,th{{border:1px solid #e5e7eb;padding:3px 5px;text-align:center}}
code{{font-size:10px;color:#6b7280}} .bits{{font-family:monospace;font-size:11px;word-break:break-all;max-height:140px;overflow:auto;
background:#f9fafb;padding:8px;border-radius:6px}} .muted{{color:#6b7280;font-size:13px}}
</style></head><body>
<h1>Demo mã hóa âm thanh bằng codec neural + RVQ</h1>
<p class="muted">Mô hình: <code>{html.escape(a.ckpt)}</code> (C = {s['C']}, bước {s.get('step', '?')}). File: <code>{html.escape(a.inp)}</code>,
{len(x) / 16000:.2f} s. Encoder → {T} khung ({T / (len(x) / 16000):.0f} khung/s) → RVQ {I.shape[0]} tầng × K = {K} ({bits} bit/chỉ số) → decoder.</p>
<h2>1. Âm thanh gốc</h2>
<div class="card"><h3>PCM 16 bit, 16 kHz = {pcm_kbps} kbps · {len(x) * 16:,} bit</h3>{svg_wave(x, '#1d4ed8')}
<audio controls src="data:audio/wav;base64,{wav_b64(x)}"></audio></div>
<h2>2. Bit mã hóa (chỉ số RVQ)</h2>
<p class="muted">Mỗi khung, tầng q gửi chỉ số từ mã gần nhất với phần dư còn lại. {nshow} khung đầu (thập phân / nhị phân):</p>
<div style="overflow-x:auto"><table><tr><th></th>{''.join(f'<th>khung {t}</th>' for t in range(nshow))}<th></th></tr>{code_rows}</table></div>
<p class="muted">Chuỗi bit truyền đi ở 2 kbps (4 tầng/khung), {len(bitstream):,} bit:</p><div class="bits">{bitstream}</div>
<h2>3. Âm thanh sau giải mã</h2>
<p class="muted">Bộ thu chỉ dùng n<sub>q</sub> tầng đầu: thêm tầng = thêm bitrate = phần dư nhỏ hơn.</p>
{dec_rows}
</body></html>"""
    open(a.out, "w", encoding="utf-8").write(page)
    print(f"T={T} K={K}; " + "; ".join(f"nq={r[0]} {r[1]:.1f}kbps SNR={r[3]:.2f}" for r in rows) + f" -> {a.out}")


if __name__ == "__main__":
    main()
