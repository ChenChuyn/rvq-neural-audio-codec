"""Nén rồi giải nén một file wav/flac 16 kHz bằng checkpoint đã huấn luyện.
python demo_codec.py --ckpt runs/C32/model.pt --in vao.wav --nq 4 --out ra.wav
In bitrate, số chỉ số đã truyền và SNR so với file gốc."""
import argparse
import soundfile as sf
import torch
from model import EncodecSpeech


@torch.no_grad()
def main():
    p = argparse.ArgumentParser()
    p.add_argument("--ckpt", required=True)
    p.add_argument("--in", dest="inp", required=True)
    p.add_argument("--nq", type=int, default=4, help="số tầng RVQ, 1..16 (0,5 kbps mỗi tầng)")
    p.add_argument("--out", default="ra.wav")
    a = p.parse_args()
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    s = torch.load(a.ckpt, map_location=dev, weights_only=True)
    m = EncodecSpeech(C=s["C"], n_q=s["n_q"]).to(dev).eval()
    m.load_state_dict(s["model"])
    assert 1 <= a.nq <= s["n_q"], f"nq phải trong 1..{s['n_q']}"
    x, sr = sf.read(a.inp, dtype="float32", always_2d=True)
    assert sr == 16000, f"cần 16 kHz, file có {sr} Hz"
    x = torch.from_numpy(x[:, 0]).to(dev)[None, None]
    x = x / x.abs().max().clamp(min=1e-4) * 0.9  # cùng chuẩn hóa đỉnh như lúc train/eval
    # bộ phát: encoder + RVQ -> chỉ số (nq × số khung), mỗi chỉ số 10 bit
    z = m.enc(x)
    res, idx = z.permute(0, 2, 1).reshape(-1, z.shape[1]), []
    for vq in m.rvq.layers[: a.nq]:
        i = vq.encode(res); idx.append(i); res = res - vq.embed[i]
    # bộ thu: chỉ số -> tra sổ mã, cộng dồn -> decoder
    zq = sum(vq.embed[i] for vq, i in zip(m.rvq.layers, idx))
    y = m.dec(zq.reshape(1, z.shape[2], -1).permute(0, 2, 1))[..., : x.shape[-1]]
    sf.write(a.out, y.flatten().cpu().numpy(), 16000)
    snr = 10 * torch.log10(x.pow(2).sum() / (x - y).pow(2).sum()).item()
    print(f"{m.kbps(a.nq):.1f} kbps, {len(idx)}×{len(idx[0])} chỉ số, SNR = {snr:.2f} dB -> {a.out}")


if __name__ == "__main__":
    main()
