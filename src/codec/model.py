"""EnCodec rút gọn cho THOẠI (16 kHz, mono).
Giữ nguyên kiến trúc lõi của facebookresearch/encodec:
  SEANet encoder (CNN + LSTM) -> RVQ (EMA k-means codebooks) -> SEANet decoder.
Bỏ: stereo, 24/48 kHz, LM entropy coding, discriminator GAN (xem REPORT.md).
"""
import math
import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.nn.utils.parametrizations import weight_norm


def conv(ci, co, k, s=1, d=1):
    return weight_norm(nn.Conv1d(ci, co, k, s, dilation=d))


def pad_same(x, k, s, d=1):
    # padding giống encodec/modules/conv.py (non-causal: chia đều 2 bên), len_out = ceil(len/s)
    k_eff = (k - 1) * d + 1
    pad = k_eff - s
    n = x.shape[-1]
    n_frames = (n - k_eff + pad) / s + 1
    extra = (math.ceil(n_frames) - 1) * s + (k_eff - pad) - n
    return F.pad(x, (pad - pad // 2, pad // 2 + extra), mode="reflect" if x.shape[-1] > pad else "constant")


class SConv(nn.Module):
    def __init__(self, ci, co, k, s=1, d=1):
        super().__init__()
        self.c, self.k, self.s, self.d = conv(ci, co, k, s, d), k, s, d

    def forward(self, x):
        return self.c(pad_same(x, self.k, self.s, self.d))


class SConvT(nn.Module):
    def __init__(self, ci, co, k, s):
        super().__init__()
        self.c, self.trim = weight_norm(nn.ConvTranspose1d(ci, co, k, s)), k - s

    def forward(self, x):
        y = self.c(x)
        r = self.trim // 2
        return y[..., self.trim - r: y.shape[-1] - r]


class ResUnit(nn.Module):
    def __init__(self, c, d):
        super().__init__()
        self.b = nn.Sequential(nn.ELU(), SConv(c, c // 2, 3, d=d), nn.ELU(), SConv(c // 2, c, 1))
        self.sc = SConv(c, c, 1)  # true_skip=False như encodec

    def forward(self, x):
        return self.sc(x) + self.b(x)


class LSTM(nn.Module):
    def __init__(self, c, n=2):
        super().__init__()
        self.l = nn.LSTM(c, c, n)

    def forward(self, x):
        y = x.permute(2, 0, 1)
        return (self.l(y)[0] + y).permute(1, 2, 0)


class Encoder(nn.Module):
    def __init__(self, C=32, D=128, ratios=(2, 4, 5, 8)):
        super().__init__()
        L = [SConv(1, C, 7)]
        for r in ratios:  # encoder dùng thứ tự ngược với decoder (encodec: reversed(ratios))
            L += [ResUnit(C, 1), nn.ELU(), SConv(C, 2 * C, 2 * r, r)]
            C *= 2
        L += [LSTM(C), nn.ELU(), SConv(C, D, 7)]
        self.net = nn.Sequential(*L)

    def forward(self, x):
        return self.net(x)


class Decoder(nn.Module):
    def __init__(self, C=32, D=128, ratios=(8, 5, 4, 2)):
        super().__init__()
        C = C * 2 ** len(ratios)
        L = [SConv(D, C, 7), LSTM(C)]
        for r in ratios:
            L += [nn.ELU(), SConvT(C, C // 2, 2 * r, r), ResUnit(C // 2, 1)]
            C //= 2
        L += [nn.ELU(), SConv(C, 1, 7)]
        self.net = nn.Sequential(*L)

    def forward(self, z):
        return self.net(z)


class VQ(nn.Module):
    """Một codebook, cập nhật EMA + khởi tạo k-means + thay code chết (như encodec/core_vq.py)."""

    def __init__(self, dim, K=1024, decay=0.99, eps=1e-5, dead=2):
        super().__init__()
        self.decay, self.eps, self.dead = decay, eps, dead
        self.register_buffer("inited", torch.tensor(False))
        self.register_buffer("embed", torch.randn(K, dim))
        self.register_buffer("size", torch.zeros(K))
        self.register_buffer("embed_avg", self.embed.clone())

    @torch.no_grad()
    def _kmeans(self, x, iters=10):
        K = len(self.embed)  # ít vector hơn K thì lấy mẫu có lặp (như encodec sample_vectors)
        idx = torch.randperm(len(x), device=x.device)[:K] if len(x) >= K else torch.randint(0, len(x), (K,), device=x.device)
        e = x[idx]
        for _ in range(iters):
            idx = torch.cdist(x, e).argmin(1)
            cnt = torch.bincount(idx, minlength=len(e)).float()
            s = torch.zeros_like(e).index_add_(0, idx, x)
            e = torch.where(cnt[:, None] > 0, s / cnt.clamp(min=1)[:, None], e)
        self.embed.copy_(e); self.embed_avg.copy_(e); self.size.fill_(1); self.inited.fill_(True)

    def encode(self, x):  # x: (N, dim)
        return torch.cdist(x, self.embed).argmin(1)

    def forward(self, x):
        if self.training and not self.inited:
            self._kmeans(x)
        idx = self.encode(x)
        q = self.embed[idx]
        if self.training:
            with torch.no_grad():
                oh = F.one_hot(idx, len(self.embed)).type(x.dtype)
                self.size.mul_(self.decay).add_(oh.sum(0), alpha=1 - self.decay)
                self.embed_avg.mul_(self.decay).add_(oh.t() @ x, alpha=1 - self.decay)
                n = self.size.sum()
                sz = (self.size + self.eps) / (n + len(self.embed) * self.eps) * n
                self.embed.copy_(self.embed_avg / sz[:, None])
                dead = self.size < self.dead
                if dead.any():  # thay code chết bằng vector ngẫu nhiên của batch
                    r = x[torch.randint(0, len(x), (int(dead.sum()),), device=x.device)]
                    self.embed[dead] = r; self.embed_avg[dead] = r; self.size[dead] = self.dead
        return q, idx


class RVQ(nn.Module):
    def __init__(self, dim=128, n_q=16, K=1024):
        super().__init__()
        self.layers = nn.ModuleList(VQ(dim, K) for _ in range(n_q))

    def forward(self, z, n_q):
        """z: (B, D, T). Lượng tử lần lượt phần dư qua n_q tầng. Trả về zq (straight-through), commit loss."""
        x = z.permute(0, 2, 1).reshape(-1, z.shape[1])
        res, out, commit = x, torch.zeros_like(x), 0.0
        for vq in self.layers[:n_q]:
            q, _ = vq(res.detach() if self.training else res)
            commit = commit + F.mse_loss(res, q.detach())
            out = out + q
            res = res - q.detach()
        zq = out.reshape(z.shape[0], z.shape[2], -1).permute(0, 2, 1)
        return z + (zq - z).detach(), commit


class EncodecSpeech(nn.Module):
    SR, HOP = 16000, 320  # 50 khung/giây

    def __init__(self, C=32, D=128, n_q=16, K=1024):
        super().__init__()
        self.enc, self.dec, self.rvq = Encoder(C, D), Decoder(C, D), RVQ(D, n_q, K)
        self.n_q, self.bits = n_q, int(math.log2(K))

    def kbps(self, n_q):
        return n_q * self.bits * self.SR / self.HOP / 1000

    def forward(self, x, n_q=None):
        n_q = n_q or self.n_q
        z = self.enc(x)
        zq, commit = self.rvq(z, n_q)
        return self.dec(zq)[..., : x.shape[-1]], commit, z, zq


if __name__ == "__main__":  # self-check hình dạng + bitrate
    m = EncodecSpeech(C=16, n_q=4)
    x = torch.randn(2, 1, 16000)
    y, c, z, zq = m(x)
    assert y.shape == x.shape and z.shape == (2, 128, 50), (y.shape, z.shape)
    assert m.kbps(8) == 4.0
    print("ok params=%.2fM" % (sum(p.numel() for p in m.parameters()) / 1e6))
