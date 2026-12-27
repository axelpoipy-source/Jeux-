#!/usr/bin/env python3
"""Ce qui défend une cité devant sa palissade (idée 5 de la guerre, 26/12) : le fossé, les pieux croisés et la tour
de guet. Dessins en pixels fins (2 par unité du monde).

- sprites/camp/fosse_defense.png, pieux_croises.png : un raccord par colonne, dans l'ordre de `masques()`
  (outils/assets_canaux.py, le même que scripts/canaux.gd), deux allures par rangée ;
- sprites/camp/fosse_defense_bout.png, pieux_croises_bout.png : un tronçon pour le livre et les icônes ;
- sprites/antiquite/tour_guet.png : la tour, modelée en volume (outils/relief.py) ;

Usage : python3 outils/assets_defenses.py (puis outils/assets_chantiers.py et outils/emprises.py).
"""
import math
import os

import numpy as np
from PIL import Image

import assets_canaux as C
import relief as R
from assets_canaux import CASE, bras, c, h, masques, place
from moulins_relief import bardeaux, bois
from assets_palissade import c as pal
from relief import boite, cone

RACINE = C.RACINE
CAMP = os.path.join(RACINE, "assets", "sprites", "camp")
LEVRE, FOND = 17.0, 11.5            # demi-largeur du fossé avec ses bords, puis de son creux
TERRE, TERRE_C, TERRE_S, TERRE_N = c("6b4f36"), c("8f6e4c"), c("4a3628"), c("291c25")
BOIS_C, BOIS, BOIS_S, BOIS_N = pal("sable_1"), c("7c5e46"), c("4c3e2a"), c("3c282f")
COEUR = pal("sable_2")


def fosse(dirs, allure, cote=CASE):
    """Un fossé à parois raides : la paroi du fond se voit, le reste est dans l'ombre ; la terre sortie fait un bourrelet."""
    a = np.zeros((cote, cote, 4), np.uint8)
    o = cote // 2
    dist = np.full((cote, cote), 1e9)
    loin = np.full((cote + 28, cote + 28), 1e9)            # le même, plus long : la paroi ne s'arrête pas au bord de la case
    for j in range(-14, cote + 14):
        for i in range(-14, cote + 14):
            loin[j + 14, i + 14] = min([place(i - o + .5, j - o + .5, [d], 0.0, 90)[0] for d in dirs] + [place(i - o + .5, j - o + .5, dirs)[0]])
            if 0 <= j < cote and 0 <= i < cote:
                dist[j, i] = place(i - o + .5, j - o + .5, dirs)[0]

    def creux(j, i):
        return loin[j + 14, i + 14] < FOND + 1.6 * (h(i // 4, j // 4, allure, 2) - .5)

    for j in range(cote):
        for i in range(cote):
            d = dist[j, i]
            if creux(j, i) and d < 1e8:
                k = next((k for k in range(1, 12) if not creux(j - k, i)), 0)
                v = h(i // 2, j // 2, allure, 3)
                if k and k <= 9:                      # la paroi du fond, de plus en plus sombre
                    a[j, i] = TERRE if k <= 2 else TERRE_S if k <= 6 or v > .8 else TERRE_N
                    if k == 1:
                        a[j, i] = TERRE_C
                elif not creux(j + 1, i) or not creux(j + 2, i):
                    a[j, i] = TERRE_N
                else:
                    a[j, i] = TERRE_S if v > .72 else TERRE_N
            elif d < LEVRE + 3.0 * (h(i // 3, j // 3, allure, 4) - .5):      # la terre sortie, en mottes
                v = h(i // 3, j // 2, allure, 5)
                if d > LEVRE - 2 and v < .45:
                    continue
                a[j, i] = TERRE_C if v > .62 else TERRE if v > .22 else TERRE_S
                if creux(j - 1, i):
                    a[j, i] = TERRE_C
    return a


def baton(a, x0, y0, x1, y1):
    """Un pieu de trois pixels, écorcé et blanchi à la pointe (x1, y1)."""
    n = int(max(abs(x1 - x0), abs(y1 - y0), 1)) * 2
    debout = abs(y1 - y0) > abs(x1 - x0)
    for k in range(n + 1):
        u = k / n
        x, y = x0 + (x1 - x0) * u, y0 + (y1 - y0) * u
        large = 2 if u < .8 else 1 if u < .93 else 0
        for q in range(-large - 1, large + 2):
            i, j = (int(round(x)) + q, int(round(y))) if debout else (int(round(x)), int(round(y)) + q)
            if not (0 <= j < a.shape[0] and 0 <= i < a.shape[1]):
                continue
            if abs(q) == large + 1:
                if a[j, i, 3] == 0:
                    a[j, i] = BOIS_N
                continue
            a[j, i] = (COEUR if q <= 0 else BOIS_C) if u > .8 else BOIS_C if q < 0 else BOIS if q <= 1 else BOIS_S


def pointes(dirs, allure, cote=CASE):
    """Des pieux épointés croisés sur une perche couchée."""
    a = np.zeros((cote, cote, 4), np.uint8)
    o = cote // 2
    pieux = []
    for n, (dx, dy) in enumerate(dirs if dirs else [(1, 0), (-1, 0)]):
        lg = math.hypot(dx, dy)
        ux, uy = dx / lg, dy / lg
        bout = C.PAS / 2 * lg
        baton_ = [(o + ux * t, o + uy * t) for t in np.arange(0, bout + 1, 1)]
        for x, y in baton_:                                # la perche qui les tient
            for q, t in enumerate((BOIS_C, BOIS, BOIS_S)):
                i, j = int(round(x)), int(round(y)) - 7 + q
                if 0 <= j < cote:
                    a[j, i] = t
        k = 0
        t = 5.0
        while t < bout:
            sens = 1 if (k + n) % 2 else -1
            r = h(k, n, allure, 9)
            px, py = -uy, ux
            x, y = o + ux * t, o + uy * t
            w = 11 + r * 2
            penche = sens * abs(ux) * 8
            pieux.append((y + sens * py * w * .5, x + sens * px * w * .7 - penche, y + sens * py * w * .5, x - sens * px * w * .8 + penche + (r - .5) * 3, y - sens * py * w * .1 - 20 - r * 4))
            t += 9.5
            k += 1
    for _, x0, y0, x1, y1 in sorted(pieux):
        baton(a, x0, y0, x1, y1)
    return a


def planche(peindre):
    return Image.fromarray(np.concatenate([np.concatenate([peindre(bras(m), v) for v in range(2)], 0) for m in masques()], 1))


def bout(peindre):
    v = Image.new("RGBA", (40 * 3 + 32, CASE))
    for k in range(3):
        v.alpha_composite(Image.fromarray(peindre([(1, 0), (-1, 0)], k % 2)).crop((16, 0, 56, CASE)), (16 + k * 40, 0))
    x0, y0, x1, y1 = v.getbbox()
    return v.crop((x0, y0 - (y0 - y1) % 4, x1 + (x0 - x1) % 4, y1))


# ------------------------------------------------------------------ la tour de guet
def tour():
    s = R.Scene()
    e, z1 = 23, 74                                         # demi-écart des poteaux au sol, hauteur du plancher
    for x in (-1, 1):
        for y in (-1, 1):
            s.plus(cone((x * e, y * e, 0), (x * 17, y * 17, z1 + 44), 3.0, 2.3), bois((124, 88, 58), 2, 12, 3))
    def au(z):
        return e + (17 - e) * z / (z1 + 44)
    for z0, z2 in ((6, 36), (38, 68)):                     # les croix qui tiennent les poteaux
        a, b = au(z0), au(z2)
        for c_ in (-1, 1):
            for d in (-1, 1):
                s.plus(cone((d * a, c_ * a, z0), (-d * b, c_ * b, z2), 1.5), bois((104, 72, 48), 2, 12, 5))
                s.plus(cone((c_ * a, d * a, z0), (c_ * b, -d * b, z2), 1.5), bois((104, 72, 48), 2, 12, 6))
    s.plus(boite((0, 0, z1), (25, 25, 1.8)), bois((138, 100, 66), 0, 5, 8))
    for c_ in (-1, 1):                                      # le garde-corps de planches épointées
        for k in range(-3, 4):
            hz = 9.5 + (k % 2) * 1.5
            s.plus(boite((k * 7.1, c_ * 24, z1 + 2 + hz), (3.1, 1.2, hz)), bois((132, 94, 62), 2, 20, 11 + k))
            s.plus(boite((c_ * 24, k * 7.1, z1 + 2 + hz), (1.2, 3.1, hz)), bois((118, 84, 56), 2, 20, 21 + k))
        s.plus(cone((-25, c_ * 25.4, z1 + 12), (25, c_ * 25.4, z1 + 12), 1.2), bois((92, 64, 44), 0, 9))
        s.plus(cone((c_ * 25.4, -25, z1 + 12), (c_ * 25.4, 25, z1 + 12), 1.2), bois((92, 64, 44), 1, 9))
    n = math.hypot(26, 22)
    for c_ in (-1, 1):                                      # le toit de bardeaux
        m = R.rot("x", -c_ * math.degrees(math.atan2(22, 26)))
        centre = (0, c_ * 13.5, z1 + 64 - 11.4)
        s.plus(boite(centre, (30, n / 2 + 1, 1.3), m), bardeaux((0, 0, z1 + 64), (0, c_ * 26 / n, -22 / n), (1, 0, 0), 31 + c_, ((112, 88, 66), (96, 74, 58), (126, 100, 74), (84, 64, 52)), rang=6, larg=5.5))
    s.plus(cone((-31, 0, z1 + 64.6), (31, 0, z1 + 64.6), 1.7), bois((92, 64, 44), 0, 9))
    for y in (-8.5, 8.5):                                   # l'échelle, sur le devant
        s.plus(cone((-9 + y * .55, -34, 0), (-9 + y * .55, -25, z1 + 7), 1.4), bois((150, 110, 72), 2, 9))
    for k in range(9):
        z = 6 + k * 8.4
        y = -34 + 9 * z / (z1 + 7)
        s.plus(cone((-14, y, z), (-4, y, z), 1.1), bois((150, 110, 72), 0, 9))
    return R.rendre(s, (124, 196), ((0, 0, 0), (62, 170)), yaw=-32, pitch=27, ombre=0.35, portee=220, recul=(20, 90, 0.35))


if __name__ == "__main__":
    planche(fosse).save(os.path.join(CAMP, "fosse_defense.png"))
    planche(pointes).save(os.path.join(CAMP, "pieux_croises.png"))
    bout(fosse).save(os.path.join(CAMP, "fosse_defense_bout.png"))
    bout(pointes).save(os.path.join(CAMP, "pieux_croises_bout.png"))
    tour().save(os.path.join(RACINE, "assets", "sprites", "antiquite", "tour_guet.png"))
    print("fossé, pieux et tour")
