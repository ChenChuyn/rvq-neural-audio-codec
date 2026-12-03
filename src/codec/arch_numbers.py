"""Số tham số theo khối, trường tiếp nhận và bitrate của codec tích chập thật (model.py) cho Bảng 4.1, 4.2.
Chạy (cần torch, thường trên máy chủ): python arch_numbers.py --out ../../results  -> results/codec_arch.csv"""
import argparse, csv, os
import torch
from model import EncodecSpeech, SConv


def n(m):
    return sum(p.numel() for p in m.parameters())


def receptive_field(enc):
    rf, jump = 1, 1  # chỉ phần tích chập (LSTM nhìn toàn bộ quá khứ); công thức đệ quy rf += (k_eff - 1) * jump, jump *= stride
    for mod in enc.modules():
        if isinstance(mod, SConv):
            rf += (mod.k - 1) * mod.d * jump
            jump *= mod.s
    return rf


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="results")
    a = p.parse_args()
    rows = []
    for C in (16, 32, 64):
        m = EncodecSpeech(C=C)
        L = list(m.enc.net)
        # Encoder.net = [conv vào] + 4×[ResUnit, ELU, conv bước] + [LSTM, ELU, conv ra latent]
        blocks = [("Conv vào k=7", L[:1])] + [(f"ResUnit + Conv bước {r}", L[1 + 3 * i: 4 + 3 * i])
                                            for i, r in enumerate((2, 4, 5, 8))]
        blocks += [("LSTM 2 lớp", L[13:14]), ("Conv ra latent k=7", L[14:])]
        for name, mods in blocks:
            rows.append({"C": C, "khoi": name, "params": sum(n(x) for x in mods)})
        rows.append({"C": C, "khoi": "encoder", "params": n(m.enc)})
        rows.append({"C": C, "khoi": "decoder", "params": n(m.dec)})
        rows.append({"C": C, "khoi": "tong", "params": n(m)})
        rows.append({"C": C, "khoi": "truong_tiep_nhan_conv_mau", "params": receptive_field(m.enc)})
        assert sum(r["params"] for r in rows[-11:-4]) == n(m.enc)
    os.makedirs(a.out, exist_ok=True)
    with open(os.path.join(a.out, "codec_arch.csv"), "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, rows[0].keys()); w.writeheader(); w.writerows(rows)
    for r in rows:
        print(f"C={r['C']:2d} {r['khoi']:24s} {r['params']:>12,d}")
    m = EncodecSpeech()
    print("kbps theo n_q:", [m.kbps(q) for q in (1, 2, 4, 8, 16)])  # sổ mã không phải tham số học (buffer EMA)


if __name__ == "__main__":
    main()
