#!/usr/bin/env python3
"""Ce qui se porte sur la tête, au cou, sur le corps et au dos (demande d'Axel, 24/12 : « je veux qu'on
puisse mettre des trucs dedans », « toutes d'époque »), dessiné par code.

- props/atelier/<id>_0.png et son miroir _1.png : la pièce posée sur la peau, source de tous les autres
  dessins de l'objet (relancer ensuite outils/dessins_objets.py) ;
- sprites/coiffes/<id>.png : la coiffe portée, une case par vue (profil, face, dos), que le jeu pose sur la
  tête image par image (scripts/coiffe.gd) ;
- data/coiffes.json « tetes » : où est la tête dans chaque image de chaque feuille de personnage, relevé
  sur les cheveux ;
- data/palettes/vetements.json : les teintes employées.

Chaque forme est un volume : sa hauteur vient de la distance au bord, la lumière du haut à gauche lui donne
ses teintes, une matière (poil, laine, tresse, plis) la travaille.

Usage : python3 outils/assets_vetements.py [planche]   (puis outils/dessins_objets.py)
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ASSETS = os.path.join(RACINE, "assets")
PALETTE = os.path.join(RACINE, "data", "palettes", "vetements.json")
COIFFES = os.path.join(RACINE, "data", "coiffes.json")
F = 8                        # finesse du tracé avant réduction
OMBRE = (133, 86, 63)        # l'ombre des pièces de la peau (outils/dessins_objets.py)
TRAIT = "1f1512"

# du plus sombre au plus clair
R = {
    "poil": "2a1a14 43291c 63402a 84593a a67a52 c69c70",
    "poil_gris": "3a3836 56534f 787470 9c968c c0b9ac e0d9ca",
    "cuir": "2e1a12 4a2a1a 6d4026 8f5a36 b07a4c cf9d6a",
    "cuir_sombre": "1f1512 33211a 4c3224 684733 866046 a5805f",
    "paille": "5a4420 806430 a8873f c9a95a e2c97e f2e2a8",
    "lin": "4a3f30 7d7260 a89c80 cbbf9f e6dcc0 f2ead6",
    "blanchi": "6c6660 928a80 b8afa2 d8d1c4 ece6da faf6ec",
    "guede": "1b2338 26304d 3a4870 4f6190 6f82ae 95a5c8",
    "garance": "3f1614 5e1f1b 83302a 9c3a2e b5594a cc8573",
    "terre": "4a2217 6e3422 95492f b26444 cb8763 e3b08e",
    "laine": "261918 3c2a22 553c2e 6e5140 8a6a54 a5866c",
    "feutre": "3b342b 5b5142 7d715d a09378 c1b598 dcd2b8",
    "vert": "1d2a20 2c4030 3f5a42 587657 7a9472 a3b697",
    "bronze": "4a3216 6b4a22 9a7034 c49a4c e3c77e f6e9b8",
    "or": "5a3c14 8a6420 b98f35 dcb95a f0dc90 fbf3cc",
    "osier": "3c2817 5c4024 7f5c34 a27b48 c29c64 dcbd8a",
    "nuit": "15181f 22262f 323844 454c5a 5c6473 7a8292",
    "coque": "3d4450 667080 95a0b0 c3ccd8 dde3ec eef2f8",
    "lueur": "2f6f8f 3f93af 5fb8d0 84d2e2 a8ecf4 d2f6fa",
    "corne": "3a2c22 5e4a38 88705a b09a80 d2c2a8 ece2ce",
}


def rampe(nom):
    return np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in R[nom].split()], np.uint8)


def courbe(pts, n=14):
    """Contour fermé et souple passant par ces points."""
    p = np.array(pts, float)
    m = len(p)
    t = np.arange(n)[:, None] / n
    res = []
    for i in range(m):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % m], p[(i + 2) % m]
        res.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(res)


class Dessin:
    def __init__(self, l, h, graine=1):
        self.l, self.h = l, h
        self.o = np.zeros((h, l, 4), np.uint8)
        self.y, self.x = np.mgrid[0:h, 0:l].astype(float)
        self.rng = np.random.default_rng(graine)

    # -------------------------------------------------------------- formes (masques)
    def _masque(self, tracer):
        im = Image.new("L", (self.l * F, self.h * F))
        tracer(ImageDraw.Draw(im))
        return np.array(im.resize((self.l, self.h), Image.BOX)) > 127

    def forme(self, pts, souple=True):
        p = courbe(pts) if souple else np.array(pts, float)
        return self._masque(lambda d: d.polygon([tuple(q * F) for q in p], fill=255))

    def rond(self, cx, cy, rx, ry):
        return self._masque(lambda d: d.ellipse([(cx - rx) * F, (cy - ry) * F, (cx + rx) * F, (cy + ry) * F], fill=255))

    def corde(self, pts, e, ferme=False):
        """Bande souple d'épaisseur e suivant ces points."""
        p = np.array(pts, float)
        if ferme:
            c = courbe(p)
            c = np.concatenate([c, c[:1]])
        else:
            q = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
            c = np.concatenate([courbe(q)[14 * (i + 1):14 * (i + 2)] for i in range(len(p) - 1)] + [p[-1:]])

        def tracer(d):
            d.line([tuple(v * F) for v in c], fill=255, width=int(e * F), joint="curve")
            for v in (c[0], c[-1]):
                d.ellipse([v[0] * F - e * F / 2, v[1] * F - e * F / 2, v[0] * F + e * F / 2, v[1] * F + e * F / 2], fill=255)
        return self._masque(tracer)

    # -------------------------------------------------------------- matières (-1..1 autour de 0)
    def poils(self, angle=1.2, long=3.0, force=0.30):
        """Mèches couchées dans une direction."""
        g = self.rng.normal(size=(self.h + 40, self.l + 40))
        g = nd.rotate(nd.gaussian_filter(nd.rotate(g, np.degrees(angle), reshape=False), (0.45, long)), -np.degrees(angle), reshape=False)
        g = g[20:20 + self.h, 20:20 + self.l]
        return force * np.clip(g / (g.std() + 1e-6), -1.6, 1.6)

    def tissage(self, force=0.07):
        g = self.rng.normal(size=(self.h, self.l))
        return force * (np.where((self.x + self.y) % 2 < 1, 0.6, -0.6) + 0.7 * g)

    def plis(self, fonction, periode, force=0.3):
        """Plis réguliers : crête claire, creux sombre, le long de la fonction."""
        return force * np.sin(fonction / periode * 2 * np.pi)

    # -------------------------------------------------------------- peinture
    def peindre(self, m, rampe_, galbe=6.0, matiere=0.0, clair=0.0, trait=True, bord=0.62, lumiere=(-0.55, -0.70)):
        """Un volume : galbe = distance au bord (en pixels) où la surface devient plate."""
        if not m.any():
            return m
        r = rampe(rampe_)
        d = nd.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1]
        u = np.clip(d / galbe, 0, 1)
        haut = nd.gaussian_filter(np.sqrt(1 - (1 - u) ** 2) * galbe * 0.8, 0.8)
        gy, gx = np.gradient(haut)
        lum = 0.56 + clair + (gx * -lumiere[0] + gy * -lumiere[1]) * 0.42 + matiere
        lum = np.broadcast_to(lum, m.shape)
        i = np.clip(np.round(lum * (len(r) - 1)), 0, len(r) - 1).astype(int)
        i = np.where(m & ~nd.binary_erosion(np.pad(m, 1))[1:-1, 1:-1], np.minimum(i, np.maximum(0, np.round(i * bord).astype(int))), i)
        self.o[m, :3] = r[i][m]
        self.o[m, 3] = 255
        if trait:            # ce qui est dessous s'assombrit au bord de la pièce posée dessus
            autour = nd.binary_dilation(m) & ~m & (self.o[..., 3] > 0)
            self.o[autour, :3] = (self.o[autour, :3] * 0.0 + r[0]).astype(np.uint8)
        return m

    def points(self, pts, couleur):
        for x, y in pts:
            x, y = int(round(x)), int(round(y))
            if 0 <= x < self.l and 0 <= y < self.h and self.o[y, x, 3]:
                self.o[y, x, :3] = tuple(int(couleur[i:i + 2], 16) for i in (0, 2, 4))

    def couture(self, pts, clair, pas=3):
        """Points de couture le long d'une ligne."""
        c = np.array(pts, float)
        n = int(np.hypot(*np.diff(c, axis=0).T).sum())
        s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
        for k in range(0, n, pas):
            self.points([(np.interp(k + j, s, c[:, 0]), np.interp(k + j, s, c[:, 1])) for j in range(max(1, pas - 2))], clair)

    def meches(self, m, rampe_, bas=True, longueur=3):
        """Bord irrégulier d'une fourrure : quelques poils dépassent."""
        r = rampe(rampe_)
        bord = m & ~nd.binary_erosion(np.pad(m, 1))[1:-1, 1:-1]
        for y, x in zip(*np.where(bord)):
            if self.rng.random() < 0.42:
                dx = int(np.sign(x - np.where(m)[1].mean()))
                for k in range(1, 1 + self.rng.integers(1, longueur)):
                    yy, xx = y + (k if bas else -k), x + (dx if k > 1 else 0)
                    if 0 <= yy < self.h and 0 <= xx < self.l and not self.o[yy, xx, 3]:
                        self.o[yy, xx] = (*r[2 if k == 1 else 1], 255)

    def fini(self, contour=True):
        if contour:
            p = self.o[..., 3] > 0
            b = nd.binary_dilation(p) & ~p
            self.o[b] = (*[int(TRAIT[i:i + 2], 16) for i in (0, 2, 4)], 255)
        im = Image.fromarray(self.o)
        return im.crop(im.getbbox())


# ------------------------------------------------------------------ sur la tête
def bonnet_fourrure():
    d = Dessin(72, 66, 3)
    calotte = d.forme([(13, 42), (15, 22), (26, 9), (38, 7), (51, 13), (58, 27), (59, 42), (36, 47)])
    d.peindre(calotte, "poil", 20, d.poils(1.35, 3.2, 0.17))
    d.couture([(37, 9), (35, 20), (36, 34)], "c69c70", 4)
    d.couture([(38, 9), (36, 20), (37, 34)], "2a1a14", 4)
    bande = d.forme([(8, 41), (13, 34), (36, 38), (59, 34), (64, 41), (62, 52), (36, 58), (10, 52)])
    d.peindre(bande, "poil_gris", 8, d.poils(1.5, 2.2, 0.16), 0.06)
    d.meches(bande, "poil_gris")
    return d.fini()


def chapeau_tresse():
    d = Dessin(78, 60, 4)
    cx, cy = 39, 36
    bord = d.rond(cx, cy, 35, 17)
    a = np.arctan2((d.y - cy) * 2.05, d.x - cx)
    r = np.hypot(d.x - cx, (d.y - cy) * 2.05)
    tresse = 0.15 * np.sin(r * 1.35) + 0.06 * np.sign(np.sin(a * 17 + (r // 4.6) * 1.57))
    d.peindre(bord, "paille", 5, tresse, 0.02)
    ombre = d.rond(cx + 2, cy + 1, 20, 11)
    d.peindre(ombre, "paille", 3, tresse * 0.5, -0.30, trait=False, bord=1)
    dome = d.forme([(21, 34), (24, 17), (33, 9), (45, 9), (54, 17), (57, 34), (39, 42)])
    rang = 0.13 * np.sign(np.sin(d.y * 1.6)) * np.sign(np.sin((d.x - cx) * 0.95 / np.maximum(0.45, np.cos((d.x - cx) / 26)) + (d.y // 4) * 1.57))
    d.peindre(dome, "paille", 15, rang, 0.03)
    ruban = d.forme([(20.5, 34), (21.5, 28), (39, 34), (56.5, 28), (57.5, 34), (39, 42.5)])
    d.peindre(ruban, "cuir", 4)
    d.meches(bord, "paille", True, 2)
    return d.fini()


def bonnet_laine():
    d = Dessin(66, 60, 5)
    calotte = d.forme([(9, 44), (10, 24), (21, 9), (33, 6), (46, 9), (56, 24), (57, 44), (33, 50)])
    cotes = 0.12 * np.sin((d.x - 33) / np.maximum(0.35, np.cos((d.x - 33) / 21.0)) * 1.15) + d.tissage(0.05)
    d.peindre(calotte, "laine", 20, cotes, 0.07)
    revers = d.forme([(5, 42), (9, 36), (33, 41), (57, 36), (61, 42), (58, 52), (33, 57), (8, 52)])
    d.peindre(revers, "lin", 7, 0.14 * np.sin(d.x * 1.6) + d.tissage(0.04), -0.02)
    d.peindre(d.rond(33, 7, 4, 3.5), "laine", 4, 0, 0.12)
    return d.fini()


def chapka():
    d = Dessin(76, 72, 6)
    for s in (-1, 1):
        X = lambda v: 38 + s * v
        patte = d.forme([(X(27), 34), (X(33), 44), (X(30), 58), (X(23), 62), (X(18), 54), (X(18), 38)])
        d.peindre(patte, "poil", 9, d.poils(1.55, 2.6, 0.18), 0.04 if s < 0 else -0.05)
        d.meches(patte, "poil")
        d.peindre(d.corde([(X(24), 60), (X(26), 65), (X(23), 69)], 1.6), "cuir", 2)
    calotte = d.forme([(12, 34), (15, 16), (28, 6), (48, 6), (61, 16), (64, 34), (38, 40)])
    d.peindre(calotte, "cuir", 17, d.tissage(0.03) + 0.05 * np.sin(d.x * 0.35), 0.02)
    d.couture([(38, 7), (37, 26)], "cf9d6a")
    d.couture([(24, 9), (20, 26)], "cf9d6a")
    d.couture([(52, 9), (56, 26)], "cf9d6a")
    front = d.forme([(8, 34), (14, 22), (38, 25), (62, 22), (68, 34), (64, 45), (38, 49), (12, 45)])
    d.peindre(front, "poil", 11, d.poils(1.45, 2.8, 0.20), 0.10)
    d.meches(front, "poil")
    return d.fini()


def petase():
    d = Dessin(80, 62, 7)
    cx, cy = 40, 30
    d.peindre(d.corde([(17, 34), (24, 50), (40, 56), (56, 50), (63, 34)], 1.8), "cuir", 2)
    d.peindre(d.rond(40, 56, 2.6, 2.6), "cuir", 3)
    bord = d.forme([(4, 31), (14, 19), (40, 14), (66, 19), (76, 31), (62, 43), (40, 47), (18, 43)])
    onde = 0.05 * np.sin(np.arctan2((d.y - cy) * 2, d.x - cx) * 3)
    d.peindre(bord, "feutre", 6, d.tissage(0.035) + onde, 0.04)
    d.peindre(d.rond(cx + 2, cy + 2, 21, 9.5), "feutre", 3, 0, -0.26, trait=False, bord=1)
    dome = d.forme([(22, 30), (24, 17), (33, 10), (47, 10), (56, 17), (58, 30), (40, 38)])
    d.peindre(dome, "feutre", 14, d.tissage(0.035), 0.06)
    d.peindre(d.forme([(21.5, 30), (22.5, 25), (40, 31), (57.5, 25), (58.5, 30), (40, 38.5)]), "garance", 4)
    return d.fini()


def chaperon():
    d = Dessin(74, 76, 8)
    pointe = d.forme([(45, 9), (56, 12), (66, 24), (69, 42), (65, 45), (60, 32), (50, 22)])
    d.peindre(pointe, "garance", 7, d.tissage(0.03), -0.08)
    cape = d.forme([(23, 40), (12, 50), (5, 66), (18, 71), (36, 73), (54, 71), (67, 66), (60, 50), (49, 40)])
    a = np.arctan2(d.x - 36, d.y - 18)
    d.peindre(cape, "garance", 9, d.plis(a, 0.27, 0.15) + d.tissage(0.03))
    d.couture([(7, 63), (18, 68), (36, 70), (54, 68), (65, 63)], "e3c77e", 3)
    tete = d.forme([(15, 42), (13, 24), (21, 10), (36, 5), (50, 9), (58, 24), (57, 42), (48, 50), (36, 52), (24, 50)])
    d.peindre(tete, "garance", 15, d.tissage(0.03), 0.04)
    creux = d.forme([(23, 40), (22, 26), (28, 17), (36, 14), (44, 17), (50, 26), (49, 40), (36, 48)])
    d.peindre(creux, "cuir_sombre", 7, 0, -0.38)
    ourlet = creux & ~nd.binary_erosion(creux, iterations=2)
    d.peindre(ourlet, "lin", 2, 0.10 * np.sin((d.x + d.y) * 1.3), 0.05, trait=False, bord=1)
    d.peindre(d.rond(36, 53, 2.4, 2.4), "bronze", 3)
    return d.fini()


# ------------------------------------------------------------------ au cou
def gourde_peau():
    d = Dessin(66, 80, 9)
    d.peindre(d.corde([(27, 20), (10, 28), (6, 46), (15, 62)], 2.6), "cuir", 2)
    d.peindre(d.corde([(37, 20), (54, 26), (60, 42), (52, 60)], 2.6), "cuir", 2)
    outre = d.forme([(26, 20), (20, 34), (11, 50), (14, 68), (32, 75), (52, 68), (55, 51), (45, 35), (39, 20)])
    froisse = nd.gaussian_filter(d.rng.normal(size=(d.h, d.l)), 2.4)
    d.peindre(outre, "cuir", 19, 0.10 * froisse / froisse.std() + d.poils(1.4, 1.6, 0.035), 0.03)
    d.couture([(47, 38), (54, 52), (50, 67)], "f2ead6", 4)
    d.peindre(d.forme([(24, 23), (24, 17), (41, 17), (41, 23), (33, 25)]), "cuir_sombre", 3, 0.13 * np.sin(d.y * 2.4))
    d.peindre(d.forme([(28, 17), (27, 8), (32, 5), (38, 8), (37, 17)]), "corne", 5, 0, 0.04)
    return d.fini()


def gourde_terre():
    d = Dessin(72, 80, 10)
    d.peindre(d.corde([(20, 22), (8, 12), (30, 3), (56, 5), (64, 14), (52, 22)], 2.4), "osier", 2, 0.16 * np.sin((d.x + d.y) * 1.7))
    for s in (-1, 1):
        d.peindre(d.corde([(36 + s * 7, 17), (36 + s * 18, 19), (36 + s * 19, 31)], 4.2), "terre", 3)
    cx, cy = 36, 49
    r = np.hypot(d.x - cx, d.y - cy)
    corps = d.rond(cx, cy, 26, 26)
    d.peindre(corps, "terre", 20, np.where(np.abs((r % 6.5) - 3) < 0.6, -0.17, 0) + d.tissage(0.02), 0.03)
    d.peindre(d.rond(cx, cy, 4.5, 4.5), "terre", 5, 0, 0.10)
    a = np.arctan2(d.y - cy, d.x - cx)
    for k in range(18):
        t = k / 18 * 2 * np.pi
        d.points([(cx + np.cos(t) * 17.2, cy + np.sin(t) * 17.2), (cx + np.cos(t) * 18.2, cy + np.sin(t) * 18.2)], "e3b08e")
    d.peindre(d.forme([(30, 26), (31, 14), (28, 10), (44, 10), (41, 14), (42, 26)], False), "terre", 5, 0, 0.02)
    d.peindre(d.forme([(27, 12), (28, 8), (44, 8), (45, 12)], False), "terre", 2, 0, 0.12)
    d.peindre(d.forme([(32, 8), (33, 4), (39, 4), (40, 8)], False), "osier", 3)
    return d.fini()


def gourde_cuir():
    d = Dessin(72, 82, 11)
    d.peindre(d.corde([(15, 38), (4, 22), (20, 7), (52, 7), (68, 22), (57, 38)], 3.4), "cuir_sombre", 2, 0, 0.05)
    d.peindre(d.rond(62, 13, 3.4, 3.4), "bronze", 3)
    corps = d.forme([(29, 23), (17, 33), (10, 50), (13, 69), (36, 77), (59, 69), (62, 50), (55, 33), (43, 23)])
    d.peindre(corps, "cuir", 20, d.tissage(0.025) + 0.03 * np.sin(d.x * 0.6), -0.02)
    dedans = nd.binary_erosion(corps, iterations=5)
    lis = dedans & ~nd.binary_erosion(dedans)
    d.points([(x, y) for y, x in zip(*np.where(lis)) if (x + y) % 3], "cf9d6a")
    for s in (-1, 1):
        d.peindre(d.forme([(36 + s * 19, 33), (36 + s * 25, 36), (36 + s * 24, 43), (36 + s * 18, 41)]), "cuir_sombre", 3)
    # croisillon gravé, comme sur les gourdes de pèlerin
    for s in (-1, 1):
        d.couture([(36 - s * 9, 43), (36 + s * 9, 63)], "4a2a1a", 3)
        d.couture([(36 - s * 9, 44), (36 + s * 9, 64)], "cf9d6a", 3)
    d.peindre(d.forme([(29, 26), (30, 18), (42, 18), (43, 26), (36, 28)]), "cuir_sombre", 4, 0, 0.04)
    d.peindre(d.forme([(32, 18), (31, 12), (41, 12), (40, 18)], False), "corne", 4)
    return d.fini()


# ------------------------------------------------------------------ sur le corps
def _habit(d, manche, bas, rampe_, matiere, cou=9.0, epaule=17.0, taille=15.0, haut=8.0, clair=0.0):
    """Tunique à plat : manches (longueur, ouverture), bas (largeur, longueur) ; renvoie son corps."""
    cx = d.l / 2
    lm, om = manche
    lb, yb = bas
    for s in (-1, 1):
        X = lambda v: cx + s * v
        if lm > 0:
            m = d.forme([(X(epaule - 3), haut + 1), (X(epaule + 3), haut + 4), (X(epaule + lm * 0.42), haut + lm * 0.95), (X(epaule + lm * 0.42 - om * 0.95), haut + lm * 0.95 + om * 0.42),
                         (X(epaule - 3), haut + 16)], False)
            d.peindre(m, rampe_, 7, matiere, clair + (0.03 if s < 0 else -0.06))
    corps = d.forme([(cx - cou, haut - 2), (cx - epaule, haut + 2), (cx - epaule + 1, haut + 16), (cx - taille, yb * 0.55), (cx - lb, yb - 2), (cx - lb * 0.5, yb), (cx, yb + 1), (cx + lb * 0.5, yb), (cx + lb, yb - 2),
                     (cx + taille, yb * 0.55), (cx + epaule - 1, haut + 16), (cx + epaule, haut + 2), (cx + cou, haut - 2)], False)
    d.peindre(corps, rampe_, 12, matiere, clair)
    return corps


def _encolure(d, larg, prof, rampe_, haut=6.0, pointe=False):
    cx = d.l / 2
    pts = [(cx - larg, haut - 1), (cx - larg * 0.75, haut + prof * 0.6), (cx, haut + prof), (cx + larg * 0.75, haut + prof * 0.6), (cx + larg, haut - 1)]
    trou = d.forme(pts, False) if pointe else d.forme(pts + [(cx, haut - 2)])
    lisere = nd.binary_dilation(trou, iterations=2) & (d.o[..., 3] > 0) & ~trou
    d.peindre(lisere, rampe_, 2, 0, 0.04, trait=False, bord=1)
    d.o[trou] = 0
    # le dos du col, vu par l'encolure
    dos = d.forme([(cx - larg, haut - 1), (cx, haut + 1.5), (cx + larg, haut - 1), (cx + larg * 0.8, haut + prof * 0.42), (cx, haut + prof * 0.5), (cx - larg * 0.8, haut + prof * 0.42)], False) & trou
    d.peindre(dos, rampe_, 3, 0, -0.34, trait=False, bord=1)


def _ceinture(d, corps, y, rampe_, boucle="bronze", e=2.4):
    b = corps & (np.abs(d.y - y - 1.6 * np.cos((d.x - d.l / 2) / 14)) < e)
    d.peindre(b, rampe_, 2.5)
    if boucle:
        d.peindre(d.rond(d.l / 2, y + 1.6, 3.6, 3.6), boucle, 4)


def tunique_laine():
    d = Dessin(72, 74, 12)
    plis = d.plis(d.x - 36 + (d.y - 40) * (d.x - 36) * 0.006, 8.5, 0.10) * np.clip((d.y - 34) / 20, 0, 1)
    c = _habit(d, (17, 11), (19, 67), "laine", plis + d.tissage(0.06), clair=0.10)
    bas = c & (d.y > 60)
    d.peindre(bas, "lin", 3, 0.10 * np.sin(d.x * 1.6), -0.02, trait=False, bord=1)
    _encolure(d, 7.5, 8, "lin")
    _ceinture(d, c, 39, "cuir")
    d.points([(36, 40.6)], "f6e9b8")
    return d.fini()


def tunique_carreaux():
    d = Dessin(76, 80, 13)
    # les braies dépassent dessous
    for s in (-1, 1):
        X = lambda v: 38 + s * v
        j = d.forme([(X(1), 50), (X(16), 50), (X(17), 72), (X(15), 77), (X(5), 77), (X(3), 70)], False)
        d.peindre(j, "guede", 7, 0.09 * np.sin(d.x * 1.4) + d.tissage(0.03), -0.04)
        d.peindre(j & (d.y > 73), "cuir", 2, 0.12 * np.sin(d.x * 2.2), trait=False)
    c = np.zeros((d.h, d.l))
    c += np.where((d.x - 38) % 11 < 3.2, -0.20, 0) + np.where(d.y % 11 < 3.2, -0.20, 0)
    c += np.where(np.abs((d.x - 38) % 11 - 7) < 0.6, 0.22, 0) + np.where(np.abs(d.y % 11 - 7) < 0.6, 0.22, 0)
    m = _habit(d, (22, 10), (18, 60), "vert", c + d.tissage(0.03), clair=0.08)
    _encolure(d, 7.5, 6.5, "garance")
    d.peindre(m & (d.y > 57), "garance", 2, 0, 0.02, trait=False, bord=1)
    _ceinture(d, m, 37, "cuir")
    return d.fini()


def chiton():
    d = Dessin(68, 80, 14)
    cx = 34
    corps = d.forme([(13, 9), (22, 11), (28, 16), (34, 18), (40, 16), (46, 11), (55, 9), (57, 24), (50, 36), (56, 60), (58, 74), (46, 76), (34, 75), (22, 76), (10, 74), (12, 60), (18, 36), (11, 24)], False)
    vers = (d.x - cx) / (1 + np.clip(np.abs(d.y - 38), 0, 40) * 0.013)
    plis = np.where(d.y > 38, d.plis(vers, 5.4, 0.24), d.plis(np.hypot((d.x - cx) * 0.75, d.y + 6), 6.2, 0.20))
    d.peindre(corps, "blanchi", 9, plis, 0.13)
    d.peindre(corps & (d.y > 69), "guede", 3, 0, 0.0, trait=False, bord=1)
    zig = corps & (d.y > 69) & (np.abs((d.y - 72.0) - np.where((d.x // 2) % 2 < 1, -0.8, 0.8)) < 0.6)
    d.points([(x, y) for y, x in zip(*np.where(zig))], "ece6da")
    ceint = corps & (np.abs(d.y - 37) < 1.8)
    d.peindre(ceint, "garance", 2)
    d.peindre(d.corde([(33, 38), (30, 46), (31, 52)], 1.7), "garance", 2)
    d.peindre(d.corde([(35, 38), (38, 45), (37, 50)], 1.7), "garance", 2)
    for x in (18, 50):
        d.peindre(d.rond(x, 11, 3.2, 3.2), "bronze", 3)
    return d.fini()


def cotte():
    d = Dessin(78, 84, 15)
    plis = d.plis((d.x - 39) / (1 + np.clip(d.y - 40, 0, 40) * 0.016), 7.2, 0.17) * np.clip((d.y - 40) / 14, 0, 1)
    c = _habit(d, (27, 9), (24, 78), "guede", plis + d.tissage(0.03), epaule=17, taille=14, clair=0.06)
    d.peindre(c & (d.y > 74), "lin", 2, 0, 0.0, trait=False, bord=1)
    _encolure(d, 7.5, 5.5, "lin")
    fente = d.forme([(38, 11), (40, 11), (40, 25), (38, 25)], False)
    d.peindre(fente, "lin", 1, 0, -0.2)
    for y in (14, 18, 22):
        d.points([(36, y), (37, y + 1), (38, y + 1), (39, y), (40, y + 1), (41, y)], "f2ead6")
    _ceinture(d, c, 41, "cuir_sombre")
    d.peindre(d.corde([(42, 43), (44, 52), (43, 58)], 2.4), "cuir_sombre", 2)
    d.peindre(d.forme([(24, 43), (31, 43), (32, 51), (28, 54), (23, 51)]), "cuir", 4)
    d.points([(27, 47), (28, 47)], "e3c77e")
    return d.fini()


# ------------------------------------------------------------------ sur les épaules
def manteau_laine():
    d = Dessin(80, 72, 16)
    cx = 40
    a = np.arctan2(d.x - cx, d.y + 10)
    c = d.forme([(28, 9), (40, 12), (52, 9), (64, 24), (75, 48), (73, 60), (58, 65), (40, 67), (22, 65), (7, 60), (5, 48), (16, 24)])
    d.peindre(c, "laine", 12, d.plis(a, 0.23, 0.18) + d.tissage(0.05), 0.09)
    r = np.hypot(d.x - cx, d.y + 10)
    d.peindre(c & (np.abs(r - 60 - 4 * np.abs(a)) < 1.6), "lin", 2, 0, -0.05, trait=False, bord=1)
    d.meches(c & (d.y > 54), "laine", True, 4)
    d.peindre(d.forme([(27, 12), (31, 6), (40, 9), (49, 6), (53, 12), (40, 20)]), "laine", 5, d.tissage(0.05), 0.16)
    creux = d.forme([(32, 9), (40, 11), (48, 9), (44, 15), (40, 17), (36, 15)])
    d.peindre(creux, "laine", 4, 0, -0.42)
    d.peindre(d.corde([(33, 21), (47, 18)], 2.2), "bronze", 2)
    d.peindre(d.rond(33, 21, 3.4, 3.4), "bronze", 4)
    d.peindre(d.rond(47, 18, 3.0, 3.0), "bronze", 4)
    return d.fini()


def manteau_drape():
    d = Dessin(74, 78, 17)
    pan = d.forme([(18, 10), (32, 6), (52, 10), (62, 26), (64, 54), (60, 72), (44, 74), (24, 73), (12, 66), (10, 34)])
    diag = (d.x * 0.62 + d.y * 0.78)
    d.peindre(pan, "lin", 10, d.plis(diag + 3 * np.sin(d.x / 9), 8.2, 0.20) + d.tissage(0.025), 0.06)
    bas = pan & (nd.distance_transform_edt(pan) < 4.5) & (d.y > 34)
    d.peindre(bas, "garance", 3, 0, 0.0, trait=False, bord=1)
    echarpe = d.forme([(12, 26), (20, 8), (34, 4), (40, 10), (50, 28), (64, 42), (66, 54), (52, 50), (34, 36), (24, 30), (18, 40)])
    d.peindre(echarpe, "lin", 8, d.plis(d.x * -0.62 + d.y * 0.78, 5.4, 0.22), 0.12)
    lis = echarpe & (np.abs((d.x - 20) * 0.62 - (d.y - 34) * 0.78 + 5.0) < 1.6) & (d.x > 26)
    d.peindre(lis, "garance", 2, 0, 0.05, trait=False, bord=1)
    d.peindre(d.rond(28, 14, 3.6, 3.6), "bronze", 4)
    return d.fini()


def manteau_fourrure():
    d = Dessin(80, 82, 18)
    cx = 40
    a = np.arctan2(d.x - cx, d.y + 16)
    c = d.forme([(26, 14), (54, 14), (64, 30), (71, 58), (72, 74), (56, 78), (40, 77), (24, 78), (8, 74), (9, 58), (16, 30)])
    d.peindre(c, "vert", 12, d.plis(a, 0.20, 0.17) + d.tissage(0.03), 0.03)
    dedans = d.forme([(38, 20), (42, 20), (48, 46), (53, 77), (40, 76), (27, 77), (32, 46)])
    d.peindre(dedans, "poil_gris", 9, d.poils(1.5, 2.6, 0.17), -0.08)
    # queues d'hermine sur la doublure
    for x, y in [(40, 34), (36, 46), (44, 48), (39, 58), (33, 66), (47, 67)]:
        d.points([(x, y), (x, y + 1), (x, y + 2)], "3a3836")
    ourlet = c & (d.y > 71 + np.abs(d.x - cx) * -0.03) & ~dedans
    d.peindre(ourlet, "poil_gris", 4, d.poils(1.5, 1.6, 0.15), 0.08)
    col = d.forme([(20, 22), (23, 11), (33, 5), (47, 5), (57, 11), (60, 22), (50, 26), (44, 19), (40, 23), (36, 19), (30, 26)])
    d.peindre(col, "poil_gris", 8, d.poils(1.2, 2.2, 0.17), 0.10)
    d.meches(col, "poil_gris")
    d.peindre(d.forme([(33, 9), (40, 11), (47, 9), (44, 15), (40, 18), (36, 15)]), "poil_gris", 3, 0, -0.45)
    d.peindre(d.corde([(32, 25), (40, 28), (48, 25)], 1.8), "bronze", 2, 0.2 * np.sin(d.x * 2.1))
    for x in (32, 48):
        d.peindre(d.rond(x, 25, 2.8, 2.8), "bronze", 3)
    return d.fini()


# ------------------------------------------------------------------ au dos
def hotte():
    d = Dessin(70, 82, 19)
    cx = 35
    for s in (-1, 1):
        d.peindre(d.corde([(cx + s * 13, 18), (cx + s * 30, 30), (cx + s * 29, 52), (cx + s * 16, 66)], 3.6), "cuir", 2, 0, 0.03)
    corps = d.forme([(9, 16), (35, 24), (61, 16), (56, 46), (49, 72), (35, 77), (21, 72), (14, 46)])
    brin = np.sin((d.x - cx) / (1.0 - d.y * 0.0042) * 0.95)
    rang = np.sin((d.y - 0.012 * (d.x - cx) ** 2 * -1) * 1.25)
    d.peindre(corps, "osier", 16, 0.17 * np.sign(brin) * np.sign(rang) + 0.07 * rang, 0.0)
    for y in (38, 58):
        b = corps & (np.abs(d.y + 0.008 * (d.x - cx) ** 2 - y - 3) < 1.7)
        d.peindre(b, "osier", 2, 0.16 * np.sin(d.x * 1.8), 0.14)
    bouche = d.rond(cx, 16, 27, 9)
    d.peindre(bouche, "osier", 3, 0.16 * np.sin(np.arctan2((d.y - 16) * 3, d.x - cx) * 26), 0.12)
    d.peindre(d.rond(cx, 16.5, 22.5, 6), "osier", 5, 0.09 * np.sign(np.sin(d.x * 1.1)), -0.42)
    return d.fini()


# ------------------------------------------------------------------ l'âge industriel
def chemise_gilet():
    """Chemise de coton blanc, gilet de drap boutonné, foulard noué : l'habit de l'ouvrier."""
    d = Dessin(82, 76, 21)
    cx = 41
    corps = _habit(d, (28, 10), (18, 68), "blanchi", 0.05 * np.sin(d.x * 0.9 + d.y * 0.2) + d.tissage(0.025), clair=0.10)
    gilet = d.forme([(cx - 13, 7), (cx - 3, 30), (cx, 33), (cx + 3, 30), (cx + 13, 7), (cx + 17, 11), (cx + 14, 24), (cx + 16, 58),
                     (cx + 8, 56), (cx, 63), (cx - 8, 56), (cx - 16, 58), (cx - 14, 24), (cx - 17, 11)], False) & corps
    d.peindre(gilet, "guede", 8, d.tissage(0.03) + 0.04 * np.sin(d.x * 1.1), 0.0)
    d.peindre(d.forme([(cx - 0.8, 33), (cx + 0.8, 33), (cx + 0.8, 62), (cx - 0.8, 62)], False), "guede", 1, 0, -0.3, trait=False)
    for y in (36, 42, 48, 54):
        d.peindre(d.rond(cx + 3, y, 1.4, 1.4), "bronze", 1.5, 0, 0.15)
    for x in (cx - 9, cx + 9):
        d.peindre(d.forme([(x - 4, 45), (x + 4, 45), (x + 4, 47), (x - 4, 47)], False), "guede", 1, 0, -0.25, trait=False)
    d.peindre(d.corde([(cx + 4, 42), (cx + 7, 48), (cx + 11, 46)], 1.2), "or", 1, 0.2 * np.sin(d.x * 2.4), 0.1, trait=False)
    _encolure(d, 7.0, 5.0, "blanchi")
    d.peindre(d.corde([(cx - 8, 9), (cx, 14), (cx + 8, 9)], 4.0), "garance", 3, 0.10 * np.sin(d.x * 1.9))
    d.peindre(d.forme([(cx - 1, 13), (cx + 5, 21), (cx + 1, 24), (cx - 2, 17)]), "garance", 3)
    d.peindre(d.forme([(cx + 1, 13), (cx - 5, 20), (cx - 2, 23), (cx + 2, 17)]), "garance", 3, 0, -0.08)
    return d.fini()


def redingote():
    """Long manteau de drap noir, cintré, à revers et deux rangs de boutons."""
    d = Dessin(82, 86, 22)
    cx = 41
    plis = d.plis((d.x - cx) / (1 + np.clip(d.y - 42, 0, 44) * 0.018), 8.4, 0.13) * np.clip((d.y - 44) / 12, 0, 1)
    corps = _habit(d, (29, 11), (24, 80), "nuit", plis + d.tissage(0.03), taille=13, clair=0.10)
    d.peindre(d.forme([(cx - 6, 7), (cx + 6, 7), (cx + 1, 30), (cx - 1, 30)], False), "blanchi", 4, 0, 0.06)
    d.peindre(d.forme([(cx - 2.5, 9), (cx + 2.5, 9), (cx + 2, 24), (cx, 27), (cx - 2, 24)], False), "garance", 2)
    for s in (-1, 1):
        X = lambda v: cx + s * v
        d.peindre(d.forme([(X(5), 6), (X(10), 5), (X(16), 13), (X(12), 17), (X(13), 21), (X(1), 36), (X(2), 26)], False), "nuit", 5, d.tissage(0.02), 0.20 if s < 0 else 0.12)
        for y in (38, 45, 52):
            d.peindre(d.rond(X(6), y, 1.6, 1.6), "bronze", 1.5, 0, 0.12)
        d.peindre(d.forme([(X(12), 57), (X(20), 57), (X(20), 60), (X(12), 60)], False), "nuit", 2, 0, 0.16)
    d.peindre(corps & (np.abs(d.x - cx) < 0.8) & (d.y > 36), "nuit", 1, 0, -0.4, trait=False)
    return d.fini()


def haut_de_forme():
    """Chapeau de soie haut et luisant, ruban sombre."""
    d = Dessin(74, 74, 23)
    cx = 37
    d.peindre(d.forme([(3, 56), (12, 51), (cx, 49), (62, 51), (71, 56), (60, 65), (cx, 68), (14, 65)]), "nuit", 5, 0, 0.06)
    d.peindre(d.rond(cx + 1, 58, 22, 6), "nuit", 3, 0, -0.35, trait=False, bord=1)
    fut = d.forme([(17, 58), (18, 36), (14, 11), (cx, 13), (60, 11), (56, 36), (57, 58), (cx, 63)], False)
    reflet = 0.30 * np.exp(-((d.x - 27) / 3.0) ** 2) + 0.12 * np.exp(-((d.x - 49) / 2.4) ** 2)
    d.peindre(fut, "nuit", 13, reflet, -0.02)
    d.peindre(d.rond(cx, 11, 23, 5.5), "nuit", 4, 0, 0.12)
    d.peindre(d.forme([(17, 50), (cx, 55), (57, 50), (57, 58), (cx, 63.5), (17, 58)], False), "garance", 4, 0, -0.10)
    return d.fini()


# ------------------------------------------------------------------ l'ère moderne et le futur
def costume():
    """Veston de drap gris à revers, chemise blanche et cravate, un mouchoir à la poche."""
    d = Dessin(82, 76, 24)
    cx = 41
    raies = np.where(np.abs((d.x - cx) % 6 - 3) < 0.6, 0.07, 0.0)
    _habit(d, (29, 10), (17, 66), "nuit", raies + d.tissage(0.02), taille=14, clair=0.16)
    d.peindre(d.forme([(cx - 8, 6), (cx + 8, 6), (cx + 1, 38), (cx - 1, 38)], False), "blanchi", 5, 0, 0.08)
    d.peindre(d.forme([(cx - 2.4, 11), (cx + 2.4, 11), (cx + 1.4, 15), (cx + 3, 31), (cx, 35), (cx - 3, 31), (cx - 1.4, 15)], False), "garance", 2, 0.10 * np.sin((d.x + d.y) * 1.2))
    for s in (-1, 1):
        X = lambda v: cx + s * v
        d.peindre(d.forme([(X(7), 5), (X(12), 5), (X(16), 15), (X(11.5), 18), (X(13), 22), (X(0.6), 41), (X(2), 32)], False), "nuit", 5, 0, 0.26 if s < 0 else 0.18)
        d.peindre(d.forme([(X(7), 52), (X(15), 51), (X(15), 53.6), (X(7), 54.6)], False), "nuit", 2, 0, 0.0)
        d.peindre(d.forme([(X(1), 5), (X(7), 4), (X(8), 9), (X(4), 14)], False), "blanchi", 2.5, 0, 0.1)
    d.peindre(d.forme([(cx + 9, 27), (cx + 11, 22), (cx + 12.5, 25), (cx + 14.5, 22.5), (cx + 15, 27)], False), "blanchi", 2, 0, 0.1)
    for y in (45, 54):
        d.peindre(d.rond(cx + 1, y, 1.7, 1.7), "corne", 1.5)
    return d.fini()


def pardessus():
    """Imperméable de gabardine, col relevé, ceinture nouée et deux rangs de boutons."""
    d = Dessin(84, 88, 25)
    cx = 42
    plis = d.plis((d.x - cx) / (1 + np.clip(d.y - 48, 0, 40) * 0.016), 9.0, 0.12) * np.clip((d.y - 50) / 10, 0, 1)
    corps = _habit(d, (30, 12), (24, 82), "feutre", plis + d.tissage(0.025), taille=15, clair=0.12)
    d.peindre(corps & (np.abs(d.x - cx - 3) < 0.8) & (d.y > 24), "feutre", 1, 0, -0.35, trait=False)
    for s in (-1, 1):
        X = lambda v: cx + s * v
        d.peindre(d.forme([(X(3), 8), (X(11), 1), (X(17), 12), (X(12), 19), (X(6), 27), (X(1), 19)], False), "feutre", 5, d.tissage(0.02), 0.26 if s < 0 else 0.16)
        for y in (32, 41, 59, 68):
            d.peindre(d.rond(X(8), y, 1.8, 1.8), "cuir_sombre", 1.5, 0, 0.08)
        d.peindre(d.forme([(X(14), 17), (X(21), 14), (X(22), 17), (X(15), 20)], False), "feutre", 2, 0, 0.0)
    _ceinture(d, corps, 49, "feutre", None, 3.0)
    d.peindre(d.forme([(cx - 5, 46), (cx + 5, 46), (cx + 5, 55), (cx - 5, 55)], False) & ~d.forme([(cx - 2.6, 48.4), (cx + 2.6, 48.4), (cx + 2.6, 52.6), (cx - 2.6, 52.6)], False), "cuir", 2)
    return d.fini()


def chapeau_feutre():
    """Feutre mou à bord baissé, calotte pincée, ruban sombre."""
    d = Dessin(82, 60, 26)
    cx = 41
    d.peindre(d.forme([(3, 40), (12, 34), (cx, 32), (70, 34), (79, 40), (66, 50), (cx, 54), (16, 50)]), "laine", 6, d.tissage(0.02), 0.10)
    calotte = d.forme([(18, 42), (20, 22), (25, 10), (34, 7), (cx, 12), (49, 6), (58, 11), (62, 23), (64, 42), (cx, 48)])
    creux = -0.30 * np.exp(-((d.x - cx) / 3.4) ** 2) * np.clip((26 - d.y) / 12, 0, 1)
    d.peindre(calotte, "laine", 12, creux + d.tissage(0.02), 0.14)
    d.peindre(d.forme([(18.6, 34), (cx, 40), (63.4, 34), (64, 42), (cx, 48), (18, 42)], False), "cuir_sombre", 3)
    return d.fini()


def combinaison():
    """Combinaison d'une pièce : épaules de couleur, liseré qui luit, fermeture et ceinture blanches."""
    d = Dessin(84, 92, 27)
    cx = 42
    for s in (-1, 1):       # les jambes
        X = lambda v: cx + s * v
        j = d.forme([(X(0.6), 50), (X(15), 48), (X(16.5), 76), (X(4), 77)], False)
        d.peindre(j, "nuit", 8, d.tissage(0.015), 0.22)
        d.peindre(d.forme([(X(3.6), 73), (X(16.8), 72), (X(18), 86), (X(3), 87)], False), "coque", 5, 0, 0.04)
        d.peindre(j & d.forme([(X(13.4), 50), (X(15.4), 50), (X(16.6), 72), (X(14.6), 72)], False), "guede", 2, 0, 0.1, trait=False)
    corps = _habit(d, (30, 10), (15, 56), "nuit", d.tissage(0.015), taille=14, clair=0.22)
    for s in (-1, 1):
        X = lambda v: cx + s * v
        d.peindre(d.forme([(X(6), 5), (X(17), 9), (X(24), 17), (X(16), 25), (X(3), 20)], False), "guede", 7, d.tissage(0.015), 0.10 if s < 0 else 0.0)
        d.peindre(d.corde([(X(2), 21), (X(9), 23.5), (X(16), 26)], 1.8), "lueur", 1, 0, 0.25, trait=False)
    d.peindre(corps & (np.abs(d.x - cx) < 1.0) & (d.y > 12), "coque", 1, 0, 0.0, trait=False)
    _ceinture(d, corps, 48, "coque", "lueur", 2.6)
    d.peindre(d.rond(cx + 8, 32, 2.8, 2.8), "lueur", 2, 0, 0.2)
    _encolure(d, 7.5, 4.5, "coque")
    return d.fini()


def blouson_gonfle():
    """Blouson à boudins, très chaud et presque sans poids, col montant."""
    d = Dessin(84, 76, 28)
    cx = 42
    boudins = 0.24 * np.abs(np.sin((d.y + 0.10 * np.abs(d.x - cx)) / 8.0 * np.pi)) - 0.14
    corps = _habit(d, (29, 14), (19, 64), "vert", boudins, epaule=18, taille=17, clair=0.16)
    d.peindre(corps & (d.y > 59), "coque", 3, d.plis(d.x, 3.0, 0.12), 0.0)
    d.peindre(corps & (np.abs(d.x - cx) < 1.2) & (d.y > 14) & (d.y < 60), "lueur", 1, 0, 0.2, trait=False)
    d.peindre(d.forme([(cx - 12, 11), (cx - 11, 2), (cx, 5), (cx + 11, 2), (cx + 12, 11), (cx, 18)], False), "coque", 5, d.plis(d.y, 5.0, 0.10), 0.06)
    for s in (-1, 1):
        d.peindre(d.forme([(cx + s * 8, 42), (cx + s * 14, 50), (cx + s * 12.6, 51.4), (cx + s * 6.6, 43.4)], False), "coque", 1.5, 0, 0.05)
    return d.fini()


OBJETS = {f.__name__: f for f in (bonnet_fourrure, chapeau_tresse, bonnet_laine, chapka, petase, chaperon, gourde_peau, gourde_terre,
                                  gourde_cuir, tunique_laine, tunique_carreaux, chiton, cotte, manteau_laine, manteau_drape,
                                  manteau_fourrure, hotte, chemise_gilet, redingote, haut_de_forme,
                                  costume, pardessus, chapeau_feutre, combinaison, blouson_gonfle)}


# ------------------------------------------------------------------ portées, image par image
CASE = (48, 40)              # une vue de la coiffe portée
PRISE = (24, 14)             # dans la case : le sommet du crâne, au milieu
VUES = ["", "_face", "_dos"]


def _tete(vue):
    """Le crâne dans la case : bord gauche, bord droit, sommet, bas du front (la nuque de dos)."""
    x, y = PRISE
    return (x - 10.5, x + 9.5, y, y + 7) if vue == "" else (x - 10.5, x + 10.5, y, y + (7 if vue == "_face" else 11))


def _calotte(d, vue, rampe_, matiere, haut=3.0, large=1.0, bas=0.0, clair=0.0):
    g, r, t, f = _tete(vue)
    g, r, t, f = g - large, r + large, t - haut, f + bas
    m, l = (g + r) / 2, (r - g) / 2
    return d.peindre(d.forme([(g, f), (g + l * 0.10, t + 5.0), (m - l * 0.55, t + 0.8), (m, t), (m + l * 0.55, t + 0.8), (r - l * 0.10, t + 5.0), (r, f), (m, f + 1.5)]), rampe_, 8, matiere, clair)


def _bande(d, vue, rampe_, matiere, haut, epais, large=2.0, creux=1.0, clair=0.0):
    """Ce qui ceint le front : creux > 0, la bande descend au milieu (vue de face et de dos)."""
    g, r, t, f = _tete(vue)
    g, r, m = g - large, r + large, (g + r) / 2
    c = creux if vue else creux * 0.4
    y = f - haut - (1.5 if vue == "_face" else 0.5)      # les yeux restent visibles
    return d.peindre(d.forme([(g, y), (m, y + c), (r, y), (r + 0.6, y + epais / 2), (r, y + epais), (m, y + epais + c), (g, y + epais), (g - 0.6, y + epais / 2)]), rampe_, 3.2, matiere, clair)


def _aile(d, vue, rampe_, matiere, large, plat, y0=5.0):
    """Le bord d'un chapeau vu d'un peu au-dessus."""
    g, r, t, f = _tete(vue)
    m, y = (g + r) / 2, t + y0
    d.peindre(d.rond(m, y, (r - g) / 2 + large, plat), rampe_, 2.5, matiere)
    return m, y


def porter_bonnet_fourrure(d, v):
    _calotte(d, v, "poil", d.poils(1.35, 1.6, 0.13), 5, 0.2)
    d.meches(_bande(d, v, "poil_gris", d.poils(1.5, 1.2, 0.14), 5, 5.5, 0.6, 1.2, 0.06), "poil_gris", True, 2)


def porter_chapeau_tresse(d, v):
    m, y = _aile(d, v, "paille", 0.13 * np.sin(np.hypot(d.x - PRISE[0], (d.y - PRISE[1] - 5) * 2.4) * 2.0), 8.5, 6.2)
    g, r, t, f = _tete(v)
    d.peindre(d.forme([(m - 9.5, y), (m - 8.5, t - 2), (m - 4, t - 5), (m + 4, t - 5), (m + 8.5, t - 2), (m + 9.5, y), (m, y + 2.6)]), "paille", 7, 0.10 * np.sin(d.y * 2.0), 0.03)
    d.peindre(d.forme([(m - 9.6, y + 0.4), (m - 9.3, y - 2.2), (m, y), (m + 9.3, y - 2.2), (m + 9.6, y + 0.4), (m, y + 3)]), "cuir", 2, trait=False)


def porter_bonnet_laine(d, v):
    _calotte(d, v, "laine", 0.11 * np.sin(d.x * 1.9), 5.5, 0, 0, 0.09)
    _bande(d, v, "lin", 0.12 * np.sin(d.x * 2.1), 4.5, 4.5, 0.4, 1.2)


def porter_chapka(d, v):
    g, r, t, f = _tete(v)
    pattes = {"": [(g + 5.5, 0)], "_face": [(g - 0.5, -1), (r + 0.5, 1)], "_dos": [(g + 0.5, -1), (r - 0.5, 1)]}[v]
    for x, s in pattes:
        p = d.forme([(x - 3.2, f - 4), (x + 3.2, f - 4), (x + 3.2 + s * 0.6, f + 5), (x + s * 0.8, f + 9), (x - 3.2 + s * 0.6, f + 5)])
        d.meches(d.peindre(p, "poil", 3, d.poils(1.55, 1.4, 0.14), 0.0), "poil", True, 2)
    if v == "_dos":
        d.meches(d.peindre(d.forme([(g, f - 6), (r, f - 6), (r - 1, f + 3), (g + 1, f + 3)]), "poil", 4, d.poils(1.55, 1.6, 0.14)), "poil", True, 2)
    _calotte(d, v, "cuir", 0.04 * np.sin(d.x * 0.9), 6, 0.2, 0, 0.04)
    d.meches(_bande(d, v, "poil", d.poils(1.45, 1.4, 0.15), 7, 6.5, 1.2, 1.0, 0.12), "poil", True, 2)


def porter_petase(d, v):
    m, y = _aile(d, v, "feutre", d.tissage(0.03), 9.0, 5.2, 5.5)
    g, r, t, f = _tete(v)
    d.peindre(d.forme([(m - 9.6, y), (m - 8.4, t - 1), (m - 4, t - 3.6), (m + 4, t - 3.6), (m + 8.4, t - 1), (m + 9.6, y), (m, y + 2.4)]), "feutre", 7, d.tissage(0.03), 0.08)
    d.peindre(d.forme([(m - 9.7, y + 0.4), (m - 9.4, y - 1.8), (m, y + 0.2), (m + 9.4, y - 1.8), (m + 9.7, y + 0.4), (m, y + 2.8)]), "garance", 2, trait=False)


def _capuche(d, v, teinte, ourlet, pointe=True):
    g, r, t, f = _tete(v)
    m = (g + r) / 2
    if v == "":              # le visage sort à droite, la pointe pend dans le dos
        if pointe:
            d.peindre(d.forme([(g - 1, t + 2), (g - 6, t + 7), (g - 8, t + 17), (g - 5.5, t + 17), (g - 2, t + 10)]), teinte, 3, 0, -0.08)
        d.peindre(d.forme([(g - 1.5, t + 14), (g - 2, t + 5), (g + 3, t - 1.5), (m + 1, t - 2.5), (r - 1, t - 0.5), (r + 0.6, t + 5), (r - 3, t + 7), (r - 6.5, t + 11), (r - 5, t + 17), (g + 1, t + 20)]), teinte, 7, d.tissage(0.03), 0.03)
        d.peindre(d.corde([(r + 0.4, t + 5), (r - 3.4, t + 7.2), (r - 6.6, t + 11.5), (r - 5.2, t + 16.5)], 1.7), ourlet, 1.5, trait=False)
    else:
        # la collerette couvre les épaules, le capuchon serre la tête
        d.peindre(d.forme([(m - 9, t + 12), (m + 9, t + 12), (m + 15, t + 19), (m + 14, t + 23), (m, t + 25), (m - 14, t + 23), (m - 15, t + 19)]), teinte, 5,
                  d.plis(d.x - m, 5.5, 0.12), 0.0)
        tout = d.forme([(m - 9.5, t + 15), (m - 12, t + 8), (m - 10, t + 1), (m - 4, t - 3), (m + 1, t - 4.5), (m + 5, t - 2.5), (m + 10, t + 1), (m + 12, t + 8), (m + 9.5, t + 15), (m, t + 18)])
        if v == "_face":
            trou = d.forme([(m - 6.5, t + 14), (m - 8.4, t + 8), (m - 6, t + 3.5), (m, t + 2), (m + 6, t + 3.5), (m + 8.4, t + 8), (m + 6.5, t + 14), (m, t + 16.5)])
            tout &= ~trou
            d.o[trou] = 0
        d.peindre(tout, teinte, 6, d.tissage(0.03), 0.03)
        if v == "_dos" and pointe:
            d.peindre(d.forme([(m - 3.5, t + 2), (m + 3, t + 2), (m + 1.5, t + 12), (m + 2.5, t + 22), (m - 0.5, t + 22), (m - 2.5, t + 12)]), teinte, 3, 0, -0.04)
        elif v == "_face":
            d.peindre(tout & nd.binary_dilation(trou), ourlet, 1.5, trait=False, bord=1)


def porter_chaperon(d, v):
    _capuche(d, v, "garance", "lin")


def porter_capuchon(d, v):
    """Celui de l'espion : sombre, sans rien qui dépasse."""
    _capuche(d, v, "nuit", "poil_gris", False)


def porter_lunettes(d, v):
    g, r, t, f = _tete(v)
    m, y = (g + r) / 2, t + 10.5
    if v == "_dos":
        return
    for x in ([r - 2.5] if v == "" else [m - 3.6, m + 3.6]):
        a = d.rond(x, y, 2.6 if v else 1.8, 2.6)
        d.peindre(a & ~nd.binary_erosion(a), "cuir_sombre", 2)
    d.points([(m, y)], "4c3224")
    if v == "":
        d.peindre(d.forme([(g + 9, y - 1), (r - 4, y - 1), (r - 4, y), (g + 9, y)], False), "cuir_sombre", 1)


def porter_haut_de_forme(d, v):
    m, y = _aile(d, v, "nuit", 0, 4.0, 3.2, 4.0)
    g, r, t, f = _tete(v)
    fut = d.forme([(m - 8.6, y), (m - 8.4, t - 4), (m - 8.8, t - 8), (m + 8.8, t - 8), (m + 8.4, t - 4), (m + 8.6, y), (m, y + 1.8)], False)
    d.peindre(fut, "nuit", 6, 0.32 * np.exp(-((d.x - m + 4) / 1.3) ** 2), 0.0)
    d.peindre(d.rond(m, t - 8, 8.8, 1.8), "nuit", 2, 0, 0.14)
    d.peindre(d.forme([(m - 8.7, y - 3), (m, y - 1.2), (m + 8.7, y - 3), (m + 8.7, y), (m, y + 2), (m - 8.7, y)], False), "garance", 2, 0, -0.08, trait=False)


def porter_chapeau_feutre(d, v):
    m, y = _aile(d, v, "laine", 0, 2.2, 2.6, 4.0)
    g, r, t, f = _tete(v)
    d.peindre(d.forme([(m - 8.6, y), (m - 8, t - 1), (m - 5.5, t - 5), (m, t - 3.4), (m + 5.5, t - 5), (m + 8, t - 1), (m + 8.6, y), (m, y + 2)]), "laine", 6,
              -0.22 * np.exp(-((d.x - m) / 1.8) ** 2) * (d.y < t + 1), 0.12)
    d.peindre(d.forme([(m - 8.4, y - 3), (m, y - 1.2), (m + 8.4, y - 3), (m + 8.6, y), (m, y + 2), (m - 8.6, y)], False), "cuir_sombre", 2, 0, 0.0, trait=False)


def porter_couronne(d, v):
    """La couronne du souverain : un cercle d'or fin posé sur les cheveux, trois grands fleurons, deux petits."""
    g, r, t, f = _tete(v)
    g, r = g + 1.8, r - 1.8
    m = (g + r) / 2
    y, creux = t + 1.6, (1.2 if v else 0.4)              # le haut du cercle
    for x, h in ((g + 1, 5.2), (m - 4.2, 3.0), (m, 6.2), (m + 4.2, 3.0), (r - 1, 5.2)):
        b = y + creux * (1 - ((x - m) / (r - m)) ** 2)
        d.peindre(d.forme([(x - 1.5, b + 1), (x - 0.9, b - h * 0.55), (x, b - h), (x + 0.9, b - h * 0.55), (x + 1.5, b + 1)], False), "or", 1.6, 0, 0.12, trait=False)
    d.peindre(d.forme([(g, y), (m, y + creux), (r, y), (r, y + 3.2), (m, y + 3.2 + creux), (g, y + 3.2)]), "or", 2.0, 0, 0.10)
    d.points([(m, y + creux + 1.6)], "9c3a2e")
    d.points([(m - 5, y + creux * 0.7 + 1.6), (m + 5, y + creux * 0.7 + 1.6)], "4f6190")


COIFFES_PORTEES = {n[7:]: f for n, f in list(globals().items()) if n.startswith("porter_")}


def coiffe(nom):
    """La feuille d'une coiffe portée : une case par vue."""
    o = Image.new("RGBA", (CASE[0] * 3, CASE[1]))
    for i, v in enumerate(VUES):
        d = Dessin(*CASE, 30 + i)
        COIFFES_PORTEES[nom](d, v)
        p = d.o[..., 3] > 0
        if nom != "lunettes":
            b = nd.binary_dilation(p) & ~p
            d.o[b] = (*[int(TRAIT[k:k + 2], 16) for k in (0, 2, 4)], 255)
        o.paste(Image.fromarray(d.o), (i * CASE[0], 0))
    return o


# ------------------------------------------------------------------ où est la tête
C = 80                       # côté d'une case des feuilles de personnages
GENS = ["heros_pl", "tribu_pl_homme", "tribu_pl_femme", "tribu_pl_enfant"]
HABITS = ["", "_cape_fourrure", "_vetement_chaud", "_vetement_leger"]


def tetes(feuille):
    """{ligne: [[x, y] du sommet du crâne par image]}, en unités du monde depuis les pieds : la tête de la
    première image de repos est retrouvée dans chaque autre image, là où elle lui ressemble le plus."""
    a = np.array(Image.open(os.path.join(ASSETS, "sprites", feuille + ".png")).convert("RGBA")).astype(np.float32)
    n, k = a.shape[1] // C, a.shape[0] // C
    a[..., :3] *= a[..., 3:] / 255
    a[..., 3] *= 1.5
    ref = a[:C, :C]
    pleins = ref[..., 3] > 0
    t = int(np.where(pleins.any(1))[0][0])
    xs = np.where(pleins[t:t + 5].any(0))[0]
    m = int(round((xs[0] + xs[-1]) / 2))
    H, L = 15, 9
    modele = ref[t:t + H, m - L:m + L + 1]
    res = {}
    for l in range(k):
        suivi = []
        for i in range(n):
            c = a[l * C:(l + 1) * C, i * C:(i + 1) * C]
            if not (c[..., 3] > 0).any():
                break
            v = np.lib.stride_tricks.sliding_window_view(c[:t + H + 34], modele.shape)[:, :, 0]
            y, x = np.unravel_index(np.argmin(np.abs(v - modele).sum((-1, -2, -3))), v.shape[:2])
            suivi.append([(int(x) + L - C / 2 + 0.5) / 2, (int(y) - C) / 2])
        if suivi:
            res[str(l)] = suivi
    return res


def piece(im):
    """L'objet posé sur la peau : 160 x 160, ombre portée en bas à droite (comme outils/dessins_objets.py)."""
    c = Image.new("RGBA", (160, 160))
    x, y = (160 - im.width) // 2, (160 - im.height) // 2 - 4
    c.paste(Image.new("RGBA", im.size, OMBRE + (255,)), (x + 3, y + 4), im.split()[3])
    c.alpha_composite(im, (x, y))
    return c


def planche():
    k = 3
    o = Image.new("RGB", (6 * 250, 5 * 260), (150, 110, 75))
    for i, (n, f) in enumerate(OBJETS.items()):
        im = f()
        im = im.resize((im.width * k, im.height * k), 0)
        o.paste(im, (i % 6 * 250 + 5, i // 6 * 260 + 5), im)
        ImageDraw.Draw(o).text((i % 6 * 250 + 5, i // 6 * 260 + 245), n)
    o.save("/tmp/vetements.png")


def planche_portees():
    """Contrôle : quelques images de chaque personnage, coiffées."""
    noms = list(COIFFES_PORTEES)
    o = Image.new("RGB", (9 * 240, 12 * 200), (120, 150, 90))
    r = 0
    for g in GENS:
        for iv, v in enumerate(VUES):
            f = g + HABITS[(r + iv) % 4] + v
            im = Image.open(os.path.join(ASSETS, "sprites", f + ".png")).convert("RGBA")
            t = tetes(f)
            for i in range(9):
                l = [0, 1, 2, 3, 4, 5, 6, 7, 0][i]
                im_ = min(len(t[str(l)]) - 1, [0, 3, 6, 4, 5, 4, 4, 5, 2][i])
                c = Image.new("RGBA", (C, C + 20))
                c.alpha_composite(im.crop((im_ * C, l * C, im_ * C + C, l * C + C)), (0, 20))
                x, y = t[str(l)][im_]
                h = coiffe(noms[(i + r) % len(noms)]).crop((iv * CASE[0], 0, (iv + 1) * CASE[0], CASE[1]))
                p = Image.new("RGBA", c.size)
                p.paste(h, (int(x * 2 + C / 2) - PRISE[0], int(y * 2 + C) - PRISE[1] + 20))
                c.alpha_composite(p)
                c = c.resize((240, 300), 0).crop((0, 20, 240, 220))
                o.paste(c, (i * 240, r * 200), c)
            r += 1
    o.save("/tmp/coiffes.png")


def ecrire():
    os.makedirs(os.path.join(ASSETS, "sprites", "coiffes"), exist_ok=True)
    faits = []
    for n, f in OBJETS.items():
        im = f()
        for k, v in enumerate((im, im.transpose(Image.FLIP_LEFT_RIGHT))):
            faits.append("props/atelier/%s_%d.png" % (n, k))
            piece(v).save(os.path.join(ASSETS, faits[-1]))
    for n in COIFFES_PORTEES:
        faits.append("sprites/coiffes/%s.png" % n)
        coiffe(n).save(os.path.join(ASSETS, faits[-1]))
    couleurs = {"%s_%d" % (n, i + 1): h for n in R for i, h in enumerate(R[n].split())}
    couleurs.update({"trait": TRAIT, "ombre_portee": "%02x%02x%02x" % OMBRE})
    avant = json.load(open(PALETTE, encoding="utf-8"))["assets"] if os.path.exists(PALETTE) else []
    with open(PALETTE, "w", encoding="utf-8") as s:
        json.dump({"age": "antiquite", "famille": "vetements",
                   "note": "Teintes des coiffes, gourdes, habits et manteaux de chaque époque (outils/assets_vetements.py).",
                   "couleurs": couleurs, "assets": sorted(set(avant) | set(faits))}, s, ensure_ascii=False, indent=2)
        s.write("\n")
    from multiprocessing import Pool
    feuilles = [g + h + v for g in GENS for h in HABITS for v in VUES]
    with Pool() as p:
        ou = p.map(tetes, feuilles)
    portes = json.load(open(COIFFES, encoding="utf-8"))["coiffes"]        # les casques et cuirasses d'outils/assets_armes.py restent
    portes.update({n: "sprites/coiffes/%s.png" % n for n in COIFFES_PORTEES})
    with open(COIFFES, "w", encoding="utf-8") as s:
        s.write('{\n"note": "Coiffes portées, posées sur la tête image par image (scripts/coiffe.gd). Écrit par outils/assets_vetements.py, à relancer après avoir changé une feuille de personnage ou une coiffe. coiffes : feuille, une case par vue (profil, face, dos). case, prise : en pixels fins, la prise est le sommet du crâne. tetes : par feuille puis par ligne, le sommet du crâne de chaque image, en unités du monde depuis les pieds.",\n')
        s.write('"case": %s, "prise": %s,\n"coiffes": %s,\n"tetes": {\n' % (list(CASE), list(PRISE), json.dumps(portes)))
        s.write(",\n".join('"sprites/%s.png": %s' % (f, json.dumps(t)) for f, t in zip(feuilles, ou)) + "\n}\n}\n")
    print(len(OBJETS), "objets,", len(COIFFES_PORTEES), "coiffes,", len(feuilles), "feuilles relevées")


if __name__ == "__main__":
    if sys.argv[1:] == ["planche"]:
        planche()
        planche_portees()
    else:
        ecrire()
