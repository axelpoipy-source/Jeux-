#!/usr/bin/env python3
"""Arbre des savoirs, habillage de la préhistoire : la peau blanchie où les savoirs sont peints,
et le médaillon d'os qui porte chaque savoir. Pixels fins (2x), palette de l'âge, aucun noir sec :
les bords sont en bruns de la palette.

Usage : python3 outils/assets_arbre.py   (depuis la racine du projet)
Écrit assets/ui/arbre_peau.png (9 tranches : coins de 40 pixels fins, bords et centre répétables
sur 16 pixels) et assets/ui/arbre_medaillon.png (anneau d'os, creux transparent au centre où le
jeu peint la couleur de la branche).
Quel âge utilise quel habillage : data/technologies/branches.json, « ages[].interface ».
"""
import math
import os

import numpy as np

from atelier_art import RACINE, Toile, decale, ellipse, erosions, hache, modele, poly, rgb, trait

PEAU = 256          # texture à 9 tranches de la peau : coins de 40 pixels fins (20 unités)
MARGE = 40
PAS = 16            # période des motifs du bord et du grain du centre (raccord sans couture)


def peau():
    """Peau de daim blanchie, tendue par des lacets passés dans des œillets réguliers, ornée d'une
    frise peinte (points d'ocre entre deux traits de charbon) et, aux coins, d'un disque d'os
    gravé d'une spirale. Le centre, clair, laisse lire l'arbre."""
    n, m = PEAU, MARGE
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    bord0 = 10                                   # la peau commence à 10 pixels du bord de la texture
    # bord à festons de période PAS : la peau tire un peu vers chaque lacet
    fx = (np.abs(((x - m) % PAS) - PAS / 2) / (PAS / 2) * 2).round().astype(int)
    fy = (np.abs(((y - m) % PAS) - PAS / 2) / (PAS / 2) * 2).round().astype(int)
    peau_m = (x >= bord0 + fy) & (x < n - bord0 - fy) & (y >= bord0 + fx) & (y < n - bord0 - fx)
    for (cx, cy) in ((bord0, bord0), (n - bord0, bord0), (bord0, n - bord0), (n - bord0, n - bord0)):
        sx, sy = np.sign(n / 2 - cx), np.sign(n / 2 - cy)
        coin = (np.abs(x - cx) < 8) & (np.abs(y - cy) < 8) & (np.hypot(x - cx - sx * 8, y - cy - sy * 8) > 8)
        peau_m &= ~coin
    # ombre de la peau sur ce qu'il y a derrière
    t.a[(decale(peau_m, 2, 3) | decale(peau_m, 1, 2)) & ~peau_m] = rgb("terre_1")
    d = erosions(peau_m, 24)
    # tons : bord roulé plus sombre, centre clair et uni (une tache répétée se verrait d'une
    # tranche à l'autre), grain fin
    fin = hache(n, n, 41)
    ton = np.select([d < 2, d < 5], [0, 1], 2)
    ton = np.where((fin < .02) & (d > 5), ton - 1, ton)
    for i, nom in enumerate(["terre_4", "sable_2", "sable_3", "ciel_4"]):
        t.peindre(peau_m & (np.clip(ton, 0, 3) == i), nom)
    # pores et fibres de la peau, très discrets
    t.peindre(peau_m & (d > 5) & (fin > .985), "sable_2")
    t.peindre(peau_m & (d > 22) & (fin > .5) & (fin < .503), "ciel_4")
    # œillets et lacets qui partent vers le cadre, un tous les PAS pixels
    for k in range(m + PAS // 2, n - m, PAS):    # pas d'œillet dans les coins : place au disque d'os
        for (ox, oy, lx, ly) in ((k, bord0 + 6, k, 0), (k, n - bord0 - 7, k, n - 1),
                                 (bord0 + 6, k, 0, k), (n - bord0 - 7, k, n - 1, k)):
            lacet = trait(t, [(ox, oy), (lx, ly)], 2)
            modele(t, lacet, ["roux_2", "sable_1", "sable_2"], ox + oy, .05)
            t.peindre(ellipse(t, ox, oy, 2, 2), "terre_1")
            t.peindre(ellipse(t, ox - .5, oy - .5, 1, 1), "brun_2")
    # frise peinte : deux traits de charbon et une rangée de points d'ocre entre eux
    for e, nom in ((11, "gris_3"), (19, "gris_3")):
        trace = peau_m & (d == e)
        t.peindre(trace & (hache(n, n, e) > .12), nom)
    pts = peau_m & (d == 15) & ((((x - m) % 8) == 4) | (((y - m) % 8) == 4))
    for (dx, dy) in ((0, 0), (1, 0), (0, 1), (1, 1)):
        t.peindre(decale(pts, dx, dy) & peau_m & (d >= 14) & (d <= 16), "roux_4")
    # coins : disque d'os gravé d'une spirale à l'ocre, cerclé de perles
    for (cx, cy) in ((m - 12, m - 12), (n - m + 11, m - 12), (m - 12, n - m + 11), (n - m + 11, n - m + 11)):
        _disque_os(t, cx, cy)
    return t


def _disque_os(t, cx, cy):
    for k in range(10):
        a = k * math.tau / 10
        px, py = cx + 10 * math.cos(a), cy + 10 * math.sin(a)
        modele(t, ellipse(t, px, py, 2.2, 2.2), ["roux_2", "roux_3", "roux_4"] if k % 2 else ["sable_1", "sable_2", "sable_3"], k, 0)
    t.peindre(ellipse(t, cx + 1, cy + 1, 7.5, 7.5), "terre_2")
    modele(t, ellipse(t, cx, cy, 7, 7), ["sable_1", "terre_4", "sable_2", "sable_3", "ciel_4"], cx + cy, .04)
    for k in range(40):
        a = k * 0.42
        r = 0.5 + k * 0.14
        t.a[int(round(cy + r * math.sin(a))), int(round(cx + r * math.cos(a)))] = rgb("roux_3")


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
    peau().image().save(os.path.join(RACINE, "assets/ui/arbre_peau.png"))
    medaillon().image().save(os.path.join(RACINE, "assets/ui/arbre_medaillon.png"))


if __name__ == "__main__":
    main()
