#!/usr/bin/env python3
"""Petit atelier d'icônes fines (Axel, 24/12 : « c'est grossier à l'intérieur des fenêtres »).

On pose des formes (disques, polygones, tiges) dans un carré de 48 unités ; chacune est bombée, éclairée d'en
haut à gauche, porte sa matière (bois, métal martelé, toile, osier…) et un trait sombre la détache de ce qu'elle
recouvre. L'icône est peinte six fois trop grande puis ramenée au pixel fin et aux couleurs de la palette : le
même dessin sort net à toutes les tailles (48 pixels pour une image montrée à 24 unités).

Sert à outils/assets_voisins.py. Seulement numpy, Pillow et scipy.
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PALETTES = os.path.join(RACINE, "data", "palettes")
P = {}
for _nom in ("prehistoire", "antiquite"):
    with open(os.path.join(PALETTES, _nom + ".json"), encoding="utf-8") as _f:
        P.update({k: np.array([int(v[i:i + 2], 16) for i in (0, 2, 4)], float) for k, v in json.load(_f)["couleurs"].items()})

S = 6
LUMIERE = np.array((-0.52, -0.62, 0.59))
# rampes du sombre au clair
R = {
    "bronze": ["brun_1", "bronze_1", "bronze_2", "bronze_3", "bronze_4", "bronze_5", "lin_4"],
    "bois": ["brun_2", "terre_1", "roux_2", "roux_3", "terre_2", "terre_3", "terre_4"],
    "bois_clair": ["terre_1", "terre_2", "terre_3", "sable_1", "terre_4", "sable_2", "sable_3"],
    "garance": ["ocre_rouge_1", "garance_1", "garance_1", "garance_2", "garance_2", "fruit_2", "ocre_rouge_4"],
    "guede": ["nuit_1", "guede_1", "guede_1", "guede_2", "guede_3", "ciel_2", "lointain_2"],
    "lin": ["terre_1", "lin_1", "lin_1", "lin_2", "lin_3", "lin_4", "ciel_4"],
    "peau": ["peau_2", "peau_3", "peau_3", "peau_4", "peau_5", "peau_5", "ciel_4"],
    "argile": ["peau_1", "peau_2", "roux_3", "roux_4", "peau_4", "roux_5", "peau_5"],
    "vert": ["vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_3", "vegetation_4", "vegetation_5"],
    "patine": ["aiguille_1", "eau_1", "patine_1", "patine_1", "patine_2", "eau_2", "lin_4"],
    "grain": ["terre_2", "sable_1", "bronze_3", "bronze_4", "sable_2", "bronze_5", "sable_3"],
    "gris": ["nuit_1", "gris_2", "gris_3", "pierre_1", "gris_4", "pierre_2", "gris_5"],
    "eau": ["guede_1", "nuit_bleue_3", "eau_1", "eau_1", "eau_2", "eau_2", "ciel_4"],
    "nuit": ["nuit_1", "nuit_1", "brun_1", "brun_2", "terre_1", "terre_2", "terre_2"],
    "rouge": ["ocre_rouge_1", "ocre_rouge_1", "ocre_rouge_2", "ocre_rouge_2", "ocre_rouge_3", "ocre_rouge_3", "ocre_rouge_4"],
    "feu": ["feu_3", "feu_3", "feu_1", "feu_1", "feu_1", "feu_2", "feu_2"],
    "neige": ["lointain_1", "ciel_2", "lointain_2", "neige_ombre", "neige_ombre", "ciel_4", "ciel_4"],
    "sable": ["terre_2", "terre_3", "sable_1", "sable_1", "sable_2", "sable_2", "sable_3"],
}


def bruit(x, y, e, g=0):
    """Bruit lisse 0..1, tache de e unités, toujours le même."""
    i, j = np.floor(x / e).astype(int), np.floor(y / e).astype(int)
    fx, fy = x / e - i, y / e - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)

    def h(a, b):
        n = (a * 374761393 + b * 668265263 + g * 974711) & 0xffffffff
        n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
        return ((n ^ (n >> 16)) & 0xffff) / 65535.0
    return (h(i, j) * (1 - fx) + h(i + 1, j) * fx) * (1 - fy) + (h(i, j + 1) * (1 - fx) + h(i + 1, j + 1) * fx) * fy


# ------------------------------------------------------------------ matières : ce qu'elles ajoutent à la lumière
def martele(x, y):
    return (bruit(x, y, 2.2, 3) - 0.5) * 0.16


def fibres(angle=0.0, pas=2.2):
    c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
    return lambda x, y: (bruit((x * c + y * s) / 7.0, (-x * s + y * c) * 1.0, pas / 2, 5) - 0.5) * 0.42


def toile(x, y):
    return np.where((np.floor(x * 1.0) + np.floor(y * 1.0)) % 2 == 0, 0.05, -0.05) + (bruit(x, y, 5, 7) - 0.5) * 0.2


def osier(x, y):
    rang = np.floor(y / 2.4)
    return np.sin((x / 2.6 + rang * 0.5) * 2 * np.pi) * 0.13 - (np.mod(y, 2.4) < 0.7) * 0.2


def briques(x, y):
    rang = np.floor(y / 3.6)
    joint = (np.mod(y, 3.6) < 0.8) | (np.mod(x + rang * 3.2, 6.4) < 0.8)
    return np.where(joint, -0.26, (bruit(np.floor((x + rang * 3.2) / 6.4) * 9 + .5, rang * 9 + .5, 1.0, 9) - 0.5) * 0.24)


def grains(x, y):
    return (bruit(x, y, 1.1, 11) - 0.5) * 0.75


def chaume(x, y):
    return (bruit(x, y / 6.0, 1.0, 13) - 0.5) * 0.6 - (np.mod(y, 5.0) < 0.8) * 0.16


class Icone:
    """Un carré de 48 unités, peint à cote * S pixels."""

    def __init__(self, cote):
        self.cote, self.n = cote, cote * S
        self.k = self.n / 48.0
        g = (np.arange(self.n) + 0.5) / self.k
        self.x, self.y = np.meshgrid(g, g)
        self.c = np.zeros((self.n, self.n, 3))
        self.op = np.zeros((self.n, self.n), bool)
        self.vues = {"nuit_1"}

    # formes : des masques
    def disque(self, cx, cy, rx, ry=None, angle=0.0):
        ry = rx if ry is None else ry
        c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
        dx, dy = self.x - cx, self.y - cy
        return ((dx * c + dy * s) / rx) ** 2 + ((-dx * s + dy * c) / ry) ** 2 <= 1

    def poly(self, pts):
        im = Image.new("1", (self.n, self.n))
        ImageDraw.Draw(im).polygon([(px * self.k, py * self.k) for px, py in pts], fill=1)
        return np.array(im)

    def rect(self, x0, y0, x1, y1):
        return (self.x >= x0) & (self.x <= x1) & (self.y >= y0) & (self.y <= y1)

    def tige(self, *pts, r=1.2, r1=None):
        """Trait épais passant par des points, de rayon r au début et r1 à la fin."""
        r1 = r if r1 is None else r1
        m = np.zeros_like(self.op)
        for i in range(len(pts) - 1):
            (ax, ay), (bx, by) = pts[i], pts[i + 1]
            l2 = max((bx - ax) ** 2 + (by - ay) ** 2, 1e-6)
            t = np.clip(((self.x - ax) * (bx - ax) + (self.y - ay) * (by - ay)) / l2, 0, 1)
            u = (i + t) / (len(pts) - 1)
            m |= np.hypot(self.x - ax - t * (bx - ax), self.y - ay - t * (by - ay)) <= r + (r1 - r) * u
        return m

    def poser(self, m, rampe, bombe=3.0, ton=0.0, matiere=None, trait=0.8, creux=False, relief=1.0):
        """Pose une forme : bombée sur « bombe » unités depuis son bord, éclairée, cernée de sombre."""
        if not m.any():
            return m
        if trait and self.op.any():
            bord = ndi.distance_transform_edt(~m) <= trait * self.k
            cerne = bord & self.op & ~m
            self.c[cerne] = self.c[cerne] * 0.25 + P["nuit_1"] * 0.75
            # ombre portée, en bas à droite
            d = int(1.6 * self.k)
            omb = np.zeros_like(m)
            omb[d:, d:] = m[:-d, :-d]
            omb &= self.op & ~m & ~bord
            self.c[omb] *= 0.78
        d = ndi.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1] / self.k
        u = np.clip(d / max(bombe, 0.01), 0, 1)
        h = bombe * np.sqrt(np.clip(1 - (1 - u) ** 2, 0, 1)) * relief
        h = ndi.gaussian_filter(h, 0.5 * self.k)
        gy, gx = np.gradient(h, 1 / self.k)
        if creux:
            gx, gy = -gx, -gy
        nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
        lum = (-gx * LUMIERE[0] - gy * LUMIERE[1] + LUMIERE[2]) * nz
        t = 0.5 + (lum - 0.59) * 0.75 + ton
        if matiere is not None:
            t = t + matiere(self.x, self.y)
        noms = R[rampe]
        self.vues.update(noms)
        tons = np.array([P[q] for q in noms])
        f = np.clip(t, 0, 1) * (len(noms) - 1)
        i = np.minimum(f.astype(int), len(noms) - 2)
        a = (f - i)[..., None]
        self.c[m] = (tons[i] * (1 - a) + tons[i + 1] * a)[m]
        self.op |= m
        return m

    def aplat(self, m, nom):
        """Une petite marque unie : un œil, un trait gravé, un reflet."""
        self.vues.add(nom)
        self.c[m] = P[nom]
        self.op |= m

    def rendre(self, contour="nuit_1"):
        n = self.cote
        bl = lambda a: a.reshape(n, S, n, S, *a.shape[2:])
        poids = bl(self.op.astype(float)).sum((1, 3))
        coul = bl(self.c * self.op[..., None]).sum((1, 3)) / np.maximum(poids, 1)[..., None]
        plein = poids >= S * S * 0.5
        plein[[0, -1]] = False
        plein[:, [0, -1]] = False
        noms = sorted(self.vues)
        tons = np.array([P[q] for q in noms])
        e = coul[:, :, None] - tons[None, None]
        proche = ((e ** 2) * (0.3, 0.59, 0.11)).sum(-1).argmin(-1)
        out = np.zeros((n, n, 4), np.uint8)
        out[..., :3][plein] = tons[proche][plein]
        out[..., 3][plein] = 255
        if contour:
            autour = ndi.binary_dilation(plein) & ~plein
            out[autour] = [*P[contour].astype(int), 255]
        return Image.fromarray(out, "RGBA")
