#!/usr/bin/env python3
"""Ce que fabriquent les ateliers de la cité (Axel, 24/12 : « chaque atelier produit ce qu'il montre ») :
deux rouleaux d'étoffe teinte, et un lot d'outils tiré des pièces de l'atelier (hache et faucille), sans PixelLab.

Usage : python3 outils/assets_biens.py   puis   python3 outils/dessins_objets.py
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PIECES = os.path.join(RACINE, "assets", "props", "atelier")
OMBRE = (133, 86, 63)
OMBRE_HACHE = (122, 75, 47)
# pastel, lin écru, garance ; du plus sombre au plus clair
PASTEL = [(34, 48, 70), (48, 72, 98), (68, 98, 124), (92, 124, 146), (124, 152, 166)]
LIN = [(107, 67, 38), (141, 107, 68), (190, 162, 122), (216, 194, 154), (236, 220, 186)]
GARANCE = [(74, 28, 32), (112, 42, 42), (148, 58, 50), (180, 82, 64), (206, 116, 90)]


def piece(nom):
    return np.asarray(Image.open(os.path.join(PIECES, nom + "_0.png")).convert("RGBA")).copy()


def sans_ombre(a):
    """Efface l'ombre portée en partant du vide : la même teinte à l'intérieur du dessin reste."""
    a = a.copy()
    vide = a[..., 3] == 0
    lab, _ = nd.label(vide | (a[..., :3] == OMBRE).all(-1) | (a[..., :3] == OMBRE_HACHE).all(-1))
    a[np.isin(lab, np.unique(lab[vide]))] = 0
    return a


def permises(teintes):
    """À la couleur permise la plus proche (tests/test_assets.gd)."""
    with open(os.path.join(RACINE, "data", "palettes", "prehistoire_pixellab.json"), encoding="utf-8") as f:
        p = np.array([[int(h.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)] for h in json.load(f)["couleurs"].values()], np.float32)
    t = np.array(teintes, np.float32)
    return [tuple(int(v) for v in c) for c in p[((t[:, None] - p[None]) ** 2).sum(-1).argmin(1)]]


def tissu():
    """Un rouleau d'étoffe garance et un autre, pastel, derrière ; le premier se déroule devant, avec ses franges."""
    im = Image.new("RGBA", (160, 160))
    d = ImageDraw.Draw(im)
    trait = permises([(40, 28, 26)])[0] + (255,)
    lin = [c + (255,) for c in permises(LIN)]

    def rouleau(x0, x1, cy, r, rampe):
        """Couché en travers, le bout à droite avec sa spirale."""
        t = [c + (255,) for c in permises(rampe)]
        e = round(r * 0.55)
        d.ellipse([x0 - e, cy - r, x0 + e, cy + r], fill=t[2], outline=trait)
        for y in range(-r, r + 1):
            clair = 4 if -r * 0.72 < y < -r * 0.42 else 3 if y < -r * 0.05 else 2 if y < r * 0.55 else 1
            b = round(e * (1 - (y / r) ** 2) ** 0.5)
            d.line([(x0 - b, cy + y), (x1, cy + y)], fill=t[clair])
            d.point([(x0 - b, cy + y)], fill=trait)
            for k, c in ((8, 3), (11, 2), (12, 2)):          # la lisière claire, qui suit la rondeur
                d.point([(x0 - b + k, cy + y)], fill=lin[c if y < r * 0.4 else c - 1])
        d.line([(x0, cy - r), (x1, cy - r)], fill=trait)
        d.line([(x0, cy + r), (x1, cy + r)], fill=trait)
        d.ellipse([x1 - e, cy - r, x1 + e, cy + r], fill=t[3], outline=trait)
        d.ellipse([x1 - e + 3, cy - r + 4, x1 + e - 3, cy + r - 4], outline=t[1])
        d.ellipse([x1 - e + 5, cy - r + 8, x1 + e - 5, cy + r - 8], outline=t[1], fill=t[0])
        return t

    rouleau(58, 104, 66, 14, PASTEL)
    t = rouleau(48, 98, 88, 16, GARANCE)
    # le pan déroulé, qui tombe du rouleau et s'étale vers nous
    haut, bas, fuite = 86, 116, 10
    for y in range(haut, bas):
        dx = round(fuite * (y - haut) / (bas - haut))
        clair = 3 if y < haut + 4 else 2 if y < haut + 18 else 3 if y < bas - 5 else 4
        d.line([(46 - dx, y), (90 - dx, y)], fill=t[clair])
        d.point([(46 - dx, y), (90 - dx, y)], fill=trait)
        for k, c in ((5, 3), (8, 2), (9, 2), (35, 2), (36, 2), (39, 3)):
            d.point([(46 - dx + k, y)], fill=lin[c])
    for x in range(46 - fuite, 91 - fuite, 4):               # les franges
        d.line([(x, bas), (x, bas + 4)], fill=lin[3])
        d.line([(x + 1, bas), (x + 1, bas + 4)], fill=lin[1])
    a = np.asarray(im)
    ombre = np.zeros_like(a)
    ombre[a[..., 3] > 0] = OMBRE + (255,)
    fond = Image.fromarray(np.roll(ombre, (4, 4), (0, 1)))
    fond.alpha_composite(im)
    return fond


def outillage():
    """La hache, et la faucille retournée couchée derrière elle."""
    fond = Image.new("RGBA", (160, 160))
    for nom, dx, dy, retourne in (("faucille", -20, -10, True), ("hache_polie", 12, 8, False)):
        a = sans_ombre(piece(nom))
        im = Image.fromarray(a[:, ::-1] if retourne else a)
        plat = np.asarray(im)[..., 3] > 0
        ombre = np.zeros((160, 160, 4), np.uint8)
        ombre[plat] = OMBRE + (255,)
        fond.alpha_composite(Image.fromarray(np.roll(ombre, (dy + 4, dx + 4), (0, 1))))
        fond.alpha_composite(Image.fromarray(np.roll(np.asarray(im), (dy, dx), (0, 1))))
    return fond


def main():
    for nom, im in (("tissu", tissu()), ("outillage", outillage())):
        im.save(os.path.join(PIECES, nom + "_0.png"))
        im.transpose(Image.FLIP_LEFT_RIGHT).save(os.path.join(PIECES, nom + "_1.png"))


if __name__ == "__main__":
    main()
