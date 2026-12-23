#!/usr/bin/env python3
"""Icônes de la carte du monde (demande d'Axel du 21/12 : « faut absolument une carte, qui se
développe petit à petit ») : le bouton de la carte (une peau dessinée roulée aux bords), le
repère du personnage, recentrer, zoomer et dézoomer. Pixels fins, palette de la préhistoire,
contour sombre ; l'orange vif reste réservé au feu.

Usage : python3 outils/assets_carte_monde.py   (depuis la racine du projet)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def icone(chemin, dessin, taille=24, hauteur=None):
    t = Toile(P, taille, hauteur or taille)
    dessin(t)
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def ic_carte(t):
    """Le bouton : une peau tendue, roulée sur ses deux bords, où l'on a tracé une rivière, des
    monts et le feu du camp."""
    # la peau, aux bords irréguliers
    pts = []
    for k in range(40):
        a = k / 40 * 2 * math.pi
        r = 1 + 0.08 * math.sin(a * 5 + 1) + 0.05 * math.cos(a * 9)
        pts.append((12 + 9.5 * r * math.cos(a), 12 + 7.5 * r * math.sin(a)))
    t.poly(pts, "peau_4")
    t.ellipse(12, 12.5, 7.6, 5.6, "peau_5")
    # les bords roulés
    for x in (2, 20):
        t.rect(x, 3, x + 2, 21, "peau_3")
        t.rect(x, 4, x, 20, "peau_5")
        t.rect(x + 2, 4, x + 2, 20, "peau_2")
    # une rivière qui serpente
    prev = None
    for k in range(13):
        x = 6 + k
        y = 13 + 2.2 * math.sin(k * 0.7)
        if prev:
            t.membre(prev, (x, y), 0.7, 0.7, "eau_1")
        prev = (x, y)
    # deux monts à l'encre
    for (x, y) in ((7, 9.5), (13, 8.5)):
        t.poly([(x - 2, y + 1.5), (x, y - 2), (x + 2, y + 1.5)], "terre_1")
        t.px(x, y - 1, "sable_3")
    # le feu du camp : un point d'ocre rouge (l'orange vif est réservé au vrai feu)
    t.ellipse(16.5, 8.5, 1.2, 1.2, "ocre_rouge_3")


def repere_heros(t):
    """Le repère du personnage sur la carte : une goutte d'ocre rouge pointée vers le bas, œil d'os."""
    cx, cy = 5.5, 5.5
    t.poly([(cx - 4.2, cy + 0.5), (cx, cy + 8.5), (cx + 4.2, cy + 0.5)], "ocre_rouge_2")
    t.ellipse(cx, cy, 4.6, 4.6, "ocre_rouge_2")
    t.ellipse(cx - 0.6, cy - 0.6, 3.6, 3.6, "ocre_rouge_3")
    t.ellipse(cx, cy, 1.8, 1.8, "ciel_4")


def repere_tribu(t):
    """Un membre de la tribu : un galet d'ocre plus petit."""
    t.ellipse(3.5, 3.5, 3, 3, "ocre_rouge_1")
    t.ellipse(3.1, 3.1, 2, 2, "ocre_rouge_4")


def ic_recentrer(t):
    """Recentrer : un anneau d'os autour d'un point d'ocre, quatre traits vers le centre."""
    t.ellipse(12, 12, 8.5, 8.5, "sable_3")
    t.ellipse(12, 12, 6.5, 6.5, "terre_2")
    t.ellipse(12, 12, 2.8, 2.8, "ocre_rouge_3")
    for (dx, dy) in ((0, -1), (1, 0), (0, 1), (-1, 0)):
        t.membre((12 + dx * 10.5, 12 + dy * 10.5), (12 + dx * 6, 12 + dy * 6), 1.1, 0.8, "sable_3")


def galet(t):
    t.ellipse(12, 12.5, 9.5, 8.5, "pierre_1")
    t.ellipse(11.4, 11.6, 8.2, 7.2, "pierre_2")


def ic_zoom_plus(t):
    """Zoomer : un galet gravé d'une croix d'os."""
    galet(t)
    t.membre((6.5, 12), (17, 12), 1.5, 1.5, "sable_3")
    t.membre((11.7, 6.5), (11.7, 17.5), 1.5, 1.5, "sable_3")


def ic_zoom_moins(t):
    """Dézoomer : un galet gravé d'un trait d'os."""
    galet(t)
    t.membre((6.5, 12), (17, 12), 1.5, 1.5, "sable_3")


# ------------------------------------------------------------------ repères posés par le joueur
def medaillon(t, bord="ocre_rouge_2"):
    """Un repère du joueur : un médaillon d'os cerclé, sur une pointe qui touche le sol à l'endroit
    exact. Le cercle change de teinte avec le symbole : on le reconnaît même en tout petit."""
    t.poly([(6.5, 18), (11.5, 26.5), (16.5, 18)], bord)
    t.ellipse(11.5, 11, 9.4, 9.4, bord)
    t.ellipse(11.5, 11, 7.4, 7.4, "sable_3")
    t.ellipse(11, 10.4, 6.4, 6.4, "ciel_4")


def rep_croix(t):
    medaillon(t, "ocre_rouge_2")
    t.membre((8.5, 8), (14.5, 14), 1.3, 1.3, "ocre_rouge_2")
    t.membre((14.5, 8), (8.5, 14), 1.3, 1.3, "ocre_rouge_2")


def rep_eau(t):
    medaillon(t, "eau_1")
    t.poly([(11.5, 5), (8, 11.5), (15, 11.5)], "eau_2")
    t.ellipse(11.5, 12.3, 3.5, 3.3, "eau_2")
    t.membre((10, 12), (10.6, 13.8), 0.6, 0.6, "ciel_4")


def rep_plante(t):
    medaillon(t, "vegetation_2")
    t.membre((11.5, 16), (11.5, 9), 0.8, 0.8, "vegetation_1")
    t.poly([(11.5, 12), (6.5, 10.5), (7.5, 7), (11, 9)], "vegetation_3")
    t.poly([(11.5, 10.5), (16.5, 9), (15.5, 5.5), (12, 7.5)], "vegetation_3")


def motif(t, lignes, couleur, x0, y0):
    """Un petit dessin posé pixel par pixel : # est de la couleur donnée, le reste ne change pas."""
    for j, ligne in enumerate(lignes):
        for i, signe in enumerate(ligne):
            if signe == "#":
                t.px(x0 + i, y0 + j, couleur)


def rep_gibier(t):
    """Une empreinte : la paume et quatre doigts."""
    medaillon(t, "terre_2")
    motif(t, ["...##.##...",
              "...##.##...",
              "##.##.##.##",
              "##.......##",
              "##..###..##",
              "...#####...",
              "..#######..",
              "..#######..",
              "...##.##..."], "terre_1", 6, 6)


def rep_pierre(t):
    """Un bloc de roche à facettes."""
    medaillon(t, "pierre_1")
    t.poly([(6.5, 14.5), (8.5, 8), (12.5, 6.5), (16.5, 11), (16, 14.5)], "gris_3")
    t.poly([(8.5, 8), (12.5, 6.5), (11.5, 10.5), (7.8, 11.5)], "gris_5")
    t.membre((11.5, 10.5), (13, 14.5), 0.5, 0.5, "pierre_1")


def rep_danger(t):
    """Un crâne : ne pas y retourner sans arme."""
    medaillon(t, "nuit_2")
    motif(t, ["..#######..",
              ".#########.",
              "###########",
              "#...###...#",
              "#...###...#",
              "#...###...#",
              "#####.#####",
              ".#########.",
              "..#.#.#.#..",
              "..#.#.#.#.."], "nuit_2", 6, 6)


def rep_abri(t):
    """Une tente de peaux."""
    medaillon(t, "terre_3")
    t.poly([(11.5, 5.5), (6, 15), (17, 15)], "terre_2")
    t.poly([(11.5, 9.5), (9.5, 15), (13.5, 15)], "nuit_2")


def rep_etoile(t):
    medaillon(t, "sable_1")
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        r = 5.6 if k % 2 == 0 else 2.4
        pts.append((11.5 + r * math.cos(a), 11 + r * math.sin(a)))
    t.poly(pts, "sable_1")


def oeil(t, ouvert):
    amande = [(2, 12), (6, 7.5), (12, 5.5), (18, 7.5), (22, 12), (18, 16.5), (12, 18.5), (6, 16.5)]
    t.poly(amande, "sable_3" if ouvert else "pierre_2")
    if ouvert:
        t.ellipse(12, 12, 4.4, 4.4, "terre_2")
        t.ellipse(12, 12, 2.2, 2.2, "nuit_1")
        t.px(10, 10, "ciel_4")
        t.px(11, 10, "ciel_4")
    else:
        t.ellipse(12, 12, 4, 4, "pierre_1")
        t.membre((4.5, 19.5), (19.5, 4.5), 1.4, 1.4, "ocre_rouge_3")


def ic_oeil(t):
    """Repère montré à l'écran de jeu."""
    oeil(t, True)


def ic_oeil_barre(t):
    """Repère gardé sur la carte seulement."""
    oeil(t, False)


def ic_repere(t):
    """Poser un repère là où je suis : un médaillon et un petit plus."""
    t.poly([(4.5, 13), (9, 21), (13.5, 13)], "ocre_rouge_2")
    t.ellipse(9, 9, 6.6, 6.6, "ocre_rouge_2")
    t.ellipse(8.6, 8.6, 4.4, 4.4, "ciel_4")
    t.membre((15, 17), (21.5, 17), 1.3, 1.3, "sable_3")
    t.membre((18.2, 13.8), (18.2, 20.3), 1.3, 1.3, "sable_3")


def ic_repere_retirer(t):
    """Retirer le repère : le médaillon barré d'une croix rouge."""
    t.poly([(4.5, 13), (9, 21), (13.5, 13)], "pierre_1")
    t.ellipse(9, 9, 6.6, 6.6, "pierre_1")
    t.ellipse(8.6, 8.6, 4.4, 4.4, "ciel_4")
    t.membre((14.5, 13.5), (21, 20), 1.4, 1.4, "ocre_rouge_3")
    t.membre((21, 13.5), (14.5, 20), 1.4, 1.4, "ocre_rouge_3")


REPERES = {"croix": rep_croix, "eau": rep_eau, "plante": rep_plante, "gibier": rep_gibier,
           "pierre": rep_pierre, "danger": rep_danger, "abri": rep_abri, "etoile": rep_etoile}


if __name__ == "__main__":
    icone("ui/icone_carte.png", ic_carte)
    icone("ui/carte_heros.png", repere_heros, 12, 16)
    icone("ui/carte_tribu.png", repere_tribu, 8)
    icone("ui/icone_recentrer.png", ic_recentrer)
    icone("ui/icone_zoom_plus.png", ic_zoom_plus)
    icone("ui/icone_zoom_moins.png", ic_zoom_moins)
    for nom, dessin in REPERES.items():
        icone("ui/reperes/%s.png" % nom, dessin, 24, 28)
    icone("ui/reperes/oeil.png", ic_oeil)
    icone("ui/reperes/oeil_barre.png", ic_oeil_barre)
    icone("ui/reperes/poser.png", ic_repere)
    icone("ui/reperes/retirer.png", ic_repere_retirer)
    print("icônes de la carte du monde écrites")
