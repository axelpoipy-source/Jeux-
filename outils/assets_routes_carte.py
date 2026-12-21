#!/usr/bin/env python3
"""Dalles des voies pavées du monde vivant (demande d'Axel du 21/12 : des routes se tracent entre les
villages et les villes, des marchands y passent). Une piste de terre reprend les bouts de sentier des
assises ; une fois la voie pavée connue, les routes sont faites de ces petits groupes de dalles posés
en chapelet (scripts/monde_vivant.gd, data/monde_vivant.json « routes.pavees »).

Chaque dessin : trois à cinq dalles irrégulières, joints sombres, un peu de terre entre elles, une
dalle parfois manquante ; aucune trame régulière. Pas d'orange (réservé au feu).
Usage : python3 outils/assets_routes_carte.py
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, nouvelle_fine, sauver  # noqa: E402
from affinage import ECHELLE  # noqa: E402

DOSSIER = "props/carte/routes"
VARIANTES = 4
W, H = 14, 10
TONS = ["gris_3", "gris_4", "pierre_2", "gris_5"]


def dalle(img, rng, x0, y0, w, h):
    ton = rng.choice(TONS)
    clair = "gris_5" if ton != "gris_5" else "gris_4"
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            coin = (x in (x0, x0 + w - 1)) and (y in (y0, y0 + h - 1))
            if coin and rng.random() < 0.8:
                continue
            if not (0 <= x < img.width and 0 <= y < img.height):
                continue
            bord = x in (x0, x0 + w - 1) or y in (y0, y0 + h - 1)
            if bord and y == y0 + h - 1:
                c = "gris_2"          # joint d'ombre sous la dalle
            elif bord and y == y0:
                c = clair             # arête éclairée
            elif rng.random() < 0.08:
                c = rng.choice(["gris_2", "terre_2"])
            else:
                c = ton
            img.putpixel((x, y), P[c])


def dessin(k):
    rng = random.Random(5100 + k * 37)
    img = nouvelle_fine(W, H)
    w, h = W * ECHELLE, H * ECHELLE
    # terre tassée entre les dalles
    for y in range(3, h - 2):
        for x in range(2, w - 2):
            if rng.random() < 0.18:
                img.putpixel((x, y), P[rng.choice(["terre_2", "terre_3", "terre_1"])])
    y = 2
    while y < h - 5:
        x = 1 + rng.randint(0, 3)
        hd = rng.randint(5, 7)
        while x < w - 6:
            wd = rng.randint(7, 11)
            if rng.random() > 0.12:
                dalle(img, rng, x, y, min(wd, w - 1 - x), min(hd, h - 1 - y))
            x += wd + 1
        y += hd + 1
    sauver(img, f"{DOSSIER}/pave_{k + 1}.png")


def main():
    for k in range(VARIANTES):
        dessin(k)
    print(f"{VARIANTES} dessins de dalles dans assets/{DOSSIER}")


if __name__ == "__main__":
    main()
