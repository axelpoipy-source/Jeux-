#!/usr/bin/env python3
"""Feuilles mortes au sol (demande d'Axel, 21/12 : « rajoute des feuilles par terre »).

Chaque famille d'arbres laisse ses propres feuilles : la forme, les teintes et la taille changent.
On dessine feuille par feuille (limbe, nervure, bord dans l'ombre), du fond vers l'avant :
- des tas à ramasser, entourés de feuilles éparses (assets/sprites/feuilles/<famille>_<n>.png) ;
- une planche de feuilles éparses pour le sol des bois (assets/tiles/carte/details/feuilles.png),
  posée par data/carte/generation.json « details ».

Pixels fins natifs (2 par unité du monde), couleurs de la palette de l'âge, jamais d'orange feu.
Usage : python3 outils/assets_feuilles.py   (depuis la racine du projet)
"""
import json
import math
import os

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAL = json.load(open(os.path.join(RACINE, "data/palettes/prehistoire.json"), encoding="utf-8"))["couleurs"]
L, H = 80, 36          # un tas : 40 x 18 unités du monde
VARIANTES = 5
EPARSES = 18            # cases de feuilles éparses : autant que les autres petits détails des bois

# forme, demi-longueur et demi-largeur (px fins), teintes [ombre, corps, lumière, nervure]
FAMILLES = {
    "chene": ("lobee", 5.0, 3.0, [("roux_2", "roux_4", "roux_5", "roux_3"), ("terre_1", "terre_3", "terre_4", "terre_2"),
                                  ("roux_2", "roux_3", "roux_4", "roux_1"), ("terre_2", "sable_1", "sable_2", "terre_2")]),
    "hetre": ("ovale", 4.2, 2.4, [("peau_2", "peau_3", "peau_4", "peau_2"), ("roux_3", "roux_5", "sable_2", "roux_4"),
                                  ("roux_2", "roux_4", "roux_5", "roux_3"), ("peau_2", "peau_4", "peau_5", "peau_3")]),
    "bouleau": ("ovale", 3.2, 2.3, [("sable_1", "sable_2", "sable_3", "sable_1"), ("vegetation_3", "vegetation_5", "sable_3", "vegetation_4"),
                                    ("terre_3", "terre_4", "sable_2", "terre_3"), ("vegetation_2", "vegetation_4", "vegetation_5", "vegetation_3")]),
    "saule": ("ovale", 5.4, 1.3, [("vegetation_2", "vegetation_4", "vegetation_5", "vegetation_3"), ("sable_1", "sable_2", "sable_3", "sable_1"),
                                  ("vegetation_1", "vegetation_3", "vegetation_4", "vegetation_2"), ("terre_2", "terre_4", "sable_2", "terre_3")]),
    "merisier": ("ovale", 4.0, 2.2, [("ocre_rouge_1", "fruit_1", "peau_4", "ocre_rouge_1"), ("roux_2", "roux_4", "roux_5", "roux_3"),
                                     ("peau_1", "peau_3", "peau_5", "peau_2"), ("sable_1", "sable_2", "sable_3", "terre_3")]),
    "savane": ("ovale", 3.4, 1.6, [("terre_2", "terre_4", "sable_3", "terre_3"), ("sable_1", "sable_2", "sable_3", "sable_1"),
                                   ("terre_1", "terre_3", "terre_4", "terre_2"), ("vegetation_2", "vegetation_4", "vegetation_5", "vegetation_3")]),
}


def rgb(nom):
    h = PAL[nom]
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def feuille(img, cx, cy, angle, forme, lo, la, teintes, sombre=False, plat=0.75):
    """Une feuille posée : limbe tourné et un peu écrasé par la vue, moitié éclairée, nervure,
    liseré d'ombre dessous (ce qui la détache de ses voisines)."""
    ombre, corps, clair, nerv = teintes
    h, w = img.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    dx, dy = x - cx, (y - cy) / plat
    u = (dx * math.cos(angle) + dy * math.sin(angle)) / lo
    v = (-dx * math.sin(angle) + dy * math.cos(angle)) / la
    dans = np.abs(u) <= 1
    bord = np.sqrt(np.clip(1 - u * u, 0, 1)) * (1 - 0.25 * u)
    if forme == "lobee":
        bord = bord * (0.78 + 0.34 * np.cos(u * 9.5))
    m = dans & (np.abs(v) <= bord)
    tige = (np.abs(v * la) < 0.55) & (u < -0.95) & (u > -1.4)
    dessous = np.zeros_like(m)
    dessous[1:] = (m | tige)[:-1]
    img[dessous & ~m] = rgb("brun_2" if sombre else ombre)
    img[m] = rgb(ombre if sombre else corps)
    if not sombre:
        haut = (v * math.cos(angle)) < -0.15        # le demi-limbe tourné vers le ciel
        img[m & haut] = rgb(clair)
    img[m & (np.abs(v * la) < 0.5)] = rgb(nerv if not sombre else "brun_2")
    img[tige] = rgb(nerv)


def _teinte(rng, teintes):
    return teintes[rng.choice(len(teintes), p=[.4, .25, .2, .15])]


def tas(famille, n):
    """Un tas : couche sombre au sol, feuilles empilées en dôme, feuilles éparses autour."""
    forme, lo, la, teintes = FAMILLES[famille]
    rng = np.random.default_rng([sum(map(ord, famille)), n])
    img = np.zeros((H, L, 4), np.uint8)
    rx, ry = rng.uniform(17, 25), rng.uniform(8, 12)
    cx, cy = L / 2 + rng.uniform(-4, 4), H - 11
    bosses = [(rng.uniform(-.5, .5), rng.uniform(.6, 1)) for _ in range(3)]

    def hauteur(t):      # profil irrégulier du tas (0 au bord)
        return max(max(0, 1 - ((t - b) / .75) ** 2) * k for b, k in bosses) * max(0, 1 - t * t)

    def pose(px, py, sombre=False):
        k = rng.uniform(.8, 1.15)
        px = min(max(px, lo + 3), L - lo - 4)
        py = min(max(py, lo + 1), H - lo * .75 - 2)
        feuille(img, px, py, rng.uniform(0, 2 * math.pi), forme, lo * k, la * k, _teinte(rng, teintes), sombre)

    for _ in range(int(rng.integers(9, 15))):           # feuilles éparses, plus rares au loin
        a, r = rng.uniform(0, 2 * math.pi), rng.uniform(1.05, 1.7)
        pose(cx + math.cos(a) * rx * r, cy + math.sin(a) * 9 * r)
    aire = rx * 10 / (lo * la)
    for _ in range(int(aire * 1.8)):                    # le dessous, dans l'ombre
        a, r = rng.uniform(0, 2 * math.pi), math.sqrt(rng.uniform(0, 1))
        t = math.cos(a) * r
        pose(cx + t * rx, cy + 1 + math.sin(a) * 6 * r - hauteur(t) * ry * rng.uniform(0, .8), True)
    pts = []
    for _ in range(int(aire * 2.2)):                    # le tas, du fond vers l'avant
        t = rng.uniform(-1, 1)
        p = rng.uniform(-1, 1) * math.sqrt(1 - t * t)
        pts.append((p, cx + t * rx, cy + p * 6 - hauteur(t) * ry * (1 - .55 * abs(p) - .3 * p)))
    for p, px, py in sorted(pts):
        pose(px, py, rng.random() < .12)
    return img


def eparses(n):
    """Une case de sol (32 px) avec quelques feuilles d'une ou deux essences."""
    rng = np.random.default_rng([2112, n])
    img = np.zeros((32, 32, 4), np.uint8)
    noms = list(rng.choice(["chene", "hetre", "bouleau", "merisier"], size=1 + int(rng.random() < .4), replace=False,
                           p=[.4, .3, .2, .1]))
    cx, cy = rng.uniform(12, 20), rng.uniform(12, 20)
    for _ in range(int(rng.integers(2, 8))):
        forme, lo, la, teintes = FAMILLES[noms[rng.integers(len(noms))]]
        k = rng.uniform(.7, 1)
        x = min(max(cx + rng.normal(0, 6), 7), 24)
        y = min(max(cy + rng.normal(0, 5), 7), 24)
        feuille(img, x, y, rng.uniform(0, 2 * math.pi), forme, lo * k, la * k, _teinte(rng, teintes), rng.random() < .15)
    return img


def main():
    dossier = os.path.join(RACINE, "assets/sprites/feuilles")
    os.makedirs(dossier, exist_ok=True)
    for f in FAMILLES:
        for n in range(VARIANTES):
            Image.fromarray(tas(f, n), "RGBA").save(os.path.join(dossier, "%s_%d.png" % (f, n + 1)))
    Image.fromarray(np.concatenate([eparses(n) for n in range(EPARSES)], axis=1), "RGBA").save(
        os.path.join(RACINE, "assets/tiles/carte/details/feuilles.png"))
    print("%d tas de feuilles, %d cases de feuilles éparses" % (len(FAMILLES) * VARIANTES, EPARSES))


if __name__ == "__main__":
    main()
