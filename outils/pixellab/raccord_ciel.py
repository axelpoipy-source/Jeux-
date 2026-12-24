#!/usr/bin/env python3
"""Raccorde le ciel d'un décor de la cinématique cousu de deux moitiés (critique du 24/12 : une ligne
verticale coupait le ciel de « Qui es-tu ? »). Les bandes de couleur n'étaient pas à la même hauteur de
part et d'autre : on les fait glisser l'une vers l'autre, un peu plus à chaque colonne en approchant de la
couture, puis les deux côtés se fondent en touches horizontales. Aucune couleur nouvelle, rien d'autre
que le ciel ne bouge.

Usage : python3 outils/pixellab/raccord_ciel.py <décor>   (une seule fois par décor, depuis la racine ;
integrer_cinematique.py le refait de lui-même)
"""
import sys

import numpy as np
from PIL import Image

# décor : colonne de la couture, bas du ciel, largeur du glissement à gauche et à droite, largeur du fondu
CIELS = {"monde": {"x": 576, "bas": 222, "gauche": 110, "droite": 110, "fondu": 44}}


def aligner(a, b):
    """Pour deux profils de couleur (haut en bas), les couples de hauteurs qui se correspondent."""
    n = len(a)
    e = np.sqrt(((a[:, None] - b[None]) ** 2).sum(2)) + 0.6 * np.abs(np.subtract.outer(np.arange(n), np.arange(n)))
    c = np.full((n + 1, n + 1), np.inf)
    c[0, 0] = 0
    for i in range(n):
        for j in range(n):
            c[i + 1, j + 1] = e[i, j] + min(c[i, j], c[i, j + 1] + 4, c[i + 1, j] + 4)
    i, j, couples = n, n, []
    while i and j:
        couples.append((i - 1, j - 1))
        k = int(np.argmin([c[i - 1, j - 1], c[i - 1, j] + 4, c[i, j - 1] + 4]))
        i, j = i - (k != 2), j - (k != 1)
    return np.array(couples[::-1], float)


def raccorder(im, x, bas, gauche, droite, fondu):
    src = np.asarray(im.convert("RGBA"))
    out = src.copy()
    ciel = src[:bas, :, :3].astype(float)
    couples = aligner(np.median(ciel[:, x - 14:x - 2], 1), np.median(ciel[:, x + 2:x + 14], 1))
    milieu = couples.mean(1)
    ys = np.arange(bas)
    lisse = np.ones(9) / 9
    ecarts = []
    for k in (0, 1):                               # d'où vient chaque hauteur, à la couture
        e = np.array([(couples[:, k] - milieu)[np.abs(milieu - y) < 1].mean() if (np.abs(milieu - y) < 1).any() else np.nan for y in ys])
        e = np.interp(ys, ys[~np.isnan(e)], e[~np.isnan(e)])
        e = np.convolve(np.pad(e, 4, mode="edge"), lisse, "valid")
        ecarts.append(e * np.clip((bas - 1 - ys) / 12, 0, 1))
    for k, largeur, cote in ((0, gauche, -1), (1, droite, 1)):
        for i in range(largeur):
            col = x - 1 - i if k == 0 else x + i
            t = 1 - i / largeur
            part = t * t * (3 - 2 * t)
            y = np.clip(np.round(ys + ecarts[k] * part), 0, bas - 1).astype(int)
            out[:bas, col] = src[y, col]
    # fondu : des touches horizontales prises de l'autre côté, de plus en plus rares en s'éloignant
    rng = np.random.default_rng(x)
    bruit = rng.random((bas, 2 * fondu + 12))
    bruit = np.stack([np.convolve(l, np.ones(5) / 5, "same") for l in bruit])
    bruit = bruit.argsort(None).argsort().reshape(bruit.shape) / bruit.size
    pose = out.copy()
    for i in range(fondu):
        part = 0.5 * (1 - (i + 0.5) / fondu)
        for col, miroir, b in ((x - 1 - i, x + i, fondu - 1 - i), (x + i, x - 1 - i, fondu + i)):
            prend = bruit[:, b + 6] < part
            prend[bas - 6:] = False
            out[:bas, col][prend] = pose[:bas, miroir][prend]
    return Image.fromarray(out)


if __name__ == "__main__":
    for nom in sys.argv[1:]:
        chemin = f"assets/cinematique/pl_{nom}.png"
        raccorder(Image.open(chemin), **CIELS[nom]).save(chemin)
