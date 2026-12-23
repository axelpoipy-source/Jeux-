#!/usr/bin/env python3
"""Remet dans leur case les semelles qui débordent sur la case du dessous.

Dans une feuille de personnage, un pied qui descend plus bas que la case laisse un trait noir tout en
haut de la case suivante : à la course, un point noir sautait de gauche à droite au-dessus de la tête
(Axel, 23/12). Ce script remonte la rangée fautive de la hauteur du débord (la semelle est rendue au
pied) et nettoie la case d'en dessous. Il ôte aussi les grains sombres isolés (neige soulevée, dessinée
en noir par PixelLab) des rangées repos, marche, course et action.

À relancer après integrer_heros.py, integrer_tenues.py ou integrer_tribu.py, puis relancer
outils/outils_en_main.py (la main remonte avec la rangée). Sans effet sur une feuille déjà propre.
Vérifié par tests/test_vues.gd. Usage : python3 outils/pixellab/debords.py [feuille.png…]
"""
import glob
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

SPRITES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "sprites")
C = 80              # côté d'une image, en pixels fins
DEBORD_MAX = 6      # un débord est un bout de semelle, jamais plus haut
GRAIN = 4           # pixels d'un grain isolé, au plus
ALLURES = (0, 1, 2, 3)  # repos, marche, course, action


def debords(a):
    """{rangée qui déborde: (hauteur du débord, masque des pixels débordants dans la feuille)}"""
    plein = a[..., 3] > 0
    res = {}
    for r in range(1, a.shape[0] // C):
        masque = np.zeros(plein.shape, bool)
        haut = 0
        for c in range(a.shape[1] // C):
            cadre = (slice(r * C, r * C + C), slice(c * C, c * C + C))
            morceaux, _ = ndimage.label(plein[cadre], np.ones((3, 3)))
            dessus = np.convolve(plein[r * C - 1, cadre[1]], [1, 1, 1], "same") > 0
            for i in np.unique(morceaux[0][dessus]):
                m = morceaux == i
                h = int(np.nonzero(m)[0].max()) + 1
                if i == 0 or h > DEBORD_MAX:
                    continue
                masque[cadre] |= m
                haut = max(haut, h)
        if haut:
            res[r - 1] = (haut, masque)
    return res


def nettoyer(chemin):
    a = np.array(Image.open(chemin).convert("RGBA"))
    trouves = debords(a)
    propre = a.copy()
    for _, m in trouves.values():
        propre[m] = 0
    sortie = propre.copy()
    for r, (h, m) in trouves.items():
        if propre[r * C:r * C + h, :, 3].any():
            raise SystemExit(f"{chemin} : pas la place de remonter la rangée {r} de {h} px")
        suite = np.where(m[..., None], a, 0)[(r + 1) * C:(r + 1) * C + h]
        sortie[r * C:(r + 1) * C] = np.concatenate([propre[r * C + h:(r + 1) * C], suite])
    grains = 0
    for r in range(1, a.shape[0] // C):     # reste au bord haut d'une case, sans pied au-dessus : un éclat perdu
        for c in range(a.shape[1] // C):
            cadre = sortie[r * C:r * C + C, c * C:c * C + C]
            morceaux, _ = ndimage.label(cadre[..., 3] > 0, np.ones((3, 3)))
            for i in np.unique(morceaux[0][morceaux[0] > 0]):
                if (morceaux == i).sum() <= GRAIN:
                    cadre[morceaux == i] = 0
                    grains += 1
    for r in ALLURES:
        for c in range(a.shape[1] // C):
            cadre = sortie[r * C:r * C + C, c * C:c * C + C]
            morceaux, n = ndimage.label(cadre[..., 3] > 0, np.ones((3, 3)))
            for i in range(1, n + 1):
                if (morceaux == i).sum() <= GRAIN:
                    cadre[morceaux == i] = 0
                    grains += 1
    if trouves or grains:
        Image.fromarray(sortie).save(chemin)
        print(os.path.basename(chemin), {r: h for r, (h, _) in trouves.items()}, f"{grains} grains")


if __name__ == "__main__":
    for f in sys.argv[1:] or sorted(glob.glob(os.path.join(SPRITES, "heros_pl*.png")) + glob.glob(os.path.join(SPRITES, "tribu_pl*.png"))):
        nettoyer(f)
