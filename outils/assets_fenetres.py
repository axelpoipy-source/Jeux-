#!/usr/bin/env python3
"""Habillage des fenêtres de la préhistoire : panneau de cuir orné (9 tranches), frise de titre,
bouton cousu et infobulle. Pixels fins (2x), palette de l'âge, aucun noir sec : les bords sont en
bruns. Même famille que le sac (cordelette tressée, disques d'os) et que l'arbre (frise d'ocre).

Usage : python3 outils/assets_fenetres.py   (depuis la racine du projet)
Écrit assets/ui/fenetre_panneau.png (96x96 pixels fins, marges de 28 pixels fins), fenetre_frise.png
(motif de 16x12 pixels fins, répété), fenetre_bouton.png / fenetre_bouton_presse.png (9 tranches,
marges de 4 unités) et fenetre_bulle.png (infobulle, marges de 4 unités).
Quel âge utilise quoi : data/technologies/branches.json, « ages[].interface ».
Les bords se répètent sur 4 pixels fins (AXIS_STRETCH_MODE_TILE_FIT).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402
from assets_inventaire import _pendeloque, _tresse  # noqa: E402


def _fin(t):
    t.img.info["fine"] = True
    return t.img


def _disque(t, cx, cy):
    """Petit disque d'os poli, gravé d'un point d'ocre, cerclé de six perles alternées."""
    for k in range(6):
        a = k * math.tau / 6 + math.pi / 6
        t.ellipse(cx + 6.2 * math.cos(a), cy + 6.2 * math.sin(a), 1.6, 1.6, "roux_4" if k % 2 else "sable_2")
    t.ellipse(cx + .5, cy + .5, 4.6, 4.6, "terre_1")
    t.ellipse(cx, cy, 4.2, 4.2, "sable_3")
    t.ellipse(cx - .6, cy - .6, 3, 3, "ciel_4")
    t.ellipse(cx, cy, 1.2, 1.2, "roux_3")
    t.px(cx - 2, cy - 2, "ciel_4")


def panneau():
    """Panneau de fenêtre (96x96 pixels fins, marges de 28) : peau épaisse bordée d'une double
    cordelette tressée, bande de cuir cousue d'os, disques d'os gravés cerclés de perles aux coins
    (comme le sac), centre de cuir brun chaud au grain discret."""
    W = 96
    t = Toile(P, W, W)
    t.d.rounded_rectangle([0, 0, W - 1, W - 1], radius=12, fill=P["terre_1"])
    t.d.rounded_rectangle([1, 1, W - 2, W - 2], radius=11, fill=P["terre_2"])
    t.rect(12, 1, W - 13, 1, "terre_3")                   # arête éclairée en haut
    t.rect(12, W - 2, W - 13, W - 2, "roux_2")            # ombre en bas
    # double cordelette tressée
    for o in (3, 8):
        _tresse(t, 12, o, W - 13, 0, True)
        _tresse(t, 12, W - 4 - o, W - 13, 0, True)
        _tresse(t, o, 12, 0, W - 13, False)
        _tresse(t, W - 4 - o, 12, 0, W - 13, False)
    # bande de cuir cousue, puis liseré et creux du centre
    t.d.rounded_rectangle([13, 13, W - 14, W - 14], radius=6, fill=P["terre_1"])
    t.d.rounded_rectangle([14, 14, W - 15, W - 15], radius=5, fill=P["peau_3"])
    t.rect(16, 15, W - 17, 15, "peau_4")
    t.d.rounded_rectangle([22, 22, W - 23, W - 23], radius=3, fill=P["terre_1"])
    t.d.rounded_rectangle([23, 23, W - 24, W - 24], radius=2, fill=P["roux_1"])
    t.rect(24, 24, W - 25, W - 25, "peau_1")
    for k in range(16, W - 16, 4):
        for (x, y) in ((k, 18), (k, W - 19), (18, k), (W - 19, k)):
            t.px(x, y, "sable_3")
            t.px(x + (1 if y in (18, W - 19) else 0), y + (0 if y in (18, W - 19) else 1), "sable_1")
    # grain du cuir, périodique sur 16 (le centre se répète sans couture)
    for y in range(25, W - 25):
        for x in range(25, W - 25):
            if (x * 7 + y * 13) % 16 == 0 and (x // 4 + y // 4) % 3 == 0:
                t.px(x, y, "brun_2")
    for (cx, cy) in ((12, 12), (W - 13, 12), (12, W - 13), (W - 13, W - 13)):
        _pendeloque(t, cx, cy)
    return _fin(t)


def frise():
    """Frise de titre (16x12, répétée) : cordelette d'où pendent une dent, une perle d'ocre et une
    perle d'os, entre deux points de charbon."""
    t = Toile(P, 16, 12)
    for x in range(16):
        t.px(x, 1, "sable_2" if x % 4 in (0, 1) else "sable_1")
        t.px(x, 2, "terre_2")
    # dent
    t.rect(2, 3, 3, 5, "ciel_4")
    t.px(2, 6, "sable_3")
    # perle d'ocre
    t.ellipse(8, 5, 1.6, 1.6, "roux_4")
    t.px(7, 4, "roux_5")
    t.px(8, 3, "terre_2")
    # perle d'os allongée
    t.rect(13, 3, 14, 6, "sable_3")
    t.px(14, 6, "sable_2")
    return _fin(t)


def bouton(presse=False):
    """Bouton (9 tranches, 32x32 pixels fins, marges de 8) : pièce de cuir cousue, bord brun chaud,
    couture claire ; pressé : cuir enfoncé, plus sombre."""
    t = Toile(P, 32, 32)
    t.d.rounded_rectangle([0, 0, 31, 31], radius=4, fill=P["terre_1"])
    t.d.rounded_rectangle([1, 1, 30, 30], radius=3, fill=P["roux_2" if presse else "terre_3"])
    t.d.rounded_rectangle([2, 2 if not presse else 3, 29, 29], radius=2, fill=P["peau_1" if presse else "peau_2"])
    if not presse:
        t.rect(3, 2, 28, 2, "peau_3")
    t.rect(3, 28, 28, 29, "peau_1" if not presse else "brun_2")
    for k in range(4, 28, 4):
        for (x, y) in ((k, 4), (k, 27), (4, k), (27, k)):
            t.px(x, y, "sable_2" if not presse else "terre_4")
    return _fin(t)


def bulle():
    """Infobulle (9 tranches, 12x12 unités, marges de 4) : cuir sombre, liseré d'os."""
    t = Toile(P, 24, 24)
    t.d.rounded_rectangle([0, 0, 23, 23], radius=4, fill=P["terre_1"])
    t.d.rounded_rectangle([1, 1, 22, 22], radius=3, fill=P["sable_2"])
    t.d.rounded_rectangle([2, 2, 21, 21], radius=2, fill=P["brun_2"])
    return _fin(t)


def main():
    sauver(panneau(), "ui/fenetre_panneau.png")
    sauver(frise(), "ui/fenetre_frise.png")
    sauver(bouton(), "ui/fenetre_bouton.png")
    sauver(bouton(True), "ui/fenetre_bouton_presse.png")
    sauver(bulle(), "ui/fenetre_bulle.png")


if __name__ == "__main__":
    main()
