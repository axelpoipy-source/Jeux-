#!/usr/bin/env python3
"""Silhouette de chasseur montrée au-dessus d'une grosse bête : une par chasseur qu'il faut
(data/chasse.json, scripts/objet_carte.gd). Usage : python3 outils/assets_chasse.py"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402

t = Toile(P, 20, 24)
t.ellipse(8, 5, 2.8, 2.8, "sable_3")                                  # tête
t.poly([(5, 9), (11, 9), (12, 16), (4, 16)], "sable_2")               # torse en peau
t.membre((6, 16), (5, 21), 1.3, 1.2, "sable_2")
t.membre((10, 16), (11, 21), 1.3, 1.2, "sable_2")
t.membre((11, 10), (15, 12), 1.2, 1.0, "sable_3")                     # bras tendu
t.ligne((15, 4), (15, 21), "terre_4")                                 # lance
t.poly([(14, 4), (16, 4), (15, 1)], "sable_3")
t.contour()
t.img.info["fine"] = True
sauver(t.img, "ui/chasseur.png")
