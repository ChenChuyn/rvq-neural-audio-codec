"""Kiểm tra đầu ra autoencoder (n_q = 0) có bị trễ / đảo dấu so với đầu vào không.
In độ trễ tốt nhất (mẫu), hệ số tương quan, SNR trước và sau khi bù trễ + dấu."""
import argparse, glob, os
import numpy as np, soundfile as sf, torch
from model import EncodecSpeech


def snr(x, y):
    return 10 * np.log10((x ** 2).sum() / max(((x - y) ** 2).sum(), 1e-12))


@torch.no_grad()
def main():
    p = argparse.ArgumentParser()
    p.add_argument("--data", required=True)
    p.add_argument("--runs", nargs="+", required=True)
    p.add_argument("--n_files", type=int, default=20)
    p.add_argument("--max_lag", type=int, default=4000)
    a = p.parse_args()
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    files = sorted(glob.glob(os.path.join(a.data, "**", "*.flac"), recursive=True))
    files = files[:: max(1, len(files) // a.n_files)][: a.n_files]
    print("run,lag_median,corr_mean,snr_raw,snr_aligned")
    for r in a.runs:
        s = torch.load(os.path.join(r, "model.pt"), map_location=dev)
        m = EncodecSpeech(C=s["C"], n_q=s["n_q"]).to(dev).eval()
        m.load_state_dict(s["model"])
        lags, corrs, raw, ali = [], [], [], []
        for f in files:
            x, _ = sf.read(f, dtype="float32")
            x = x / np.abs(x).max() * 0.9
            y = m.dec(m.enc(torch.from_numpy(x).to(dev)[None, None]))[0, 0, : len(x)].cpu().numpy()
            n = len(x)
            c = np.fft.irfft(np.fft.rfft(y, 2 * n) * np.conj(np.fft.rfft(x, 2 * n)))  # c[k] = sum y[t+k] x[t]
            c = np.concatenate([c[-a.max_lag:], c[: a.max_lag + 1]])
            k = int(np.argmax(np.abs(c))) - a.max_lag
            ys = np.roll(y, -k)
            rho = float(np.dot(ys, x) / (np.linalg.norm(ys) * np.linalg.norm(x) + 1e-12))
            g = np.dot(ys, x) / max(np.dot(ys, ys), 1e-12)  # gain + dấu tối ưu
            lags.append(k); corrs.append(rho); raw.append(snr(x, y)); ali.append(snr(x, g * ys))
        print(f"{os.path.basename(r)},{int(np.median(lags))},{np.mean(corrs):.3f},{np.mean(raw):.2f},{np.mean(ali):.2f}", flush=True)


if __name__ == "__main__":
    main()
