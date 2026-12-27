#!/usr/bin/env python3
"""Dessins des dangers de la cité (data/perils.json) : bouffée de fumée, et ruines tirées des vrais bâtiments : ce qui reste des
murs, noirci par le feu ou couvert de boue. Palette commune. Les signes et les icônes de
leur fenêtre : outils/assets_voisins.py.

Usage : python3 outils/assets_perils.py   (depuis la racine du projet)
"""
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import ASSETS, P, sauver  # noqa: E402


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
    os.makedirs(os.path.join(ASSETS, "sprites/perils"), exist_ok=True)
    fumee()
    for i, s in enumerate(("sprites/maison_torchis_pl.png", "sprites/antiquite/maison_briques.png",
                           "sprites/camp/four_potier_pl.png", "sprites/medieval/maison_colombages.png",
                           "sprites/industrie/maison_ouvriere.png", "sprites/industrie/atelier_machines.png", "sprites/industrie/filature.png", "sprites/industrie/acierie.png"), 1):
        ruine(s, "sprites/perils/ruine_brulee_%d.png" % i, 10 + i, ["nuit_1", "brun_1", "gris_1", "gris_2", "gris_3"], 10 if i == 3 else 26)
        ruine(s, "sprites/perils/ruine_boue_%d.png" % i, 20 + i, ["terre_1", "terre_2", "terre_3", "sable_1", "sable_2"], 9 if i == 3 else 22)
