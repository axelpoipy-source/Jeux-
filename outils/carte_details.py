"""Petits détails posés sur le sol de la carte vue de dessus : touffes, fleurs, cailloux, taches de
terre, feuilles mortes, brindilles, coquillages, flaques, lichens… (demande d'Axel du 18/12 :
« une grande diversité de tuiles de sol, aucune qui se répète des centaines de fois »).

Chaque terrain a une planche d'une ligne de détails de 32x32 pixels d'art (une case du monde),
fond transparent, dessinés au centre avec une marge pour ne jamais toucher le bord de la case.
Le jeu en pose un sur une part des cases entièrement couvertes par ce terrain, choisi par un
hachage de la position et de la graine (data/carte/generation.json « details ») : le motif ne se
répète jamais régulièrement.

Une planche peut aussi venir d'ailleurs (tuiles faites à la main, Retro Diffusion…) : toute image
de N x 32 pixels de large et 32 de haut se déclare dans « details » sans toucher au code.

Toutes les couleurs viennent de la palette de l'âge. Usage : python3 outils/carte_details.py
"""
import json
import math
import os

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = 32
PAR_TERRAIN = 32
SORTIE = os.path.join(RACINE, "assets", "tiles", "carte", "details")

with open(os.path.join(RACINE, "data", "palettes", "prehistoire.json"), encoding="utf-8") as f:
    PAL = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in json.load(f)["couleurs"].items()}


def _graine(*cles) -> int:
    h = 2166136261
    for c in str(cles).encode():
        h = ((h ^ c) * 16777619) & 0xFFFFFFFF
    return h


class Case:
    def __init__(self):
        self.img = np.zeros((T, T, 4), np.uint8)

    def px(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 2 <= x < T - 2 and 2 <= y < T - 2:
            self.img[y, x] = PAL[c]

    def tache(self, cx, cy, rx, ry, c, rng, bruit=0.25):
        for y in range(T):
            for x in range(T):
                a = math.atan2(y - cy, x - cx)
                r = 1 + bruit * math.sin(3 * a + rng.uniform(0, 0.01) + cx) * math.cos(2 * a + cy)
                if ((x - cx) / (rx * r)) ** 2 + ((y - cy) / (ry * r)) ** 2 <= 1:
                    self.px(x, y, c)


def _pos(rng, marge=6):
    return rng.uniform(marge, T - marge), rng.uniform(marge + 2, T - marge)


# ------------------------------------------------------------------ motifs
def touffe(c, rng, couleurs=("vegetation_2", "vegetation_3", "vegetation_4"), hauteur=(3, 7)):
    cx, cy = _pos(rng)
    n = int(rng.integers(4, 9))
    for k in range(n):
        x = cx + rng.uniform(-3, 3)
        h = int(rng.integers(*hauteur))
        pente = rng.uniform(-0.5, 0.5)
        col = couleurs[rng.integers(len(couleurs))]
        for j in range(h):
            c.px(x + pente * j, cy - j, col)
    c.px(cx, cy + 1, "vegetation_1")


def fleurs(c, rng, couleurs=("ciel_4", "sable_3", "fruit_2", "ciel_2")):
    cx, cy = _pos(rng)
    col = couleurs[rng.integers(len(couleurs))]
    for _ in range(int(rng.integers(3, 8))):
        x, y = cx + rng.uniform(-5, 5), cy + rng.uniform(-3, 3)
        c.px(x, y + 1, "vegetation_2")
        c.px(x, y + 2, "vegetation_2")
        c.px(x, y, col)
        if rng.random() < 0.5:
            c.px(x + 1, y, col)
            c.px(x, y - 1, col)
        c.px(x + 1, y + 1, "sable_3" if col != "sable_3" else "roux_4")


def cailloux(c, rng, couleurs=("pierre_1", "pierre_2", "gris_3")):
    cx, cy = _pos(rng)
    for _ in range(int(rng.integers(1, 4))):
        x, y = cx + rng.uniform(-6, 6), cy + rng.uniform(-3, 3)
        w, h = int(rng.integers(2, 5)), int(rng.integers(1, 3))
        col = couleurs[rng.integers(len(couleurs))]
        for j in range(h + 1):
            for i in range(w):
                c.px(x + i, y + j, "roche_ombre" if j == h else col)
        c.px(x, y, "pierre_2")


def tache_terre(c, rng, couleurs=("terre_3", "terre_2", "terre_4")):
    cx, cy = _pos(rng, 9)
    c.tache(cx, cy, rng.uniform(3, 8), rng.uniform(2, 4.5), couleurs[0], rng)
    for _ in range(int(rng.integers(3, 9))):
        c.px(cx + rng.uniform(-5, 5), cy + rng.uniform(-2, 2), couleurs[1 + rng.integers(len(couleurs) - 1)])


def feuilles(c, rng, couleurs=("roux_4", "roux_3", "sable_1", "brun_2", "roux_5")):
    cx, cy = _pos(rng)
    for _ in range(int(rng.integers(3, 8))):
        x, y = cx + rng.uniform(-7, 7), cy + rng.uniform(-4, 4)
        col = couleurs[rng.integers(len(couleurs))]
        c.px(x, y, col)
        c.px(x + 1, y, col)
        c.px(x, y + 1, "terre_1")


def brindilles(c, rng):
    cx, cy = _pos(rng)
    for _ in range(int(rng.integers(1, 4))):
        a = rng.uniform(0, math.pi)
        lg = rng.uniform(4, 10)
        for j in range(int(lg)):
            c.px(cx + math.cos(a) * (j - lg / 2), cy + math.sin(a) * (j - lg / 2) * 0.5, "terre_2")
        c.px(cx + math.cos(a) * lg / 2, cy + math.sin(a) * lg / 4, "terre_3")


def champignons(c, rng):
    cx, cy = _pos(rng)
    chapeau = ["sable_3", "roux_4", "terre_4", "ciel_4"][rng.integers(4)]
    for _ in range(int(rng.integers(1, 4))):
        x, y = cx + rng.uniform(-4, 4), cy + rng.uniform(-2, 2)
        c.px(x, y + 1, "ciel_4")
        c.px(x - 1, y, chapeau)
        c.px(x, y, chapeau)
        c.px(x + 1, y, chapeau)
        c.px(x, y - 1, chapeau)
        c.px(x, y + 2, "terre_1")


def fougere(c, rng):
    cx, cy = _pos(rng, 8)
    for k in range(int(rng.integers(3, 6))):
        a = -math.pi / 2 + rng.uniform(-1.1, 1.1)
        for j in range(7):
            x, y = cx + math.cos(a) * j, cy + math.sin(a) * j * 0.7
            c.px(x, y, "vegetation_2")
            if j % 2 == 0:
                c.px(x + 1, y + 1, "vegetation_3")
                c.px(x - 1, y + 1, "vegetation_3")


def mousse(c, rng):
    cx, cy = _pos(rng, 8)
    c.tache(cx, cy, rng.uniform(3, 6), rng.uniform(2, 3.5), "vegetation_3", rng)
    for _ in range(8):
        c.px(cx + rng.uniform(-4, 4), cy + rng.uniform(-2, 2), "vegetation_4")


def taupiniere(c, rng):
    cx, cy = _pos(rng, 9)
    c.tache(cx, cy, 4.5, 3, "terre_2", rng, 0.1)
    c.tache(cx, cy - 1, 3, 2, "terre_3", rng, 0.1)
    c.px(cx - 1, cy - 2, "terre_4")
    c.px(cx + 1, cy - 1, "terre_4")


def trefle(c, rng):
    cx, cy = _pos(rng)
    for _ in range(int(rng.integers(4, 9))):
        x, y = cx + rng.uniform(-6, 6), cy + rng.uniform(-3, 3)
        c.px(x, y, "vegetation_4")
        c.px(x + 1, y, "vegetation_3")
        c.px(x, y + 1, "vegetation_3")
    if rng.random() < 0.5:
        c.px(cx, cy - 1, "ciel_4")


def coquillages(c, rng):
    cx, cy = _pos(rng)
    for _ in range(int(rng.integers(1, 4))):
        x, y = cx + rng.uniform(-6, 6), cy + rng.uniform(-3, 3)
        col = ["ciel_4", "peau_5", "sable_3", "fruit_2"][rng.integers(4)]
        c.px(x, y, col)
        c.px(x + 1, y, col)
        c.px(x, y + 1, "sable_1")


def laisse(c, rng):
    cx, cy = _pos(rng)
    lg = rng.uniform(8, 18)
    for j in range(int(lg)):
        x = cx - lg / 2 + j
        y = cy + math.sin(j * 0.6) * 1.2
        c.px(x, y, ["vegetation_1", "terre_1", "brun_1"][j % 3])
        if j % 3 == 0:
            c.px(x, y + 1, "terre_2")


def rides(c, rng, col="sable_3"):
    cx, cy = _pos(rng)
    for k in range(int(rng.integers(2, 4))):
        for j in range(int(rng.uniform(5, 12))):
            c.px(cx - 5 + j, cy + k * 2 + math.sin(j * 0.8) * 0.6, col)


def flaque(c, rng):
    cx, cy = _pos(rng, 9)
    c.tache(cx, cy, rng.uniform(3, 7), rng.uniform(2, 3.5), "eau_1", rng)
    c.px(cx - 1, cy - 1, "eau_2")
    c.px(cx, cy - 1, "eau_2")
    c.px(cx + 2, cy, "ciel_2")


def roseaux(c, rng):
    touffe(c, rng, ("vegetation_3", "vegetation_4", "sable_1"), (6, 11))


def lichen(c, rng):
    cx, cy = _pos(rng)
    for _ in range(int(rng.integers(5, 12))):
        c.px(cx + rng.uniform(-5, 5), cy + rng.uniform(-3, 3), ["vegetation_4", "sable_3", "gris_4"][rng.integers(3)])


def fissure(c, rng, col="roche_ombre"):
    x, y = _pos(rng)
    for _ in range(int(rng.integers(5, 12))):
        c.px(x, y, col)
        x += rng.choice([-1, 0, 1])
        y += 1 if rng.random() < 0.6 else 0


def congere(c, rng):
    cx, cy = _pos(rng, 9)
    c.tache(cx, cy, rng.uniform(4, 8), rng.uniform(1.5, 3), "neige_ombre", rng)
    for j in range(int(rng.uniform(4, 9))):
        c.px(cx - 3 + j, cy - 2, "ciel_4")


def pierre_affleurante(c, rng):
    cx, cy = _pos(rng, 9)
    c.tache(cx, cy, rng.uniform(2.5, 5), rng.uniform(1.5, 3), "pierre_1", rng, 0.15)
    c.px(cx - 1, cy - 1, "pierre_2")
    for j in range(4):
        c.px(cx - 2 + j, cy + 2, "neige_ombre")


def traces(c, rng, col="neige_ombre"):
    cx, cy = _pos(rng)
    a = rng.uniform(0, math.pi)
    for j in range(5):
        x = cx + math.cos(a) * (j * 3 - 6)
        y = cy + math.sin(a) * (j * 3 - 6) * 0.5 + (1 if j % 2 else -1)
        c.px(x, y, col)
        c.px(x + 1, y, col)


def nenuphar(c, rng):
    cx, cy = _pos(rng, 8)
    for _ in range(int(rng.integers(1, 4))):
        x, y = cx + rng.uniform(-5, 5), cy + rng.uniform(-3, 3)
        for i in range(-2, 3):
            for j in range(-1, 2):
                if (i, j) != (1, 0):
                    c.px(x + i, y + j, "vegetation_2" if j < 1 else "vegetation_1")
        if rng.random() < 0.4:
            c.px(x, y, "ciel_4")


def reflet(c, rng):
    cx, cy = _pos(rng)
    for k in range(int(rng.integers(1, 3))):
        for j in range(int(rng.uniform(2, 6))):
            c.px(cx + j, cy + k * 3, "eau_2")


def os_sec(c, rng):
    cx, cy = _pos(rng)
    lg = int(rng.uniform(4, 7))
    for j in range(lg):
        c.px(cx + j, cy, "ciel_4")
    c.px(cx - 1, cy - 1, "ciel_4")
    c.px(cx - 1, cy + 1, "ciel_4")
    c.px(cx + lg, cy - 1, "ciel_4")
    c.px(cx + lg, cy + 1, "ciel_4")
    for j in range(lg):
        c.px(cx + j, cy + 1, "sable_1")


def aiguilles_pin(c, rng):
    cx, cy = _pos(rng)
    for _ in range(int(rng.integers(5, 10))):
        x, y = cx + rng.uniform(-6, 6), cy + rng.uniform(-3, 3)
        if rng.random() < 0.5:
            c.px(x, y, "aiguille_2")
            c.px(x + 1, y, "aiguille_2")
        else:
            c.px(x, y, "roux_3")
            c.px(x, y + 1, "roux_3")
    if rng.random() < 0.5:   # une pomme de pin
        c.px(cx, cy, "roux_2")
        c.px(cx + 1, cy, "roux_3")
        c.px(cx, cy + 1, "roux_3")
        c.px(cx + 1, cy + 1, "roux_2")


# terrain -> [(motif, poids)]
TERRAINS = {
    "herbe": [(touffe, 4), (fleurs, 4), (cailloux, 2), (tache_terre, 2), (trefle, 3), (taupiniere, 1),
              (champignons, 1), (brindilles, 1)],
    "foret": [(feuilles, 4), (brindilles, 3), (champignons, 2), (fougere, 3), (mousse, 3), (aiguilles_pin, 2),
              (cailloux, 1)],
    "steppe": [(lambda c, r: touffe(c, r, ("sable_1", "vegetation_5", "terre_4"), (3, 8)), 5), (cailloux, 3),
               (tache_terre, 3), (os_sec, 1), (lambda c, r: fleurs(c, r, ("sable_3", "ciel_4")), 2)],
    "sable": [(coquillages, 3), (rides, 4), (cailloux, 2), (laisse, 2), (os_sec, 1),
              (lambda c, r: touffe(c, r, ("vegetation_4", "sable_1"), (3, 6)), 2)],
    "rive": [(cailloux, 4), (roseaux, 3), (flaque, 2), (tache_terre, 2), (feuilles, 1)],
    "marais": [(flaque, 4), (roseaux, 4), (lambda c, r: tache_terre(c, r, ("terre_1", "brun_1", "terre_2")), 2),
               (mousse, 2), (nenuphar, 1)],
    "toundra": [(lichen, 4), (cailloux, 4), (mousse, 2), (lambda c, r: fleurs(c, r, ("ciel_4", "fruit_2", "sable_3")), 2),
                (congere, 1)],
    "roche": [(fissure, 4), (cailloux, 4), (lichen, 3), (lambda c, r: rides(c, r, "pierre_2"), 1)],
    "neige": [(congere, 4), (pierre_affleurante, 3), (traces, 2), (lambda c, r: fissure(c, r, "neige_ombre"), 2),
              (brindilles, 1)],
    "eau": [(nenuphar, 2), (reflet, 5), (feuilles, 1)],
}


def planche(terrain):
    motifs = TERRAINS[terrain]
    poids = np.array([p for _m, p in motifs], float)
    poids /= poids.sum()
    out = np.zeros((T, T * PAR_TERRAIN, 4), np.uint8)
    for k in range(PAR_TERRAIN):
        rng = np.random.default_rng(_graine(terrain, k, "detail"))
        c = Case()
        motif = motifs[rng.choice(len(motifs), p=poids)][0]
        motif(c, rng)
        if rng.random() < 0.35:     # parfois deux petites choses ensemble
            motifs[rng.choice(len(motifs), p=poids)][0](c, rng)
        out[:, k * T:(k + 1) * T] = c.img
    return out


def generer():
    os.makedirs(SORTIE, exist_ok=True)
    for terrain in TERRAINS:
        Image.fromarray(planche(terrain), "RGBA").save(os.path.join(SORTIE, terrain + ".png"))
    print("détails :", ", ".join(TERRAINS))


if __name__ == "__main__":
    generer()
