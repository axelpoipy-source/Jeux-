#!/usr/bin/env python3
"""Trou d'eau du camp (demande d'Axel, 22/12 : que la tribu ait à boire) : un trou creusé à la main,
bordé de pierres, l'eau de la nappe qui affleure au fond, le bâton à fouir planté dans la terre
rejetée. Trois images : l'eau y miroite doucement (la première sert de modèle au chantier).

Dessiné par code, PixelLab étant à zéro le 22/12, dans les teintes de ses pierres et de son puits.
Pixels fins natifs (2 par unité du monde). Usage : python3 outils/assets_trou_eau.py, puis
outils/assets_chantiers.py (pièces du montage) et outils/emprises.py."""
import json
import math
import os

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SORTIE = "sprites/camp/trou_eau.png"
L, H = 72, 48
IMAGES = 3
CX, CY, RX, RY = 31.0, 29.5, 25.5, 12.0          # cercle des pierres

CONTOUR = "1e1514"
PIERRE = ["32261e", "4b4847", "624f46", "7b6a5c", "96836f", "b09a80", "c4b094"]
TERRE = ["210c10", "321d0d", "3c3227", "513b25", "633b22"]
BOIS = ["321d0d", "513b25", "7a5232", "966b42"]
EAU = ["1a202f", "444d5d", "3e6a78", "7fa8ad", "aecde4"]
MOUSSE = ["455323", "618038"]


def _palette():
    cols = []
    for n in ("prehistoire", "prehistoire_pixellab"):
        d = json.load(open(os.path.join(RACINE, "data/palettes/%s.json" % n), encoding="utf-8"))["couleurs"]
        cols += [v for k, v in d.items() if not k.startswith("feu")]
    return np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in cols])


PAL = _palette()


def teinte(h):
    """La couleur de la palette la plus proche de h."""
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)])
    return tuple(int(v) for v in PAL[(((PAL - c) ** 2) @ np.array([3, 6, 2])).argmin()]) + (255,)


def pose(img, x, y, h):
    if 0 <= x < L and 0 <= y < H:
        img[y, x] = teinte(h)


def pierre(img, x, y, rx, ry, rng):
    """Galet cerné, éclairé d'en haut à gauche, un peu cabossé, avec un éclat ou de la mousse."""
    ph = rng.random(3) * math.tau
    gris = rng.random() * 0.12 - 0.06
    forme = {}
    for py in range(int(y - ry - 2), int(y + ry + 3)):
        for px in range(int(x - rx - 2), int(x + rx + 3)):
            u, v = (px - x) / rx, (py - y) / ry
            a = math.atan2(v, u)
            r = (abs(u) ** 2.5 + abs(v) ** 2.5) ** 0.4 / (1 + 0.07 * math.sin(2 * a + ph[0]) + 0.05 * math.sin(3 * a + ph[1]))
            if r <= 1.0:
                forme[(px, py)] = (u, v)
    for (px, py), (u, v) in forme.items():
        if any((px + dx, py + dy) not in forme for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            pose(img, px, py, CONTOUR)
            continue
        lum = 0.56 - 0.30 * u - 0.46 * v + gris + 0.07 * math.sin(px * 1.3 + ph[2]) * math.sin(py * 1.7 + ph[0]) + rng.normal(0, 0.035)
        pose(img, px, py, PIERRE[int(np.clip(lum * len(PIERRE), 1, len(PIERRE) - 1))])
    if rng.random() < 0.35:
        for k in range(3):
            q = (int(x - rx * 0.3 + k), int(y + ry * 0.45 + (k == 1)))
            if q in forme:
                pose(img, q[0], q[1], MOUSSE[k % 2])


def dessiner(phase):
    rng = np.random.default_rng(12)
    img = np.zeros((H, L, 4), np.uint8)
    # terre rejetée, derrière à droite, et le bâton à fouir planté dedans
    tas = [(px, py) for py in range(14, 40) for px in range(44, L - 1)
           if ((px - 59) / 11.5) ** 2 + ((py - 30) / (11.0 if py < 30 else 5.0)) ** 2 <= 1 + 0.10 * math.sin(px * 1.1)]
    dedans = set(tas)
    for px, py in tas:
        bord = any((px + dx, py + dy) not in dedans for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        lum = 0.62 - (px - 59) / 28 - (py - 26) / 22 + rng.normal(0, 0.13)
        pose(img, px, py, CONTOUR if bord else TERRE[int(np.clip(lum * 5, 1, 4))])
    for py in range(2, 25):
        x = 65.5 - (py - 2) * 0.22
        for k, h in enumerate((CONTOUR, BOIS[3], BOIS[2] if py % 5 else BOIS[1], BOIS[1], CONTOUR)):
            if py == 2 and k in (0, 4):
                continue
            pose(img, int(x) + k - 2, py, CONTOUR if py == 2 else h)
    # la fosse : paroi de terre en couches, puis l'eau
    for py in range(H):
        for px in range(L):
            u, v = (px - CX) / RX, (py - CY) / RY
            if u * u + v * v > 1:
                continue
            lum = 0.30 + 0.45 * max(0.0, u) + 0.10 * math.sin(py * 2.1 + px * 0.13) + rng.normal(0, 0.06)
            pose(img, px, py, TERRE[int(np.clip(lum * 5, 0, 4))])
    ex, ey, erx, ery = CX, CY + 2.4, RX * 0.80, RY * 0.72
    for py in range(H):
        for px in range(L):
            u, v = (px - ex) / erx, (py - ey) / ery
            d = u * u + v * v
            if d > 1:
                continue
            # sombre sous la paroi du fond, clair là où le ciel s'y mire
            ombre = -0.30 - 0.22 * u * u + 0.07 * math.sin(px * 0.9)
            t = 1 if v < ombre or d > 0.88 else 2
            r = math.sin(py * 1.9 + px * 0.16 + phase * math.tau / IMAGES)
            if d < 0.75 and v > -0.3 and r > 0.72:
                t = 3
            if d < 0.42 and -0.25 < v < 0.5 and r > 0.93 and px % 7 < 5:
                t = 4
            pose(img, px, py, EAU[0] if d > 0.93 and v < 0 else EAU[t])
    # les pierres, du fond vers l'avant, chacune à sa taille
    n = 14
    pierres = []
    for i in range(n):
        a = math.tau * (i + 0.5) / n + rng.uniform(-0.06, 0.06)
        s = math.sin(a)
        pierres.append((CY + RY * s * 1.02, CX + RX * math.cos(a) * 1.02,
                        5.9 + 0.5 * s + rng.uniform(-0.4, 0.7), 4.5 + 0.9 * s + rng.uniform(-0.3, 0.5)))
    for y, x, rx, ry in sorted(pierres):
        pierre(img, x, y, rx, ry, rng)
    return img


def main():
    planche = np.concatenate([dessiner(k) for k in range(IMAGES)], 1)
    Image.fromarray(planche).save(os.path.join(RACINE, "assets", SORTIE))


if __name__ == "__main__":
    main()
