"""Redessine au trait net les images lisses de l'interface (assets/lisse/), sans en changer la taille : à lancer après
lisser.py, sur les images qu'il vient de refaire. Un réseau de dessin (Real-ESRGAN « anime 6B », licence BSD-3, poids :
github.com/xinntao/Real-ESRGAN, version v0.2.2.4) les agrandit quatre fois, puis on les réduit : plus une marche
d'escalier, des contours francs. Demande torch.
python affiner.py poids.pth sortie/ [début de chemin sous assets/lisse/ …]   (« . » en sortie : sur place)"""
import os
import sys
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
from PIL import Image
from scipy.ndimage import gaussian_filter

L = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/lisse")
GRAND = 1.0e6                       # au-delà (les sols de l'atelier), on part d'une image deux fois plus petite
CARRE = 384


class Bloc(nn.Module):
    def __init__(s, n=64, g=32):
        super().__init__()
        for i in range(5):
            setattr(s, f"conv{i + 1}", nn.Conv2d(n + i * g, g if i < 4 else n, 3, 1, 1))

    def forward(s, x):
        o = [x]
        for i in range(4):
            o.append(F.leaky_relu(getattr(s, f"conv{i + 1}")(torch.cat(o, 1)), .2))
        return s.conv5(torch.cat(o, 1)) * .2 + x


class Trio(nn.Module):
    def __init__(s):
        super().__init__()
        s.rdb1, s.rdb2, s.rdb3 = Bloc(), Bloc(), Bloc()

    def forward(s, x):
        return s.rdb3(s.rdb2(s.rdb1(x))) * .2 + x


class Reseau(nn.Module):
    def __init__(s):
        super().__init__()
        c = lambda a, b: nn.Conv2d(a, b, 3, 1, 1)
        s.conv_first, s.body, s.conv_body = c(3, 64), nn.Sequential(*[Trio() for _ in range(6)]), c(64, 64)
        s.conv_up1, s.conv_up2, s.conv_hr, s.conv_last = c(64, 64), c(64, 64), c(64, 64), c(64, 3)

    def forward(s, x):
        l = lambda y: F.leaky_relu(y, .2)
        f = s.conv_first(x)
        f = f + s.conv_body(s.body(f))
        f = l(s.conv_up1(F.interpolate(f, scale_factor=2)))
        f = l(s.conv_up2(F.interpolate(f, scale_factor=2)))
        return s.conv_last(l(s.conv_hr(f)))


@torch.no_grad()
def quadruple(r, a):
    """a : image de 0 à 1 ; par carrés qui se recouvrent, pour ne pas manquer de mémoire."""
    m = 12
    h, w = a.shape[:2]
    P = np.pad(a, ((m, m), (m, m), (0, 0)), "edge").astype(np.float32)
    o = np.zeros((h * 4, w * 4, 3), np.float32)
    for y in range(0, h, CARRE):
        for x in range(0, w, CARRE):
            b, d = min(CARRE, h - y), min(CARRE, w - x)
            t = torch.from_numpy(P[y:y + b + 2 * m, x:x + d + 2 * m].copy()).permute(2, 0, 1)[None]
            o[y * 4:(y + b) * 4, x * 4:(x + d) * 4] = r(t)[0].permute(1, 2, 0).clamp(0, 1).numpy()[m * 4:-m * 4, m * 4:-m * 4]
    return o


def reduire(a, k):
    return a.reshape(a.shape[0] // k, k, a.shape[1] // k, k, -1).mean((1, 3))


def affiner(r, im):
    a = np.asarray(im.convert("RGBA")).astype(np.float64) / 255
    k = 4
    if im.width * im.height > GRAND and im.width % 2 == 0 and im.height % 2 == 0:
        p = reduire(np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], 2), 2)
        a, k = np.concatenate([p[..., :3] / np.maximum(p[..., 3:], .004), p[..., 3:]], 2).clip(0, 1), 2
    al = a[..., 3:]
    if al.min() > .99:
        return Image.fromarray((reduire(quadruple(r, a[..., :3]), k) * 255).round().astype(np.uint8), "RGB").convert("RGBA")
    # la couleur du dessin déborde sous son contour : le réseau n'y voit pas de faux bord
    c, reste = a[..., :3] * al, 1 - al
    for s in (1, 2.5, 6):
        w = gaussian_filter(al, (s, s, 0))
        c += reste * np.clip(w * 4, 0, 1) * gaussian_filter(a[..., :3] * al, (s, s, 0)) / np.maximum(w, 1e-4)
        reste = reste * (1 - np.clip(w * 4, 0, 1))
    c += reste * (a[..., :3] * al).sum((0, 1)) / max(al.sum(), 1e-3)
    C = quadruple(r, c.clip(0, 1))
    # un voile (ombre, lueur) garde sa douceur : seul un contour franc se redessine
    franc = ((al < .03) | (al > .97)).mean() > .55
    A = quadruple(r, np.repeat(al, 3, 2)).mean(2, keepdims=True) if franc else np.asarray(Image.fromarray((al[..., 0] * 255).astype(np.uint8)).resize((a.shape[1] * 4, a.shape[0] * 4), Image.BICUBIC))[..., None] / 255.
    A = np.where(A < .02, 0, np.where(A > .98, 1, A))
    q = reduire(np.concatenate([C * A, A], 2), k)
    return Image.fromarray((np.concatenate([q[..., :3] / np.maximum(q[..., 3:], .004), q[..., 3:]], 2).clip(0, 1) * 255).round().astype(np.uint8), "RGBA")


def ecrire(im, d):
    petit = im.width * im.height < 70 * 70
    os.makedirs(os.path.dirname(d), exist_ok=True)
    im.save(d, "WEBP", quality=100 if petit else 88, lossless=petit, alpha_quality=95, method=5)


if __name__ == "__main__":
    torch.set_num_threads(int(os.environ.get("FILS", 4)))
    r = Reseau()
    r.load_state_dict(torch.load(sys.argv[1], weights_only=True)["params_ema"])
    r.eval()
    sortie = L if sys.argv[2] == "." else sys.argv[2]
    l = []
    for d, _, fs in os.walk(L):
        for f in fs:
            p = os.path.join(d, f)
            n = os.path.relpath(p, L)
            if f.endswith(".lisse") and any(n.startswith(x) for x in sys.argv[3:] or ["ui/", "props/"]):
                w, h = Image.open(p).size
                l.append((w * h, n))
    for _, n in sorted(l):
        d = os.path.join(sortie, n)
        if sortie != L and os.path.exists(d):
            continue
        ecrire(affiner(r, Image.open(os.path.join(L, n))), d)
    print(len(l), "images")
