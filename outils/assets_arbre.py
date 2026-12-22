#!/usr/bin/env python3
"""Arbre des savoirs, habillage de la préhistoire : le médaillon d'os qui porte chaque savoir et les
motifs peints. Pixels fins (2x), palette de l'âge, aucun noir sec : les bords sont en bruns de la palette.
Le fond (paroi de grotte peinte) : outils/assets_arbre_grotte.py.
arbre_peau.png (l'ancien fond) ne sert plus que d'icône à une ancienne note de mise à jour.

Usage : python3 outils/assets_arbre.py   (depuis la racine du projet)
Écrit assets/ui/arbre_medaillon.png (anneau d'os, creux transparent au centre où le jeu peint la
couleur de la branche) et assets/ui/arbre_motif_*.png.
Quel âge utilise quel habillage : data/technologies/branches.json, « ages[].interface ».
"""
import math
import os

import numpy as np

from atelier_art import RACINE, Toile, decale, ellipse, hache, modele, poly, rgb, trait


def medaillon():
    """Médaillon d'un savoir : anneau d'os poli, encoches gravées et rehaussées d'ocre, quatre
    perles aux points cardinaux. Le creux central (rayon 8 unités) reste transparent."""
    n = 48                                       # 24 unités d'interface
    t = Toile(n, n, 1)
    c = n / 2 - .5
    y, x = np.mgrid[0:n, 0:n]
    r = np.hypot(x - c, y - c)
    anneau = (r <= 22.5) & (r > 15.5)
    t.a[(decale(anneau, 1, 2) | decale(anneau, 2, 2)) & ~anneau & (r > 15.5)] = rgb("terre_2")
    modele(t, anneau, ["sable_1", "terre_4", "sable_2", "sable_3", "ciel_4"], 7, .05)
    # liserés brun chaud (pas de noir) dehors et dedans
    t.peindre(anneau & (r > 21.6), "terre_1")
    t.peindre(anneau & (r <= 16.4), "terre_2")
    # encoches gravées tous les 30°, rehaussées d'ocre
    ang = np.arctan2(y - c, x - c)
    for k in range(12):
        a = k * math.tau / 12 + math.tau / 24
        enc = anneau & (np.abs(np.angle(np.exp(1j * (ang - a)))) < .07) & (r > 17.2) & (r < 21)
        t.peindre(enc, "roux_3")
    for k in range(4):
        a = k * math.tau / 4 - math.pi / 2
        px, py = c + 19 * math.cos(a), c + 19 * math.sin(a)
        t.peindre(ellipse(t, px + .5, py + .8, 2.6, 2.6), "terre_1")
        modele(t, ellipse(t, px, py, 2.2, 2.2), ["roux_2", "roux_3", "roux_4", "roux_5"], k, 0)
    return t


def main_negative():
    """Main négative, comme sur les parois ornées : l'ocre soufflé autour d'une main posée laisse
    sa forme en réserve. Ton très doux : le motif reste derrière l'arbre."""
    n = 96
    t = Toile(n, n, 1)
    main = ellipse(t, 48, 62, 15, 17)
    for (x0, y0, x1, y1) in ((36, 52, 26, 30), (43, 48, 40, 18), (50, 47, 52, 14), (57, 50, 62, 20), (62, 60, 78, 46)):
        main |= trait(t, [(x0, y0), (x1, y1)], 7)
    main |= trait(t, [(44, 76), (50, 94)], 22)
    y, x = np.mgrid[0:n, 0:n]
    r = np.hypot(x - 48, y - 52)
    h = hache(n, n, 5)
    souffle = (r < 44) & (h < np.clip(1.3 - r / 40, 0, 1) * .8) & ~main
    t.peindre(souffle, "sable_2")
    t.peindre(souffle & (h < .06), "terre_4")
    return t


def aurochs_peint():
    """Aurochs peint au trait d'ocre, comme sur les parois : silhouette, cornes, quelques taches."""
    w, h = 160, 96
    t = Toile(w, h, 1)
    corps = [(30, 40), (46, 28), (78, 30), (108, 26), (128, 34), (134, 46), (126, 60), (122, 84), (114, 84),
             (112, 62), (84, 64), (60, 62), (54, 86), (46, 86), (44, 62), (30, 58), (20, 50), (16, 44)]
    m = poly(t, corps)
    contour = m & ~(decale(m, 2, 0) & decale(m, -2, 0) & decale(m, 0, 2) & decale(m, 0, -2))
    hs = hache(h, w, 9)
    t.peindre(m & (hs < .18), "sable_2")
    t.peindre(contour & (hs > .1), "terre_4")
    for corne in ([(22, 40), (14, 26), (20, 16)], [(28, 38), (30, 22), (40, 14)]):
        t.peindre(trait(t, corne, 2), "terre_4")
    return t


def main():
    main_negative().image().save(os.path.join(RACINE, "assets/ui/arbre_motif_main.png"))
    aurochs_peint().image().save(os.path.join(RACINE, "assets/ui/arbre_motif_aurochs.png"))
    medaillon().image().save(os.path.join(RACINE, "assets/ui/arbre_medaillon.png"))


if __name__ == "__main__":
    main()
