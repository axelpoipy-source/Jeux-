#!/usr/bin/env python3
"""Petite flèche d'encre du livre : entre ce qu'un bâtiment prend et ce qu'il en fait (demande
d'Axel du 23/12 : « avec quoi il fait quoi »). Pixels fins, teintes de l'encre du livre.

Usage : python3 outils/assets_livre.py   (depuis la racine du projet)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402

if __name__ == "__main__":
    t = Toile(P, 20, 20)
    t.poly([(1, 8), (11, 8), (11, 3), (18, 10), (11, 17), (11, 12), (1, 12)], "roux_2")
    t.poly([(2, 9), (12, 9), (12, 6), (16, 10), (12, 10), (2, 10)], "roux_3")
    t.img.info["fine"] = True
    sauver(t.img, "ui/livre_fleche.png")
    print("ui/livre_fleche.png")
