#!/usr/bin/env python3
"""Dessins des dangers de la cité (data/perils.json) : signes de la crue, de l'incendie, de la maladie et
de l'hiver dur (32x32 px fins), bouffée de fumée, et ruines tirées des vrais bâtiments : ce qui reste des
murs, noirci par le feu ou couvert de boue. Palette commune ; l'orange vif seulement dans le feu.

Usage : python3 outils/assets_perils.py   (depuis la racine du projet)
"""
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from assets_mises_a_jour import icone  # noqa: E402
from generer_assets import ASSETS, P, sauver  # noqa: E402


def maison(t, x, y, mur="sable_2", toit="ocre_rouge_2"):
    t.rect(x + 2, y + 7, x + 13, y + 16, mur)
    t.rect(x + 10, y + 7, x + 13, y + 16, "sable_1")
    t.rect(x + 6, y + 11, x + 8, y + 16, "terre_1")
    t.poly([(x, y + 7), (x + 7, y), (x + 15, y + 7)], toit)
    t.ligne((x + 1, y + 6), (x + 7, y), "ocre_rouge_4")


def crue(t):
    maison(t, 8, 4)
    for y, c in ((19, "eau_2"), (20, "eau_1")):
        t.rect(2, y, 29, 28, c)
    for x in range(2, 30):                                  # la crête des vagues
        h = [0, 1, 2, 2, 1, 0, -1, -1][x % 8]
        t.ligne((x, 19 - h), (x, 22), "eau_2")
        t.px(x, 18 - h, "ciel_4")
    for x, y in ((5, 25), (13, 24), (21, 26), (9, 27), (25, 24)):
        t.ligne((x, y), (x + 3, y), "eau_2")


def incendie(t):
    maison(t, 8, 12, "terre_3", "terre_2")
    for pts, c in (([(5, 18), (4, 11), (8, 13), (11, 3), (15, 9), (19, 2), (22, 11), (27, 9), (27, 18), (22, 21), (10, 21)], "feu_3"),
                   ([(8, 18), (8, 14), (11, 14), (12, 8), (16, 13), (19, 7), (21, 14), (24, 13), (24, 18), (16, 20)], "feu_1"),
                   ([(12, 18), (13, 14), (16, 16), (19, 12), (21, 18), (16, 19)], "feu_2")):
        t.poly(pts, c)
    t.rect(10, 22, 21, 28, "terre_2")
    t.rect(14, 23, 17, 28, "feu_1")
    t.rect(15, 25, 16, 28, "feu_2")


def maladie(t):
    """Un malade au lit, un linge sur le front."""
    t.rect(3, 22, 28, 25, "terre_2")                       # le lit
    t.rect(4, 26, 6, 29, "terre_1")
    t.rect(25, 26, 27, 29, "terre_1")
    t.rect(3, 12, 5, 25, "terre_3")
    t.ellipse(10, 18, 5, 4.5, "sable_3")                   # l'oreiller
    t.ellipse(11, 16, 4.6, 4.6, "peau_4")
    t.rect(7, 12, 15, 14, "ciel_4")                          # le linge
    t.rect(7, 14, 15, 14, "ciel_3")
    t.px(10, 17, "nuit_1")
    t.px(13, 17, "nuit_1")
    t.ligne((10, 19), (12, 19), "ocre_rouge_2")
    t.px(9, 18, "fruit_2")
    t.px(14, 18, "fruit_2")
    t.poly([(13, 21), (17, 17), (26, 18), (28, 22), (28, 24), (13, 24)], "vegetation_3")
    t.poly([(13, 21), (17, 17), (26, 18), (27, 19), (17, 19)], "vegetation_4")
    for x, y in ((18, 9), (22, 6), (25, 11)):                # la fièvre
        t.ligne((x, y), (x + 1, y - 2), "fruit_2")
        t.ligne((x + 1, y - 2), (x, y - 4), "fruit_2")


def hiver(t):
    maison(t, 8, 10, "sable_1", "lointain_2")
    t.poly([(7, 17), (15, 9), (24, 17), (21, 17), (15, 12), (10, 17)], "ciel_4")
    t.rect(3, 26, 28, 29, "ciel_4")
    t.rect(3, 29, 28, 29, "ciel_3")
    for x, y in ((4, 5), (12, 3), (21, 5), (27, 11), (4, 15), (27, 21)):
        t.ligne((x - 1, y), (x + 1, y), "ciel_4")
        t.ligne((x, y - 1), (x, y + 1), "ciel_4")


def fumee():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    r = random.Random(4)
    for y in range(16):
        for x in range(16):
            d = min(((x - a) ** 2 + (y - b) ** 2) ** 0.5 / c for a, b, c in ((5, 9, 4.5), (10, 6, 5), (11, 11, 3.6)))
            if d + r.uniform(-0.1, 0.1) < 1:
                img.putpixel((x, y), P["gris_4" if d < 0.55 and y < 8 else "gris_3"])
    img.info["fine"] = True
    sauver(img, "sprites/perils/fumee.png")


def ruine(source, sortie, graine, tons, gravats):
    """Le bas des murs, au bord déchiqueté, dans les tons donnés (du sombre au clair), et des gravats."""
    src = Image.open(os.path.join(ASSETS, source)).convert("RGBA")
    w, h = src.size
    r = random.Random(graine)
    haut = [0.0] * w
    v = 0.3
    for x in range(w):                                       # ligne de cassure : des pans plus hauts que d'autres
        if x % 5 == 0:
            v = max(0.14, min(0.5, v + r.uniform(-0.1, 0.1)))
        if x % 23 < 4:                                       # un poteau resté debout
            haut[x] = v + 0.16
        else:
            haut[x] = v
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(h):
        for x in range(w):
            c = src.getpixel((x, y))
            if c[3] < 128 or (h - y) / h > haut[x]:
                continue
            lum = (0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]) / 255.0
            bord = (h - y - 2) / h > haut[x]
            n = min(len(tons) - 1, int(lum * len(tons) * 1.25))
            img.putpixel((x, y), P[tons[0] if bord else tons[n]])
    pied = src.getbbox()
    for _ in range(gravats):                                 # tombés au pied et entre les murs
        x = r.randint(pied[0] + 6, pied[2] - 10)
        y = h - 2 - int(abs(r.gauss(0, 0.09)) * h)
        a, b = r.choice([(4, 2), (6, 2), (3, 3), (9, 1)])
        for j in range(b + 1):
            for i in range(a):
                if 0 <= x + i < w and 0 <= y + j < h:
                    img.putpixel((x + i, y + j), P[tons[0] if j == b else tons[-1 if j == 0 else -2]])
    img.info["fine"] = True
    sauver(img, sortie)


if __name__ == "__main__":
    os.makedirs(os.path.join(ASSETS, "ui/perils"), exist_ok=True)
    os.makedirs(os.path.join(ASSETS, "sprites/perils"), exist_ok=True)
    for nom, f in (("crue", crue), ("incendie", incendie), ("maladie", maladie), ("hiver", hiver)):
        icone("ui/perils/%s.png" % nom, f, 32)
    fumee()
    for i, s in enumerate(("sprites/maison_torchis_pl.png", "sprites/antiquite/maison_briques.png",
                           "sprites/camp/four_potier_pl.png"), 1):
        ruine(s, "sprites/perils/ruine_brulee_%d.png" % i, 10 + i, ["nuit_1", "brun_1", "gris_1", "gris_2", "gris_3"], 26 if i < 3 else 10)
        ruine(s, "sprites/perils/ruine_boue_%d.png" % i, 20 + i, ["terre_1", "terre_2", "terre_3", "sable_1", "sable_2"], 22 if i < 3 else 9)
