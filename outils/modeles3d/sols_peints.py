"""Deux textures de sol dessinées, qui se raccordent sans couture : brins d'herbe vus d'en haut, terre à cailloux et craquelures.
Gris : la clarté (0,5 = la couleur du terrain). python3 sols_peints.py assets/shaders/relief/bruits"""
import sys
import numpy as np
from PIL import Image, ImageDraw
N, K = 1024, 2
def toile(fond):
    im = Image.new("L", (N * K, N * K), fond); return im, ImageDraw.Draw(im)
def poly(d, p, c):
    p = np.array(p) * K
    x0, y0, x1, y1 = p[:, 0].min(), p[:, 1].min(), p[:, 0].max(), p[:, 1].max()
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            q = p + (i * N * K, j * N * K)
            if x1 + i * N * K > 0 and x0 + i * N * K < N * K and y1 + j * N * K > 0 and y0 + j * N * K < N * K:
                d.polygon([tuple(z) for z in q], fill=int(np.clip(c, 0, 255)))
def herbe(r):
    im, d = toile(74)
    n = 9000
    for i in range(n):
        u = i / n
        o = r.uniform(0, N, 2); a = r.uniform(0, 2 * np.pi); l = r.uniform(26, 58); w = r.uniform(2.6, 4.6)
        k = r.uniform(-.9, .9); pts = []
        for t in np.linspace(0, 1, 6):
            b = a + k * t; pts.append(o + np.array([np.cos(b), np.sin(b)]) * l * t)
        pts = np.array(pts); g = np.gradient(pts, axis=0); g /= np.linalg.norm(g, axis=1)[:, None]
        nn = np.stack([-g[:, 1], g[:, 0]], 1) * (w * np.array([.6, 1, 1, .8, .5, 0]))[:, None]
        c = 74 + 84 * u + r.uniform(-16, 16)
        poly(d, np.concatenate([pts - nn, (pts + nn)[::-1]]), c)
        poly(d, np.concatenate([pts, (pts + nn)[::-1]]), c + 20)
    return im
def terre(r):
    im, d = toile(122)
    for _ in range(500):
        o = r.uniform(0, N, 2); s = r.uniform(18, 60); a = np.sort(r.uniform(0, 6.283, 11))
        poly(d, o + np.stack([np.cos(a) * 1.5, np.sin(a)], 1) * s * r.uniform(.75, 1, (11, 1)), 122 + r.uniform(-9, 10))
    for _ in range(110):                                     # craquelures
        o = r.uniform(0, N, 2); a = r.uniform(0, 6.283); p = [o]
        for _ in range(r.integers(4, 9)):
            a += r.uniform(-.7, .7); p.append(p[-1] + np.array([np.cos(a), np.sin(a)]) * r.uniform(9, 22))
        p = np.array(p); g = np.gradient(p, axis=0); g /= np.linalg.norm(g, axis=1)[:, None]
        m = np.stack([-g[:, 1], g[:, 0]], 1) * (np.sin(np.linspace(0, np.pi, len(p))) * 1.7)[:, None]
        poly(d, np.concatenate([p - m, (p + m)[::-1]]), 84)
    for _ in range(420):                                     # cailloux : ombre, corps, facette au soleil
        o = r.uniform(0, N, 2); s = 3 + 13 * r.uniform() ** 3; a = np.sort(r.uniform(0, 6.283, 8)); q = np.stack([np.cos(a) * 1.2, np.sin(a)], 1) * s * r.uniform(.8, 1, (8, 1))
        c = r.uniform(118, 156)
        poly(d, o + q * 1.08 + s * .28, 78); poly(d, o + q, c); poly(d, o + q * .62 - s * .16, c + 24)
    return im
def roche(r):
    """Des éclats : chaque facette a sa clarté, une arête claire d'un côté, une fente sombre de l'autre."""
    im, d = toile(126)
    for i in range(1500):
        o = r.uniform(0, N, 2); s = r.uniform(12, 74) * (1 - .55 * i / 1500); m = r.integers(5, 8)
        a = np.sort(r.uniform(0, 6.283, m)); q = np.stack([np.cos(a) * 1.25, np.sin(a)], 1) * s * r.uniform(.7, 1, (m, 1))
        c = 126 + r.uniform(-15, 13)
        poly(d, o + q * 1.03 + s * .045, 92); poly(d, o + q * 1.02 - s * .03, 158); poly(d, o + q, c)
    for _ in range(60):
        o = r.uniform(0, N, 2); a = r.uniform(0, 6.283); p = [o]
        for _ in range(r.integers(5, 12)):
            a += r.uniform(-.8, .8); p.append(p[-1] + np.array([np.cos(a), np.sin(a)]) * r.uniform(14, 36))
        p = np.array(p); g = np.gradient(p, axis=0); g /= np.linalg.norm(g, axis=1)[:, None]
        m = np.stack([-g[:, 1], g[:, 0]], 1) * (np.sin(np.linspace(0, np.pi, len(p))) * 2.6)[:, None]
        poly(d, np.concatenate([p - m + 2, (p + m)[::-1] + 2]), 160); poly(d, np.concatenate([p - m, (p + m)[::-1]]), 62)
    return im
def ecorce(r):
    """Des plaques en long, séparées de fentes ; une arête claire à gauche."""
    im, d = toile(70)
    for i in range(1500):
        o = r.uniform(0, N, 2); h = r.uniform(34, 110); w = r.uniform(7, 17); t = np.linspace(-1, 1, 7)
        b = np.cumsum(r.uniform(-2.6, 2.6, 7)); e = w * (1 - np.abs(t) ** 3 * .75) * r.uniform(.8, 1.1, 7)
        g = np.stack([b - e, t * h], 1); k = np.stack([b + e, t * h], 1); c = 124 + r.uniform(-20, 18)
        poly(d, o + np.concatenate([g, k[::-1]]) + (3, 2), 66); poly(d, o + np.concatenate([g, k[::-1]]), c)
        poly(d, o + np.concatenate([g, (g + (w * .32, 0))[::-1]]), c + 26)
    return im
if __name__ == "__main__":
    for nom, f in (("herbe_peinte", herbe), ("terre_peinte", terre), ("roche_peinte", roche), ("ecorce_peinte", ecorce)):
        f(np.random.default_rng(7)).resize((N, N), Image.LANCZOS).save(f"{sys.argv[1]}/{nom}.png", optimize=True)
