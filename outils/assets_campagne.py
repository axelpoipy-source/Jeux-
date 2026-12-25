#!/usr/bin/env python3
"""Mener une campagne (Axel, 25/12) : éclaireurs, marches, siège, trêve (assets/ui/campagne/, 48 pixels pour 24
unités et « _petit » pour 16). Mêmes pièces que outils/assets_bataille.py.

Usage : python3 outils/assets_campagne.py [planche.png]
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import assets_bataille as B
from assets_voisins import amphore, ecu, lance
from icones_fines import PALETTES, Icone, chaume, fibres, grains, toile


def eclaireurs(t):
    """Un œil ouvert sous une touffe d'herbe : on regarde sans être vu."""
    a = np.linspace(0, np.pi, 20)
    haut = [(24 - 21 * np.cos(x), 25 - 14 * np.sin(x)) for x in a]
    bas = [(24 + 21 * np.cos(x), 25 + 11 * np.sin(x)) for x in a]
    t.poser(t.poly(haut + bas), "lin", 7, .1)
    t.poser(t.disque(24, 24, 9.4), "guede", 5, .06)
    t.poser(t.disque(24, 24, 4.4), "nuit", 2, creux=True, trait=.3)
    t.aplat(t.disque(20.6, 20.6, 1.9), "ciel_4")
    t.poser(t.tige(*[(x, y - 1.4) for x, y in haut], r=1.7), "bois", 1.6)
    for x, d in ((6, -3), (12, -1), (18, 2), (30, -2), (36, 1), (42, 3)):
        t.poser(t.tige((x, 47), (x + d, 33 + abs(d)), r=1.7, r1=.5), "vert", 1.4, .06, trait=.4)


def jour(t):
    for i in range(12):
        c, s = np.cos(i * np.pi / 6), np.sin(i * np.pi / 6)
        t.poser(t.tige((24 + 15 * c, 24 + 15 * s), (24 + (22 if i % 2 else 19.4) * c, 24 + (22 if i % 2 else 19.4) * s), r=1.6, r1=.7), "bronze", 1.4, .16, trait=.5)
    t.poser(t.disque(24, 24, 12.4), "bronze", 10, .16)


def nuit(t):
    plein = t.disque(22, 24, 18.4)
    t.poser(plein & ~t.disque(31, 18.6, 15.6), "lin", 8, .1, matiere=grains)
    for x, y, r in ((35, 12, 3.6), (41, 25, 2.6), (30, 24, 2.2)):
        t.poser(t.poly([(x + (r if k % 2 == 0 else r * .36) * np.sin(k * np.pi / 4), y - (r if k % 2 == 0 else r * .36) * np.cos(k * np.pi / 4)) for k in range(8)]), "bronze", 1.2, .2, trait=.4)


def _sandale(t, x, y, k=1.0):
    t.poser(t.poly([(x - 9 * k, y + 1), (x - 8 * k, y + 6 * k), (x + 12 * k, y + 6 * k), (x + 13 * k, y + 1), (x + 5 * k, y - 1), (x - 2 * k, y - 1)]), "peau", 3, .02)
    t.poser(t.poly([(x - 8 * k, y - 11 * k), (x - 1 * k, y - 11 * k), (x, y - 2), (x + 8 * k, y), (x + 11 * k, y + 3 * k), (x - 8 * k, y + 3 * k)]), "cuir" if "cuir" in B.P else "bois", 4, .05)
    for i in range(3):
        t.aplat(t.tige((x - 8 * k, y - 8 * k + i * 4), (x + (0 + i * 3) * k, y - 8 * k + i * 4.4), r=.6), "lin_4")


def forcee(t):
    for y, a in ((12, 3), (22, 1), (32, 5)):
        t.poser(t.tige((a, y), (a + 11, y), r=1.3, r1=.7), "sable", 1.2)
    _sandale(t, 31, 17, .95)
    _sandale(t, 25, 38, 1.1)


def assaut(t):
    """L'échelle contre le rempart."""
    for x in (27, 34.5, 42):
        t.poser(t.poly([(x - 3.6, 46), (x - 3.6, 15), (x, 7), (x + 3.6, 15), (x + 3.6, 46)]), "bois", 3.4, -.04, matiere=fibres(90))
    t.poser(t.rect(23, 24, 46, 28), "bois_clair", 1.8, matiere=fibres(0))
    for d in (0, 9):
        t.poser(t.tige((3 + d, 46), (22 + d, 4), r=1.5), "bois_clair", 1.5, .12, matiere=fibres(65))
    for i in range(6):
        x, y = 5.6 + i * 3.1, 40.4 - i * 6.8
        t.poser(t.tige((x, y), (x + 9, y), r=1.1), "bois_clair", 1.1, .16)


def siege(t):
    """Une tente de toile et ses gardes de feu éteint : on s'installe."""
    t.poser(t.disque(24, 41, 22, 5.4), "vert", 4, 0, matiere=grains)
    t.poser(t.poly([(24, 8), (45, 41), (3, 41)]), "lin", 7, .02, matiere=toile)
    t.poser(t.poly([(24, 8), (31, 41), (17, 41)]), "lin", 3, -.22, creux=True, trait=.5)
    t.poser(t.poly([(24, 8), (17, 41), (10, 41)]), "garance", 3, .02, matiere=toile)
    t.poser(t.poly([(24, 8), (31, 41), (38, 41)]), "garance", 3, .02, matiere=toile)
    t.poser(t.tige((24, 12), (24, 2), r=1.2), "bois", 1.2)
    t.poser(t.poly([(24, 1.6), (34, 4.2), (24, 7)]), "garance", 2, .1)


def sommer(t):
    """La trompette du héraut et son fanion."""
    t.poser(t.tige((5, 40), (36, 15), r=2.0, r1=2.8), "bronze", 2.4, .08)
    t.poser(t.poly([(32, 13), (42, 2), (47, 9), (38, 20)]), "bronze", 3.4, .12)
    t.poser(t.disque(44.4, 5.6, 5.4, 2.2, 52), "nuit", 1.4, creux=True, trait=.4)
    t.poser(t.poly([(12, 35), (28, 22), (33, 38), (26, 37), (23, 44), (17, 41)]), "garance", 4, .02, matiere=toile)
    t.poser(t.disque(23, 32, 3.4), "bronze", 2.4, .08)


def lever(t):
    """Le paquetage sur l'épaule : on rentre."""
    t.poser(t.tige((3, 44), (44, 8), r=1.7), "bois", 1.6, .06, matiere=fibres(40))
    t.poser(t.disque(32, 27, 12.4, 11), "lin", 8, .02, matiere=toile)
    t.poser(t.poly([(28, 18), (36, 11), (41, 17), (36, 20)]), "lin", 3, .1)
    t.poser(t.tige((27, 17), (33, 20), (40, 18), r=1.3), "garance", 1.3)
    B.fleche(t, [(22, 44), (5, 44), (4, 27)], 6, 2.2, "sable", 7.5)


def treve(t):
    """Une lance baissée où l'on a noué un rameau."""
    lance(t, (4, 10), (45, 30))
    t.poser(t.tige((8, 45), (24, 33), (42, 14), r=1.2), "bois", 1.2)
    for i, (x, y) in enumerate(((13, 41), (19, 37), (25, 32), (31, 26), (37, 20), (42, 13))):
        for s in (-1, 1):
            t.poser(t.disque(x + s * 3.6, y + s * 3.4, 4.8, 2.1, -45 + s * 34), "vert", 1.8, .12, trait=.4)


def allies(t):
    lance(t, (8, 46), (15, 2))
    lance(t, (40, 46), (33, 2))
    ecu(t, 16, 30, 11.4, "vert")
    ecu(t, 32, 30, 11.4, "garance")


def sac(t):
    """Un sac de grain et une cruche : ce que l'armée emporte."""
    amphore(t, 37, 14, 30, "argile", "lin_3")
    t.poser(t.poly([(5, 44), (3, 30), (8, 19), (14, 15), (24, 15), (30, 20), (33, 31), (31, 44)]), "lin", 9, -.02, matiere=toile)
    t.poser(t.poly([(12, 15), (9, 6), (18, 9), (28, 5), (25, 15)]), "lin", 3, .06, matiere=toile)
    t.poser(t.tige((11, 15), (18, 17), (26, 15), r=1.4), "bois", 1.3)
    t.poser(t.disque(18, 31, 6.4, 7), "grain", 4, .06, matiere=chaume)


def faim(t):
    """Une jarre vide, couchée, et quelques grains."""
    t.poser(t.disque(24, 41, 21, 4.6), "terre" if "terre" in B.P else "bois", 3)
    t.poser(t.poly([(7, 26), (12, 16), (24, 12), (34, 16), (39, 21), (39, 34), (34, 38), (24, 41), (12, 37)]), "argile", 9, .02)
    t.poser(t.disque(40, 27.6, 4.6, 8.4), "argile", 2, .1)
    t.poser(t.disque(41, 27.6, 3, 6.4), "nuit", 2, creux=True, trait=.4)
    for x, y in ((44, 42), (39, 44), (33, 45)):
        t.poser(t.disque(x, y, 1.9, 1.2, 20), "grain", 1, .1, trait=.4)


ICONES = {f.__name__: f for f in (eclaireurs, jour, nuit, forcee, assaut, siege, sommer, lever, treve, allies, sac, faim)}


def main():
    os.makedirs(os.path.join(B.ASSETS, "ui/campagne"), exist_ok=True)
    faits = []
    for nom, f in ICONES.items():
        for cote in (48, 32):
            t = Icone(cote)
            f(t)
            faits.append(("ui/campagne/%s%s.png" % (nom, "_petit" if cote == 32 else ""), t.rendre()))
    for rel, im in faits:
        im.save(os.path.join(B.ASSETS, rel))
    chemin = os.path.join(PALETTES, "antiquite.json")
    with open(chemin, encoding="utf-8") as f:
        d = json.load(f)
    d["assets"] = sorted(set(d["assets"]) | {rel for rel, _ in faits})
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    if len(sys.argv) > 1:
        o = Image.new("RGB", (1240, 320), (190, 160, 120))
        for i, (rel, im) in enumerate([x for x in faits if "_petit" not in x[0]]):
            im = im.resize((144, 144), 0)
            o.paste(im, (4 + i % 8 * 152, 4 + i // 8 * 156), im)
        o.save(sys.argv[1])
    print(len(faits), "images")


if __name__ == "__main__":
    main()
