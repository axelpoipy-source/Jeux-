"""Le poil des bêtes, peint : des mèches couchées le long de u, claires au bout, sombres dessous. Se raccorde sans couture.
Gris : la clarté (0,5 = la couleur de la robe). python3 pelage_peint.py ../../assets/shaders/relief/bruits"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from sols_peints import toile, poly, N


def pelage(r):
    im, d = toile(86)
    n = 15000
    for i in range(n):
        u = i / n
        o, a, l, w = r.uniform(0, N, 2), r.normal(0, .13), r.uniform(46, 120), r.uniform(2.2, 4.6)
        k = r.normal(0, .16)
        pts = np.array([o + np.array([np.cos(a + k * t), np.sin(a + k * t)]) * l * t for t in np.linspace(0, 1, 6)])
        g = np.gradient(pts, axis=0)
        g /= np.linalg.norm(g, axis=1)[:, None]
        nn = np.stack([-g[:, 1], g[:, 0]], 1) * (w * np.array([.5, 1, 1, .8, .5, 0]))[:, None]
        c = 92 + 34 * u + r.normal(0, 15)
        poly(d, np.concatenate([pts - nn, (pts + nn)[::-1]]), c - 26)                    # l'ombre sous la mèche
        poly(d, np.concatenate([pts - nn * .55, (pts + nn)[::-1]]), c)
        poly(d, np.concatenate([pts[2:], (pts + nn * .7)[2:][::-1]]), c + 24)            # sa pointe accroche la lumière
    im = im.resize((N, N), Image.LANCZOS)
    x = np.asarray(im).astype(float)
    return Image.fromarray(np.clip((x - x.mean()) * 1.05 + 127.5, 0, 255).astype(np.uint8))


if __name__ == "__main__":
    pelage(np.random.default_rng(5)).save(sys.argv[1] + "/pelage_peint.png")
