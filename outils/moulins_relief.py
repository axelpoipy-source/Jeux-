#!/usr/bin/env python3
"""Moulin à eau et moulin à vent, vus de trois quarts comme le four et les maisons (critique du 24/12,
remarque 13, validée par Axel). Modelés en volume (outils/relief.py) : murs de pierre appareillés, bardeaux,
roue à aubes qui tourne sous la chute du bief, moulin sur pivot à ailes de toile.

Sorties : sprites/antiquite/moulin_eau.png, moulin_vent.png (8 images) et data/objets/antiquite.json.
Ensuite : python3 outils/assets_chantiers.py ; python3 outils/emprises.py.
Usage : python3 outils/moulins_relief.py [--essai planche.png]
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

import relief as R
from relief import V, boite, boule, chaine, cone, coupe, tube

pp = R.pp
NB = 8
GRAND = 2.2          # à l'échelle du personnage et des maisons (porte de 20 unités ; 1.3 pour la cinématique)
SAUF = ((234, 169, 119), (222, 148, 103), (249, 217, 118), (212, 199, 107), (214, 203, 149))


# ------------------------------------------------------------------ matières
def _plan(p, N):
    """Coordonnées (long, haut) sur la face touchée."""
    return np.where(np.abs(N[:, 0]) > np.abs(N[:, 1]), p[:, 1], p[:, 0]), p[:, 2]


def pierre(h=5.0, l=9.0, g=1, tons=((146, 136, 122), (128, 118, 108), (162, 150, 132), (112, 104, 98))):
    """Moellons par assises, taille et teinte inégales, joints creux, arête haute éclairée."""
    tons = np.array(tons, np.float32)

    def m(p, N, lum):
        a, z = _plan(p, N)
        face = (np.abs(N[:, 0]) > np.abs(N[:, 1])).astype(np.int64) * 50
        z = z + (R.bruit(p, (6, 6, 9), g) - 0.5) * 1.0
        r = np.floor(z / h).astype(np.int64)
        larg = l * (0.75 + 0.5 * R.hasard(r, face, g))
        u = a / larg + R.hasard(r, face + 7, g) * 3
        c = np.floor(u).astype(np.int64)
        fu, fz = (u - c) * larg, z - r * h
        joint = (fu < 0.75) | (fz < 0.75)
        k = R.hasard(c, r + face, g + 3)
        col = tons[np.minimum((k * len(tons)).astype(int), len(tons) - 1)]
        col = col * (0.9 + 0.2 * R.bruit(p, 1.6, g + 5))[:, None]
        mousse = (np.clip((R.bruit(p, 5, g + 8) - 0.62) * 5, 0, 1) * np.clip(1.4 - z / 9, 0, 1))[:, None]
        col = col + (V(96, 104, 66) - col) * mousse
        col = np.where(joint[:, None], V(74, 66, 64), col)
        return col.astype(np.float32), np.where(joint, lum * 0.8, np.where(fz > h - 1.1, lum + 0.10, lum))
    return m


def bois(base=(122, 84, 54), axe=2, large=4.0, g=1, dir2=0):
    """Planches posées le long d'un axe (0 x, 1 y, 2 z), joints sombres, veines."""
    base = V(*base)

    def m(p, N, lum):
        autre = np.where(np.abs(N[:, 0]) > np.abs(N[:, 1]), p[:, 1], p[:, 0]) if axe == 2 else p[:, 2] if dir2 == 0 else p[:, 1 - axe]
        c = np.floor(autre / large).astype(np.int64)
        f = autre - c * large
        k = R.hasard(c, 3, g)
        e = [1.3, 1.3, 1.3]
        e[axe] = 9
        veine = R.bruit(p, e, g)
        col = base * (0.80 + 0.34 * k + 0.24 * (veine - 0.5))[:, None]
        joint = f < 0.7
        return np.where(joint[:, None], base * 0.42, col).astype(np.float32), lum
    return m


def bardeaux(o, pente, long_axe, g=1, tons=((128, 84, 58), (108, 70, 52), (144, 98, 66), (92, 62, 50)), rang=4.4, larg=4.0):
    """Toit de bardeaux : o point du faîte, pente direction de la descente, long_axe direction du faîte."""
    o, pente, la = V(*o), V(*pente) / np.linalg.norm(pente), V(*long_axe)
    tons = np.array(tons, np.float32)

    def m(p, N, lum):
        d, a = (p - o) @ pente, (p - o) @ la
        r = np.floor(d / rang).astype(np.int64)
        fd = d - r * rang
        u = a / larg + 0.5 * (r % 2) + 0.3 * R.hasard(r, 1, g)
        c = np.floor(u).astype(np.int64)
        fu = (u - c) * larg
        k = R.hasard(c, r, g)
        fin = fd > rang - 0.95 - 0.6 * R.hasard(c, r, g + 1)
        col = tons[np.minimum((k * 4).astype(int), 3)] * (0.92 + 0.16 * R.bruit(p, 1.5, g))[:, None]
        mousse = np.clip((R.bruit(p, 6, g + 4) - 0.66) * 5, 0, 1)[:, None]
        col = col + (V(100, 104, 62) - col) * mousse * 0.8
        sombre = fin | (fu < 0.55)
        return np.where(sombre[:, None], V(54, 38, 38), col).astype(np.float32), np.where(fd < 1.2, lum + 0.08, lum)
    return m


def eau(t, sens, force=0.5):
    """Eau qui court selon sens (vecteur), reflets clairs qui avancent d'une image à l'autre et bouclent."""
    s = V(*sens)

    def m(p, N, lum):
        q = p - s * t * 12
        # deux passes fondues pour que la boucle se referme
        a = R.bruit(q, (2.2, 6.0, 3.0) if abs(s[1]) > 0.5 else 2.4, 5)
        b = R.bruit(q + s * 12, (2.2, 6.0, 3.0) if abs(s[1]) > 0.5 else 2.4, 5)
        n = a * (1 - t) + b * t
        n = 0.5 + (n - 0.5) / np.sqrt(t * t + (1 - t) ** 2)
        c = np.tile(V(64, 108, 122), (len(p), 1))
        c = np.where((n > 0.62)[:, None], V(112, 158, 164), c)
        c = np.where((n > 1.0 - force * 0.55)[:, None], V(220, 226, 214), c)
        c = np.where((n < 0.30)[:, None], V(48, 78, 98), c)
        return c.astype(np.float32), np.full(len(p), 0.62, np.float32)
    return m


def uni(c, v=0.12, e=1.8, g=1):
    c = V(*c)
    return lambda p, N, lum: ((c * (1 - v + 2 * v * R.bruit(p, e, g))[:, None]).astype(np.float32), lum)


CHENE, SOMBRE, FER = (118, 82, 54), (84, 58, 44), (76, 72, 78)


def toit(s, cx, cy, lx, ly, z0, h, mat_g, deb=3.0, ep=1.1):
    """Toit à deux pans, faîte le long de x : demi-longueur lx, demi-largeur ly, débord deb."""
    n = np.hypot(h, ly)
    ang = np.degrees(np.arctan2(h, ly))
    for c in (-1, 1):
        l = (n + deb) / 2
        m = R.rot("x", -c * ang)
        centre = V(cx, cy, z0 + h) + V(0, c * ly / n, -h / n) * l
        s.plus(boite(tuple(centre), (lx + deb, l, ep), m), bardeaux((cx, cy, z0 + h), (0, c * ly / n, -h / n), (1, 0, 0), mat_g + c))
    s.plus(tube((cx - lx - deb - 0.3, cy, z0 + h + 0.7), (cx + lx + deb + 0.3, cy, z0 + h + 0.7), 1.5), bois(SOMBRE, 0, 30))


def moulin_eau(t):
    s = R.Scene()
    lx, ly, h = 25, 21, 31                              # demi-longueur, demi-largeur, hauteur des murs
    s.plus(boite((0, 0, 1), (lx + 1.6, ly + 1.6, 2.2)), pierre(4.4, 11, 9, ((120, 112, 104), (104, 98, 94), (134, 124, 112))))
    s.plus(boite((0, 0, h / 2), (lx, ly, h / 2)), pierre(4.8, 8.5, 2))
    # pignons de planches
    pente = 17
    pignon = coupe(boite((0, 0, h + pente / 2), (lx - 0.6, ly, pente / 2 + 0.5)), ((0, ly, h), (0, pente, ly)), ((0, -ly, h), (0, -pente, ly)))
    s.plus(pignon, bois((132, 94, 62), 2, 3.6, 4))
    toit(s, 0, 0, lx, ly, h, pente, 12)
    s.plus(boite((lx - 0.2, 0, h + 0.4), (0.9, ly + 0.5, 1.1)), bois(SOMBRE, 1, 30))
    # porte cintrée et ses planches, face avant gauche (-y)
    py = -ly - 0.2
    s.plus([boite((-9, py, 7.5), (6.2, 0.9, 9.0)), tube((-9, py - 0.9, 16), (-9, py + 0.9, 16), 6.2)], uni((172, 156, 134), 0.12, 2))
    s.plus([boite((-9, py - 0.7, 7), (4.6, 0.6, 9)), tube((-9, py - 1.3, 15.6), (-9, py, 15.6), 4.6)], bois((104, 68, 46), 2, 2.4, 7))
    for z in (6, 14):
        s.plus(boite((-9.6, py - 1.5, z), (3.6, 0.35, 0.6)), FER)
    s.plus(boite((-9, py - 3, 0.9), (6.5, 2.8, 1.2)), pierre(3, 6, 3))
    # fenêtre à volet
    s.plus(boite((11, py, 18), (4.8, 0.8, 5.2)), bois(SOMBRE, 2, 30))
    s.plus(boite((11, py - 0.5, 18), (3.6, 0.6, 4.0)), (38, 30, 38))
    s.plus(boite((11, py - 0.9, 18), (0.5, 0.6, 4.0)), SOMBRE)
    s.plus(boite((17.6, py - 0.8, 18), (2.0, 0.5, 4.6)), bois((126, 86, 58), 2, 2.0, 5))
    # lucarne du pignon
    s.plus(boite((lx - 0.4, 0, h + 7), (0.9, 3.0, 3.2)), bois(SOMBRE, 2, 30))
    s.plus(boite((lx + 0.2, 0, h + 7), (0.6, 2.0, 2.2)), (38, 30, 38))
    # meule usée appuyée au mur, sacs de farine
    m = R.rot("x", 16)
    a, b = V(3, -ly - 4.4, 5.6), V(3, -ly - 2.4, 6.2)
    s.plus(tube(tuple(a), tuple(b), 5.6, 1.5), uni((164, 156, 146), 0.16, 1.4))
    for x, y, z, r in ((17, -ly - 4.6, 3, 3.3), (22.4, -ly - 3.4, 3, 3.1), (19.6, -ly - 3.6, 7.4, 2.8)):
        s.plus(boule((x, y, z), (r, r * 0.86, r * 1.12)), uni((206, 188, 154), 0.1, 1.8, int(x)), 0)
        s.plus(cone((x, y, z + r), (x + 0.4, y, z + r * 1.5), 0.9, 1.4), (176, 154, 120))
    # le bief : canal de pierre le long du pignon, l'eau y court vers nous
    wx, wr = lx + 11, 20.5
    s.plus(boite((wx + 8.5, -2, 0.6), (2.0, 34, 2.4)), pierre(3.4, 7, 6))
    s.plus(boite((wx - 8.6, -2, 0.6), (1.8, 34, 2.4)), pierre(3.4, 7, 8))
    s.plus(boite((wx, -2, -1.2), (7.2, 34, 1.6)), eau(t, (0, -1, 0), 0.42))
    # roue : deux jantes, rayons, aubes, moyeu
    cz = wr - 0.5
    for d in (-4.6, 4.6):
        s.plus(tube((wx + d - 0.8, 0, cz), (wx + d + 0.8, 0, cz), wr - 2.0, wr - 5.0), uni((112, 78, 54), 0.2, 2.2, 3))
        for k in range(6):
            a = np.radians(60 * k + 30 * t)
            e = V(0, np.cos(a), np.sin(a)) * (wr - 4)
            s.plus(cone((wx + d, 0, cz), (wx + d, float(e[1]), cz + float(e[2])), 1.05), uni((128, 90, 60), 0.2, 2, 5))
    for k in range(12):
        a = 30 * k + 30 * t
        r = np.radians(a)
        c = V(wx, 0, cz) + V(0, np.cos(r), np.sin(r)) * (wr - 2.0)
        s.plus(boite(tuple(c), (5.6, 2.9, 0.6), R.rot("x", a)), uni((142, 102, 68), 0.2, 2, k))
    s.plus(tube((lx - 1, 0, cz), (wx + 7.4, 0, cz), 1.5), uni(SOMBRE, 0.1))
    s.plus(tube((wx - 6, 0, cz), (wx + 6, 0, cz), 3.0), uni((98, 66, 48), 0.2, 2))
    s.plus(tube((wx + 6, 0, cz), (wx + 6.8, 0, cz), 1.8), FER)
    # palier extérieur
    s.plus(boite((wx + 8.6, 0, cz / 2), (1.3, 2.0, cz / 2)), bois(CHENE, 2, 30))
    # goulotte sur ses poteaux, l'eau tombe sur le haut de la roue
    gz = 2 * wr + 2.6
    s.plus(boite((wx, 20, gz), (5.4, 17, 0.8)), bois(CHENE, 1, 3, 3, 1))
    for d in (-5.0, 5.0):
        s.plus(boite((wx + d, 20, gz + 2.0), (0.8, 17, 2.2)), bois((132, 94, 62), 1, 2.4, 4))
    s.plus(boite((wx, 20, gz + 1.8), (4.4, 17.2, 0.9)), eau(t, (0, -1, 0), 0.55))
    for y in (12, 34):
        for d in (-5.0, 5.0):
            s.plus(boite((wx + d, y, gz / 2), (1.1, 1.1, gz / 2)), bois(SOMBRE, 2, 30))
    tomb = eau(t, (0, 0, -1), 0.95)
    s.plus(chaine([(wx, 3.4, gz + 1.8), (wx, 0.4, gz + 0.6), (wx, -4.5, gz - 4)], [1.6, 1.7, 1.2]), tomb)
    for d in (-3, 3):
        s.plus(chaine([(wx + d, 3.4, gz + 1.8), (wx + d, 0.0, gz + 0.4), (wx + d, -5.0, gz - 5)], [1.5, 1.6, 1.0]), tomb)
    # écume au pied de la roue
    for k in range(9):
        u = (k * 0.37 + t) % 1.0
        s.plus(boule((wx - 6 + 1.5 * k, -3 - 9 * u, 0.6 + 1.4 * np.sin(np.pi * u)), 1.0 + 0.9 * np.sin(np.pi * u)), (226, 230, 220))
    return R.rendre(s, (int(172 * GRAND), int(156 * GRAND)), ((8, 0, 0), (82 * GRAND, 108 * GRAND)), yaw=45, pitch=30, ss=2, pas=110, traits=2.4, ombre=0.45, sauf=SAUF, portee=160, facteur=0.95, echelle=GRAND)


def moulin_vent(t):
    s = R.Scene()
    # socles de pierre, croix de poutres et liens obliques qui portent le pivot
    for x, y in ((17, 0), (-17, 0), (0, 17), (0, -17)):
        s.plus(boite((x, y, 1.6), (3.6, 3.6, 2.8)), pierre(2.8, 4.2, 3 + x))
        n = V(x, y, 0) / 17
        s.plus(cone((x, y, 5), tuple(n * 2.4 + V(0, 0, 25)), 1.5), uni(CHENE, 0.2, 2.4, 2))
    s.plus(boite((0, 0, 5.4), (19.5, 1.7, 1.5)), bois(CHENE, 0, 30, 2))
    s.plus(boite((0, 0, 6.6), (1.7, 19.5, 1.5)), bois(CHENE, 1, 30, 3))
    s.plus(boite((0, 0, 17), (2.3, 2.3, 12)), bois((104, 72, 50), 2, 30, 2))
    # la cage de planches et son toit
    lx, ly, z0, z1 = 14.5, 17, 25, 60
    s.plus(boite((0, 0, z0 - 0.6), (lx + 1.4, ly + 1.4, 1.5)), bois(SOMBRE, 1, 30))
    s.plus(boite((0, 0, (z0 + z1) / 2), (lx, ly, (z1 - z0) / 2)), bois((134, 96, 64), 2, 3.4, 4))
    for c in (-1, 1):
        for d in (-1, 1):
            s.plus(boite((c * lx, d * ly, (z0 + z1) / 2), (1.3, 1.3, (z1 - z0) / 2)), bois(SOMBRE, 2, 30))
    s.plus(boite((lx, 0, 43), (0.8, ly, 0.9)), bois(SOMBRE, 1, 30))
    s.plus(boite((0, -ly, 43), (lx, 0.8, 0.9)), bois(SOMBRE, 0, 30))
    pente = 15
    pi = coupe(boite((0, 0, z1 + pente / 2), (lx, ly - 0.6, pente / 2 + 0.5)), ((lx, 0, z1), (pente, 0, lx)), ((-lx, 0, z1), (-pente, 0, lx)))
    s.plus(pi, bois((122, 86, 58), 2, 3.2, 6))
    n = np.hypot(pente, lx)
    for c in (-1, 1):                                    # faîte le long de y
        l = (n + 3) / 2
        d = V(c * lx / n, 0, -pente / n)
        s.plus(boite(tuple(V(0, 0, z1 + pente) + d * l), (l, ly + 3, 1.1), R.rot("y", c * np.degrees(np.arctan2(pente, lx)))),
               bardeaux((0, 0, z1 + pente), tuple(d), (0, 1, 0), 20 + c))
    s.plus(tube((0, -ly - 3.4, z1 + pente + 0.6), (0, ly + 3.4, z1 + pente + 0.6), 1.4), bois(SOMBRE, 1, 30))
    # porte sur le côté, palier et escalier de meunier
    s.plus(boite((lx + 0.3, 5, 34), (0.8, 4.6, 8.2)), bois(SOMBRE, 2, 30))
    s.plus(boite((lx + 0.8, 5, 33.6), (0.6, 3.5, 7.2)), (40, 30, 36))
    s.plus(boite((lx + 5, 5, 25.4), (5.2, 5.0, 0.9)), bois(CHENE, 1, 2.4, 5, 1))
    for d in (-4, 4):
        s.plus(cone((lx + 9, 5 + d, 25), (lx + 27, 5 + d, 1), 1.15), uni((112, 78, 52), 0.2, 2))
        s.plus(cone((lx + 9.6, 5 + d, 25), (lx + 9.6, 5 + d, 34), 0.75), uni(CHENE, 0.2, 2))
        s.plus(cone((lx + 9.6, 5 + d, 33.5), (lx + 26, 5 + d, 11), 0.65), uni(CHENE, 0.2, 2))
        s.plus(cone((lx + 25.6, 5 + d, 3), (lx + 25.6, 5 + d, 11.4), 0.7), uni(CHENE, 0.2, 2))
    for k in range(7):
        u = (k + 0.5) / 7
        s.plus(boite((lx + 9 + 18 * u, 5, 25 - 24 * u), (1.7, 4.0, 0.55)), uni((150, 110, 74), 0.2, 2, k))
    s.plus(boite((lx + 0.4, -8, 48), (0.7, 2.8, 3.2)), (40, 30, 36))
    s.plus(boite((lx + 0.8, -8, 48), (0.6, 0.5, 3.2)), SOMBRE)
    # sac au pied de l'escalier
    s.plus(boule((lx + 21, -7, 3), (3.4, 2.9, 3.6)), uni((206, 188, 154), 0.1, 1.8, 4))
    s.plus(cone((lx + 21, -7, 6.2), (lx + 21.3, -7, 8), 0.9, 1.4), (176, 154, 120))
    # l'arbre et les quatre ailes de toile, devant la face avant gauche
    ay, az = -ly - 6.5, 57
    s.plus(cone((0, -ly + 2, az), (0, ay - 1.6, az), 2.4, 2.8), uni((92, 64, 48), 0.2, 2))
    toile0 = V(208, 194, 164)
    for k in range(4):
        a = 90 * k + 90 * t + 14
        m = R.rot("y", -a)                               # u le long de l'aile, n en travers, face vers -y
        ra = np.radians(a)
        u, w = V(np.cos(ra), 0, np.sin(ra)), V(-np.sin(ra), 0, np.cos(ra))
        o = V(0, ay, az)
        s.plus(cone(tuple(o), tuple(o + u * 44), 1.25, 0.8), uni((96, 66, 48), 0.2, 2, k))
        mm = m @ R.rot("x", 10)
        c = o + u * 26.5 + w * 5.6 + V(0, 0.7, 0)

        def toile(p, N, lum, o=o, u=u, w=w):
            q = p - o
            a, b = q @ u, q @ w
            f = (a - 9.5) % 5.8
            col = np.tile(toile0, (len(p), 1)) * (0.9 + 0.2 * R.bruit(np.stack([a, b, a * 0], 1), (4, 2, 2), 3))[:, None]
            col = np.where((f < 0.85)[:, None], V(132, 106, 78), col)                 # lattes devinées sous la toile
            col = np.where((np.abs(b - 5.4) < 0.4)[:, None], V(158, 134, 102), col)
            return col.astype(np.float32), 0.42 + 0.5 * lum + 0.05 * np.sin(f / 5.8 * np.pi)
        s.plus(boite(tuple(c), (16.5, 0.45, 5.0), mm @ np.eye(3, dtype=np.float32)), toile)
        for d in (0.6, 10.7):
            e = o + w * d + V(0, 0.4 if d < 5 else 1.5, 0)
            s.plus(cone(tuple(e + u * 9.6), tuple(e + u * 43.3), 0.65), uni((112, 78, 54), 0.2, 2))
        for d in (9.8, 43.2):
            e = o + u * d
            s.plus(cone(tuple(e), tuple(e + w * 10.8 + V(0, 1.2, 0)), 0.65), uni((112, 78, 54), 0.2, 2))
    s.plus(boule((0, ay - 1.6, az), 2.5), FER)
    return R.rendre(s, (int(160 * GRAND), int(164 * GRAND)), ((2, 0, 0), (76 * GRAND, 138 * GRAND)), yaw=36, pitch=26, ss=2, pas=110, traits=2.4, ombre=0.4, sauf=SAUF, portee=160, facteur=0.95, echelle=GRAND)


MODELES = {"moulin_eau": (moulin_eau, 8), "moulin_vent": (moulin_vent, 6)}


def image(a):
    return MODELES[a[0]][0](a[1] / a[2])


def generer():
    fo = os.path.join(pp.RACINE, "data", "objets", "antiquite.json")
    obj = json.load(open(fo))
    par = {o["id"]: o for o in obj["objets"]}
    faits = []
    with ProcessPoolExecutor() as ex:
        for nom, (_, fps) in MODELES.items():
            ims = list(ex.map(image, [(nom, k, NB) for k in range(NB)]))
            b = [i.getbbox() for i in ims]
            g, h, d, f = min(x[0] for x in b), min(x[1] for x in b), max(x[2] for x in b), max(x[3] for x in b)
            w, t = -(-(d - g + 4) // 4) * 4, -(-(f - h + 3) // 4) * 4
            pl = Image.new("RGBA", (w * NB, t))
            for k, i in enumerate(ims):
                pl.alpha_composite(i.crop((g, h, d, f)), (k * w + (w - d + g) // 2, t - 2 - (f - h)))
            ch = "sprites/antiquite/%s.png" % nom
            pl.save(os.path.join(pp.RACINE, "assets", ch))
            faits.append(ch)
            par[nom]["sprite"].update({"cadre": [w // 2, t // 2], "animations": {"tourne": {"ligne": 0, "frames": NB, "fps": fps}}})
            print(nom, w, t)
    pp.declarer(faits)
    with open(fo, "w") as f:
        f.write(json.dumps(obj, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    if "--essai" in sys.argv:
        with ProcessPoolExecutor() as ex:
            R.fond_vert(list(ex.map(image, [("moulin_eau", 0, 8), ("moulin_vent", 0, 8), ("moulin_vent", 3, 8), ("moulin_eau", 4, 8)])), 4, 1400).save(sys.argv[sys.argv.index("--essai") + 1])
    else:
        generer()
