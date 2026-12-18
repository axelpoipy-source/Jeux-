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


# ---------------------------------------------------------------- carcasses
def _os_ligne(plein, x0, y0, x1, y1, c="gris_5", ombre="gris_4"):
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    for k in range(n + 1):
        x = round(x0 + (x1 - x0) * k / n)
        y = round(y0 + (y1 - y0) * k / n)
        plein.setdefault((x, y + 1), ombre)
        plein[(x, y)] = c


def carcasse(nom, w, h, longueur, cotes, crane, tete, graine, peau=None):
    """Carcasse d'une bête morte depuis longtemps, couchée sur le flanc, vue de dessus en 3/4 :
    colonne vertébrale, arceaux des côtes, bassin, pattes éparses, crâne (cornes ou bois),
    parfois un lambeau de peau séchée. tete : « cornes », « bois » ou « rien »."""
    rng = random.Random(graine)
    img = nouvelle(w, h)
    plein = {}
    x0 = (w - longueur) // 2
    y = h // 2 + 1
    # ombre de terre foulée sous la bête
    for yy in range(y - 3, y + 6):
        for xx in range(x0 - 2, x0 + longueur + 3):
            if ((xx - w / 2) / (longueur / 2 + 3)) ** 2 + ((yy - y - 1) / 4.5) ** 2 <= 1 and BAYER[yy % 4][xx % 4] < 6:
                plein[(xx, yy)] = "terre_2"
    if peau:
        for yy in range(y - 2, y + 4):
            for xx in range(x0 + longueur // 3, x0 + longueur // 3 + peau):
                if (xx + yy) % 4:
                    plein[(xx, yy)] = "roux_2" if BAYER[yy % 4][xx % 4] < 8 else "roux_3"
    # colonne
    for x in range(x0, x0 + longueur):
        plein[(x, y + 1)] = "gris_4"
        plein[(x, y)] = "gris_5" if x % 2 else "sable_3"
    # côtes : arceaux qui se dressent au-dessus de la colonne
    for k in range(cotes):
        x = x0 + longueur // 4 + k * 2
        hauteur = 4 + (2 if 1 < k < cotes - 2 else 0)
        for t in range(hauteur):
            plein[(x + (1 if t > hauteur - 2 else 0), y - 1 - t)] = "gris_5" if t < hauteur - 1 else "sable_3"
        plein[(x + 1, y - hauteur)] = "gris_4"
    # bassin et pattes
    _os_ligne(plein, x0, y - 1, x0 + 2, y + 1)
    for (px0, py0, dx, dy) in [(x0 + 1, y + 2, -4, 3), (x0 + 3, y + 2, 1, 4),
                               (x0 + longueur - 6, y + 2, -2, 4), (x0 + longueur - 4, y + 1, 3, 4)]:
        _os_ligne(plein, px0, py0, px0 + dx, py0 + dy)
        plein[(px0 + dx, py0 + dy)] = "sable_3"
    # crâne au bout de la colonne
    cx = x0 + longueur + 1
    for (dx, dy) in [(0, -1), (1, -1), (2, -1), (0, 0), (1, 0), (2, 0), (3, 0), (1, 1), (2, 1), (3, 1), (4, 1)]:
        plein[(cx + dx, y + dy)] = "gris_5"
    plein[(cx + 1, y)] = "nuit_2"          # orbite
    plein[(cx + 4, y + 2)] = "gris_4"
    if tete == "cornes":
        _os_ligne(plein, cx, y - 2, cx - 2, y - 5, "sable_3", "gris_3")
        _os_ligne(plein, cx - 2, y - 5, cx, y - 7, "sable_3", "gris_3")
        _os_ligne(plein, cx + 2, y - 2, cx + 4, y - 5, "sable_2", "gris_3")
    elif tete == "bois":
        for sens in (-1, 1):
            base = cx + 1 + sens
            _os_ligne(plein, base, y - 2, base + sens * 3, y - 8, "terre_4", "terre_2")
            for k in range(3):
                yy = y - 4 - k * 2
                xx = base + sens * (1 + k)
                _os_ligne(plein, xx, yy, xx + sens * 2, yy - 2, "terre_4", "terre_2")
    # quelques os épars
    for _ in range(2):
        xx = rng.randint(2, w - 6)
        yy = rng.randint(y + 3, h - 2)
        _os_ligne(plein, xx, yy, xx + 3, yy)
    for (x, yy), c in plein.items():
        if 0 <= x < w and 0 <= yy < h:
            px(img, x, yy, c)
    # contour sur les os seuls (la terre foulée se fond dans l'herbe)
    os_img = nouvelle(w, h)
    for (x, yy), c in plein.items():
        if 0 <= x < w and 0 <= yy < h and c not in ("terre_2",):
            px(os_img, x, yy, c)
    contour(os_img, 0, 0, w, h)
    sol = nouvelle(w, h)
    for (x, yy), c in plein.items():
        if 0 <= x < w and 0 <= yy < h and c == "terre_2":
            px(sol, x, yy, c)
    sol.alpha_composite(os_img)
    sauver(sol, "sprites/carte/%s.png" % nom)


def carcasses():
    carcasse("carcasse_aurochs", 48, 22, 26, 9, True, "cornes", 9101, peau=7)
    carcasse("carcasse_cerf", 44, 24, 22, 8, True, "bois", 9102)
    carcasse("carcasse_cheval", 46, 20, 26, 10, True, "rien", 9103, peau=5)


if __name__ == "__main__":
    grottes()
    carcasses()
