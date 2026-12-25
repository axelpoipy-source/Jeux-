#!/usr/bin/env python3
"""La fenêtre de bataille et la tenue de l'armée (Axel, 25/12 : « plus stratégique ») : sortes de troupe, ordres,
formations, terrains, moral, expérience (assets/ui/bataille/, 48 pixels pour 24 unités et « _petit » pour 16), et le
champ de bataille vu d'en haut, un par terrain (champ_*.png, 612 x 256 pixels pour 306 x 128 unités).

Usage : python3 outils/assets_bataille.py [planche.png]
"""
import json
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

import assets_armes as A
from assets_voisins import amphore, ecu, epi, lance
from icones_fines import P, PALETTES, RACINE, Icone, chaume, fibres, grains, martele, toile

ASSETS = os.path.join(RACINE, "assets")


def ligne(a, b, n):
    return [(a[0] + (b[0] - a[0]) * i / (n - 1), a[1] + (b[1] - a[1]) * i / (n - 1)) for i in range(n)]


# ------------------------------------------------------------------ les troupes
def lanciers(t):
    lance(t, (12, 46), (37, 3))
    lance(t, (4, 42), (24, 4))
    ecu(t, 31, 32, 12.5, "garance")


def epees(t):
    A.epee_bronze(t)
    t.poser(t.tige((44, 45), (24, 21), r=1.6), "bois", 1.6, 0.05)
    t.poser(t.poly([(21, 22), (30, 13), (27, 9), (15, 9), (10, 17), (16, 24)]), "gris", 3, 0.1, matiere=martele)
    t.aplat(t.tige((14.4, 9.8), (10.8, 16.8), r=0.5), "gris_5")


def archers(t):
    a = np.linspace(-1.15, 1.15, 24)
    arc = [(8 + 30 * np.cos(x) - 0, 24 + 23 * np.sin(x)) for x in a]
    t.poser(t.tige(arc[0], (18, 24), arc[-1], r=0.5), "lin", 0.5, 0.1)
    t.poser(t.tige(*arc, r=2.1), "bois", 2, 0.08, matiere=fibres(80))
    t.poser(t.rect(35.4, 20, 40, 28), "garance", 2)
    t.poser(t.tige((7, 24), (40, 24), r=0.95), "bois_clair", 0.9)
    t.poser(t.poly([(47, 24), (39, 20.4), (40.6, 24), (39, 27.6)]), "bronze", 1.6, 0.1)
    for s in (-1, 1):
        t.poser(t.poly([(5, 24), (3, 24 + s * 4.4), (10, 24 + s * 4.4), (13.4, 24)]), "lin", 1.2, 0.05, trait=0.4)


def peuple(t):
    t.poser(t.tige((9, 46), (30, 14), r=1.5), "bois_clair", 1.5, matiere=fibres(60))
    for d in (-5, 0, 5):
        t.poser(t.tige((30, 14), (30 + d, 11 + abs(d) * .3), (34 + d * 1.2, 2.5 + abs(d) * .2), r=1.1, r1=0.5), "bois", 1)
    t.poser(t.tige((40, 46), (17, 15), r=1.4), "bois", 1.4, matiere=fibres(120))
    t.poser(t.poly([(19, 17), (13, 8), (3, 7), (5.6, 10.4), (10.6, 13), (15.4, 19)]), "gris", 2, 0.08)


def allies(t):
    lance(t, (36, 46), (11, 3))
    lance(t, (44, 42), (24, 4))
    ecu(t, 17, 32, 12.5, "vert")


def lanciers_eux(t):
    lance(t, (36, 46), (11, 3))
    lance(t, (44, 42), (24, 4))
    ecu(t, 17, 32, 12.5, "guede")


def tous(t):
    """Un cor : l'ordre donné à toute l'armée."""
    pts = [(6 + x * 34, 34 - 26 * x ** 2.2) for x in np.linspace(0, 1, 14)]
    t.poser(t.tige(*pts, r=2.2, r1=7.4), "lin", 6, .04, matiere=fibres(120))
    t.poser(t.disque(41, 8.6, 6.6, 8.2, 40), "bronze", 2, .06)
    t.poser(t.disque(41.6, 8, 4.4, 6, 40), "nuit", 2, creux=True, trait=.4)
    for i in (3, 9):
        x, y = pts[i]
        t.poser(t.disque(x, y, 2.8 + i * .5), "bronze", 2, .06)
    t.poser(t.tige((14, 34), (18, 44), (32, 42), (34, 24), r=.9), "garance", .9)


# ------------------------------------------------------------------ les ordres
def fleche(t, pts, l=7.0, r=2.8, rampe="garance", bout=8.5):
    (ax, ay), (bx, by) = pts[-2], pts[-1]
    d = np.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / d, (by - ay) / d
    corps = list(pts[:-1]) + [(bx - ux * bout * .7, by - uy * bout * .7)]
    t.poser(t.tige(*corps, r=r), rampe, r, 0.06)
    b = (bx - ux * bout, by - uy * bout)
    t.poser(t.poly([(bx, by), (b[0] - uy * l, b[1] + ux * l), (b[0] + ux * 2, b[1] + uy * 2), (b[0] + uy * l, b[1] - ux * l)]), rampe, 2.6, 0.1)


def tenir(t):
    for x in (11, 37):
        lance(t, (x, 47), (x, 2))
    ecu(t, 13, 28, 10.5, "guede")
    ecu(t, 35, 28, 10.5, "guede")
    ecu(t, 24, 28, 12.5, "guede")


def charger(t):
    for y in (12, 36):
        t.poser(t.tige((3, y), (14, y), r=1.3, r1=0.8), "sable", 1.2)
    t.poser(t.tige((1, 24), (10, 24), r=1.3, r1=0.8), "sable", 1.2)
    fleche(t, [(12, 24), (46, 24)], 13, 5.2, "garance", 17)
    ecu(t, 15, 24, 9.5, "garance", 6)


def cadre(t):
    """Un cadre de cordes tendu autour d'un des nôtres."""
    for x, sx in ((5, 1), (43, -1)):
        for y, sy in ((5, 1), (43, -1)):
            t.poser(t.tige((x, y), (x + 11 * sx, y), r=1.7), "bronze", 1.4)
            t.poser(t.tige((x, y), (x, y + 11 * sy), r=1.7), "bronze", 1.4)
    lance(t, (31, 40), (36, 10))
    ecu(t, 22, 26, 10.5, "garance")


def contourner(t):
    ecu(t, 27, 32, 8.5, "guede", 6)
    a = np.linspace(np.pi * .82, np.pi * 2.12, 26)
    fleche(t, [(24 + 18.5 * np.cos(x), 25.5 + 18.5 * np.sin(x)) for x in a], 7.6, 2.9, "garance", 9.5)


def replier(t):
    fleche(t, [(5, 38), (24, 38), (34, 32), (36, 24), (31, 15), (21, 12), (3, 12)], 7.6, 2.9, "sable", 9.5)
    ecu(t, 17, 25, 6.6, "sable", 6)


# ------------------------------------------------------------------ les formations, vues d'en haut : l'ennemi est à droite
def _hommes(t, places, r=4.4, champ="garance"):
    for x, y in sorted(places, key=lambda q: q[1]):
        t.poser(t.disque(x, y, r), "bronze", r * .3, trait=0.6)
        t.poser(t.disque(x, y, r * .74), champ, r * .7, trait=0.35)
        t.aplat(t.disque(x, y, r * .22), "bronze_5")


def f_ligne(t):
    _hommes(t, [(30, y) for y in (6, 15, 24, 33, 42)] + [(17, y) for y in (6, 15, 24, 33, 42)])


def f_mur(t):
    for y in (9.5, 19.5, 29.5, 39.5):
        t.poser(t.tige((12, y), (45, y), r=0.8), "bois_clair", .8)
        t.poser(t.poly([(47.5, y), (42, y - 2), (42, y + 2)]), "bronze", 1, .1, trait=.4)
    _hommes(t, [(29, y) for y in (4.8, 12.5, 20.2, 27.9, 35.6, 43.3)], 5.2)
    _hommes(t, [(20, y) for y in (8.6, 16.3, 24, 31.7, 39.4)], 5.2)


def f_ouverte(t):
    _hommes(t, [(37, 8), (33, 24), (37, 40), (20, 15), (20, 34), (7, 6), (6, 24), (7, 42)], 4.2)


def f_coin(t):
    _hommes(t, [(41, 24), (31.5, 18.6), (31.5, 29.4), (22, 13), (22, 24), (22, 35), (12.5, 7.6), (12.5, 18.6), (12.5, 29.4), (12.5, 40.4)], 4.6)


# ------------------------------------------------------------------ les terrains
def _pre(t, ton=0.0):
    t.poser(t.disque(24, 34, 22, 11), "vert", 6, ton, matiere=grains)


def t_plaine(t):
    _pre(t, .1)
    for x, y in ((10, 33), (19, 39), (30, 34), (38, 38), (25, 29)):
        for d in (-2, 0, 2):
            t.aplat(t.tige((x + d * .4, y), (x + d, y - 5 + abs(d) * .5), r=.45), "vegetation_5")


def _arbre(t, x, y, k):
    t.poser(t.rect(x - 1.4 * k, y - 8 * k, x + 1.4 * k, y), "bois", 1.2 * k)
    for dx, dy, r in ((-5, -10, 5.6), (5, -10, 5.6), (0, -17, 6.6), (0, -9, 5.4)):
        t.poser(t.disque(x + dx * k, y + dy * k, r * k), "vert", 5 * k, .04, matiere=grains, trait=.45)


def t_bois(t):
    _pre(t, -.1)
    _arbre(t, 12, 31, 1)
    _arbre(t, 36, 31, 1)
    _arbre(t, 24, 41, 1.25)


def t_collines(t):
    t.poser(t.poly([(2, 42), (8, 28), (17, 17), (25, 14), (33, 20), (42, 34), (46, 42)]), "vert", 9, .02, matiere=grains)
    t.poser(t.poly([(19, 20), (25, 14), (31, 19), (33, 26), (26, 24), (21, 28)]), "gris", 3, .06)
    t.poser(t.poly([(14, 46), (22, 36), (31, 33), (40, 38), (46, 46)]), "vert", 6, .12, matiere=grains)


def t_eau(t):
    for y, s in ((13, 0), (24, .3), (35, 0)):
        pts = [(x, y + np.sin(x * .42 + s * 9) * 2.6) for x in np.arange(3, 45.5, .5)]
        t.poser(t.poly(pts + [(x, q + 6.4) for x, q in reversed(pts)]), "eau", 3, .02)


def t_mur(t):
    for x in (7, 15.5, 24, 32.5, 41):
        t.poser(t.poly([(x - 3.9, 45), (x - 3.9, 13), (x, 4), (x + 3.9, 13), (x + 3.9, 45)]), "bois", 3.6, .04, matiere=fibres(90))
    for y in (19, 35):
        t.poser(t.rect(2, y, 46, y + 4), "bois_clair", 1.8, matiere=fibres(0))


def t_pluie(t):
    for x, y, r in ((14, 17, 9), (33, 17, 9.5), (24, 12, 10.5), (24, 19, 9)):
        t.poser(t.disque(x, y, r), "gris", 7, .06, trait=.4)
    for x, y in ((11, 31), (19, 35), (27, 31), (35, 35), (15, 42), (31, 43)):
        t.poser(t.tige((x + 2, y - 3), (x - 1, y + 3), r=1.1, r1=1.5), "eau", 1, .1, trait=.4)


# ------------------------------------------------------------------ tenir une armée
def moral(t):
    t.poser(t.tige((10, 47), (10, 3), r=1.7), "bois", 1.7, .06, matiere=fibres(90))
    t.poser(t.disque(10, 4, 3), "bronze", 2.6, .1)
    haut = [(11, 7), (22, 5), (33, 9), (46, 6)]
    t.poser(t.poly(haut + [(40, 17), (46, 28), (33, 31), (22, 27), (11, 29)]), "garance", 7, .02, matiere=toile)
    t.poser(t.disque(24, 17.6, 5.6), "bronze", 5, .06, matiere=martele)


def metier(t):
    for s in (-1, 1):
        t.poser(t.tige((24 + s * 3, 44), (24 + s * 15, 37), (24 + s * 19, 24), (24 + s * 15, 11), r=1), "bois", 1)
        for i, (x, y) in enumerate(((9, 41.5), (15.4, 36), (19, 28.6), (19.6, 20.4), (16.8, 12))):
            t.poser(t.disque(24 + s * x, y, 4.6, 2.1, -s * (62 - i * 26) + (0 if s > 0 else 0)), "vert", 1.8, .12, trait=.4)
    pts = [(24 + np.sin(i * np.pi / 5) * (12.6 if i % 2 == 0 else 5.4), 23.4 - np.cos(i * np.pi / 5) * (12.6 if i % 2 == 0 else 5.4)) for i in range(10)]
    t.poser(t.poly(pts), "bronze", 4.6, .1)


def blesses(t):
    t.poser(t.poly([(4, 33), (30, 7), (41, 18), (15, 44)]), "lin", 5, .06, matiere=toile)
    for d in (0, 9, 18):
        t.aplat(t.tige((8 + d, 29.4 - d), (19 + d, 40.4 - d), r=.45), "lin_1")
    t.poser(t.disque(32, 30, 13.4), "lin", 8, .02, matiere=toile)
    t.poser(t.disque(32, 30, 5.2), "lin", 3, -.14, creux=True, trait=.5)
    for r in (7.6, 10.4):
        t.aplat(t.disque(32, 30, r) & ~t.disque(32, 30, r - .7), "lin_1")
    t.poser(t.disque(16, 21, 4.4, 3.6), "garance", 2, trait=0)


def festin(t):
    amphore(t, 14, 6, 34, "argile", "lin_3")
    t.poser(t.disque(32, 39, 15, 6), "bois", 3, matiere=fibres(5))
    t.poser(t.disque(33, 32, 11, 8), "argile", 6, -.02)
    t.poser(t.tige((41, 27), (46, 20), r=1.7), "lin", 1.6, .1)
    t.poser(t.disque(46, 18.6, 2.2), "lin", 2, .1, trait=.4)
    for x in (28, 32.4, 36.6):
        t.aplat(t.tige((x, 27.4), (x - 1.8, 33.4), r=.55), "peau_1")


def exercices(t):
    t.poser(t.rect(21.4, 14, 26.6, 47), "bois", 2.4, matiere=fibres(90))
    t.poser(t.rect(6, 17, 42, 21.6), "bois", 2.2, .04, matiere=fibres(0))
    t.poser(t.poly([(16, 14), (32, 14), (33.6, 34), (14.4, 34)]), "grain", 5, -.04, matiere=chaume)
    t.poser(t.disque(24, 8.4, 6.6), "lin", 5, 0, matiere=toile)
    for y in (17.4, 30):
        t.poser(t.rect(15, y, 33, y + 2), "bois", 1)
    ecu(t, 24, 24.4, 6.4, "garance", 6)
    t.poser(t.tige((46, 44), (33, 27), r=1.7), "bois_clair", 1.6, .1)


ICONES = {"lance": lanciers, "epee": epees, "arc": archers, "peuple": peuple, "allie": allies, "lance_eux": lanciers_eux, "tous": tous, "tenir": tenir, "charger": charger, "cadre": cadre,
          "contourner": contourner, "replier": replier, "f_ligne": f_ligne, "f_mur": f_mur, "f_ouverte": f_ouverte, "f_coin": f_coin,
          "t_plaine": t_plaine, "t_bois": t_bois, "t_collines": t_collines, "t_eau": t_eau, "t_mur": t_mur, "t_pluie": t_pluie,
          "moral": moral, "metier": metier, "blesses": blesses, "festin": festin, "exercices": exercices}


# ------------------------------------------------------------------ le champ de bataille
def champ(terrain):
    """L'herbe foulée, la terre battue au milieu, là où les lignes se heurtent ; jamais de quadrillage."""
    rng = np.random.default_rng({"plaine": 3, "bois": 5, "collines": 8}[terrain])
    l, h = 612, 256
    bruit = lambda s: (lambda b: (b - b.mean()) / b.std())(ndi.gaussian_filter(rng.standard_normal((h, l)), s))
    y, x = np.mgrid[0:h, 0:l]
    herbe = {"plaine": ["vegetation_2", "vegetation_3", "vegetation_3", "vegetation_4"], "bois": ["vegetation_1", "vegetation_2", "vegetation_2", "vegetation_3"],
             "collines": ["vegetation_2", "vegetation_3", "vegetation_4", "sable_1"]}[terrain]
    terre = ["terre_2", "terre_3", "terre_3", "terre_4"]
    f = bruit(22) * .5 + bruit(7) * .35 + bruit(1.2) * .3
    im = np.zeros((h, l, 3))
    i = np.clip(((f + 1.3) / 2.6 * 4).astype(int), 0, 3)
    im[:] = np.array([P[n] for n in herbe])[i]
    milieu = np.exp(-((x - l / 2 + bruit(26) * 16) / 74.0) ** 2) * 1.5 + bruit(9) * .22 + bruit(2) * .12 - .62
    j = np.clip(((f + 1.3) / 2.6 * 4).astype(int), 0, 3)
    im = np.where((milieu > 0)[..., None], np.array([P[n] for n in terre])[j], im)
    bord = (milieu > -.10) & (milieu <= 0)
    im = np.where((bord & (bruit(1) > 0))[..., None], P["terre_2"], im)          # semée, jamais fondue : la palette tient
    def touffe(cx, cy, c1, c2, n=5, taille=5):
        for k in range(n):
            dx = (k - n // 2) * 1.6
            for s in range(taille - abs(k - n // 2)):
                yy, xx = int(cy - s), int(cx + dx + dx * s * .12)
                if 0 <= yy < h and 0 <= xx < l:
                    im[yy, xx] = P[c2 if s > taille / 2 else c1]
    for _ in range({"plaine": 210, "bois": 280, "collines": 120}[terrain]):
        cx, cy = rng.integers(4, l - 4), rng.integers(8, h - 2)
        if milieu[cy, cx] < -.1:
            touffe(cx, cy, "vegetation_1", "vegetation_5", 5, int(rng.integers(4, 8)))
    for _ in range({"plaine": 26, "bois": 18, "collines": 70}[terrain]):       # cailloux
        cx, cy, r = rng.integers(8, l - 8), rng.integers(8, h - 8), rng.uniform(1.5, 4 if terrain != "collines" else 7)
        d = ((x - cx) / r) ** 2 + ((y - cy) / (r * .7)) ** 2
        im[d <= 1.5] = P["gris_2"]
        im[d <= 1] = P["pierre_1"]
        im[((x - cx + r * .25) / r) ** 2 + ((y - cy + r * .25) / (r * .7)) ** 2 <= .35] = P["pierre_2"]
    return Image.fromarray(np.dstack([im, np.full((h, l), 255)]).astype(np.uint8), "RGBA")


def peindre(quoi):
    nom, cote = quoi
    if nom.startswith("champ_"):
        return "ui/bataille/%s.png" % nom, champ(nom[6:])
    t = Icone(cote)
    ICONES[nom](t)
    return "ui/bataille/%s%s.png" % (nom, "_petit" if cote == 32 else ""), t.rendre()


def main():
    os.makedirs(os.path.join(ASSETS, "ui/bataille"), exist_ok=True)
    liste = [(n, c) for n in ICONES for c in (48, 32)] + [("champ_" + n, 0) for n in ("plaine", "bois", "collines")]
    with Pool(4) as bras:
        faits = bras.map(peindre, liste)
    for rel, im in faits:
        im.save(os.path.join(ASSETS, rel))
    chemin = os.path.join(PALETTES, "antiquite.json")
    with open(chemin, encoding="utf-8") as f:
        d = json.load(f)
    d["assets"] = sorted(set(d["assets"]) | {rel for rel, _ in faits})
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    if len(sys.argv) > 1:
        o = Image.new("RGB", (1240, 1000), (190, 160, 120))
        x = y = 0
        for rel, im in faits:
            k = 1 if "champ" in rel else 3
            if "_petit" in rel:
                continue
            im = im.resize((im.width * k, im.height * k), 0)
            if x + im.width > 1240:
                x, y = 0, y + 150
            o.paste(im, (x, y), im)
            x += im.width + 6
        o.save(sys.argv[1])
    print(len(faits), "images")


if __name__ == "__main__":
    main()
