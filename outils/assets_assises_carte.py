#!/usr/bin/env python3
"""Assises des bâtiments sur la carte (demande d'Axel du 18/12 : « il faut que les bâtiments
s'intègrent mieux à l'environnement autour d'eux »). Un bâtiment habité ne pousse pas sur l'herbe
intacte : autour de lui, le sol est tassé par les allées et venues, l'herbe couchée sur les bords,
quelques cailloux et brindilles traînent. Trois sortes de dessins, une famille par terrain (herbe,
steppe, forêt, marais, toundra, sable, rive, roche, neige), dans les teintes du terrain lui-même :

- assise : la plaque de sol tassé sous le bâtiment (5 tailles x 3 dessins par terrain) ;
- touffe : une touffe d'herbe, une congère, un tas de sable ou deux cailloux au pied des murs ;
- sentier : un bout de sol foulé, posé en chapelet du bâtiment au feu de la tribu.

Aucun dessin n'est une trame régulière : les tons sont posés par taches de bruit lent, le bord est
déchiqueté et clairsemé pour que le sol de la case se voie au travers. Pas d'orange (réservé au feu).

Les réglages (tailles, terrains, part de la largeur du bâtiment…) sont dans
data/carte/generation.json « assises ». Usage : python3 outils/assets_assises_carte.py
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, nouvelle_fine, sauver  # noqa: E402
from affinage import ECHELLE  # noqa: E402

DOSSIER = "props/carte/assises"
TAILLES = [48, 64, 80, 104, 128]     # largeur logique de la plaque
VARIANTES = 3
N_TOUFFES = 4
N_SENTIERS = 4


def rgb(c):
    return P[c] if isinstance(c, str) else tuple(c) + (255,)


# sol : tons du sol tassé, du plus sombre au plus clair, assez clairs pour ne jamais passer pour une ombre
# (Axel, 24/12) ; bord : herbe couchée ou sol du terrain
# qui reprend ; miettes : brindilles, paille, feuilles ; cailloux ; touffe : ce qui pousse au pied.
TERRAINS = {
    "herbe": {"sol": ["terre_2", "terre_3", "terre_4"], "bord": ["vegetation_3", "vegetation_4", "vegetation_5"],
              "miettes": ["sable_2", "terre_1", "vegetation_5"], "cailloux": ["gris_4", "pierre_2", "gris_3"],
              "touffe": "herbe", "touffe_tons": ["vegetation_2", "vegetation_3", "vegetation_4", "vegetation_5"]},
    "steppe": {"sol": ["terre_3", "sable_1", "terre_4"], "bord": ["sable_2", "sable_1", "sable_3"],
               "miettes": ["vegetation_5", "terre_2", "sable_3"], "cailloux": ["gris_4", "pierre_2", "terre_2"],
               "touffe": "herbe", "touffe_tons": ["sable_1", "terre_4", "vegetation_5", "sable_3"]},
    "foret": {"sol": ["terre_2", "terre_3", "terre_4"], "bord": ["vegetation_1", "vegetation_2", "brun_2"],
              "miettes": ["roux_3", "roux_4", "terre_3"], "cailloux": ["gris_3", "pierre_1", "gris_4"],
              "touffe": "fougere", "touffe_tons": ["vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3"]},
    "marais": {"sol": ["terre_2", "terre_3", "terre_4"], "bord": ["lointain_3", "vegetation_2", "aiguille_2"],
               "miettes": ["eau_1", "vegetation_3", "terre_2"], "cailloux": ["gris_3", "pierre_1", "roche_ombre"],
               "touffe": "roseau", "touffe_tons": ["aiguille_1", "aiguille_2", "vegetation_3", "vegetation_4"]},
    "toundra": {"sol": ["pierre_1", "gris_4", "gris_5"], "bord": ["gris_4", "gris_5", "pierre_2"],
                "miettes": ["terre_3", "gris_5", "vegetation_3"], "cailloux": ["gris_2", "gris_4", "pierre_2"],
                "touffe": "lichen", "touffe_tons": ["gris_3", "gris_5", "vegetation_3", "vegetation_4"]},
    "sable": {"sol": ["terre_3", "sable_1", "terre_4"], "bord": ["sable_2", "sable_3", "sable_1"],
              "miettes": ["terre_3", "sable_3", "vegetation_4"], "cailloux": ["terre_3", "gris_4", "pierre_2"],
              "touffe": "dune", "touffe_tons": ["sable_1", "sable_2", "sable_3", "terre_4"]},
    "rive": {"sol": ["terre_2", "terre_3", "terre_4"], "bord": ["terre_4", "vegetation_4", "vegetation_3"],
             "miettes": ["sable_2", "terre_1", "vegetation_4"], "cailloux": ["gris_4", "pierre_2", "gris_3"],
             "touffe": "herbe", "touffe_tons": ["vegetation_2", "vegetation_3", "vegetation_4", "vegetation_5"]},
    "roche": {"sol": ["pierre_1", "gris_4", "gris_5"], "bord": ["gris_4", "gris_5", "pierre_2"],
              "miettes": ["terre_2", "gris_5", "pierre_1"], "cailloux": ["gris_2", "gris_5", "pierre_2"],
              "touffe": "cailloux", "touffe_tons": ["roche_ombre", "gris_3", "gris_4", "gris_5"]},
    "neige": {"sol": ["neige_ombre", "neige_2", "neige_1"], "bord": ["neige_ombre", "neige_2", "neige_1"],
              "miettes": ["terre_2", "terre_3", "pierre_1"], "cailloux": ["gris_3", "gris_4", "pierre_1"],
              "touffe": "congere", "touffe_tons": ["pierre_2", "neige_ombre", "neige_2", "neige_1"]},
}


class Bruit:
    """Bruit de valeur lissé (taches lentes), jamais une trame."""

    def __init__(self, rng, cellule):
        self.c = cellule
        self.g = {}
        self.rng = rng

    def _v(self, i, j):
        if (i, j) not in self.g:
            self.g[(i, j)] = self.rng.random()
        return self.g[(i, j)]

    def __call__(self, x, y):
        fx, fy = x / self.c, y / self.c
        i, j = math.floor(fx), math.floor(fy)
        u, v = fx - i, fy - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a = self._v(i, j) * (1 - u) + self._v(i + 1, j) * u
        b = self._v(i, j + 1) * (1 - u) + self._v(i + 1, j + 1) * u
        return a * (1 - v) + b * v


def ecrire(out, W, H, chemin):
    img = nouvelle_fine(W, H)
    w, h = W * ECHELLE, H * ECHELLE
    for (x, y), c in out.items():
        if 0 <= x < w and 0 <= y < h:
            img.putpixel((x, y), rgb(c))
    sauver(img, chemin)


def forme(rng, w, h, marge_x=4, marge_y=3, creux=0.12):
    """Contour irrégulier d'une plaque : rayon modulé par quelques ondes lentes."""
    ondes = [(rng.randint(2, 5), rng.uniform(0, math.tau), rng.uniform(0.3, 1.0)) for _ in range(3)]
    tot = sum(o[2] for o in ondes)
    rx, ry = w / 2 - marge_x, h / 2 - marge_y

    def rayon(a):
        m = sum(math.sin(a * k + ph) * p for k, ph, p in ondes) / tot
        return 1.0 + m * creux

    return rx, ry, rayon


# ---------------------------------------------------------------- plaque sous le bâtiment
def assise(t, W, k):
    s = TERRAINS[t]
    H = max(16, int(round(W * 0.5 / 4)) * 4)
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(sum(map(ord, t)) * 1009 + W * 31 + k * 7 + 4471)
    rx, ry, rayon = forme(rng, w, h)
    cx, cy = w / 2, h / 2
    taches = Bruit(rng, rng.uniform(10, 15))
    grain = Bruit(rng, 3.0)
    bord_b = Bruit(rng, 3.5)
    out = {}
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d = math.hypot(dx, dy)
            if d == 0:
                d = 1e-6
            d /= rayon(math.atan2(dy, dx))
            if d > 1.08:
                continue
            # au bord, la plaque s'émiette : le sol de la case reprend par îlots
            seuil = 0.70 + 0.32 * bord_b(x, y)
            if d > seuil:
                if d > 0.95 or rng.random() < (d - seuil) * 5:
                    continue
            n = taches(x, y) * 0.8 + grain(x, y) * 0.2
            # plus clair (usé) au milieu, plus sombre (tassé, humide) vers les bords
            n += 0.16 * (0.55 - d)
            i = 0 if n < 0.27 else (1 if n < 0.70 else 2)
            out[(x, y)] = s["sol"][i]
    # herbe couchée : brins qui partent du bord vers l'extérieur, couchés par les pas
    for _ in range(int(W * 1.1)):
        a = rng.uniform(0, math.tau)
        r0 = rng.uniform(0.80, 0.98) * rayon(a)
        x0, y0 = cx + math.cos(a) * rx * r0, cy + math.sin(a) * ry * r0
        lg = rng.randint(2, 5)
        dirx, diry = math.cos(a + rng.uniform(-0.6, 0.6)), math.sin(a + rng.uniform(-0.6, 0.6)) * 0.55
        c = rng.choice(s["bord"])
        for q in range(lg):
            px_, py_ = int(x0 + dirx * q), int(y0 + diry * q)
            if 0 <= px_ < w and 0 <= py_ < h:
                out[(px_, py_)] = c
    # miettes : brindilles, paille, feuilles tombées
    for _ in range(int(W * 0.35)):
        a = rng.uniform(0, math.tau)
        r0 = math.sqrt(rng.random()) * 0.85 * rayon(a)
        x0, y0 = int(cx + math.cos(a) * rx * r0), int(cy + math.sin(a) * ry * r0)
        c = rng.choice(s["miettes"])
        if rng.random() < 0.5:
            dx = rng.choice([-1, 1])
            for q in range(rng.randint(2, 4)):
                out[(x0 + q * dx, y0 + (q // 2) * rng.choice([0, 1]))] = c
        else:
            out[(x0, y0)] = c
    # cailloux, chacun avec son ombre et son reflet
    for _ in range(rng.randint(W // 24, W // 14 + 1)):
        a = rng.uniform(0, math.tau)
        r0 = rng.uniform(0.3, 0.95) * rayon(a)
        x0, y0 = int(cx + math.cos(a) * rx * r0), int(cy + math.sin(a) * ry * r0)
        lc = rng.choice([1, 2, 2, 3])
        clair, moyen, sombre = s["cailloux"][1], s["cailloux"][0], s["cailloux"][2]
        for xx in range(lc + 1):
            out[(x0 + xx, y0 + 1)] = "nuit_2" if t != "neige" else "pierre_1"
            out[(x0 + xx, y0)] = moyen
        out[(x0, y0)] = clair
        if lc > 1:
            out[(x0 + 1, y0 - 1)] = clair
            out[(x0 + lc, y0)] = sombre
    ecrire(out, W, H, f"{DOSSIER}/{t}_{W}_{k + 1}.png")


# ---------------------------------------------------------------- touffes au pied des murs
def touffe(t, k):
    s = TERRAINS[t]
    W, H = 12, 12
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(7300 + k * 97 + sum(map(ord, t)))
    tons = [c for c in s["touffe_tons"]]
    out = {}
    base = h - 3
    sorte = s["touffe"]
    if sorte in ("herbe", "fougere", "roseau"):
        nb = {"herbe": 9, "fougere": 6, "roseau": 7}[sorte] + rng.randint(-1, 2)
        for b in range(nb):
            x0 = w / 2 + rng.uniform(-w * 0.33, w * 0.33)
            haut = rng.uniform(5, 11) if sorte != "roseau" else rng.uniform(9, 15)
            pen = rng.uniform(-0.45, 0.45) + (x0 - w / 2) * 0.05
            for q in range(int(haut)):
                f = q / haut
                x = int(x0 + pen * q * (1 + f))
                y = int(base - q)
                c = tons[min(3, int(f * 3.2) + (0 if b % 3 else 1))]
                out[(x, y)] = c
                if sorte == "fougere" and q > 2 and q % 2 == 0:
                    out[(x - 1, y + 1)] = tons[min(3, int(f * 3) + 1)]
                    out[(x + 1, y + 1)] = tons[min(3, int(f * 3))]
            if sorte == "roseau" and rng.random() < 0.5:
                y = int(base - haut)
                for q in range(3):
                    out[(int(x0 + pen * haut * 2), y + q)] = "terre_2"
        for x in range(int(w * 0.2), int(w * 0.8)):
            if rng.random() < 0.6:
                out[(x, base + 1)] = tons[0]
    elif sorte in ("dune", "congere"):
        # petit amas poussé contre le mur par le vent : un dôme bas, clair dessus, ombré dessous
        rx, ry = rng.uniform(8.5, 11), rng.uniform(6, 8)
        cx = w / 2 + rng.uniform(-1.5, 1.5)
        for y in range(h):
            for x in range(w):
                dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - base) / ry
                if dy > 0.3 or dx * dx + dy * dy > 1:
                    continue
                if dy > 0.05:
                    out[(x, y)] = tons[0]
                elif dy > -0.45 + dx * 0.3:
                    out[(x, y)] = tons[1]
                else:
                    out[(x, y)] = tons[2] if rng.random() < 0.85 else tons[3]
        if sorte == "dune" and rng.random() < 0.6:
            for q in range(3):
                out[(int(cx + 5 + q), int(base - 3 - q))] = "vegetation_4"
    else:   # cailloux, lichen
        for _ in range(rng.randint(2, 3)):
            x0 = int(w / 2 + rng.uniform(-6, 5))
            y0 = int(base - rng.uniform(0, 3))
            lc, hc = rng.randint(3, 5), rng.randint(2, 4)
            for yy in range(hc):
                for xx in range(lc):
                    if (yy == 0 or yy == hc - 1) and (xx == 0 or xx == lc - 1):
                        continue
                    out[(x0 + xx, y0 - yy)] = tons[1] if yy < hc / 2 else tons[2]
            for xx in range(lc):
                out[(x0 + xx, y0 + 1)] = tons[0]
            out[(x0 + 1, y0 - hc + 1)] = tons[3]
            if sorte == "lichen":
                for q in range(rng.randint(2, 4)):
                    out[(x0 + rng.randint(0, lc - 1), y0 - rng.randint(0, hc - 1))] = "vegetation_4"
    ecrire(out, W, H, f"{DOSSIER}/touffe_{t}_{k + 1}.png")


# ---------------------------------------------------------------- bouts de sentier
def sentier(t, k):
    s = TERRAINS[t]
    W, H = 12, 8
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(8800 + k * 131 + sum(map(ord, t)) * 7)
    rx, ry, rayon = forme(rng, w, h, marge_x=3, marge_y=2, creux=0.25)
    cx, cy = w / 2, h / 2
    taches = Bruit(rng, 4.0)
    out = {}
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d = math.hypot(dx, dy) / rayon(math.atan2(dy, dx))
            if d > 1 or (d > 0.7 and rng.random() < (d - 0.7) * 3):
                continue
            n = taches(x, y) + 0.1 * (0.5 - d)
            out[(x, y)] = s["sol"][0 if n < 0.35 else (1 if n < 0.68 else 2)]
    if rng.random() < 0.7:
        x0, y0 = int(cx + rng.uniform(-6, 6)), int(cy + rng.uniform(-2, 2))
        out[(x0, y0)] = rng.choice(s["miettes"])
    ecrire(out, W, H, f"{DOSSIER}/sentier_{t}_{k + 1}.png")


def main():
    for t in TERRAINS:
        for W in TAILLES:
            for k in range(VARIANTES):
                assise(t, W, k)
        for k in range(N_TOUFFES):
            touffe(t, k)
        for k in range(N_SENTIERS):
            sentier(t, k)
    print(f"{len(TERRAINS)} terrains : assises {TAILLES} x {VARIANTES}, {N_TOUFFES} touffes, {N_SENTIERS} sentiers")


if __name__ == "__main__":
    main()
