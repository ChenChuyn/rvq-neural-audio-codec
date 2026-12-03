"""Kiểm tra mô hình có học thuộc nổi MỘT đoạn 1 s không (bỏ RVQ, chỉ loss L1). Mạng đúng phải vượt 10 dB SNR.
Không vượt được -> lỗi kiến trúc/căn thời gian, không phải do trọng số loss.
python overfit_check.py --data data/LibriSpeech/train-clean-100 --C 16 --steps 1500"""
import argparse, glob, os
import soundfile as sf
import torch
import torch.nn.functional as F
from model import EncodecSpeech


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--data", required=True)
    p.add_argument("--C", type=int, default=16)
    p.add_argument("--steps", type=int, default=1500)
    p.add_argument("--no_lstm", action="store_true", help="bỏ LSTM (thay bằng đồng nhất) để khoanh vùng lỗi")
    a = p.parse_args()
    torch.manual_seed(0)
    f = sorted(glob.glob(os.path.join(a.data, "**", "*.flac"), recursive=True))[0]
    x, _ = sf.read(f, dtype="float32", frames=32000)
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    x = torch.from_numpy(x[16000:32000]).to(dev)[None, None]
    x = x / x.abs().max() * 0.9
    m = EncodecSpeech(C=a.C).to(dev)
    if a.no_lstm:
        for net in (m.enc.net, m.dec.net):
            for i, mod in enumerate(net):
                if type(mod).__name__ == "LSTM":
                    net[i] = torch.nn.Identity()
    opt = torch.optim.Adam(m.parameters(), 3e-4)
    for step in range(1, a.steps + 1):
        y = m.dec(m.enc(x))[..., : x.shape[-1]]
        loss = F.l1_loss(y, x)
        opt.zero_grad(); loss.backward(); opt.step()
        if step % 100 == 0 or step == 1:
            snr = 10 * torch.log10(x.pow(2).sum() / (x - y).pow(2).sum()).item()
            print(f"{step:5d} L1={loss.item():.4f} SNR={snr:6.2f} dB  rms_y/rms_x={(y.std() / x.std()).item():.3f}", flush=True)


if __name__ == "__main__":
    main()
