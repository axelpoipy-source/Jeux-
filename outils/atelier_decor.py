#!/usr/bin/env python3
"""Décor de l'atelier : la litière de feuilles répétable (elle sert de fond à l'arbre des savoirs) et les
petites bêtes qui se promènent sur le sol et la peau (fourmi, scarabée, cloporte), dessinées vues de dessus
dans 8 directions, 2 images de marche chacune. Le sol d'herbe et la peau : outils/atelier_prairie.py.
Le nombre de bêtes et leurs réglages se changent dans data/ambiance/prehistoire.json, « atelier ».

Tout est peint dans la palette de l'âge (data/palettes/prehistoire.json), en pixels fins (2 par
unité d'interface). Les tirages sont fixés par une graine : l'image produite est toujours la même.

Usage : python3 outils/atelier_decor.py   (depuis la racine du projet)
Écrit assets/ui/atelier_terre.png et assets/ui/atelier/bestiole_*.png.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import atelier_art as A  # noqa: E402

RACINE = A.RACINE
rgb = A.rgb

SOL = 256                     # motif de litière répétable (pixels fins)
COTE_BETE = 24                # case d'une image de bestiole (pixels fins)


# ------------------------------------------------------------------ sol de litière
def feuille(t, rng, cx, cy, g):
    rampes = [
        ["terre_1", "terre_2", "terre_3", "roux_2"],           # feuille morte brune
        ["terre_2", "roux_2", "roux_3", "sable_1"],           # rousse
        ["terre_3", "sable_1", "sable_2", "sable_3"],         # jaunie
        ["aiguille_1", "vegetation_1", "vegetation_2", "vegetation_3"],   # encore verte
        ["brun_2", "terre_1", "terre_2", "terre_3"],          # pourrissante
    ]
    poids = [.3, .22, .16, .14, .18]
    rampe = rampes[rng.choice(len(rampes), p=poids)]
    a = rng.uniform(0, math.pi)
    l, e = rng.uniform(9, 15), rng.uniform(4, 6.5)
    c, s = math.cos(a), math.sin(a)
    pts = []
    for i in range(12):                                     # limbe en amande, un peu dentelé
        u = -1 + 2 * i / 11
        w = e * math.sqrt(max(0, 1 - u * u)) * (1 + .12 * rng.uniform(-1, 1))
        pts.append((cx + c * l * u - s * w, cy + s * l * u + c * w))
    for i in range(11, -1, -1):
        u = -1 + 2 * i / 11
        w = e * math.sqrt(max(0, 1 - u * u)) * (1 + .12 * rng.uniform(-1, 1))
        pts.append((cx + c * l * u + s * w, cy + s * l * u - c * w))
    m = A.poly(t, pts)
    if rng.rand() < .35:                                    # feuille grignotée : un trou
        m &= ~A.ellipse(t, cx + c * l * .3, cy + s * l * .3, 1.6, 1.4)
    t.a[A.decale(m, 1, 1) & ~m] = rgb("brun_1")             # ombre portée sur ce qui est dessous
    A.modele(t, m, rampe, g, .05, taches=.3)
    t.peindre(A.trait(t, [(cx - c * l * .9, cy - s * l * .9), (cx + c * l * 1.1, cy + s * l * 1.1)], 1) & (m | ~m), rampe[0])
    for k in (-.4, 0, .4):                                  # nervures
        bx, by = cx + c * l * k, cy + s * l * k
        for sg in (-1, 1):
            t.peindre(A.trait(t, [(bx, by), (bx + c * 2 + sg * -s * e * .7, by + s * 2 + sg * c * e * .7)], 1) & m, rampe[1])


def sol():
    """Litière de sous-bois répétable : terre sombre, feuilles mortes en couches, cailloux, brindilles, mousse."""
    n = SOL
    t = A.Toile(n, n, 1)
    tout = np.ones((n, n), bool)
    mot = A.doux_periodique(n, n, 7, 16) * .4 + A.doux_periodique(n, n, 8, 64) * .6
    fin = A.hache(n, n, 9)
    niv = np.where(mot > .62, 2, np.where(mot < .36, 0, 1))
    niv = np.where(fin > .95, niv + 1, niv)
    niv = np.where(fin < .04, 0, niv)
    for i, nom in enumerate(["brun_2", "terre_1", "terre_2", "terre_3"]):
        t.peindre(tout & (np.clip(niv, 0, 3) == i), nom)
    rng = np.random.RandomState(5)
    # mousse en coussins
    for i in range(6):
        def mousse(x, y, g=i):
            m = A.galet(t, np.random.RandomState(g + 50), x, y, 9, 6, .35, 9)
            A.modele(t, m, ["aiguille_1", "vegetation_0", "vegetation_1", "vegetation_2"], g + 50, .3, taches=.6)
            t.peindre(m & (A.hache(n, n, g + 51) > .9), "vegetation_3")
        A.tamponner(t, mousse, rng.uniform(0, n), rng.uniform(0, n))
    # brindilles
    for _ in range(9):
        x0, y0, dx, dy = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(-16, 16), rng.uniform(-6, 6)

        def brindille(x, y, dx=dx, dy=dy):
            b = A.trait(t, [(x, y), (x + dx * .5, y + dy * .5 + 1), (x + dx, y + dy)], 1)
            t.a[A.decale(b, 1, 1) & ~b] = rgb("brun_1")
            t.peindre(b, "terre_3")
            t.peindre(b & ~A.decale(b, 0, 1), "sable_1")
        A.tamponner(t, brindille, x0, y0)
    # feuilles mortes, en trois couches
    for i in range(170):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        sous = np.random.RandomState(1000 + i)

        def f(x, y, i=i, sous=sous):
            feuille(t, np.random.RandomState(1000 + i), x, y, 1000 + i)
        A.tamponner(t, f, x, y)
    # petits cailloux par-dessus
    for i in range(22):
        r = rng.uniform(2.4, 5.2)

        def caillou(x, y, r=r, g=i):
            c = A.galet(t, np.random.RandomState(g), x, y, r, r * .72, .3, 7)
            t.a[(A.decale(c, 1, 1) | A.decale(c, 1, 2)) & ~c] = rgb("brun_1")
            A.modele(t, c, ["roche_ombre", "gris_3", "pierre_1", "gris_4", "pierre_2"], g, .1, taches=.2)
        A.tamponner(t, caillou, rng.uniform(0, n), rng.uniform(0, n))
    return t


# ------------------------------------------------------------------ petites bêtes
def _forme(d, cote, angle, formes):
    """Dessine des formes décrites dans le repère de la bête (avant = -y) tournées de angle."""
    c, s = math.cos(angle), math.sin(angle)
    o = cote / 2

    def tr(px, py):
        return (o + px * c - py * s, o + px * s + py * c)
    for kind, pts, coul, ep in formes:
        p = [tr(*q) for q in pts]
        if kind == "poly":
            d.polygon(p, fill=coul)
        elif kind == "ligne":
            d.line(p, fill=coul, width=ep)
        elif kind == "point":
            d.point(p, fill=coul)


def _ovale(cx, cy, rx, ry, n=14):
    return [(cx + rx * math.cos(2 * math.pi * i / n), cy + ry * math.sin(2 * math.pi * i / n)) for i in range(n)]


def _pattes(paires, y0, pas, long_, coul, image, avance=1.6):
    f = []
    for i in range(paires):
        yy = y0 + i * pas
        for sg in (-1, 1):
            groupe = (i + (0 if sg < 0 else 1)) % 2               # marche en trépied alterné
            dy = (-avance if groupe == image else avance)
            f.append(("ligne", [(0, yy), (sg * long_ * .6, yy + dy * .3), (sg * long_, yy + dy)], coul, 1))
    return f


def bete(espece, image, angle):
    cote = COTE_BETE
    im = Image.new("RGBA", (cote, cote), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    N1, N2, C1, C2 = rgb("nuit_1"), rgb("nuit_2"), rgb("ciel_1"), rgb("ciel_2")
    if espece == "fourmi":
        f = _pattes(3, -0.5, 1.4, 4.2, N1, image)
        f += [("ligne", [(-.6, -4.5), (-2.4, -7.2)], N1, 1), ("ligne", [(.6, -4.5), (2.4, -7.2)], N1, 1),
              ("poly", _ovale(0, -4, 1.4, 1.4, 8), N2, 0), ("poly", _ovale(0, 0, 1.1, 1.8, 8), N2, 0),
              ("poly", _ovale(0, 4.2, 2.2, 2.8, 10), N2, 0),
              ("point", [(-.6, 3.2)], C1, 0), ("point", [(-.4, -4.5)], C1, 0)]
    elif espece == "scarabee":
        V0, V1, V2 = rgb("aiguille_1"), rgb("vegetation_1"), rgb("vegetation_3")
        f = _pattes(3, -1.5, 2.4, 6.0, N1, image, 2.0)
        f += [("ligne", [(-1, -6.5), (-3, -8.5)], N1, 1), ("ligne", [(1, -6.5), (3, -8.5)], N1, 1),
              ("poly", _ovale(0, -5.6, 2.0, 1.4, 8), N2, 0),
              ("poly", _ovale(0, 1.2, 4.4, 6.0, 16), V0, 0),
              ("poly", _ovale(-1.1, -.3, 2.4, 3.6, 12), V1, 0),
              ("ligne", [(0, -4.4), (0, 7)], N1, 1),
              ("ligne", [(-2.2, -2.5), (-2.4, 1.5)], V2, 1)]
    else:   # cloporte
        G1, G2, G3 = rgb("gris_2"), rgb("gris_3"), rgb("gris_4")
        f = _pattes(7, -3.5, 1.15, 4.6, G1, image, 1.0)
        f += [("ligne", [(-1.2, -6.2), (-3.5, -8.4)], G1, 1), ("ligne", [(1.2, -6.2), (3.5, -8.4)], G1, 1),
              ("poly", _ovale(0, 0, 3.8, 6.4, 16), G2, 0)]
        for k in range(-5, 6, 2):
            f.append(("ligne", [(-3.4 * math.sqrt(max(0, 1 - (k / 6.4) ** 2)), k), (3.4 * math.sqrt(max(0, 1 - (k / 6.4) ** 2)), k)], G1, 1))
        f.append(("ligne", [(-1.2, -4), (-1.6, 3)], G3, 1))
    _forme(d, cote, angle, f)
    return im


def planche_bete(espece):
    """8 directions (lignes : 0 = vers le haut, puis sens horaire par 45°) x 2 images de marche."""
    pl = Image.new("RGBA", (COTE_BETE * 2, COTE_BETE * 8), (0, 0, 0, 0))
    for di in range(8):
        for im in range(2):
            pl.alpha_composite(bete(espece, im, di * math.pi / 4), (im * COTE_BETE, di * COTE_BETE))
    return pl


def main():
    sol().image().save(os.path.join(RACINE, "assets/ui/atelier_terre.png"))
    os.makedirs(os.path.join(RACINE, "assets/ui/atelier"), exist_ok=True)
    for b in ("fourmi", "scarabee", "cloporte"):
        planche_bete(b).save(os.path.join(RACINE, "assets/ui/atelier/bestiole_%s.png" % b))
    # icône (20x20 pixels fins) pour la note de mise à jour : une fourmi de biais
    icone = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    icone.alpha_composite(bete("fourmi", 0, math.pi / 4).crop((2, 2, 22, 22)))
    icone.save(os.path.join(RACINE, "assets/ui/atelier/icone_fourmi.png"))
    print("décor de l'atelier écrit")


if __name__ == "__main__":
    main()
