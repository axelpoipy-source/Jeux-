#!/usr/bin/env python3
"""Dessins des plans fantômes de bâtiments (demande d'Axel du 21/12 : on pose le plan d'un
bâtiment par terre, on y apporte les ressources et il se monte petit à petit ; un point
d'interrogation au-dessus du plan dit, en symboles, ce qu'il manque).

- ui/plan_question.png : le point d'interrogation, sur une pastille de cuir (comme l'outil qui
  manque au-dessus d'un arbre), qu'on touche pour voir les ressources manquantes ;
- ui/plan_demonter.png : démonter le plan, les bâtons déposés reviennent (flèche d'ocre) ;
- ui/plan_deplacer.png : déplacer le chantier, quatre flèches d'ocre autour d'un piquet.

Pixels fins, palette de la préhistoire ; pas d'orange vif (réservé au feu).
Usage : python3 outils/assets_plans.py   (depuis la racine du projet)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def fin(t, chemin, contour=True):
    if contour:
        t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def ic_question(t):
    """Pastille de cuir cousue, point d'interrogation d'ocre clair tracé d'un geste."""
    w = t.img.width
    c = (w - 1) / 2
    R = c - 0.5
    for y in range(w):
        for x in range(w):
            d = math.hypot(x - c, y - c)
            if d <= R:
                # cuir : plus clair en haut à gauche, plus sombre en bas à droite
                lum = (x + y) / (2 * w)
                t.px(x, y, "terre_2" if lum < 0.45 else "terre_1")
    for a in range(0, 360, 4):
        x = c + math.cos(math.radians(a)) * (R - 0.4)
        y = c + math.sin(math.radians(a)) * (R - 0.4)
        t.px(x, y, "terre_3")
    # couture de point en point
    for a in range(0, 360, 30):
        x = c + math.cos(math.radians(a)) * (R - 2.6)
        y = c + math.sin(math.radians(a)) * (R - 2.6)
        t.px(x, y, "terre_4")
    # le « ? » : crosse arrondie puis hampe, et le point
    k = w / 28.0
    pts = []
    for i in range(0, 15):
        a = math.radians(200 - i * 17)
        pts.append((c + math.cos(a) * 4.6 * k, c - 4.2 * k - math.sin(a) * 4.4 * k))
    pts += [(c + 0.6 * k, c + 2.2 * k), (c, c + 3.8 * k)]
    for p0, p1 in zip(pts, pts[1:]):
        t.membre(p0, p1, 1.6 * k, 1.6 * k, "sable_3")
    for p0, p1 in zip(pts[:10], pts[1:10]):
        t.membre((p0[0] - 0.5, p0[1] - 0.5), (p1[0] - 0.5, p1[1] - 0.5), 0.5, 0.5, "sable_1")
    t.ellipse(c, c + 8.0 * k, 1.9 * k, 1.9 * k, "sable_3")
    t.px(c - 0.6, c + 7.4 * k, "sable_1")


def ic_demonter(t):
    """Fagot de bâtons en bas, flèche d'ocre en demi-tour au-dessus : tout est rendu."""
    for (x0, y0, x1, y1) in ((3, 20, 20, 15), (4, 16, 21, 19), (3, 18, 21, 17)):
        t.membre((x0, y0), (x1, y1), 1.5, 1.3, "roux_2")
        t.ligne((x0 + 1, y0 - 1), (x1 - 1, y1 - 1), "roux_4")
    t.membre((11.5, 14.5), (12, 20.5), 0.9, 0.9, "sable_2")
    # demi-tour : part de la droite, passe par-dessus, redescend à gauche
    arc = []
    for i in range(0, 13):
        a = math.radians(-5 - i * 14)
        arc.append((12 + math.cos(a) * 7.0, 10.5 + math.sin(a) * 6.5))
    for p0, p1 in zip(arc, arc[1:]):
        t.membre(p0, p1, 1.25, 1.25, "ocre_rouge_3")
    bx, by = arc[-1]
    # pointe vers le bas, à gauche
    t.poly([(bx - 3.6, by - 1.0), (bx + 3.2, by - 1.0), (bx - 0.2, by + 4.2)], "ocre_rouge_3")
    for p0, p1 in zip(arc[3:9], arc[4:9]):
        t.px(p0[0], p0[1] - 0.8, "ocre_rouge_4")


def ic_deplacer(t):
    """Quatre flèches qui partent d'un piquet : on le plante ailleurs."""
    c = 12
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        t.membre((c + dx * 3, c + dy * 3), (c + dx * 7, c + dy * 7), 1.25, 1.25, "ocre_rouge_3")
        bx, by = c + dx * 6.5, c + dy * 6.5
        t.poly([(bx + dy * 3.4, by + dx * 3.4), (bx - dy * 3.4, by - dx * 3.4), (bx + dx * 4.2, by + dy * 4.2)],
               "ocre_rouge_3")
        t.px(bx + dx, by + dy - (1 if dx else 0), "ocre_rouge_4")
    t.ellipse(c, c, 2.4, 2.4, "sable_2")
    t.px(c - 1, c - 1, "sable_1")


def ic_route(t):
    """Une route de dalles qui serpente et s'éloigne, entre deux bornes."""
    axe = [(12 + math.sin(i / 11.0 * 5.2) * 5.0 * (1 - i / 14.0), 22 - i * 1.75) for i in range(12)]
    for bord, teinte in ((1.4, "brun_1"), (0.0, "sable_2")):
        for i, (p0, p1) in enumerate(zip(axe, axe[1:])):
            l0, l1 = 5.0 - i * 0.32, 5.0 - (i + 1) * 0.32
            t.membre(p0, p1, l0 + bord, l1 + bord, teinte)
    for i, (x, y) in enumerate(axe[:-1]):               # joints et dalles claires
        l = 4.2 - i * 0.3
        t.ligne((x - l, y), (x + l, y), "sable_1")
        t.px(x - l * 0.4 + (i % 2) * l * 0.8, y - 1, "sable_3")


def tout():
    for chemin, dessin, w, h in (("ui/plan_question.png", ic_question, 28, 28),
                                 ("ui/plan_demonter.png", ic_demonter, 24, 24),
                                 ("ui/plan_deplacer.png", ic_deplacer, 24, 24),
                                 ("ui/icone_route.png", ic_route, 24, 24)):
        t = Toile(P, w, h)
        dessin(t)
        fin(t, chemin)


if __name__ == "__main__":
    tout()
    print("Dessins des plans fantômes : ui/plan_question.png, ui/plan_demonter.png, ui/plan_deplacer.png")
