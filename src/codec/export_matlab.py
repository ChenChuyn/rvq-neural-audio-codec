"""Xuất checkpoint sang .mat cho demo MATLAB (src/demo/): gộp weight_norm, kèm một cặp vào/ra tham chiếu.
python export_matlab.py --ckpt runs/C32_v5b/model.pt --wav <câu test 16 kHz> --out codec_C32_v5b.mat"""
import argparse
import soundfile as sf
import torch
from scipy.io import savemat
from torch.nn.utils import parametrize
from model import EncodecSpeech


@torch.no_grad()
def main():
    p = argparse.ArgumentParser()
    p.add_argument("--ckpt", required=True)
    p.add_argument("--wav", required=True)
    p.add_argument("--out", required=True)
    a = p.parse_args()
    s = torch.load(a.ckpt, map_location="cpu", weights_only=True)
    m = EncodecSpeech(C=s["C"], n_q=s["n_q"]).eval()
    m.load_state_dict(s["model"])
    for mod in m.modules():  # weight = g * v / ||v|| -> trọng số thường
        if parametrize.is_parametrized(mod):
            parametrize.remove_parametrizations(mod, "weight")
    W = {k.replace(".", "_"): v.numpy() for k, v in m.state_dict().items()
         if not k.endswith(("embed_avg", "size", "inited"))}
    x, sr = sf.read(a.wav, dtype="float32", always_2d=True)
    assert sr == 16000
    x = torch.from_numpy(x[:32000, 0])[None, None]
    x = x / x.abs().max() * 0.9
    z = m.enc(x)
    res, idx = z[0].T, []
    for vq in m.rvq.layers:
        i = vq.encode(res); idx.append(i); res = res - vq.embed[i]
    ref = {"x": x.flatten().numpy(), "z": z[0].numpy(), "idx": torch.stack(idx).numpy()}
    for nq in (4, 16):
        zq = sum(vq.embed[i] for vq, i in zip(m.rvq.layers, idx[:nq]))
        ref[f"y{nq}"] = m.dec(zq.T[None])[..., : x.shape[-1]].flatten().numpy()
    savemat(a.out, {"W": W, "ref": ref, "C": s["C"], "n_q": s["n_q"]}, do_compression=True)
    print("ok", len(W), "tensors ->", a.out)


if __name__ == "__main__":
    main()
