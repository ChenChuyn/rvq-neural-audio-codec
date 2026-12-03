"""Đo SNqR theo số codebook n_q và tách sai số CNN / sai số lượng tử hóa.
python eval_snqr.py --data data/LibriSpeech/test-clean --runs runs/C16 runs/C32 runs/C64 --out results
Với mỗi model và n_q = 0 (không lượng tử, chỉ CNN autoencoder), 1..16:
  SQNR_z  = 10log10(||z||² / ||z - zq||²)   (sai số lượng tử trong không gian ẩn)
  SNR     = 10log10(||x||² / ||x - x̂||²)    (đầu ra waveform)
  SI-SNR, Mel-L1, entropy sử dụng codebook (bit thực dùng / 10 bit)
"""
import argparse, csv, glob, os, math
import numpy as np
import soundfile as sf
import torch
import torchaudio
from model import EncodecSpeech


def snr(x, y):
    return 10 * torch.log10(x.pow(2).sum() / (x - y).pow(2).sum().clamp(min=1e-12)).item()


def si_snr(x, y):
    x, y = x - x.mean(), y - y.mean()
    s = (x * y).sum() / x.pow(2).sum() * x
    return snr(s, y)  # ||s||² / ||y - s||²


@torch.no_grad()
def evaluate(ck, files, dev, wav_dir=None):
    s = torch.load(ck, map_location=dev)
    m = EncodecSpeech(C=s["C"], n_q=s["n_q"]).to(dev).eval()
    m.load_state_dict(s["model"])
    mel = torchaudio.transforms.MelSpectrogram(16000, n_fft=1024, hop_length=256, n_mels=80).to(dev)
    nqs = [0] + list(range(1, s["n_q"] + 1))
    acc = {q: {"snr": [], "sisnr": [], "mel": [], "sqnr_z": []} for q in nqs}
    counts = torch.zeros(s["n_q"], 1024, device=dev)
    for fi, f in enumerate(files):
        x, _ = sf.read(f, dtype="float32")
        x = torch.from_numpy(x).to(dev)[None, None]
        x = x / x.abs().max() * 0.9
        z = m.enc(x)
        # mã hóa RVQ một lần, lấy tổng tích lũy từng tầng
        flat = z.permute(0, 2, 1).reshape(-1, z.shape[1])
        res, partial, cum = flat, [], torch.zeros_like(flat)
        for i, vq in enumerate(m.rvq.layers):
            idx = vq.encode(res)
            counts[i] += torch.bincount(idx, minlength=1024)
            q = vq.embed[idx]
            cum = cum + q; res = res - q
            partial.append(cum.clone())
        lx = torch.log(mel(x) + 1e-5)
        for q in nqs:
            zq = z if q == 0 else partial[q - 1].reshape(1, z.shape[2], -1).permute(0, 2, 1)
            y = m.dec(zq)[..., : x.shape[-1]]
            a = acc[q]
            a["snr"].append(snr(x, y)); a["sisnr"].append(si_snr(x.flatten(), y.flatten()))
            a["mel"].append((lx - torch.log(mel(y) + 1e-5)).abs().mean().item())
            a["sqnr_z"].append(float("inf") if q == 0 else snr(z, zq))
            if wav_dir and fi < 3 and q in (0, 1, 2, 4, 8, 16):
                os.makedirs(wav_dir, exist_ok=True)
                sf.write(f"{wav_dir}/utt{fi}_nq{q}.wav", y.flatten().cpu().numpy(), 16000)
        if wav_dir and fi < 3:
            sf.write(f"{wav_dir}/utt{fi}_ref.wav", x.flatten().cpu().numpy(), 16000)
    p = counts / counts.sum(1, keepdim=True)
    ent = (-(p * torch.log2(p.clamp(min=1e-12))).sum(1)).tolist()  # bit thực dùng mỗi codebook
    params = sum(t.numel() for t in m.parameters()) / 1e6
    rows = []
    for q in nqs:
        a = acc[q]
        rows.append({"C": s["C"], "params_M": round(params, 3), "n_q": q, "kbps": m.kbps(q),
                     "snr": np.mean(a["snr"]), "sisnr": np.mean(a["sisnr"]), "mel": np.mean(a["mel"]),
                     "sqnr_z": np.mean(a["sqnr_z"]) if q else float("nan"),
                     "entropy_bits": ent[q - 1] if q else float("nan")})
    return rows


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--data", required=True)
    p.add_argument("--runs", nargs="+", required=True)
    p.add_argument("--n_files", type=int, default=200)
    p.add_argument("--out", default="results")
    a = p.parse_args()
    os.makedirs(a.out, exist_ok=True)
    files = sorted(glob.glob(os.path.join(a.data, "**", "*.flac"), recursive=True))
    files = files[:: max(1, len(files) // a.n_files)][: a.n_files]  # lấy đều các speaker
    rows = []
    for r in a.runs:
        rows += evaluate(os.path.join(r, "model.pt"), files, "cuda" if torch.cuda.is_available() else "cpu", os.path.join(a.out, "wav", os.path.basename(r)))
        print(f"done {r}", flush=True)
    with open(os.path.join(a.out, "snqr.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, rows[0].keys()); w.writeheader(); w.writerows(rows)
    for r in rows:
        print("C={C:3d} nq={n_q:2d} {kbps:4.1f}kbps SNR={snr:6.2f} SI-SNR={sisnr:6.2f} "
              "SQNRz={sqnr_z:6.2f} mel={mel:.3f} H={entropy_bits:.2f}".format(**r))


if __name__ == "__main__":
    main()
