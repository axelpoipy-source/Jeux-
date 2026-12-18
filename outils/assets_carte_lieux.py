#!/usr/bin/env python3
"""Lieux de la carte vue de dessus qui n'existaient qu'en vue de côté (18/12, audit de cohérence) :
l'entrée de grotte, vue en 3/4 de dessus. Une butte de gros blocs rocheux, coiffée d'herbe et de
mousse, percée à l'avant d'une bouche sombre où l'on entre ; quelques blocs éboulés devant.
Trois dispositions différentes (pas de doublon).

Usage : python3 outils/assets_carte_lieux.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import BAYER, contour, nouvelle, px, sauver  # noqa: E402

W, H = 80, 56


def _bloc(img, rng, cx, cy, rx, ry, plein):
    """Un gros bloc arrondi : sommet éclairé, flanc en ombre, fissures."""
    for y in range(cy - ry, cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if d > 1.0 or not (0 <= x < W and 0 <= y < H):
                continue
            haut = (y - cy) / ry           # -1 en haut, +1 en bas
            gauche = (x - cx) / rx
            # grain de la roche : bruit doux, pas de trame régulière
            grain = 0.22 * math.sin(x * 1.31 + y * 0.77 + cx) * math.sin(y * 1.17 - x * 0.41 + cy)
            lum = -haut * 0.8 - gauche * 0.35 + grain
            if lum > 0.5:
                c = "gris_5"
            elif lum > 0.15:
                c = "pierre_2"
            elif lum > -0.3:
                c = "pierre_1"
            elif lum > -0.7:
                c = "roche_ombre"
            else:
                c = "gris_2"
            if d > 0.86 and haut > -0.2:
                c = "nuit_2"                # joint sombre entre les blocs
            plein[(x, y)] = c
    # fissure
    fx = cx + rng.randint(-rx // 2, rx // 2)
    for k in range(rng.randint(2, 4)):
        plein[(fx + (k % 2), cy - ry // 2 + k)] = "nuit_2"


def _herbe(img, rng, plein, n):
    """Touffes d'herbe et de mousse sur le haut de la butte."""
    hauts = {}
    for (x, y) in plein:
        if x not in hauts or y < hauts[x]:
            hauts[x] = y
    for _ in range(n):
        x = rng.choice(list(hauts))
        y = hauts[x]
        for k in range(rng.randint(2, 5)):
            xx = x + k - 2
            if xx in hauts:
                yy = hauts[xx] + rng.randint(0, 1)
                plein[(xx, yy)] = "vegetation_3" if k % 2 else "vegetation_2"
                if rng.random() < 0.5:
                    plein[(xx, yy - 1)] = "vegetation_4"


def _bouche(plein, cx, bas, demi, haut):
    """Ouverture de la grotte : arche sombre, plus noire au fond, seuil de terre."""
    for y in range(bas - haut, bas + 1):
        t = (bas - y) / haut               # 0 au sol, 1 en haut de l'arche
        larg = demi * math.sqrt(max(0.0, 1 - t * t))
        for x in range(int(cx - larg), int(cx + larg) + 1):
            prof = abs(x - cx) / max(1.0, larg)
            c = "nuit_1" if prof < 0.65 or t > 0.5 else "nuit_2"
            plein[(x, y)] = c
    # arête claire de l'arche
    for y in range(bas - haut, bas + 1):
        t = (bas - y) / haut
        larg = demi * math.sqrt(max(0.0, 1 - t * t))
        for x in (int(cx - larg) - 1, int(cx + larg) + 1):
            if (x, y) in plein and plein[(x, y)] != "nuit_1":
                plein[(x, y)] = "pierre_2"
    for x in range(int(cx - demi) + 1, int(cx + demi)):
        plein[(x, bas)] = "terre_1" if x % 3 else "terre_2"


DISPOSITIONS = [
    # blocs (cx, cy, rx, ry), bouche (cx, demi-largeur, hauteur), éboulis (x, y, r)
    {"blocs": [(22, 36, 16, 13), (40, 26, 20, 17), (58, 34, 16, 14), (46, 42, 14, 9), (30, 44, 12, 8)],
     "bouche": (40, 10, 14), "eboulis": [(18, 52, 3), (62, 50, 2), (55, 53, 2)]},
    {"blocs": [(30, 28, 22, 18), (54, 32, 17, 15), (18, 40, 12, 10), (44, 44, 16, 8), (64, 46, 10, 6)],
     "bouche": (34, 9, 13), "eboulis": [(58, 53, 3), (14, 52, 2)]},
    {"blocs": [(46, 24, 20, 16), (24, 32, 16, 14), (62, 38, 13, 12), (40, 42, 18, 10), (18, 46, 9, 6)],
     "bouche": (44, 11, 15), "eboulis": [(24, 53, 2), (30, 52, 3), (66, 52, 2)]},
]


def grottes():
    for i, d in enumerate(DISPOSITIONS):
        rng = random.Random(8100 + i)
        img = nouvelle(W, H)
        plein = {}
        # blocs du fond d'abord (les plus hauts), ceux de devant par-dessus
        for b in sorted(d["blocs"], key=lambda b: b[1]):
            _bloc(img, rng, *b, plein)
        _herbe(img, rng, plein, 22)
        cx, demi, haut = d["bouche"]
        bas = max(y for (x, y) in plein if abs(x - cx) < 3) - 1
        _bouche(plein, cx, bas, demi, haut)
        for (x0, y0, r) in d["eboulis"]:
            for y in range(y0 - r, y0 + 1):
                for x in range(x0 - r - 1, x0 + r + 2):
                    if ((x - x0) / (r + 1.2)) ** 2 + ((y - y0) / (r + 0.4)) ** 2 <= 1:
                        plein[(x, y)] = "pierre_2" if y < y0 - r // 2 else "pierre_1"
        for (x, y), c in plein.items():
            if 0 <= x < W and 0 <= y < H:
                px(img, x, y, c)
        contour(img, 0, 0, W, H)
        sauver(img, "sprites/carte/grotte_%d.png" % (i + 1))


if __name__ == "__main__":
    grottes()
