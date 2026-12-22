#!/usr/bin/env python3
"""Icônes de l'onglet « Mises à jour » (demande d'Axel du 18/12) : le petit rouleau de peau qui
ouvre les notes, et les pictogrammes des notes (data/mises_a_jour.json). Pixels fins, palette de
la préhistoire, contour sombre ; l'orange vif (feu_1) reste réservé au feu.

Une note peut aussi réutiliser n'importe quelle icône existante (ui/icone_camp.png,
ui/ressources/*.png…) : n'ajouter ici un dessin que s'il n'existe rien d'approchant.

Usage : python3 outils/assets_mises_a_jour.py   (depuis la racine du projet)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def icone(chemin, dessin, taille=20):
    t = Toile(P, taille, taille)
    dessin(t)
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def ic_rouleau(t):
    """Onglet : un rouleau de peau noué d'une cordelette, un bout déroulé."""
    t.poly([(4, 8), (16, 8), (17, 17), (5, 17)], "peau_3")       # partie déroulée
    t.poly([(4, 8), (7, 8), (8, 17), (5, 17)], "peau_2")
    for y in (11, 13, 15):                                         # traits gravés
        t.ligne((8, y), (15, y), "peau_1")
    t.ellipse(10, 6, 8, 3, "peau_4")                               # rouleau du haut
    t.ellipse(10, 6, 8, 1.4, "peau_3")
    t.ellipse(2.5, 6, 1.4, 2.6, "peau_2")
    t.rect(10, 2, 11, 10, "terre_2")                               # cordelette nouée
    t.px(9, 11, "terre_3")
    t.px(12, 12, "terre_3")


def ic_carte(t):
    """Vue de dessus : une carte en peau avec un fleuve et des bois."""
    t.poly([(2, 4), (17, 3), (18, 16), (2, 17)], "sable_3")
    t.poly([(2, 4), (5, 4), (5, 17), (2, 17)], "sable_2")
    t.membre((6, 3), (9, 9), 1.2, 1.2, "eau_2")
    t.membre((9, 9), (8, 17), 1.2, 1.2, "eau_2")
    for (x, y) in ((13, 7), (15, 11), (12, 13)):
        t.ellipse(x, y, 1.8, 1.8, "vegetation_3")
        t.px(x - 1, y - 1, "vegetation_4")


def ic_manette(t):
    """Manette au doigt et touches : un rond et ses quatre flèches."""
    t.ellipse(10, 10, 8, 8, "pierre_1")
    t.ellipse(10, 10, 6.5, 6.5, "pierre_2")
    t.ellipse(10, 10, 2.5, 2.5, "sable_3")
    for (a, b, c) in (((10, 3), (8, 6), (12, 6)), ((10, 17), (8, 14), (12, 14)),
                      ((3, 10), (6, 8), (6, 12)), ((17, 10), (14, 8), (14, 12))):
        t.poly([a, b, c], "sable_1")


def ic_harde(t):
    """Hardes : trois bêtes qui paissent ensemble, de profil."""
    for (x, y, c, o) in ((1, 7, "roux_3", "roux_2"), (9, 5, "roux_4", "roux_3"), (5, 13, "gris_3", "gris_2")):
        t.ellipse(x + 4, y, 4, 2.2, c)                    # corps
        t.rect(x + 1, y + 1, x + 7, y + 2, o)
        t.membre((x + 8, y - 1), (x + 10, y + 1), 1.3, 1.0, c)   # cou et tête baissée
        t.px(x + 9, y - 2, "sable_3")                       # corne
        for dx in (1, 3, 6, 7):
            t.ligne((x + dx, y + 2), (x + dx, y + 4), o)


def ic_fleuve(t):
    """Grands fleuves : larges eaux qu'on ne traverse pas, berges vertes."""
    t.rect(0, 2, 19, 17, "vegetation_2")
    t.poly([(0, 6), (19, 4), (19, 15), (0, 14)], "eau_1")
    t.poly([(0, 8), (19, 6), (19, 13), (0, 12)], "eau_2")
    for x in (3, 9, 15):
        t.ligne((x, 10), (x + 2, 9), "ciel_4")


def ic_nomades(t):
    """Nomades : un adulte et un enfant qui marchent, bâton à la main."""
    for (x, y, h, c) in ((7, 3, 1.0, "roux_3"), (14, 8, 0.65, "sable_2")):
        t.ellipse(x, y, 2, 2, "peau_4")
        t.px(x - 1, y - 2, "nuit_2")
        t.poly([(x - 2.5 * h, y + 2.5), (x + 2.5 * h, y + 2.5), (x + 3 * h, y + 2.5 + 8 * h), (x - 3 * h, y + 2.5 + 8 * h)], c)
        bas = y + 2.5 + 8 * h
        t.membre((x - 1, bas), (x - 2.5, 18), 0.9, 0.8, "peau_3")
        t.membre((x + 1, bas), (x + 2, 18), 0.9, 0.8, "peau_3")
    t.ligne((3, 4), (2, 18), "terre_3")


def ic_ordre(t):
    """Cohérence : des marches de pierre qu'on monte une à une (pas d'étape brûlée)."""
    t.rect(1, 14, 18, 18, "pierre_1")
    t.rect(6, 9, 18, 13, "pierre_2")
    t.rect(11, 4, 18, 8, "pierre_1")
    t.rect(1, 14, 18, 14, "sable_3")
    t.rect(6, 9, 18, 9, "sable_3")
    t.rect(11, 4, 18, 4, "sable_3")


def ic_genoux(t):
    """Eau aux genoux : des jambes qui disparaissent sous la surface, rides autour."""
    t.membre((8, 2), (8, 10), 1.3, 1.3, "peau_4")
    t.membre((12, 2), (12, 10), 1.3, 1.3, "peau_4")
    t.rect(6, 1, 14, 5, "terre_2")
    t.rect(1, 11, 18, 18, "eau_1")
    t.rect(1, 11, 18, 12, "eau_2")
    t.ligne((3, 11), (6, 11), "ciel_4")
    t.ligne((14, 11), (17, 11), "ciel_4")


def ic_loup(t):
    """Prédateurs : tête de loup de face dans la nuit, deux yeux clairs."""
    t.rect(0, 0, 19, 19, "nuit_2")
    t.poly([(4, 2), (8, 7), (3, 9)], "gris_2")                     # oreilles
    t.poly([(16, 2), (12, 7), (17, 9)], "gris_2")
    t.ellipse(10, 10, 6.5, 5.5, "gris_3")                          # crâne
    t.poly([(7, 11), (13, 11), (11, 18), (9, 18)], "gris_4")       # museau
    t.px(10, 17, "nuit_1")                                         # truffe
    t.px(10, 16, "nuit_1")
    t.rect(7, 9, 8, 9, "sable_3")                                  # yeux
    t.rect(12, 9, 13, 9, "sable_3")


def ic_taniere(t):
    """Tanière : talus d'herbe et de terre, trou noir, deux yeux au fond."""
    t.ellipse(10, 13, 9, 9, "terre_2")
    t.ellipse(10, 9, 7, 5, "vegetation_3")
    t.ellipse(10, 8, 5, 3, "vegetation_4")
    t.ellipse(10, 15, 5.5, 5.5, "nuit_1")
    t.rect(0, 18, 19, 19, "terre_3")
    t.rect(7, 14, 8, 14, "sable_3")
    t.rect(12, 14, 13, 14, "sable_3")
    t.ligne((3, 19), (6, 17), "ciel_4")


def ic_envol(t):
    """Oiseaux : un corbeau qui s'envole au-dessus de son ombre, ailes levées."""
    t.rect(0, 0, 19, 19, "ciel_3")
    t.ellipse(10, 17, 4, 1.2, "terre_2")                           # ombre au sol
    t.poly([(3, 4), (9, 9), (6, 10)], "nuit_2")                     # aile gauche levée
    t.poly([(17, 3), (11, 9), (14, 10)], "nuit_2")                  # aile droite
    t.ellipse(10, 10, 3, 2, "nuit_1")                              # corps
    t.poly([(12, 9), (15, 8), (13, 10)], "nuit_1")                 # tête
    t.px(15, 8, "sable_2")                                         # bec
    t.poly([(7, 11), (5, 13), (8, 12)], "nuit_1")                   # queue


def ic_telephone(t):
    """Version Android : un téléphone tenu à l'horizontale, un camp sous la lune à l'écran."""
    t.rect(1, 5, 18, 15, "gris_2")
    t.rect(1, 5, 18, 5, "gris_3")
    t.rect(3, 7, 16, 13, "ciel_1")
    t.rect(3, 12, 16, 13, "aiguille_1")
    t.poly([(8, 12), (10, 8), (12, 12)], "peau_3")                 # tente
    t.px(14, 8, "ciel_4")                                          # lune
    t.px(17, 10, "gris_4")                                         # bouton


def ic_retour(t):
    """Touche retour : une flèche qui revient en arrière, gravée sur la pierre."""
    t.ellipse(10, 10, 8, 8, "pierre_1")
    t.ellipse(10, 10, 6.5, 6.5, "pierre_2")
    t.membre((13, 14), (13, 9), 1.0, 1.0, "terre_1")
    t.membre((13, 9), (8, 8), 1.0, 1.0, "terre_1")
    t.poly([(4, 8), (8, 4), (8, 12)], "terre_1")


def ic_village(t):
    """Monde vivant : une hutte de chaume et une maison de torchis côte à côte, fumée du foyer."""
    t.poly([(1, 12), (6, 5), (11, 12)], "sable_3")                  # hutte : toit conique
    t.poly([(6, 5), (11, 12), (8, 12)], "terre_4")
    t.rect(5, 10, 7, 12, "nuit_2")                                 # porte
    t.rect(9, 11, 18, 17, "sable_2")                               # maison : murs
    t.poly([(8, 11), (13, 6), (19, 11)], "terre_3")                # toit de chaume
    t.ligne((9, 10), (18, 10), "terre_2")
    t.rect(12, 13, 13, 17, "nuit_2")                               # porte
    t.rect(15, 13, 16, 14, "nuit_2")                               # fenêtre
    t.rect(1, 12, 8, 17, "peau_3")                                 # pied de la hutte
    t.px(4, 3, "gris_4")                                           # fumée
    t.px(5, 2, "gris_5")
    t.px(4, 1, "gris_5")


def ic_route(t):
    """Routes et marchands : une route de dalles qui serpente, un ballot de marchandises."""
    for (x, y) in ((2, 17), (5, 15), (8, 13), (10, 10), (12, 7), (15, 5), (18, 3)):
        t.rect(x - 1, y - 1, x + 1, y, "gris_4")
        t.px(x - 1, y + 1, "gris_2")
        t.px(x + 1, y - 1, "gris_5")
    t.ellipse(5, 6, 3, 2.5, "peau_2")                              # ballot
    t.ligne((3, 6), (7, 6), "terre_2")
    t.ellipse(15, 14, 2.5, 2.5, "sable_2")                         # jarre
    t.rect(14, 11, 16, 12, "terre_3")


def tout():
    icone("ui/icone_mises_a_jour.png", ic_rouleau)
    icone("ui/mises_a_jour/carte.png", ic_carte)
    icone("ui/mises_a_jour/manette.png", ic_manette)
    icone("ui/mises_a_jour/harde.png", ic_harde)
    icone("ui/mises_a_jour/fleuve.png", ic_fleuve)
    icone("ui/mises_a_jour/nomades.png", ic_nomades)
    icone("ui/mises_a_jour/ordre.png", ic_ordre)
    icone("ui/mises_a_jour/genoux.png", ic_genoux)
    icone("ui/mises_a_jour/loup.png", ic_loup)
    icone("ui/mises_a_jour/taniere.png", ic_taniere)
    icone("ui/mises_a_jour/envol.png", ic_envol)
    icone("ui/mises_a_jour/telephone.png", ic_telephone)
    icone("ui/mises_a_jour/retour.png", ic_retour)
    icone("ui/mises_a_jour/village.png", ic_village)
    icone("ui/mises_a_jour/route.png", ic_route)
    print("Icônes des mises à jour générées.")


if __name__ == "__main__":
    tout()
