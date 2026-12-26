#!/usr/bin/env python3
"""Le terrain, le chef de guerre et les récompenses de la guerre (Axel, 26/12, idées 1 à 3) :

- sprites/guerre/tertre_{herbe,sec,neige}.png : la butte devant un rempart, posée à plat, sur laquelle on monte ;
- sprites/guerre/trophee.png : le poteau où l'on pend les boucliers des vaincus, près de la caserne ;
- ui/bataille/chef, cri, rallier ; ui/campagne/greniers, recrues, armurier, trophee, et leurs « _petit ».

L'étendard du chef vient de outils/assets_guerre.py. Usage : python3 outils/assets_gloire.py [planche.png]
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

from assets_bataille import fleche
from assets_voisins import ecu, lance, sac
from icones_fines import P, PALETTES, RACINE, Icone, fibres, martele, toile

ASSETS = os.path.join(RACINE, "assets")
RAYON, HAUT = (152, 88), 22                 # en pixels : data/combat.json « tertre », deux pixels par unité
SOLS = {
    "herbe": (["vegetation_1", "vegetation_2", "vegetation_2", "vegetation_3", "vegetation_3", "vegetation_4", "vegetation_5"], "vegetation_1", "vegetation_4"),
    "sec": (["terre_2", "terre_3", "sable_1", "sable_1", "sable_2", "sable_2", "sable_3"], "terre_3", "sable_3"),
    "neige": (["ciel_2", "neige_ombre", "neige_ombre", "neige_2", "neige_2", "neige_1", "neige_1"], "ciel_2", "neige_1"),
}


# ------------------------------------------------------------------ la butte
def tertre(sol):
    """Un dôme au contour irrégulier, éclairé d'en haut à gauche ; son bord se perd dans le sol, sans cerne."""
    noms, sombre, clair = SOLS[sol]
    rng = np.random.default_rng(41)
    l, h = 372, 236
    cx, cy = l / 2, h / 2
    def bruit(s):
        b = ndi.gaussian_filter(rng.standard_normal((h, l)), s)
        return b / b.std()
    y, x = np.mgrid[0:h, 0:l].astype(float)
    u = np.hypot((x - cx) / RAYON[0], (y - cy) / RAYON[1]) + bruit(16) * .045
    alt = np.clip((1.0 - u) * 2.6, 0, 1)
    alt = alt * alt * (3 - 2 * alt) * HAUT + bruit(5) * .5 * np.clip((1.04 - u) * 5, 0, 1)
    gy, gx = np.gradient(ndi.gaussian_filter(alt, 1.5))
    grain = bruit(1.1) * .3 + bruit(4) * .28 + bruit(12) * .25
    lum = 3.1 + 5.2 * gx * .55 - 3.1 * np.clip(-gy, 0, 1) + 2.2 * np.clip(gy, 0, 1) + alt / HAUT * .75 + grain * 1.05
    im = np.zeros((h, l, 4), np.uint8)
    tons = np.array([P[n] for n in noms])
    fondu = np.clip((1.06 - u) * 7, 0, 1)      # le bord : de moins en moins de brins
    seme = rng.random((h, l))
    for j in range(h):                         # du fond vers l'avant : ce qui est devant cache ce qui est derrière
        for i in range(l):
            if seme[j, i] >= fondu[j, i]:
                continue
            k = int(np.clip(round(lum[j, i]), 0, 6))
            haut = int(round(j - alt[j, i]))
            bas = j if alt[j, i] > .5 else haut
            for q in range(max(0, haut), min(h, bas + 1) if j + 1 >= h else min(h, max(haut + 1, int(round(j + 1 - alt[min(h - 1, j + 1), i]))))):
                im[q, i, :3], im[q, i, 3] = tons[k], 255
    plein = im[..., 3] > 0
    def touffe(px, py, taille):
        for k in range(-2, 3):
            for s in range(taille - abs(k)):
                a, b = int(py - s), int(px + k * 1.5 + k * s * .14)
                if 0 <= a < h and 0 <= b < l:
                    im[a, b] = [*P[clair if s > taille / 2 else sombre].astype(int), 255]
    for _ in range(90 if sol == "herbe" else 34):
        px, py = rng.integers(20, l - 20), rng.integers(20, h - 20)
        if u[py, px] < .95 and plein[int(py - alt[py, px]), px]:
            touffe(px, py - alt[py, px], int(rng.integers(3, 7)))
    for _ in range(17):                        # des pierres affleurent sur le versant qui nous fait face
        a = rng.uniform(.1, 3.04)
        d = rng.uniform(.6, .9)
        px, py, r = cx + np.cos(a) * RAYON[0] * d, cy + np.sin(a) * RAYON[1] * d, rng.uniform(2.5, 6.5)
        py -= alt[int(py), int(px)]
        e = ((x - px) / r) ** 2 + ((y - py) / (r * .7)) ** 2
        im[e <= 1.45] = [*P["gris_2"].astype(int), 255]
        im[e <= 1] = [*P["pierre_1"].astype(int), 255]
        im[((x - px + r * .28) / r) ** 2 + ((y - py + r * .3) / (r * .7)) ** 2 <= .36] = [*P["pierre_2"].astype(int), 255]
    return Image.fromarray(im, "RGBA")


# ------------------------------------------------------------------ le trophée
class Haute(Icone):
    """Le même atelier, sur une feuille plus haute que large."""

    def __init__(self, l, h):
        super().__init__(h)
        self.large = l

    def rendre(self, contour="nuit_1"):
        im = super().rendre(contour)
        x = (self.cote - self.large) // 2
        return im.crop((x, 0, x + self.large, self.cote))


def trophee_dresse():
    t = Haute(72, 104)
    # 48 unités font 104 pixels
    t.poser(t.disque(24, 45.2, 9.5, 2.6), "bois", 2, -.1)
    t.poser(t.tige((24, 45.6), (24, 8), r=1.35), "bois", 1.3, .06, matiere=fibres(90))
    t.poser(t.tige((12.5, 21), (35.5, 21), r=1.0), "bois", 1.0, .1, matiere=fibres(0))
    for s in (-1, 1):
        t.poser(t.tige((24 + s * 3, 45.6), (24 + s * 12.5, 9.5), r=.6), "bois_clair", .6)
        t.poser(t.poly([(24 + s * 14, 3.4), (24 + s * 11, 8.4), (24 + s * 12.2, 11), (24 + s * 14.4, 9)]), "bronze", 1.2, .08, trait=.5)
    for y in (20, 22):
        t.aplat(t.tige((22.4, y), (25.6, y + .6), r=.28), "lin_3")
    t.poser(t.poly([(19.2, 10.4), (19.7, 7), (21.6, 4.2), (24, 3), (26.4, 4.2), (28.3, 7), (28.8, 10.4)]), "bronze", 4, .04, matiere=martele)
    t.poser(t.poly([(18.6, 9.6), (29.4, 9.6), (29.4, 11.4), (18.6, 11.4)]), "bronze", .9, .1, trait=.4)
    t.poser(t.disque(24, 2.7, .9), "garance", .9)
    return t.rendre()


# ------------------------------------------------------------------ les icônes
def _etendard(t, x, haut, bas, large=20.0, k=1.0):
    t.poser(t.tige((x, bas), (x, haut), r=1.5 * k), "bois", 1.4, .06, matiere=fibres(90))
    t.poser(t.disque(x, haut, 2.6 * k), "bronze", 2.2, .1)
    y = haut + 4 * k
    b = y + 17 * k
    t.poser(t.poly([(x + 1, y), (x + large * .4, y - 1.6 * k), (x + large * .75, y + 1.4 * k), (x + large, y - .4), (x + large * .8, (y + b) / 2),
                    (x + large, b), (x + large * .7, b + 1.6 * k), (x + large * .38, b - 1.4 * k), (x + 1, b)]), "garance", 5, .04, matiere=toile)
    t.poser(t.disque(x + large * .44, (y + b) / 2, 4.6 * k), "bronze", 3.6, .06, matiere=martele)


def _tete(t, x, y, k=1.0, cimier="garance"):
    t.poser(t.poly([(x - 15 * k, y + 28 * k), (x - 12 * k, y + 15 * k), (x - 5 * k, y + 11 * k), (x + 5 * k, y + 11 * k), (x + 12 * k, y + 15 * k), (x + 15 * k, y + 28 * k)]), "bronze", 6, 0, matiere=martele)
    t.poser(t.disque(x, y + 3 * k, 8 * k, 10 * k), "peau", 6, -.04)
    for d in (-3, 3):
        t.aplat(t.disque(x + d * k, y + 2.6 * k, 1.1 * k, 1.2 * k), "nuit_1")
    t.aplat(t.tige((x - 2.4 * k, y + 8.6 * k), (x + 2.4 * k, y + 8.6 * k), r=.5 * k), "peau_2")
    t.poser(t.poly([(x - 9.6 * k, y + 1 * k), (x - 9 * k, y - 7 * k), (x - 4 * k, y - 12 * k), (x + 4 * k, y - 12 * k), (x + 9 * k, y - 7 * k), (x + 9.6 * k, y + 1 * k), (x + 6 * k, y - 1.6 * k), (x, y - 2.4 * k), (x - 6 * k, y - 1.6 * k)]), "bronze", 6, .06, matiere=martele)
    for s in (-1, 1):
        t.poser(t.poly([(x + s * 9.6 * k, y), (x + s * 6.4 * k, y), (x + s * 5.4 * k, y + 8 * k), (x + s * 8.4 * k, y + 10 * k)]), "bronze", 1.6, .02, trait=.5)
    t.poser(t.poly([(x - 10 * k, y - 11 * k), (x - 6 * k, y - 17 * k), (x, y - 19 * k), (x + 6 * k, y - 17 * k), (x + 10 * k, y - 11 * k), (x + 4 * k, y - 12.4 * k), (x - 4 * k, y - 12.4 * k)]), cimier, 3, .06, matiere=fibres(90))


def chef(t):
    _etendard(t, 8, 4, 46, 17, .82)
    _tete(t, 27, 23, .92)


def cri(t):
    """Un cor, et le son qui part."""
    pts = [(5 + x * 23, 38 - 20 * x ** 2.0) for x in np.linspace(0, 1, 12)]
    t.poser(t.tige(*pts, r=1.8, r1=6.2), "lin", 5, .04, matiere=fibres(120))
    t.poser(t.disque(29, 17.4, 5.8, 7.4, 40), "bronze", 2, .06)
    t.poser(t.disque(29.6, 16.8, 3.8, 5.4, 40), "nuit", 2, creux=True, trait=.4)
    t.poser(t.disque(13, 34.2, 3.2), "garance", 2, .06)
    for r in (9, 14.6):
        a = np.linspace(-1.25, .25, 14)
        t.poser(t.tige(*[(31 + r * np.cos(q), 15 + r * np.sin(q)) for q in a], r=1.5), "sable", 1.4, .1)


def rallier(t):
    _etendard(t, 21, 2.6, 40, 18, .9)
    t.poser(t.disque(21.4, 41, 8, 3), "bois", 2)
    fleche(t, [(1, 45), (10, 34)], 5.4, 2.4, "sable", 7)
    fleche(t, [(44, 45), (34, 34)], 5.4, 2.4, "sable", 7)


def greniers(t):
    sac(t, 16, 30, 24, 28, "lin")
    sac(t, 33, 33, 20, 23, "argile")
    for x in (8, 13, 18, 23):
        t.poser(t.tige((15.6 + (x - 15.6) * .4, 16), (x, 4), r=1.7, r1=.8), "grain", 1.4, .1)
    t.poser(t.poly([(24, 47), (28, 40), (36, 39.4), (44, 42), (47, 47)]), "grain", 4, .06)


def recrues(t):
    _tete(t, 33, 22, .74, "guede")
    t.poser(t.disque(15, 27, 7.4, 8.6), "peau", 6)
    t.poser(t.poly([(1, 47), (4, 39), (11, 35.4), (19, 35.4), (26, 39), (29, 47)]), "guede", 6, .02, matiere=toile)
    t.poser(t.poly([(7, 27), (8, 19.6), (15, 16.6), (22, 19.6), (23, 27), (20, 23.4), (10, 23.4)]), "bois", 3, matiere=fibres(80))
    for d in (-2.6, 2.6):
        t.aplat(t.disque(15 + d, 27.6, 1.0, 1.1), "nuit_1")
    lance(t, (3, 46), (3, 3))


def armurier(t):
    """L'enclume, le marteau, la lame qu'on bat."""
    t.poser(t.poly([(14, 47), (17, 38), (31, 38), (34, 47)]), "bois", 3, matiere=fibres(90))
    t.poser(t.poly([(3, 27), (12, 26), (45, 26), (45, 32), (33, 34), (30, 39), (18, 39), (15, 33.6), (8, 31.4)]), "gris", 4, .02, matiere=martele)
    t.poser(t.poly([(7, 25.6), (13, 22.6), (42, 22.6), (42, 25.6)]), "bronze", 1.6, .1)
    t.poser(t.tige((43, 5), (27, 13.6), r=1.6), "bois_clair", 1.5, .04)
    t.poser(t.poly([(19, 9), (27, 5), (32, 15.4), (24, 19.4)]), "gris", 3, .08, matiere=martele)
    for x, y in ((13, 16), (17.6, 12.4), (9, 19)):
        t.aplat(t.disque(x, y, 1.1), "bronze_5")


def trophee(t):
    t.poser(t.tige((24, 47), (24, 7), r=1.9), "bois", 1.8, .06, matiere=fibres(90))
    for s in (-1, 1):
        t.poser(t.tige((24 + s * 6, 47), (24 + s * 17, 6), r=1.1), "bois_clair", 1)
        t.poser(t.poly([(24 + s * 18.6, .8), (24 + s * 14.6, 6.6), (24 + s * 16.4, 10), (24 + s * 19.2, 7)]), "bronze", 1.6, .08)
    t.poser(t.poly([(16.4, 14), (17, 8.4), (20, 4.4), (24, 2.8), (28, 4.4), (31, 8.4), (31.6, 14), (24, 15.4)]), "bronze", 6, .04, matiere=martele)
    ecu(t, 14, 29, 9, "guede", 6)
    ecu(t, 34, 29, 9, "vert", 6)
    ecu(t, 24, 36, 9.6, "garance", 6)


ICONES = {"bataille": {"chef": chef, "cri": cri, "rallier": rallier}, "campagne": {"greniers": greniers, "recrues": recrues, "armurier": armurier, "trophee": trophee}}


def main():
    faits = [("sprites/guerre/tertre_%s.png" % n, tertre(n)) for n in SOLS] + [("sprites/guerre/trophee.png", trophee_dresse())]
    for ou, liste in ICONES.items():
        for nom, f in liste.items():
            for cote in (48, 32):
                t = Icone(cote)
                f(t)
                faits.append(("ui/%s/%s%s.png" % (ou, nom, "_petit" if cote == 32 else ""), t.rendre()))
    for rel, im in faits:
        im.save(os.path.join(ASSETS, rel))
    chemin = os.path.join(PALETTES, "antiquite.json")
    with open(chemin, encoding="utf-8") as f:
        d = json.load(f)
    d["assets"] = sorted(set(d["assets"]) | {rel for rel, _ in faits})
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    if len(sys.argv) > 1:
        o = Image.new("RGB", (1500, 900), (116, 130, 74))
        x = y = 4
        for rel, im in faits:
            if "_petit" in rel:
                continue
            k = 2 if "tertre" in rel else 3
            im = im.resize((im.width * k, im.height * k), 0)
            if x + im.width > 1500:
                x, y = 4, y + 480 if "tertre" in rel else y + 0
            o.paste(im, (x % 1400, y + (0 if "tertre" in rel else 520)), im)
            x += im.width + 4
        o.save(sys.argv[1])
    print(len(faits), "images")


if __name__ == "__main__":
    main()
