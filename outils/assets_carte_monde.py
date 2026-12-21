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


if __name__ == "__main__":
    icone("ui/icone_carte.png", ic_carte)
    icone("ui/carte_heros.png", repere_heros, 12, 16)
    icone("ui/carte_tribu.png", repere_tribu, 8)
    icone("ui/icone_recentrer.png", ic_recentrer)
    icone("ui/icone_zoom_plus.png", ic_zoom_plus)
    icone("ui/icone_zoom_moins.png", ic_zoom_moins)
    print("icônes de la carte du monde écrites")
