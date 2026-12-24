#!/usr/bin/env python3
"""Traces persistantes vues de dessus, pour la carte (18/12) : ce que le monde garde de ce qui
s'y est passé. Souches d'arbres abattus, cendres d'un feu éteint, éboulis d'un rocher cassé,
cercle de pierres du foyer, éclats de taille, tessons, traces de pas dans la neige, le sable et la
boue, flaques après la pluie. Plusieurs dessins par trace : la position choisit (jamais la même
souche partout). Dessiné en pixels fins, palette de la préhistoire (pas d'orange : il est au feu).

Les déclarations sont dans data/traces/ (« sprite_carte », « variantes_carte »).

Usage : python3 outils/assets_traces_carte.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, nouvelle_fine, sauver  # noqa: E402
from affinage import ECHELLE  # noqa: E402
from assets_flancs_carte import ROCHES, caillou, contour_fin, doux, hache, ton  # noqa: E402


def ecrire(out, W, H, chemin):
    img = nouvelle_fine(W, H)
    for (x, y), c in out.items():
        if 0 <= x < W * ECHELLE and 0 <= y < H * ECHELLE:
            img.putpixel((x, y), P[c] if isinstance(c, str) else c)
    sauver(img, chemin)


def ellipse(out, cx, cy, rx, ry, couleur, g=0):
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                out[(x, y)] = couleur(x, y) if callable(couleur) else couleur


# ---------------------------------------------------------------- souches
def souche(k):
    """Souche d'arbre abattu en 3/4 : dessus coupé à cernes, écorce, racines, copeaux."""
    W, H = 26, 22
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(9900 + k)
    out = {}
    cx, base = w / 2, h - 8
    rx = rng.uniform(8, 11)
    ry = rx * 0.5
    haut = rng.uniform(5, 9)
    ecorce = ["terre_3", "terre_2", "brun_2", "terre_1", "brun_1"] if k % 3 else ["gris_4", "gris_3", "pierre_1", "gris_2", "gris_1"]
    # racines qui plongent dans le sol
    for a in [rng.uniform(-0.3, 0.3) + i * math.pi / 3.5 for i in range(-1, 5)]:
        if math.sin(a) < -0.1:
            continue
        lg = rng.uniform(5, 10)
        for t in range(int(lg)):
            x = cx + math.cos(a) * (rx + t * 0.9)
            y = base + math.sin(a) * (ry + t * 0.35)
            ep = max(1, int(3 - t * 0.3))
            for e in range(ep):
                out[(int(x), int(y) - e)] = ecorce[1] if e else ecorce[3]
    # fût
    for x in range(int(cx - rx), int(cx + rx) + 1):
        u = (x - cx) / rx
        if abs(u) > 1:
            continue
        yb = base + ry * math.sqrt(1 - u * u)
        yh = base - haut + ry * math.sqrt(1 - u * u)
        for y in range(int(yh), int(yb) + 1):
            s = 0.2 + 0.5 * (u + 1) / 2 + (0.15 if (x + int(y * 0.3)) % 4 == 0 else 0)
            out[(x, y)] = ton(ecorce, s, x, y, 9900 + k)
    # dessus coupé : bois clair, cernes, cœur, fente
    cy = base - haut
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            d = math.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
            if d > 1:
                continue
            c = "sable_3" if d < 0.85 else ecorce[0]
            if 0.15 < d < 0.85 and int(d * 9 + doux(x, y, k, 3) * 0.8) % 2 == 0:
                c = "sable_2"
            if d < 0.12:
                c = "terre_4"
            out[(x, y)] = c
    for t in range(int(rx * 0.7)):
        out[(int(cx + t * 0.8), int(cy + t * 0.15))] = "terre_3"
    # copeaux
    for _ in range(rng.randint(4, 8)):
        x, y = cx + rng.uniform(-w * 0.45, w * 0.45), base + rng.uniform(2, 7)
        out[(int(x), int(y))] = "sable_2"
        out[(int(x) + 1, int(y))] = "terre_4"
    contour_fin(out, w, h)
    ecrire(out, W, H, "props/carte/souche_%d.png" % (k + 1))


# ---------------------------------------------------------------- feu, foyer
def cendres(k):
    """Cendres d'un feu éteint : tache grise, braises mortes, bûches charbonneuses, sol noirci."""
    W, H = 24, 16
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(9950 + k)
    out = {}
    cx, cy = w / 2, h / 2 + 2
    # sol roussi aux bords effrangés, cendre grise au milieu
    for y in range(h):
        for x in range(w):
            d = math.sqrt(((x - cx) / (w * 0.44)) ** 2 + ((y - cy) / (h * 0.36)) ** 2) + (doux(x, y, k, 3) - 0.5) * 0.45
            if d < 0.62:
                out[(x, y)] = ton(["gris_5", "gris_4", "pierre_1", "gris_3"], 0.15 + doux(x, y, k + 3, 3) * 0.6 + d * 0.4, x, y, k)
            elif d < 1.0 and hache(x, y, k) < 1.25 - d:
                out[(x, y)] = "brun_2" if doux(x, y, k + 5, 2) > 0.5 else "terre_1"
    for _ in range(3):
        a = rng.uniform(0, math.pi)
        for t in range(-7, 8):
            x, y = cx + math.cos(a) * t, cy + math.sin(a) * t * 0.5
            out[(int(x), int(y))] = "gris_1" if t % 3 else "nuit_2"
            out[(int(x), int(y) + 1)] = "nuit_1"
    for _ in range(14):
        out[(int(cx + rng.uniform(-10, 10)), int(cy + rng.uniform(-5, 5)))] = "nuit_2"
    ecrire(out, W, H, "props/carte/cendres_%d.png" % (k + 1))


def foyer():
    """Cercle de pierres du foyer, cendres au milieu."""
    W, H = 26, 18
    w, h = W * ECHELLE, H * ECHELLE
    out = {}
    cx, cy = w / 2, h / 2 + 2
    ellipse(out, cx, cy, w * 0.28, h * 0.2, lambda x, y: ton(["gris_4", "pierre_1", "gris_3", "gris_2"], doux(x, y, 7, 3), x, y, 7))
    R = ROCHES["granite"]
    for i in range(9):
        a = i * 2 * math.pi / 9
        caillou(out, cx + math.cos(a) * w * 0.36, cy + math.sin(a) * h * 0.3, 3.2 + (i % 3) * 0.6, R, 31 + i, w, h)
    contour_fin(out, w, h)
    ecrire(out, W, H, "props/carte/foyer_pierres.png")


# ---------------------------------------------------------------- pierre
def eboulis(k):
    """Rocher cassé : gravats et blocs épars, poussière claire."""
    W, H = 28, 16
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(9970 + k)
    R = ROCHES[["granite", "calcaire", "basalte", "gres"][k % 4]]
    out = {}
    ellipse(out, w / 2, h * 0.6, w * 0.4, h * 0.26, lambda x, y: R["dessus"][2] if hache(x, y, k) < 0.25 else None)
    out = {p: c for p, c in out.items() if c}
    for _ in range(rng.randint(9, 14)):
        caillou(out, rng.uniform(6, w - 6), rng.uniform(h * 0.35, h - 4), rng.uniform(1.2, 4.2), R, 9970 + k, w, h)
    contour_fin(out, w, h)
    ecrire(out, W, H, "props/carte/eboulis_%d.png" % (k + 1))


def eclats():
    """Éclats de taille du silex, à plat."""
    W, H = 18, 12
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(9990)
    out = {}
    for _ in range(9):
        x, y = rng.uniform(4, w - 4), rng.uniform(4, h - 3)
        a = rng.uniform(0, math.pi)
        for t in range(rng.randint(2, 4)):
            out[(int(x + math.cos(a) * t), int(y + math.sin(a) * t * 0.5))] = "nuit_2" if t else "ciel_2"
            out[(int(x + math.cos(a) * t), int(y + math.sin(a) * t * 0.5) + 1)] = "pierre_2"
    ecrire(out, W, H, "props/carte/eclats_debitage.png")


def tessons():
    """Tessons de poterie cuite, à plat."""
    W, H = 18, 12
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(9995)
    out = {}
    for _ in range(6):
        x, y = rng.uniform(5, w - 5), rng.uniform(4, h - 4)
        ellipse(out, x, y, rng.uniform(1.6, 3.2), rng.uniform(1, 1.8), "terre_3")
        out[(int(x) - 1, int(y) - 1)] = "terre_4"
        out[(int(x) + 1, int(y) + 1)] = "terre_1"
    contour_fin(out, w, h)
    ecrire(out, W, H, "props/carte/tessons.png")


# ---------------------------------------------------------------- pas, flaques
def pas(nom, creux, bord):
    """Une empreinte de pied nu : talon, plante, cinq orteils ; creux sombre, bourrelet clair."""
    W, H = 4, 8
    out = {}
    for (cx, cy, rx, ry) in [(4, 11, 1.8, 2.0), (4.3, 6.5, 2.0, 3.0)]:
        ellipse(out, cx, cy, rx, ry, creux)
    for i, (x, y) in enumerate([(2, 2), (3.5, 1.4), (4.8, 1.6), (5.8, 2.3), (6.4, 3.2)]):
        out[(int(x), int(y))] = creux
    bourrelet = {}
    for (x, y) in out:
        for dx, dy in ((0, 1), (1, 0)):
            if (x + dx, y + dy) not in out:
                bourrelet[(x + dx, y + dy)] = bord
    out.update(bourrelet)
    ecrire(out, W, H, "props/carte/pas_%s.png" % nom)


def flaque(k):
    """Flaque de pluie : eau qui reflète le ciel, bord de boue mouillée, reflet clair."""
    W, H = 22, 12
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(9800 + k)
    out = {}
    lobes = [(w / 2, h / 2, w * 0.34, h * 0.3)] + [(w / 2 + rng.uniform(-w * 0.25, w * 0.25), h / 2 + rng.uniform(-3, 3),
                                                     rng.uniform(w * 0.12, w * 0.2), rng.uniform(h * 0.15, h * 0.25)) for _ in range(3)]
    eau = {}
    for (cx, cy, rx, ry) in lobes:
        ellipse(eau, cx, cy, rx, ry, "eau_1")
    for (x, y) in list(eau):
        for dx, dy in ((0, 1), (1, 0), (-1, 0), (0, -1), (1, 1)):
            if (x + dx, y + dy) not in eau:
                out[(x + dx, y + dy)] = "terre_1" if dy >= 0 else "terre_2"
    for (x, y) in eau:
        haut = (x, y - 1) not in eau
        out[(x, y)] = "eau_2" if haut or doux(x, y, k, 5) > 0.66 else ("ciel_1" if doux(x, y, k + 2, 4) > 0.6 else "eau_1")
    cx, cy = lobes[0][0], lobes[0][1]
    for t in range(5):
        out[(int(cx - 6 + t), int(cy - 2))] = "ciel_4"
    ecrire(out, W, H, "props/carte/flaque_%d.png" % (k + 1))


def front_taille():
    """Flanc épuisé : un tertre de gravats, quelques gros blocs taillés, poussière claire."""
    W, H = 56, 26
    w, h = W * ECHELLE, H * ECHELLE
    rng = random.Random(9500)
    R = ROCHES["granite"]
    out = {}
    for y in range(h):
        for x in range(w):
            d = math.sqrt(((x - w / 2) / (w * 0.45)) ** 2 + ((y - h * 0.6) / (h * 0.33)) ** 2) + (doux(x, y, 3, 4) - 0.5) * 0.4
            if d < 1.0 and hache(x, y, 5) < 1.1 - d:
                out[(x, y)] = R["dessus"][2] if hache(x, y, 6) < 0.6 else R["paroi"][3]
    pierres = [(rng.uniform(10, w - 10), rng.uniform(h * 0.35, h - 5), rng.uniform(1.2, 3.5)) for _ in range(34)]
    pierres += [(w * 0.38, h * 0.55, 6.5), (w * 0.6, h * 0.5, 7.5), (w * 0.5, h * 0.7, 5.0)]
    for (x, y, r) in sorted(pierres, key=lambda p: p[1]):
        caillou(out, x, y, r, R, 9500 + int(x), w, h)
    contour_fin(out, w, h)
    ecrire(out, W, H, "props/carte/front_taille.png")


def main():
    for k in range(4):
        souche(k)
    for k in range(3):
        cendres(k)
        eboulis(k)
        flaque(k)
    eboulis(3)
    front_taille()
    foyer()
    eclats()
    tessons()
    pas("neige", "neige_ombre", "neige_1")
    pas("sable", "sable_1", "sable_3")
    pas("boue", "terre_1", "terre_3")


if __name__ == "__main__":
    main()
