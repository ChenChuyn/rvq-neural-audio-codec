"""Một lần trước khi train: liệt kê flac hỏng (do tải dở) vào bad.txt, đo tốc độ/bộ nhớ GPU theo C."""
import gc, glob, sys, time
import soundfile as sf
import torch

sys.path.insert(0, "D:/RVQ")
bad = []
for f in glob.glob("D:/RVQ/data/LibriSpeech/**/*.flac", recursive=True):
    try:
        sf.read(f)
    except Exception:
        bad.append(f)
gc.collect()
open("D:/RVQ/bad.txt", "w").write("\n".join(bad))
print("bad flac:", bad, flush=True)

from model import EncodecSpeech
from train import MelLoss

for C in (16, 32, 64):
    m = EncodecSpeech(C=C).cuda(); mel = MelLoss().cuda(); opt = torch.optim.Adam(m.parameters())
    x = torch.randn(32, 1, 16000).cuda() * 0.1
    for i in range(12):
        if i == 2:
            torch.cuda.synchronize(); t = time.time()
        y, c, _, _ = m(x, 8); l = mel(y, x) + c; opt.zero_grad(); l.backward(); opt.step()
    torch.cuda.synchronize()
    print(f"C={C} params={sum(p.numel() for p in m.parameters())/1e6:.1f}M {(time.time()-t)/10:.3f}s/step "
          f"mem={torch.cuda.max_memory_allocated()/2**30:.2f}GB", flush=True)
    del m, opt; gc.collect(); torch.cuda.empty_cache(); torch.cuda.reset_peak_memory_stats()
