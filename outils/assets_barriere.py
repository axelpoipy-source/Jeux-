#!/usr/bin/env python3
"""Barrière basse en branches tressées (plessis) et son portillon : la clôture des bêtes (Axel, 24/12 :
« un enclos qu'on peut faire nous avec des petites palissades »). Même assemblage que la palissade de pieux
(data/clotures.json) : une rangée de brins posés tous les 10 pixels fins vers chaque section voisine.

Usage : python3 outils/assets_barriere.py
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


# ------------------------------------------------------------------ le portillon
VUE = (100, 132)
SEUIL = 44                   # sous le seuil, dans la case : le montant de devant y tient en entier
CORDE = [(156, 122, 78), (226, 201, 147)]


def montant(a, x, y, haut=42):
    pieu(a, x - 3, y, haut, 7)
    for y0 in (y - haut + 9, y - haut + 12):      # la corde qui tient le battant
        for k in range(1, 6):
            point(a, x - 3 + k, y0, CORDE[k % 2])


def battant(a, x0, x1, bas, haut=28, fuite=0):
    """Des perches liées, une en travers. fuite : de combien le bout recule vers le fond (ouvert)."""
    n = max(1, x1 - x0)
    rng = random.Random("battant")
    for r in range(4):
        for x in range(x0, x1 + 1):
            y = bas - 4 - r * (haut - 6) // 3 - fuite * (x - x0) // n
            for k, c in enumerate([BOIS[4], BOIS[3], BOIS[2], BOIS[1], NOIR]):
                if k == 1 and rng.random() < 0.15:
                    c = BOIS[2]
                point(a, x, y - 3 + k, c)
    for x in range(x0 + 2, x1 - 4):                # l'écharpe
        y = bas - 4 - (haut - 6) * (x - x0) // n - fuite * (x - x0) // n
        for k, c in enumerate([NOIR, BOIS[3], BOIS[2], BOIS[1], NOIR]):
            point(a, x, y - 2 + k, c)
    for x in (x0 + 1, x1 - 4):                     # les deux perches debout
        y = bas - fuite * (x - x0) // n
        for yy in range(y - haut - 3, y + 1):
            for k, c in enumerate([NOIR, BOIS[4], BOIS[2], BOIS[1], NOIR]):
                point(a, x + k, yy, NOIR if yy in (y, y - haut - 3) else c)


def chant(a, x, y0, y1, haut=28):
    """Le battant fermé vu par son bout : le dessus file vers le fond."""
    for y in range(y0 - haut, y1 + 1):
        for k, c in enumerate([NOIR, BOIS[4], BOIS[3], BOIS[2], BOIS[1], NOIR]):
            if y > y1 - haut:
                c = [NOIR, BOIS[3], BOIS[2], BOIS[1], BOIS[0], NOIR][k]
            elif (y - y0) % 13 == 0:
                c = NOIR if k in (0, 5) else BOIS[1]
            point(a, x - 3 + k, y, c)


def vues():
    """Quarante unités (80 pixels) entre les montants, comme la porte de la palissade."""
    w, h = VUE
    seuil, g, d, m = h - SEUIL, 10, 90, 50
    res = []
    for ouverte in (False, True):
        a = np.zeros((h, w, 4), "uint8")
        if ouverte:
            battant(a, g + 3, g + 24, seuil - 1, fuite=16)
        else:
            battant(a, g + 3, d - 4, seuil - 1)
        montant(a, g, seuil)
        montant(a, d, seuil)
        res.append(a)
    nord, sud = seuil - 40, seuil + 40
    for ouverte in (False, True):
        a = np.zeros((h, w, 4), "uint8")
        montant(a, m, nord)
        if ouverte:
            battant(a, m + 3, m + 40, nord + 3, fuite=-4)
        else:
            chant(a, m, nord + 3, sud - 1)
        res.append(a)
    a = np.zeros((h, w, 4), "uint8")
    montant(a, m, seuil)
    res.append(a)
    return res


def section(n):
    """n brins côte à côte, pour les fenêtres et le livre."""
    im = Image.new("RGBA", (10 * n + 6, BRIN[1]))
    for k in range(n):
        im.alpha_composite(Image.fromarray(brin((k * 3 + 1) % NB)), (k * 10 + 1, 0))
    return im


def cadrer(im, w, h):
    f = Image.new("RGBA", (w, h))
    f.alpha_composite(im, ((w - im.width) // 2, h - im.height))
    return f


def ecrire():
    faits = []
    v = vues()
    for im, nom in [(Image.fromarray(np.concatenate([brin(i) for i in range(NB)], 1)), "barriere_brins"),
                    (Image.fromarray(np.concatenate(v, 1)), "porte_barriere_vues"),
                    (cadrer(section(7), 88, 48), "barriere"),
                    (cadrer(Image.fromarray(v[0]).crop((0, VUE[1] - SEUIL - 46, 100, VUE[1] - SEUIL + 2)), 100, 48), "porte_barriere")]:
        pp.quantifier(im).save(os.path.join(pp.RACINE, "assets/sprites/camp", nom + ".png"))
        faits.append("sprites/camp/%s.png" % nom)
    pp.declarer(faits)


if __name__ == "__main__":
    ecrire()
