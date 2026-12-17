#!/usr/bin/env python3
"""Sac à dos et inventaire : icône du sac, panneau de cuir ornementé, cases cousues, silhouettes
des emplacements d'outils (main, ceinture). Dessin direct en pixels fins (2x), palette de l'âge.

Usage : python3 outils/assets_inventaire.py   (depuis la racine du projet ; appelé aussi par
outils/generer_assets.py, partie interface).
Les textures à 9 tranches (panneau, cases) ont des bords à motif de période 4 pixels fins :
elles se répètent sans couture (AXIS_STRETCH_MODE_TILE_FIT).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def _fin(t):
    t.img.info["fine"] = True
    return t.img


def sac():
    """Sac à dos de peau : rabat cousu fermé par une cheville d'os, sangles, peau roulée dessus."""
    t = Toile(P, 24, 24)
    # bretelle visible derrière
    t.membre((5, 8), (4, 18), 1.2, 1.2, "terre_1")
    # corps du sac, bombé
    t.d.rounded_rectangle([4, 8, 19, 22], radius=4, fill=P["terre_2"])
    t.d.rounded_rectangle([5, 9, 17, 21], radius=3, fill=P["terre_3"])
    t.rect(6, 19, 17, 21, "terre_2")                       # ombre du bas
    t.rect(17, 10, 18, 20, "terre_2")                      # flanc dans l'ombre
    # peau roulée sur le dessus (fourrure rousse, deux bouts)
    t.d.rounded_rectangle([3, 4, 20, 8], radius=2, fill=P["roux_3"])
    t.rect(5, 5, 18, 5, "roux_4")
    for x in range(5, 19, 3):
        t.px(x, 7, "roux_2")
    t.ellipse(3.5, 6, 1.5, 2, "roux_2")
    t.ellipse(20, 6, 1.5, 2, "roux_2")
    t.px(20, 6, "roux_4")
    # lien qui tient la peau
    t.rect(11, 4, 12, 8, "terre_1")
    # rabat cousu
    t.d.rounded_rectangle([6, 9, 17, 15], radius=2, fill=P["terre_4"])
    t.rect(7, 14, 16, 15, "terre_3")
    for x in range(7, 17, 2):
        t.px(x, 10, "sable_2")                             # couture du rabat
    # cheville d'os qui ferme le rabat
    t.rect(10, 15, 13, 16, "ciel_4")
    t.px(9, 15, "ciel_3")
    t.px(14, 16, "ciel_3")
    # poche cousue
    t.d.rounded_rectangle([8, 17, 15, 21], radius=1, fill=P["terre_4"])
    t.px(9, 18, "sable_2")
    t.px(14, 18, "sable_2")
    t.contour()
    return _fin(t)


def _tresse(t, x0, y0, x1, y1, horizontal):
    """Cordelette tressée de 4 pixels, motif de période 4 (se répète sans couture)."""
    rangs = (("sable_2", (0, 1)), ("sable_3", (1, 2)), ("sable_2", (2, 3)), ("sable_1", (3, 0)))
    for i, (clair, phase) in enumerate(rangs):
        for k in range(x0 if horizontal else y0, (x1 if horizontal else y1) + 1):
            c = clair if k % 4 in phase else ("terre_2" if i < 3 else "terre_1")
            if horizontal:
                t.px(k, y0 + i, c)
            else:
                t.px(x0 + i, k, c)


def _pendeloque(t, cx, cy):
    """Ornement de coin : disque d'os gravé d'une spirale à l'ocre, cerclé de perles."""
    t.ellipse(cx, cy, 11, 11, "nuit_1")
    for k in range(10):
        a = k * math.tau / 10
        t.ellipse(cx + 9 * math.cos(a), cy + 9 * math.sin(a), 1.8, 1.8, "fruit_1" if k % 2 else "sable_2")
        t.px(cx + 9 * math.cos(a) - 1, cy + 9 * math.sin(a) - 1, "ciel_3" if k % 2 else "sable_3")
    t.ellipse(cx, cy, 6.6, 6.6, "nuit_1")
    t.ellipse(cx, cy, 5.8, 5.8, "ciel_3")
    t.ellipse(cx - 0.6, cy - 0.6, 5, 5, "ciel_4")
    # spirale gravée, peinte à l'ocre rouge
    for k in range(26):
        a = k * 0.55
        r = 0.4 + k * 0.17
        t.px(cx + r * math.cos(a), cy + r * math.sin(a), "fruit_1")
    t.px(cx - 3, cy - 3, "ciel_4")


def panneau():
    """Panneau du sac (texture à 9 tranches, 44x44 unités, marges de 14 unités) : peau épaisse,
    cordelette tressée tout autour, couture, disques d'os gravés cerclés de perles aux coins,
    centre de cuir brun chaud."""
    W = 88
    t = Toile(P, W, W)
    t.d.rounded_rectangle([0, 0, W - 1, W - 1], radius=11, fill=P["nuit_1"])
    t.d.rounded_rectangle([1, 1, W - 2, W - 2], radius=10, fill=P["terre_2"])
    t.d.rounded_rectangle([3, 3, W - 4, W - 4], radius=9, fill=P["terre_1"])
    t.rect(11, 2, W - 12, 2, "terre_3")                    # arête éclairée en haut
    t.rect(11, W - 3, W - 12, W - 3, "roux_2")             # ombre en bas
    # cordelette tressée sur le rebord
    _tresse(t, 12, 5, W - 13, 0, True)
    _tresse(t, 12, W - 9, W - 13, 0, True)
    _tresse(t, 5, 12, 0, W - 13, False)
    _tresse(t, W - 9, 12, 0, W - 13, False)
    # cadre intérieur : liseré sombre, bande de cuir cousue, creux
    t.d.rounded_rectangle([11, 11, W - 12, W - 12], radius=5, fill=P["nuit_1"])
    t.d.rounded_rectangle([12, 12, W - 13, W - 13], radius=4, fill=P["terre_2"])
    t.d.rounded_rectangle([15, 15, W - 16, W - 16], radius=3, fill=P["roux_1"])
    t.d.rounded_rectangle([16, 16, W - 17, W - 17], radius=2, fill=P["brun_2"])
    for k in range(16, W - 16, 4):
        for (x, y) in ((k, 13), (k, W - 14), (13, k), (W - 14, k)):
            t.px(x, y, "sable_2")
    # grain du cuir, périodique sur 16 (le centre se répète)
    for y in range(17, W - 17):
        for x in range(17, W - 17):
            h = (x * 7 + y * 13) % 16
            if h == 0:
                t.px(x, y, "roux_2")
            elif h == 9 and (x + y) % 3 == 0:
                t.px(x, y, "brun_1")
    for (cx, cy) in ((11, 11), (W - 12, 11), (11, W - 12), (W - 12, W - 12)):
        _pendeloque(t, cx, cy)
    return _fin(t)


def frise():
    """Frise sous l'en-tête (motif de 16x12 pixels, répété) : cordelette d'où pendent une dent,
    une perle d'ocre, une perle d'os."""
    t = Toile(P, 16, 12)
    t.rect(0, 1, 15, 1, "sable_2")
    t.rect(0, 2, 15, 2, "terre_1")
    # dent percée
    t.poly([(2, 3), (5, 3), (3.5, 9)], "ciel_4")
    t.px(3, 4, "ciel_3")
    t.px(4, 7, "ciel_3")
    # perle d'ocre
    t.ellipse(8.5, 5, 2, 2, "fruit_1")
    t.px(8, 4, "ciel_3")
    # perle d'os allongée
    t.d.rounded_rectangle([12, 3, 14, 7], radius=1, fill=P["sable_3"])
    t.px(13, 6, "sable_2")
    return _fin(t)


def cordon():
    """Cordon vertical (motif 8x4, répété) entre l'équipement et le sac."""
    t = Toile(P, 8, 4)
    _tresse(t, 2, 0, 0, 3, False)
    t.rect(1, 0, 1, 3, "nuit_1")
    t.rect(6, 0, 6, 3, "nuit_1")
    return _fin(t)


def case(choisie=False):
    """Case d'inventaire (9 tranches, 12x12 unités, marges de 4) : creux de cuir sombre cousu.
    Choisie : liseré clair d'outil équipé."""
    t = Toile(P, 24, 24)
    bord = "sable_3" if choisie else "nuit_1"
    t.d.rounded_rectangle([0, 0, 23, 23], radius=4, fill=P[bord])
    t.d.rounded_rectangle([1, 1, 22, 22], radius=3, fill=P["terre_2" if not choisie else "sable_2"])
    t.d.rounded_rectangle([2, 2, 21, 21], radius=2, fill=P["nuit_1"])
    t.rect(3, 3, 21, 21, "roux_1")
    t.rect(3, 3, 20, 3, "brun_1")                          # ombre du creux en haut
    t.rect(3, 3, 3, 20, "brun_1")
    for k in range(4, 21, 4):
        for (x, y) in ((k, 1), (k, 22), (1, k), (22, k)):
            t.px(x, y, "terre_3" if not choisie else "ciel_4")
    return _fin(t)


def main_vide():
    """Silhouette d'une main ouverte, en creux, dans la case de l'outil en main."""
    t = Toile(P, 20, 20)
    c = "terre_1"
    t.d.rounded_rectangle([6, 9, 14, 17], radius=2, fill=P[c])
    for k, h in enumerate((4, 2, 3, 5)):
        t.rect(6 + k * 2, h, 7 + k * 2 - (1 if k == 3 else 0), 10, c)
    t.membre((5, 13), (2, 9), 1.2, 1, c)
    return _fin(t)


def ceinture_vide():
    """Silhouette d'une ceinture à boucle d'os, en creux, dans la case de la ceinture."""
    t = Toile(P, 20, 20)
    c = "terre_1"
    t.rect(1, 8, 18, 11, c)
    t.d.rounded_rectangle([7, 6, 12, 13], radius=1, fill=P[c])
    t.rect(9, 8, 10, 11, "roux_1")
    t.membre((13, 12), (15, 17), 1, 1, c)                  # lanière qui pend
    return _fin(t)


def fermer():
    """Deux baguettes croisées liées : refermer le sac."""
    t = Toile(P, 20, 20)
    t.membre((4, 4), (16, 16), 1.3, 1.3, "terre_4")
    t.membre((16, 4), (4, 16), 1.3, 1.3, "terre_3")
    t.ellipse(10, 10, 2.2, 2.2, "sable_2")
    t.contour()
    return _fin(t)


def main():
    sauver(sac(), "ui/icone_sac.png")
    sauver(panneau(), "ui/sac_panneau.png")
    sauver(frise(), "ui/sac_frise.png")
    sauver(cordon(), "ui/sac_cordon.png")
    sauver(case(), "ui/sac_case.png")
    sauver(case(True), "ui/sac_case_choisie.png")
    sauver(main_vide(), "ui/emplacement_main.png")
    sauver(ceinture_vide(), "ui/emplacement_ceinture.png")
    sauver(fermer(), "ui/icone_fermer.png")


if __name__ == "__main__":
    main()
