#!/usr/bin/env python3
"""Icônes du mode créatif (demande d'Axel du 23/12) : les deux modes de jeu, la gomme, les heures du
jour, les onglets du catalogue (data/creatif.json). Pixels fins, palette commune, contour sombre ;
l'orange vif reste réservé au feu.

Usage : python3 outils/assets_creatif.py   (depuis la racine du projet)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def icone(nom, dessin, taille=24):
    t = Toile(P, taille, taille)
    dessin(t)
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, "ui/creatif/%s.png" % nom)


def ic_survie(t):
    """Survie : le cœur qu'il faut garder battant."""
    t.ellipse(8, 9, 5, 5, "ocre_rouge_2")
    t.ellipse(15, 9, 5, 5, "ocre_rouge_2")
    t.poly([(3, 11), (20, 11), (12, 21), (11, 21)], "ocre_rouge_2")
    t.ellipse(7.5, 8.5, 3.6, 3.6, "ocre_rouge_3")
    t.ellipse(14.5, 8.5, 3.2, 3.2, "ocre_rouge_3")
    t.poly([(5, 11), (16, 11), (11, 17)], "ocre_rouge_3")
    t.rect(6, 6, 7, 7, "ocre_rouge_4")


def ic_creatif(t):
    """Créatif : un bout de terre qu'on tient tout entier, avec son herbe et sa pousse."""
    t.poly([(2, 11), (12, 16), (12, 22), (2, 17)], "terre_3")
    t.poly([(21, 11), (12, 16), (12, 22), (21, 17)], "terre_2")
    t.poly([(12, 6), (21, 11), (12, 16), (2, 11)], "vegetation_3")
    t.poly([(12, 8), (17, 11), (12, 14), (6, 11)], "vegetation_4")
    for x, y in ((4, 13), (8, 15), (15, 15), (19, 13)):
        t.rect(x, y, x, y + 1, "vegetation_3")
    t.px(5, 16, "terre_4")
    t.px(9, 18, "terre_4")
    t.rect(12, 5, 12, 11, "vegetation_2")
    t.ellipse(9, 5, 2.6, 1.6, "vegetation_5")
    t.ellipse(15, 3.5, 2.6, 1.6, "vegetation_4")


def ic_gomme(t):
    """Effacer : un balai de brindilles."""
    t.membre((20, 3), (12, 12), 1.0, 1.0, "terre_4")
    t.poly([(13, 9), (15, 11), (10, 20), (3, 21), (4, 14)], "sable_2")
    for a, b in (((12, 12), (5, 20)), ((13, 13), (8, 20)), ((11, 11), (4, 17))):
        t.ligne(a, b, "sable_1")
    t.membre((11, 9), (15, 13), 1.0, 1.0, "peau_3")


def ic_monde(t):
    """Le monde : le soleil au-dessus d'une colline."""
    t.ellipse(11.5, 11.5, 9.5, 9.5, "ciel_2")
    t.ellipse(15, 8, 3, 3, "sable_3")
    t.poly([(3, 15), (8, 11), (14, 15), (20, 13), (18, 18), (12, 21), (5, 18)], "vegetation_3")
    t.poly([(8, 11), (11, 13), (6, 17), (3, 15)], "vegetation_4")


def _rayons(t, cx, cy, r0, r1, angles, nom):
    for a in angles:
        r = math.radians(a)
        t.ligne((cx + math.cos(r) * r0, cy + math.sin(r) * r0), (cx + math.cos(r) * r1, cy + math.sin(r) * r1), nom)


def ic_midi(t):
    t.ellipse(9.5, 9.5, 4.6, 4.6, "sable_2")
    t.ellipse(9, 9, 3.4, 3.4, "sable_3")
    _rayons(t, 9.5, 9.5, 6.4, 8.6, range(0, 360, 45), "sable_2")


def _a_l_horizon(t, disque, clair, sol, bas):
    t.ellipse(9.5, 11, 5, 5, disque)
    t.ellipse(9, 10.5, 3.4, 3.4, clair)
    _rayons(t, 9.5, 11, 6.6, 8.6, (180, 225, 270, 315, 360), disque)
    t.rect(1, 12, 18, 16, sol)
    t.rect(1, 15, 18, 17, bas)


def ic_aube(t):
    _a_l_horizon(t, "ciel_3", "ciel_4", "vegetation_3", "vegetation_2")


def ic_soir(t):
    _a_l_horizon(t, "fruit_2", "ocre_rouge_4", "ciel_1", "nuit_2")


def ic_nuit(t):
    for y in range(20):
        for x in range(20):
            if math.hypot(x - 9, y - 10) < 7.2 and math.hypot(x - 12.5, y - 8) >= 6.2:
                t.px(x, y, "ciel_4")
    t.rect(13, 6, 14, 7, "sable_3")
    t.px(16, 11, "sable_3")
    t.px(11, 10, "sable_3")


def ic_libre(t):
    """Le temps passe : une flèche qui fait le tour."""
    for y in range(20):
        for x in range(20):
            d = math.hypot(x - 9.5, y - 9.5)
            a = math.degrees(math.atan2(y - 9.5, x - 9.5)) % 360
            if 4.8 <= d <= 7.6 and not 290 < a < 350:
                t.px(x, y, "sable_3" if d > 6.0 else "sable_2")
    t.poly([(10, 0), (16, 4), (10, 8)], "sable_3")


def ic_nature(t):
    """Un arbre rond."""
    t.rect(10, 13, 13, 21, "terre_2")
    t.rect(10, 13, 11, 21, "terre_3")
    t.ellipse(11.5, 9, 8.5, 7.5, "vegetation_2")
    t.ellipse(10, 7.5, 6.5, 5.5, "vegetation_3")
    t.ellipse(8.5, 6, 3.2, 2.4, "vegetation_4")


def ic_bete(t):
    """Une empreinte de patte."""
    t.ellipse(11.5, 16, 5.5, 4.5, "peau_4")
    t.ellipse(11, 15.2, 3.6, 2.6, "peau_5")
    for x, y in ((4.5, 10.5), (9, 6), (14.5, 6), (19, 10.5)):
        t.ellipse(x, y, 2.2, 3, "peau_4")
        t.ellipse(x - 0.4, y - 0.8, 1.2, 1.6, "peau_5")


if __name__ == "__main__":
    os.makedirs("assets/ui/creatif", exist_ok=True)
    for nom, f in (("survie", ic_survie), ("creatif", ic_creatif), ("gomme", ic_gomme), ("monde", ic_monde),
                   ("nature", ic_nature), ("bete", ic_bete)):
        icone(nom, f)
    for nom, f in (("midi", ic_midi), ("aube", ic_aube), ("soir", ic_soir), ("nuit", ic_nuit), ("libre", ic_libre)):
        icone(nom, f, 20)
