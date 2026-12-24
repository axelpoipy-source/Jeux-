#!/usr/bin/env python3
"""Ce que fabriquent les ateliers de la cité (Axel, 24/12 : « chaque atelier produit ce qu'il montre ») :
étoffe teinte et lot d'outils, tirés des pièces déjà dessinées pour la peau de l'atelier (toile pliée,
hache et faucille), sans PixelLab.

Usage : python3 outils/assets_biens.py   puis   python3 outils/dessins_objets.py
"""
import json
import os

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PIECES = os.path.join(RACINE, "assets", "props", "atelier")
OMBRE = (133, 86, 63)
# du plus sombre au plus clair : garance fanée, dans les teintes de l'Antiquité
GARANCE = np.array([(58, 30, 34), (92, 42, 44), (128, 58, 54), (158, 80, 66), (184, 106, 84), (206, 138, 110)], np.float32)


def piece(nom):
    return np.asarray(Image.open(os.path.join(PIECES, nom + "_0.png")).convert("RGBA")).copy()


def sans_ombre(a):
    a = a.copy()
    a[(a[..., :3] == OMBRE).all(-1)] = 0
    return a


def tissu():
    """La toile pliée : seul le lin est teint, la cordelette garde sa couleur."""
    a = piece("voile")
    c = a[..., :3].astype(np.float32)
    clarte = c.mean(-1)
    ombre = (a[..., :3] == OMBRE).all(-1)
    lin = (a[..., 3] > 0) & ~ombre & (clarte > 118)
    rang = np.clip((clarte - 118) / 100 * len(GARANCE), 0, len(GARANCE) - 1).astype(int)
    # à la couleur permise la plus proche (tests/test_assets.gd)
    with open(os.path.join(RACINE, "data", "palettes", "prehistoire_pixellab.json"), encoding="utf-8") as f:
        permises = np.array([[int(h.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)] for h in json.load(f)["couleurs"].values()], np.float32)
    teintes = permises[((GARANCE[:, None] - permises[None]) ** 2).sum(-1).argmin(1)]
    a[lin, :3] = teintes[rang][lin].astype(np.uint8)
    return Image.fromarray(a)


def outillage():
    """La hache, et la faucille retournée couchée derrière elle."""
    fond = Image.new("RGBA", (160, 160))
    for nom, dx, dy, retourne in (("faucille", -16, 4, True), ("hache_polie", 8, 0, False)):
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
