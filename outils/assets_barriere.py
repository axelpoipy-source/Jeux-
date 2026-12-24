#!/usr/bin/env python3
"""Barrière basse en branches tressées (plessis) et son portillon : la clôture des bêtes (Axel, 24/12 :
« un enclos qu'on peut faire nous avec des petites palissades »). Même assemblage que la palissade de pieux
(data/clotures.json) : une rangée de brins posés tous les 10 pixels fins vers chaque section voisine.

Usage : python3 outils/assets_barriere.py [planche]
"""
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixellab"))
import palette_pl as pp  # noqa: E402

BRIN = (14, 44)
NB = 6
PIED = 2                     # le pied, au-dessus du bas de la cellule
NOIR = (38, 25, 24)
BOIS = [(74, 54, 40), (107, 79, 54), (143, 110, 76), (184, 151, 112), (226, 201, 147)]
OSIER = [[(85, 52, 35), (122, 75, 47), (156, 103, 64), (189, 140, 94)],
         [(74, 54, 40), (107, 79, 54), (143, 110, 76), (200, 164, 104)],
         [(78, 70, 50), (116, 104, 70), (152, 138, 94), (196, 180, 130)]]
RANGS = 6                    # branches tressées l'une sur l'autre
EPAIS = 4


def point(a, x, y, c):
    if 0 <= x < a.shape[1] and 0 <= y < a.shape[0]:
        a[y, x] = tuple(c) + (255,)


def pieu(a, x, bas, haut, large=5):
    """Un piquet écorcé, taillé en pointe claire, éclairé d'en haut à gauche."""
    tons = [NOIR, BOIS[3], BOIS[2], BOIS[1], NOIR] if large == 5 else [NOIR, BOIS[4], BOIS[3], BOIS[2], BOIS[2], BOIS[1], NOIR]
    for y in range(bas - haut, bas + 1):
        d = y - (bas - haut)
        for k in range(large):
            if d < 3 and (k < 2 - d // 2 or k > large - 3 + d // 2):
                continue
            c = tons[k]
            if d == 0 or y == bas:
                c = NOIR
            elif d < 4 and 0 < k < large - 1:
                c = BOIS[4]
            elif (y * 7 + k * 3) % 11 == 0 and 0 < k < large - 1:
                c = BOIS[1]
            point(a, x + k, y, c)


def branche(a, y, x0, x1, teinte, rng):
    """Une branche couchée : dessus clair, dessous sombre, un nœud de temps en temps."""
    for x in range(x0, x1):
        for k, c in enumerate([teinte[3], teinte[2], teinte[1], NOIR]):
            if k == 0 and rng.random() < 0.25 or k == 1 and rng.random() < 0.12:
                c = teinte[1 if k else 2]
            point(a, x, y + k, c)


def brin(i):
    """Un piquet au milieu, les branches passent tantôt devant, tantôt derrière."""
    rng = random.Random("brin%d" % i)
    l, h = BRIN
    a = np.zeros((h, l, 4), "uint8")
    bas = h - 1 - PIED
    haut = 36 + rng.randint(-2, 3)
    x = 4 + rng.randint(0, 1)
    rangs = [(bas - 5 - EPAIS * r, OSIER[(r * 2 + rng.randint(0, 1)) % 3]) for r in range(RANGS)]
    for r, (y, t) in enumerate(rangs):
        branche(a, y - 2, 0, l, t, rng)
    # le piquet revient devant une branche sur deux
    b = np.zeros_like(a)
    pieu(b, x, bas, haut)
    for r, (y, t) in enumerate(rangs):
        if (r + i) % 2 == 0:
            b[y - 2:y + 2, :] = 0
    m = b[..., 3] > 0
    a[m] = b[m]
    if i % 3 == 1:            # un rameau dépasse du tressage
        y = rangs[-1][0] - 3
        for k in range(3):
            point(a, l - 5 + k, y - k, OSIER[0][1])
            point(a, l - 4 + k, y - k, NOIR)
    return a


def rangee():
    return np.concatenate([brin(i) for i in range(NB)], 1)


if __name__ == "__main__":
    r = Image.fromarray(rangee())
    o = Image.new("RGBA", (300, 220), (116, 130, 74, 255))
    cells = [r.crop((i * 14, 0, i * 14 + 14, 44)) for i in range(NB)]
    pts = [(40 + 10 * i, 60) for i in range(17)] + [(40, 60 + 10 * i) for i in range(1, 12)] + [(200, 60 + 10 * i) for i in range(1, 12)] + [(40 + 10 * i, 170) for i in range(17)] + [(230 + 10 * i, 80 + 10 * i) for i in range(5)]
    for n, (x, y) in enumerate(sorted(pts, key=lambda p: (p[1], p[0]))):
        c = cells[(n * 7 + n // 3) % NB]
        o.alpha_composite(c, (x - 7, y - 42))
    o.resize((1200, 880), 0).save("/tmp/b.png")
