"""Tính số tham số, trường tiếp nhận, tốc độ khung và bitrate của codec tích chập dự kiến (Bảng 4.1, 4.2).
Chạy: python src/codec/arch_numbers.py  -> in bảng; thay đổi kiến trúc thì sửa CFG và chạy lại."""
CFG = dict(fs=16000, C0=32, strides=[2, 4, 5, 8], dil=[1, 3, 9], k_res=7, k_in=7, k_out=3, D=64, K=1024, M=8)


def conv(k, cin, cout):
    return k * cin * cout + cout


def model(c):
    C, enc, rf, jump = c["C0"], [], 1, 1
    enc.append(("Conv đầu vào", conv(c["k_in"], 1, C), C, c["fs"]))
    rf += c["k_in"] - 1
    rate = c["fs"]
    for s in c["strides"]:
        p = 0
        for d in c["dil"]:
            p += conv(c["k_res"], C, C) + conv(1, C, C)
            rf += (c["k_res"] - 1) * d * jump
        p += conv(2 * s, C, 2 * C)
        rf += (2 * s - 1) * jump
        jump *= s
        rate /= s
        enc.append((f"Khối stride {s}", p, 2 * C, rate))
        C *= 2
    enc.append(("Conv ra latent", conv(c["k_out"], C, c["D"]), c["D"], rate))
    rf += (c["k_out"] - 1) * jump
    n_enc = sum(r[1] for r in enc)
    # decoder đối xứng: conv vào, 4 khối (ConvTranspose + 3 residual), conv ra
    n_dec = conv(c["k_in"], c["D"], C)
    for s in reversed(c["strides"]):
        n_dec += conv(2 * s, C, C // 2)
        C //= 2
        n_dec += sum(conv(c["k_res"], C, C) + conv(1, C, C) for _ in c["dil"])
    n_dec += conv(c["k_in"], C, 1)
    return enc, n_enc, n_dec, rf, rate


if __name__ == "__main__":
    enc, n_enc, n_dec, rf, rate = model(CFG)
    for name, p, ch, r in enc:
        print(f"{name:16s} kênh ra {ch:4d}  tốc độ {r:8.0f} khung/s  tham số {p:>10,d}")
    print(f"Encoder {n_enc:,d}  Decoder {n_dec:,d}  Tổng {n_enc + n_dec:,d}")
    print(f"Trường tiếp nhận encoder: {rf} mẫu = {1000 * rf / CFG['fs']:.1f} ms; hop {CFG['fs'] / rate:.0f} mẫu")
    bits = 10 if CFG["K"] == 1024 else CFG["K"].bit_length() - 1
    for nq in range(1, CFG["M"] + 1):
        print(f"n_q={nq}: {rate * nq * bits / 1000:.1f} kbps")
    print(f"Sổ mã: {CFG['M']}x{CFG['K']}x{CFG['D']} = {CFG['M'] * CFG['K'] * CFG['D']:,d} số")
    assert rate == 50 and abs(rate * bits - 500) < 1e-9
