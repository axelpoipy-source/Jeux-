#!/usr/bin/env python3
"""La houe (demande d'Axel du 24/12 : un outil pour bêcher la terre), dessinée par code faute de crédit
PixelLab : une lame de pierre polie, ligaturée en équerre au bout d'un manche de bois.

Écrit sa pièce de la peau (props/atelier/houe_0.png et son miroir _1), dans les couleurs de la palette
PixelLab. Le reste en est tiré par les scripts communs :
  python3 outils/assets_houe.py && python3 outils/dessins_objets.py && python3 outils/outils_en_main.py
"""
import os, sys
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.join(ICI, "pixellab")]
from assets_baton_fouir import BOIS  # noqa: E402
from assets_champs import declarer, rvb  # noqa: E402
from dessins_objets import piece, ASSETS  # noqa: E402

N = 64
PIERRE = rvb("393738", "525c62", "677280", "738581", "9d968d", "dbdcd2")
LIEN = rvb("4c2b27", "7c5e46", "b59c80")
NOIR = (16, 5, 3)


def cerne(im, dedans):
    """Contour sombre d'un pixel, à l'extérieur de la forme."""
    p = np.pad(dedans, 1)
    v = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    im[v & ~dedans] = NOIR + (255,)
    im[dedans, 3] = 255


def dessiner():
    rng = np.random.default_rng(1224)
    y, x = np.mgrid[:N, :N] + 0.5
    im = np.zeros((N, N, 4), "uint8")
    # le manche : du bas à gauche vers le haut à droite, un peu tors
    t = ((x - 5) + (59 - y)) / np.sqrt(2) / 66.0
    u = ((x - 5) - (59 - y)) / np.sqrt(2) + 1.3 * np.sin(t * 5.0)
    r = 2.7 + 0.35 * np.sin(t * 15) + 0.9 * np.exp(-((t - 0.02) / 0.04) ** 2) + 1.5 * np.exp(-((t - 0.97) / 0.07) ** 2)
    manche = (np.abs(u) < r) & (t > 0) & (t < 1.0)
    lum = 0.62 - 0.42 * u / r + 0.16 * np.sin(u * 2.4 + 3 * np.sin(t * 9)) + rng.normal(0, 0.05, (N, N))
    im[manche, :3] = np.array(BOIS)[np.clip(lum * 5.4, 0, 5).astype(int)][manche]
    cerne(im, manche)
    # la lame : en équerre, elle redescend vers la droite et s'élargit jusqu'au tranchant
    ax, ay = 47.0, 11.0
    dx, dy = np.cos(np.radians(62)), np.sin(np.radians(62))
    s = (x - ax) * dx + (y - ay) * dy
    w = -(x - ax) * dy + (y - ay) * dx - 0.012 * s * s * np.sign(1)
    larg = 3.6 + 0.17 * np.clip(s, 0, 40)
    fin = 30 - 0.10 * w * w                    # le tranchant est arrondi
    lame = (s > -6) & (s < fin) & (np.abs(w) < larg)
    bosse = np.sin(x * 0.55 + 2 * np.sin(y * 0.31)) * 0.5 + rng.normal(0, 0.35, (N, N))
    l2 = 2.6 + 1.7 * w / larg + 0.45 * bosse - 0.4 * (s < 2)
    l2 = np.where(s > fin - 4.0, l2 + 1.5, l2)   # poli, il accroche la lumière
    cerne(im, lame)
    im[lame, :3] = np.array(PIERRE)[np.clip(l2, 0, 5).astype(int)][lame]
    # la ligature, en croix sur l'emmanchure
    for a0, a1 in (((41, 9), (55, 17)), ((43, 18), (54, 7)), ((40, 13), (53, 21))):
        a0, a1 = np.array(a0, float), np.array(a1, float)
        q = np.clip(((x - a0[0]) * (a1 - a0)[0] + (y - a0[1]) * (a1 - a0)[1]) / ((a1 - a0) ** 2).sum(), 0, 1)
        d = np.hypot(x - a0[0] - q * (a1 - a0)[0], y - a0[1] - q * (a1 - a0)[1])
        plein = im[..., 3] > 0
        im[(d < 2.1) & plein, :3] = NOIR
        im[(d < 1.35) & plein, :3] = LIEN[1]
        haut = (d < 1.35) & (np.roll(d, 1, 0) >= 1.35) & plein
        im[haut, :3] = LIEN[2]
    im = Image.fromarray(im)
    return im.crop(im.getbbox())


def main():
    im = dessiner()
    rels = ["props/atelier/houe_%d.png" % i for i in (0, 1)]
    piece(im).save(os.path.join(ASSETS, rels[0]))
    piece(im.transpose(Image.FLIP_LEFT_RIGHT)).save(os.path.join(ASSETS, rels[1]))
    declarer(rels)
    print("houe :", im.size)


if __name__ == "__main__":
    main()
