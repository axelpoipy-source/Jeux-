#!/usr/bin/env python3
"""Les territoires (idée 8, Axel, 26/12) : la borne gravée qui marque une terre, et les icônes de la fenêtre des terres.

- sprites/guerre/borne.png : onze bornes côte à côte, une bande teinte par blason (0 à 9), puis la pierre nue d'une terre
  à personne ;
- ui/territoires/*.png : bois, pierre, argile, pature (ce que donne une terre), borne, terres, litige, rappeler, et
  leurs versions _petit.

Usage : python3 outils/assets_territoires.py [planche.png]
"""
import json
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icones_fines as F  # noqa: E402
from assets_gloire import Haute  # noqa: E402
from assets_voisins import BLASONS  # noqa: E402
from icones_fines import Icone, chaume, fibres, grains, martele, osier, toile  # noqa: E402

ASSETS = os.path.join(F.RACINE, "assets")


# ------------------------------------------------------------------ la borne
def stele(t, x, haut, bas, l, teinte=None, k=1.0):
    """Une pierre dressée à tête ronde, gravée de lignes d'écriture ; une bande teinte dit à qui est la terre."""
    r = l / 2.0
    corps = t.poly([(x - r * 1.12, bas), (x - r, haut + r), (x + r, haut + r), (x + r * 1.12, bas)]) | t.disque(x, haut + r, r)
    t.poser(corps, "gris", 5 * k, .06, matiere=grains)
    t.poser(t.disque(x, haut + r * 1.02, r * .56), "gris", 1.4 * k, .2, trait=.4)
    for i in range(8):                                             # un astre, comme sur les bornes de Babylone
        a = np.pi * i / 4
        t.aplat(t.tige((x + np.cos(a) * r * .12, haut + r * 1.02 + np.sin(a) * r * .12), (x + np.cos(a) * r * .42, haut + r * 1.02 + np.sin(a) * r * .42), r=.42 * k), "gris_2")
    y0 = haut + r * 1.95
    if teinte:
        t.poser(t.poly([(x - r * 1.06, y0), (x + r * 1.06, y0), (x + r * 1.08, y0 + 5.4 * k), (x - r * 1.08, y0 + 5.4 * k)]), teinte, 2 * k, .1, matiere=toile, trait=.5)
        y0 += 7 * k
    n = 0
    y = y0 + 1.5 * k
    while y < bas - 6 * k:
        for i, dx in enumerate(np.arange(-r * .72, r * .74, 2.3 * k)):
            if (i * 7 + n * 5) % 6:
                t.aplat(t.poly([(x + dx - .7 * k, y - .7 * k), (x + dx + .9 * k, y - .1 * k), (x + dx - .5 * k, y + 1.0 * k)]), "gris_2")
        y += 3.0 * k
        n += 1


def borne(i):
    t = Haute(40, 64)                                              # 48 unités font 64 pixels
    t.poser(t.disque(24, 44.6, 11.5, 2.6), "bois", 2, -.12, matiere=grains)
    stele(t, 24, 6, 44.5, 15, BLASONS[i][0] if i < len(BLASONS) else None)
    for x, y, r in ((13.6, 45, 2.4), (33.6, 45.4, 2.8), (17.5, 46, 1.8), (30, 46.2, 1.7)):
        t.poser(t.disque(x, y, r, r * .72), "gris", 1.6, -.05, matiere=grains, trait=.5)
    return t.rendre()


# ------------------------------------------------------------------ les icônes
def _sol(t, rampe, y=33.0):
    """Un rond de pays, bordé de bronze : ce qu'on y voit dit ce qu'il donne."""
    t.poser(t.disque(24, 24, 22.6), "bronze", 2.6, matiere=martele)
    dedans = t.disque(24, 24, 19.2)
    t.poser(dedans, "guede", 14, .34, trait=.9, relief=.5)
    t.poser(t.poly([(0, 48), (0, y + 2), (12, y - 1.5), (26, y + .5), (38, y - 1), (48, y + 1), (48, 48)]) & dedans, rampe, 6, .04, matiere=grains, trait=.6)
    return dedans


def bois(t):
    dedans = _sol(t, "vert")
    for x, y, k in ((13, 33, .85), (35, 33.5, .9), (24, 38, 1.2)):
        t.poser(t.rect(x - 1.3 * k, y - 5 * k, x + 1.3 * k, y + 1) & dedans, "bois", 1.2, matiere=fibres(90), trait=.5)
        for i, (l, h) in enumerate(((8, 0), (6.6, 5), (4.8, 10))):
            b = y - 4 * k - h * k
            t.poser(t.poly([(x - l * k, b), (x, b - 9.5 * k), (x + l * k, b)]) & dedans, "vert", 3, .02 + .06 * i, matiere=grains, trait=.45)


def pierre(t):
    dedans = _sol(t, "sable")
    t.poser(t.poly([(5, 36), (10, 22), (16, 17), (21, 11), (27, 14), (33, 12), (39, 22), (43, 36)]) & dedans, "gris", 7, 0, matiere=grains)
    for pts in (((14, 24), (20, 21), (26, 24)), ((25, 18), (31, 20), (36, 27)), ((17, 31), (25, 29), (33, 32))):
        t.aplat(t.tige(*pts, r=.45) & dedans, "gris_2")
    for x, y, l, h in ((11, 35, 9, 6), (21.5, 36.5, 9.5, 6), (16.5, 30, 9, 5.4)):
        t.poser(t.rect(x, y, x + l, y + h) & dedans, "gris", 2.2, .18, matiere=martele, trait=.6)


def argile(t):
    dedans = _sol(t, "argile", 28.0)
    t.poser(t.poly([(4, 39), (16, 35), (29, 37), (44, 33), (44, 48), (4, 48)]) & dedans, "eau", 4, .05, trait=.5)
    for x, y, a in ((14, 41, 5), (27, 43, 6), (33, 38.6, 4)):
        t.aplat(t.tige((x - a / 2, y), (x + a / 2, y - .5), r=.4) & dedans, "ciel_4")
    t.poser(t.poly([(12, 34), (15, 24.5), (22, 20), (30, 23), (34.5, 33), (24, 36)]) & dedans, "argile", 6, .08, matiere=martele)
    t.poser(t.tige((30, 28), (39, 11), r=1.1), "bois", 1, matiere=fibres(60))
    t.poser(t.poly([(26, 26), (32, 29), (28.6, 35.4), (22.6, 32.4)]), "bronze", 2, .1, matiere=martele, trait=.6)


def pature(t):
    dedans = _sol(t, "vert", 27.0)
    for x0 in range(6, 44, 5):
        for d in (-1.2, 0, 1.2):
            t.aplat(t.tige((x0 + d * .4, 42), (x0 + d * 1.5, 37.5), r=.36) & dedans, "vegetation_4")
    t.poser(t.disque(22.5, 27.6, 9.4, 6.4), "lin", 5, .08, matiere=osier)
    for x in (16, 19.4, 26, 29):
        t.poser(t.tige((x, 32), (x, 38.6), r=1.0), "nuit", 1, .1, trait=.35)
    t.poser(t.disque(32.6, 23.4, 4.2, 3.5, 24), "nuit", 3, .16)
    t.poser(t.disque(29.4, 22.4, 1.2, 2.6, 60), "nuit", 1, .1, trait=.35)
    t.aplat(t.disque(33.6, 22.6, .6), "lin_4")


def icone_borne(t):
    t.poser(t.disque(24, 43, 15, 3.2), "vert", 2, -.05, matiere=grains)
    stele(t, 24, 3, 42.5, 20, "garance", 1.3)


def terres(t):
    """Une peau où trois pays se touchent, chacun sa teinte, et une borne à la jonction."""
    t.poser(t.poly([(4, 9), (14, 5), (27, 8), (40, 5), (45, 11), (43, 25), (45, 38), (36, 43), (22, 40), (9, 44), (4, 35), (6, 22)]), "peau", 4, .12, matiere=grains)
    bord = t.poly([(8, 12), (15, 9), (27, 11.6), (39, 9), (41.4, 13), (39.6, 25), (41.4, 36), (35, 39.6), (22, 36.4), (10.6, 40), (8, 33), (9.6, 22)])
    a = t.poly([(0, 0), (26, 0), (22, 13), (25, 24), (12, 27), (0, 25)])
    b = t.poly([(26, 0), (48, 0), (48, 29), (36, 27), (25, 24), (22, 13)])
    t.poser(bord & a, "garance", 3, .12, matiere=toile, trait=.5)
    t.poser(bord & b, "guede", 3, .12, matiere=toile, trait=.5)
    t.poser(bord & ~a & ~b, "sable", 3, .02, matiere=toile, trait=.5)
    stele(t, 25, 13, 34, 11, None, .8)


def litige(t):
    icone_borne(t)
    for s in (-1, 1):
        t.poser(t.tige((24 - s * 17, 40), (24 + s * 12, 11), r=1.4), "bois", 1.3, .06, matiere=fibres(45 * s))
        t.poser(t.poly([(24 + s * 19.6, 3), (24 + s * 9.8, 8.6), (24 + s * 14.6, 14.2)]), "bronze", 2, .12, trait=.6)


def rappeler(t):
    t.poser(t.disque(24, 24, 22.6), "bronze", 2.6, matiere=martele)
    t.poser(t.disque(24, 24, 19.2), "guede", 14, .12, trait=.9, relief=.5)
    t.poser(t.poly([(13, 25), (24, 14), (35, 25), (32.6, 25), (32.6, 35), (15.4, 35), (15.4, 25)]), "bois_clair", 3, .06, matiere=chaume)
    t.poser(t.rect(21, 27, 27, 35), "nuit", 2, trait=.4)
    t.poser(t.poly([(41, 30), (33, 30), (33, 26.4), (25.6, 32.4), (33, 38.4), (33, 34.8), (41, 34.8)]), "garance", 2, .12, trait=.7)


ICONES = {"bois": bois, "pierre": pierre, "argile": argile, "pature": pature, "borne": icone_borne, "terres": terres, "litige": litige, "rappeler": rappeler}


def dessins():
    return [("ui/territoires/%s%s.png" % (n, s), n, c) for n in ICONES for s, c in (("", 48), ("_petit", 32))]


def peindre(d):
    t = Icone(d[2])
    ICONES[d[1]](t)
    return t.rendre()


def main():
    ecrits = {}
    with Pool(4) as p:
        bornes = p.map(borne, range(len(BLASONS) + 1))
        for (rel, _, _), im in zip(dessins(), p.map(peindre, dessins())):
            ecrits[rel] = im
    f = Image.new("RGBA", (40 * len(bornes), 64), (0, 0, 0, 0))
    for i, im in enumerate(bornes):
        f.paste(im, (40 * i, 0))
    ecrits["sprites/guerre/borne.png"] = f
    for rel, im in ecrits.items():
        os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
        im.save(os.path.join(ASSETS, rel))
    chemin = os.path.join(F.PALETTES, "antiquite.json")
    with open(chemin, encoding="utf-8") as g:
        d = json.load(g)
    d["assets"] = sorted(set(d["assets"]) | set(ecrits))
    with open(chemin, "w", encoding="utf-8") as g:
        g.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(ecrits), "images")
    if len(sys.argv) > 1:
        o = Image.new("RGBA", (1340, 560), (107, 74, 34, 255))
        o.alpha_composite(f.resize((f.width * 3, f.height * 3), 0), (6, 6))
        x = 6
        for rel, im in ecrits.items():
            if rel.startswith("ui") and "petit" not in rel:
                o.alpha_composite(im.resize((144, 144), 0), (x, 220))
                o.alpha_composite(ecrits[rel.replace(".png", "_petit.png")].resize((96, 96), 0), (x, 400))
                x += 160
        o.save(sys.argv[1])


if __name__ == "__main__":
    main()
