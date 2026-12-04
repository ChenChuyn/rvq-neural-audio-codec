"""Huấn luyện EncodecSpeech trên thoại (LibriSpeech).
python train.py --data data/LibriSpeech/train-clean-100 --C 32 --steps 60000 --out runs/C32
"""
import argparse, glob, os, random, shutil, time
import soundfile as sf
import torch
import torch.nn.functional as F
import torchaudio
from model import EncodecSpeech

BANDWIDTH_NQ = [1, 2, 4, 8, 16]  # 0.5 / 1 / 2 / 4 / 8 kbps (quantizer dropout như encodec)


class Speech(torch.utils.data.Dataset):
    def __init__(self, root, seg=16000):
        self.files = sorted(glob.glob(os.path.join(root, "**", "*.flac"), recursive=True)
                            + glob.glob(os.path.join(root, "**", "*.wav"), recursive=True))
        assert self.files, f"không thấy file audio trong {root}"
        self.seg = seg

    def __len__(self):
        return len(self.files)

    def __getitem__(self, i):
        try:  # đọc cả file rồi cắt: seek giữa FLAC bằng libsndfile trên Windows hay lỗi "lost sync"
            x, sr = sf.read(self.files[i], dtype="float32")
        except Exception:
            return self[random.randrange(len(self))]
        assert sr == 16000, self.files[i]
        st = random.randint(0, max(0, len(x) - self.seg))
        x = torch.from_numpy(x[st: st + self.seg])
        x = F.pad(x, (0, self.seg - len(x)))
        return (x / x.abs().max().clamp(min=1e-4) * random.uniform(0.3, 0.95))[None]  # chuẩn hóa + random gain


class MelLoss(torch.nn.Module):
    """Multi-scale mel loss của encodec: cửa sổ 2^5..2^11, L1 + L2."""

    def __init__(self, sr=16000):
        super().__init__()
        self.mels = torch.nn.ModuleList(
            torchaudio.transforms.MelSpectrogram(sr, n_fft=max(2 ** i, 512), win_length=2 ** i,
                                                 hop_length=2 ** i // 4, n_mels=64, normalized=True)
            for i in range(5, 12))

    def forward(self, x, y):
        l = 0
        for m in self.mels:
            a, b = m(x), m(y)
            l = l + F.l1_loss(a, b) + F.mse_loss(a, b)
        return l


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--data", required=True)
    p.add_argument("--C", type=int, default=32)
    p.add_argument("--n_q", type=int, default=16)
    p.add_argument("--steps", type=int, default=60000)
    p.add_argument("--bs", type=int, default=32)
    p.add_argument("--lr", type=float, default=3e-4)
    p.add_argument("--out", default="runs/C32")
    p.add_argument("--lt", type=float, default=0.1, help="trọng số L1 miền thời gian (encodec: 0,1)")
    p.add_argument("--lf", type=float, default=1.0, help="trọng số mel đa thang")
    p.add_argument("--no_rvq", action="store_true", help="bỏ RVQ: chỉ autoencoder (chẩn đoán)")
    p.add_argument("--cmt_mean", action="store_true", help="commitment lấy trung bình theo tầng như encodec, thay vì tổng")
    p.add_argument("--workers", type=int, default=4)  # Windows spawn: giữ nhỏ
    p.add_argument("--seed", type=int, help="cố định khởi tạo và thứ tự lấy mẫu cho các lần chạy đối chứng")
    a = p.parse_args()
    if a.seed is not None:
        random.seed(a.seed)
        torch.manual_seed(a.seed)
    os.makedirs(a.out, exist_ok=True)
    dev = "cuda" if torch.cuda.is_available() else "cpu"
    m = EncodecSpeech(C=a.C, n_q=a.n_q).to(dev)
    mel = MelLoss().to(dev)
    opt = torch.optim.Adam(m.parameters(), a.lr, betas=(0.5, 0.9))
    dl = torch.utils.data.DataLoader(Speech(a.data), a.bs, shuffle=True, num_workers=a.workers, drop_last=True,
                                     persistent_workers=True)
    ck = os.path.join(a.out, "model.pt")
    ms = os.path.join(a.out, "max_steps")  # cho phép giảm số bước của 1 cỡ mà không sửa run.sh đang chạy
    if os.path.exists(ms):
        a.steps = int(open(ms).read())
    step = 0
    if os.path.exists(ck):  # resume
        s = torch.load(ck, map_location=dev)
        m.load_state_dict(s["model"]); opt.load_state_dict(s["opt"]); step = s["step"]
    print(f"params={sum(p.numel() for p in m.parameters())/1e6:.2f}M  files={len(dl.dataset)}  start={step}")
    t0 = time.time()
    while step < a.steps:
        for x in dl:
            x = x.to(dev)
            nq = random.choice(BANDWIDTH_NQ)
            if a.no_rvq:
                y, commit = m.dec(m.enc(x))[..., : x.shape[-1]], torch.zeros((), device=dev)
            else:
                y, commit, _, _ = m(x, nq)
                if a.cmt_mean:
                    commit = commit / nq
            lt, lf = F.l1_loss(y, x), mel(y, x)
            loss = a.lt * lt + a.lf * lf + commit  # mặc định như encodec (λt=0.1, λf=1, λw=1)
            opt.zero_grad(); loss.backward(); opt.step()
            step += 1
            if step == 1 or step % 200 == 0 or step == a.steps:
                print(f"{step} nq={nq} loss={loss.item():.3f} l1={lt.item():.4f} mel={lf.item():.3f} "
                      f"commit={commit.item():.4f} {time.time()-t0:.0f}s", flush=True)
            if step % 5000 == 0 or step == a.steps:
                torch.save({"model": m.state_dict(), "opt": opt.state_dict(), "step": step, "C": a.C,
                            "n_q": a.n_q}, ck)
                if step == 10000:  # mốc so sánh công bằng giữa các cỡ CNN
                    shutil.copy(ck, os.path.join(a.out, "model_10k.pt"))
            if step >= a.steps:
                break


if __name__ == "__main__":
    main()
