#!/usr/bin/env python3
"""Campements abandonnés de la carte vue de dessus (demande d'Axel, 18/12).

Un groupe de nomades est passé par là puis est reparti : foyer froid cerclé de pierres, cendres et
tisons noircis, abri de perches effondré, os de repas, et parfois un ballot oublié. Vus en 3/4 de
dessus, posés à plat sur la carte, ancrés en bas au centre.

Chaque campement a deux lignes : intact (le ballot oublié est encore là), puis fouillé (le ballot
ouvert, vidé). Trois dispositions différentes, sans doublon. Pas d'orange : le feu est éteint.

Usage : python3 outils/assets_rencontres.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import BAYER, contour, nouvelle, px, sauver  # noqa: E402

W, H = 64, 40


def _sol_pietine(img, ox, rng, cx, cy, rx, ry):
    """Terre battue irrégulière, bord effrangé, tramée de deux tons."""
    for y in range(cy - ry - 2, cy + ry + 3):
        for x in range(cx - rx - 3, cx + rx + 4):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            bruit = 0.18 * math.sin(x * 0.9 + y * 1.7) + 0.12 * math.sin(x * 0.37 - y * 2.3)
            if d + bruit > 1.0:
                continue
            c = "terre_3" if BAYER[y % 4][x % 4] < 4 else "terre_4"
            if d + bruit > 0.7 and BAYER[y % 4][x % 4] < int((d + bruit - 0.7) * 50):
                continue   # bord effrangé : l'herbe de la carte repasse entre les mottes
            px(img, x, y, c, ox)
    for _ in range(rx * ry // 10):
        x = rng.randint(cx - rx + 2, cx + rx - 2)
        y = rng.randint(cy - ry + 1, cy + ry - 1)
        if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 0.7:
            px(img, x, y, "terre_2", ox)


def _foyer_froid(img, ox, rng, cx, cy, rx=9, ry=5):
    """Cercle de pierres, cendres grises, tisons noircis."""
    for y in range(cy - ry + 1, cy + ry):
        for x in range(cx - rx + 2, cx + rx - 1):
            if ((x - cx) / (rx - 1.5)) ** 2 + ((y - cy) / (ry - 0.8)) ** 2 <= 1:
                px(img, x, y, "gris_4" if BAYER[y % 4][x % 4] < 8 else "gris_3", ox)
    for _ in range(5):
        x = cx + rng.randint(-rx + 3, rx - 3)
        y = cy + rng.randint(-ry + 2, ry - 2)
        px(img, x, y, "gris_5", ox)
    # tisons à moitié consumés
    for k in range(3):
        a = rng.uniform(0, math.pi)
        l = rng.randint(3, 5)
        for t in range(l):
            x = round(cx + math.cos(a) * (t - l / 2))
            y = round(cy + math.sin(a) * (t - l / 2) * 0.5)
            px(img, x, y, "nuit_2" if t % 2 else "brun_2", ox)
    # pierres : celles du fond d'abord, celles de devant par-dessus
    n = 9
    pierres = []
    for k in range(n):
        a = 2 * math.pi * k / n + rng.uniform(-0.15, 0.15)
        pierres.append((round(cx + math.cos(a) * rx), round(cy + math.sin(a) * ry), rng.choice([1, 2, 2])))
    pierres.sort(key=lambda p: p[1])
    for (x0, y0, r) in pierres:
        for y in range(y0 - 1, y0 + 2):
            for x in range(x0 - r, x0 + r + 1):
                if abs(x - x0) == r and y != y0:
                    continue
                c = "pierre_2" if y < y0 else ("pierre_1" if y == y0 else "roche_ombre")
                px(img, x, y, c, ox)
        px(img, x0 - r, y0 + 1, "nuit_2", ox)


def _perche(img, ox, x0, y0, x1, y1, c="terre_2", ombre="terre_1"):
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    for k in range(n + 1):
        x = round(x0 + (x1 - x0) * k / n)
        y = round(y0 + (y1 - y0) * k / n)
        px(img, x, y + 1, ombre, ox)
        px(img, x, y, c, ox)


def _abri_effondre(img, ox, rng, x, y, sens, peau=True):
    """Abri de perches à moitié tombé : deux perches encore croisées et penchées, les autres à
    terre, et un lambeau de peau qui pend encore."""
    # perches à terre, en éventail
    for k in range(3):
        l = rng.randint(13, 17)
        a = 0.15 + 0.3 * k + rng.uniform(-0.06, 0.06)
        _perche(img, ox, x - sens * 2, y + 2, round(x - sens * 2 + math.cos(a) * l * sens),
                round(y + 2 - math.sin(a) * l * 0.35), "terre_3" if k % 2 else "terre_2")
    # deux perches encore debout, croisées en haut, penchées
    hx, hy = x + sens * 7, y - 16
    _perche(img, ox, x, y, hx + sens * 2, hy - 2, "terre_2")
    _perche(img, ox, x + sens * 10, y + 1, hx - sens * 2, hy - 2, "terre_3")
    if peau:
        # lambeau de peau accroché au croisement, qui pend sur le flanc, bas déchiré
        for dy in range(0, 11):
            larg = 1 + dy // 2
            cx = hx - sens * (dy // 3)
            for dx in range(-larg, larg + 1):
                if dy > 7 and (dx * 3 + dy) % 4 == 0:
                    continue   # bas effiloché
                c = "roux_4" if dx * sens < 0 else "roux_3"
                if BAYER[(hy + dy) % 4][(cx + dx) % 4] < 3:
                    c = "roux_2"
                px(img, cx + dx, hy + dy, c, ox)
        px(img, hx, hy, "roux_5", ox)
        px(img, hx - sens * 2, hy + 6, "roux_1", ox)


def _os(img, ox, rng, cx, cy, n):
    """Os de repas éparpillés : côtes courbes, un os long à têtes renflées."""
    for _ in range(n):
        x = cx + rng.randint(-6, 6)
        y = cy + rng.randint(-2, 2)
        if rng.random() < 0.5:
            for t in range(4):
                px(img, x + t, y - (1 if t in (1, 2) else 0), "gris_5", ox)
        else:
            for t in range(5):
                px(img, x + t, y, "gris_5", ox)
            px(img, x, y - 1, "gris_5", ox)
            px(img, x + 4, y - 1, "gris_5", ox)
            px(img, x + 2, y + 1, "gris_4", ox)


def _ballot(img, ox, x, y, ouvert):
    """Ballot de peau lié d'une cordelette ; ouvert, la peau est à plat et vide."""
    if not ouvert:
        for dy in range(-5, 1):
            larg = 4 if dy > -4 else 3
            for dx in range(-larg, larg + 1):
                c = "peau_4" if dx < 0 and dy < -2 else ("peau_3" if dy < -1 else "peau_2")
                px(img, x + dx, y + dy, c, ox)
        for dx in range(-3, 4):
            px(img, x + dx, y - 3, "brun_2", ox)
        px(img, x, y - 6, "peau_3", ox)
        px(img, x - 1, y - 6, "peau_4", ox)
        # un nucléus de silex posé à côté
        for (dx, dy, c) in [(6, 0, "pierre_1"), (7, 0, "roche_ombre"), (6, -1, "pierre_2"), (7, -1, "pierre_1")]:
            px(img, x + dx, y + dy, c, ox)
    else:
        for dy in range(-2, 1):
            for dx in range(-6, 7):
                if abs(dx) == 6 and dy == -2:
                    continue
                px(img, x + dx, y + dy, "peau_3" if (dx + dy) % 3 else "peau_2", ox)
        px(img, x + 7, y, "brun_2", ox)
        px(img, x + 8, y + 1, "brun_2", ox)


DISPOSITIONS = [
    # foyer, abri (x, y, sens, peau), os (x, y, n), ballot (x, y), sol (cx, cy, rx, ry)
    {"foyer": (34, 30), "abri": (12, 30, 1, True), "os": (44, 35, 3), "ballot": (52, 29), "sol": (32, 30, 24, 8)},
    {"foyer": (28, 29), "abri": (50, 31, -1, True), "os": (16, 34, 4), "ballot": (12, 28), "sol": (32, 30, 25, 8)},
    {"foyer": (24, 29), "abri": (46, 29, -1, False), "os": (34, 35, 2), "ballot": (40, 36), "sol": (32, 30, 23, 9)},
]


def campements():
    for i, d in enumerate(DISPOSITIONS):
        sol = nouvelle(W * 2, H)
        img = nouvelle(W * 2, H)
        for f in range(2):
            ox = f * W
            rng = random.Random(7300 + i)   # même tirage pour les deux images : seul le ballot change
            _sol_pietine(sol, ox, rng, *d["sol"])
            ax, ay, sens, peau = d["abri"]
            _abri_effondre(img, ox, rng, ax, ay, sens, peau)
            _foyer_froid(img, ox, rng, *d["foyer"])
            _os(img, ox, rng, *d["os"])
            _ballot(img, ox, *d["ballot"], ouvert=f == 1)
            contour(img, ox, 0, W, H)
        # la terre battue n'a pas de contour : elle se fond dans l'herbe de la carte
        sol.alpha_composite(img)
        # une ligne par état : intact (ligne 0), fouillé (ligne 1)
        feuille = nouvelle(W, H * 2)
        feuille.alpha_composite(sol.crop((0, 0, W, H)), (0, 0))
        feuille.alpha_composite(sol.crop((W, 0, W * 2, H)), (0, H))
        sauver(feuille, "sprites/campement_abandonne_%d.png" % (i + 1))


if __name__ == "__main__":
    campements()
