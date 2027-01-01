#!/usr/bin/env python3
"""Icônes du panneau « Réglages et options » (demande d'Axel du 18/12 : moins de boutons en haut
à droite, tout ce qui est réglage rangé derrière une seule icône). Pixels fins, palette de la
préhistoire (pierre, os, peau), contour sombre ; l'orange vif reste réservé au feu.

Usage : python3 outils/assets_reglages.py   (depuis la racine du projet)
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402


def icone(chemin, dessin, taille=24):
    t = Toile(P, taille, taille)
    dessin(t)
    t.contour()
    t.img.info["fine"] = True
    sauver(t.img, chemin)


def ic_reglages(t):
    """Le bouton : une roue de pierre crantée percée d'un trou, cheville d'os au centre."""
    cx, cy = 11.5, 11.5
    pts = []
    for k in range(48):
        a = k / 48 * 2 * math.pi
        r = 10 if (k // 3) % 2 == 0 else 7.6
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    t.poly(pts, "pierre_1")
    t.ellipse(cx - 0.8, cy - 0.8, 6.4, 6.4, "pierre_2")
    t.ellipse(cx, cy, 3.2, 3.2, "roche_ombre")
    t.membre((cx - 3.5, cy + 3.5), (cx + 3.5, cy - 3.5), 1.3, 1.1, "sable_3")
    t.px(cx + 3.5, cy - 4.5, "sable_3")


def ic_sauver(t):
    """Sauvegarder : un ballot de peau ficelé, prêt à emporter."""
    t.ellipse(12, 14, 9, 7, "peau_2")
    t.ellipse(11, 13, 7.5, 5.5, "peau_3")
    t.poly([(8, 7), (16, 7), (13, 3), (11, 3)], "peau_3")
    t.rect(3, 12, 20, 13, "terre_2")
    t.rect(11, 5, 12, 20, "terre_2")
    t.ellipse(11.5, 12.5, 1.8, 1.8, "terre_3")


def ic_charger(t):
    """Charger : le ballot ouvert, une flèche qui en ressort."""
    t.ellipse(12, 17, 9, 4.5, "peau_2")
    t.ellipse(12, 16, 7, 3, "peau_1")
    t.poly([(12, 2), (6, 9), (10, 9), (10, 15), (14, 15), (14, 9), (18, 9)], "sable_3")


def ic_nouvelle(t):
    """Nouvelle partie : une pousse qui sort de terre."""
    t.ellipse(12, 19, 9, 3, "terre_2")
    t.ellipse(12, 18.5, 7, 1.8, "terre_3")
    t.membre((12, 18), (12, 8), 1.1, 0.9, "vegetation_3")
    t.ellipse(8, 9, 3.6, 2, "vegetation_4")
    t.ellipse(16, 7, 3.6, 2, "vegetation_3")
    t.ellipse(12, 5, 1.6, 2.4, "vegetation_5")


def ic_commandes(t):
    """Commandes : quatre galets plats gravés de flèches (les touches)."""
    for (x, y, a) in ((12, 5, 0), (5, 14, 3), (12, 14, 2), (19, 14, 1)):
        t.ellipse(x, y, 3.8, 3.4, "pierre_1")
        t.ellipse(x - 0.4, y - 0.4, 3, 2.6, "pierre_2")
        d = [(0, -1.6), (1.6, 0), (0, 1.6), (-1.6, 0)][a]
        n = (-d[1], d[0])
        t.poly([(x + d[0], y + d[1]), (x - d[0] + n[0], y - d[1] + n[1]), (x - d[0] - n[0], y - d[1] - n[1])], "sable_3")


def ic_plein_ecran(t):
    """Plein écran : quatre coins d'os qui s'écartent."""
    for (x, y, sx, sy) in ((3, 3, 1, 1), (20, 3, -1, 1), (3, 20, 1, -1), (20, 20, -1, -1)):
        t.membre((x, y), (x + 6 * sx, y), 1.2, 1.0, "sable_3")
        t.membre((x, y), (x, y + 6 * sy), 1.2, 1.0, "sable_3")
    t.rect(8, 8, 15, 15, "peau_2")


def ic_quitter(t):
    """Quitter : l'entrée de la hutte et des pas qui s'en vont."""
    t.poly([(1, 21), (9, 3), (17, 21)], "peau_3")
    t.poly([(1, 21), (9, 3), (6, 21)], "peau_2")
    t.poly([(6, 21), (9, 12), (12, 21)], "nuit_1")
    for (x, y) in ((17, 16), (21, 11)):
        t.ellipse(x, y, 1.4, 2.2, "sable_2")


def ic_musique(t):
    """Musique : une flûte d'os percée de trous."""
    t.membre((3, 19), (20, 4), 2.4, 2.0, "sable_3")
    t.membre((3, 19), (20, 4), 1.2, 1.0, "sable_2")
    t.ellipse(3, 19, 2.8, 2.8, "sable_3")
    for k in range(4):
        t.ellipse(7.5 + k * 3.2, 15 - k * 2.85, 0.9, 0.9, "terre_1")


def ic_bruits(t):
    """Bruits : une oreille et les ondes du monde."""
    t.ellipse(9, 12, 5.5, 8, "peau_4")
    t.ellipse(10, 11, 3, 5, "peau_3")
    t.ellipse(10.5, 12, 1.2, 2, "peau_1")
    for r in (4, 7):
        for k in range(-3, 4):
            a = k * 0.3
            t.px(15 + r * math.cos(a) - 2, 12 + r * math.sin(a), "ciel_4")


def _oreille(t):
    t.ellipse(8, 12, 5.5, 8, "peau_4")
    t.ellipse(9, 11, 3, 5, "peau_3")
    t.ellipse(9.5, 12, 1.2, 2, "peau_1")


def ic_son(t):
    """Son : l'oreille et trois ondes du monde qui lui parviennent."""
    _oreille(t)
    for r in (4, 6.5, 9):
        for k in range(-4, 5):
            a = k * 0.22
            t.px(13 + r * math.cos(a), 12 + r * math.sin(a), "ciel_4")


def ic_son_coupe(t):
    """Son coupé : la même oreille, sans ondes, barrée d'un trait d'ocre."""
    _oreille(t)
    t.membre((3, 21), (21, 3), 1.4, 1.2, "ocre_rouge_3")


def ic_voix(t):
    """Voix du conteur : un visage de profil, bouche ouverte, et la parole qui s'en va."""
    t.ellipse(8, 9, 6, 7, "peau_3")
    t.poly([(12, 7), (16, 11), (12, 12)], "peau_3")
    t.poly([(4, 13), (12, 13), (12, 17), (10, 22), (3, 22)], "peau_3")
    t.poly([(2, 9), (4, 2), (11, 1), (13, 5), (7, 6), (6, 14), (3, 15)], "roux_2")
    t.rect(10, 13, 14, 15, "peau_1")
    t.px(11, 8, "nuit_1")
    for r in (4, 7):
        for k in range(-3, 4):
            a = k * 0.25
            t.px(14 + r * math.cos(a), 14 + r * math.sin(a), "ciel_4")


def _bonhomme(t, x, y, peau, habit):
    t.ellipse(x, y, 2.6, 2.6, peau)
    t.poly([(x - 3.5, y + 11), (x + 3.5, y + 11), (x + 2.4, y + 3.5), (x - 2.4, y + 3.5)], habit)


def ic_ensemble(t):
    """Jouer ensemble : deux silhouettes côte à côte, main dans la main."""
    _bonhomme(t, 7, 6, "peau_3", "terre_3")
    _bonhomme(t, 17, 6, "peau_3", "vegetation_3")
    t.membre((9, 11), (15, 11), 1.1, 1.1, "peau_2")
    t.ellipse(12, 20, 9, 1.6, "terre_2")


def ic_inviter(t):
    """Inviter : une corne d'appel et son souffle."""
    t.poly([(3, 17), (6, 20), (14, 14), (17, 5), (12, 9)], "sable_3")
    t.poly([(4, 17.5), (6, 19), (12, 14), (11, 11)], "sable_2")
    t.membre((7, 14), (10, 17), 0.8, 0.8, "terre_3")
    t.membre((19, 9), (21, 11), 0.8, 0.8, "ciel_3")
    t.membre((18, 3), (21, 2), 0.8, 0.8, "ciel_3")
    t.membre((20, 6), (23, 6), 0.8, 0.8, "ciel_3")


def ic_chercher(t):
    """Chercher autour : un oeil ouvert et des ondes de part et d'autre."""
    t.poly([(4, 12), (12, 6), (20, 12), (12, 18)], "sable_3")
    t.ellipse(12, 12, 3.8, 3.8, "ciel_2")
    t.ellipse(12, 12, 1.8, 1.8, "terre_1")
    t.membre((2, 5), (5, 3), 0.8, 0.8, "ciel_3")
    t.membre((19, 3), (22, 5), 0.8, 0.8, "ciel_3")


def ic_copier(t):
    """Copier : deux tablettes d'os superposées, gravées des mêmes traits."""
    t.rect(4, 3, 14, 16, "sable_2")
    t.rect(9, 7, 19, 20, "sable_3")
    for y in (10, 13, 16):
        t.rect(11, y, 17, y, "terre_3")


def ic_fluidite(t):
    """Relevé de fluidité : trois filets d'eau qui coulent, réguliers."""
    for y, c in ((5, "ciel_3"), (11, "eau_2"), (17, "ciel_3")):
        for x in range(3, 21):
            t.rect(x, round(y + 1.6 * math.sin(x * math.pi / 4.5)), x, round(y + 1.6 * math.sin(x * math.pi / 4.5)) + 1, c)


def ic_stats(t):
    """Partager où l'on en est : des pas qui montent vers un fanion."""
    for x, y in ((3, 19), (8, 15), (13, 11)):
        t.rect(x, y, x + 3, y + 2, "sable_3")
    t.rect(18, 3, 19, 20, "terre_3")
    t.poly([(11, 3), (18, 3), (18, 8), (11, 8), (13, 5.5)], "vegetation_3")


def ic_langue(t):
    """Langue : le globe de terre cuite, ses méridiens et ses parallèles gravés."""
    t.ellipse(11.5, 11.5, 9.5, 9.5, "eau_1")
    t.ellipse(11, 11, 8.4, 8.4, "eau_2")
    t.poly([(5, 7), (9, 4), (13, 6), (12, 10), (9, 11), (8, 14), (5, 11)], "vegetation_3")
    t.poly([(14, 11), (18, 9), (19, 13), (16, 18), (14, 15)], "vegetation_3")
    t.poly([(6, 7), (9, 5), (11, 7), (8, 9)], "vegetation_4")
    t.ellipse(8, 17.5, 2.2, 1, "vegetation_3")


def ic_yeux(t):
    """Première personne : un œil grand ouvert."""
    t.poly([(1, 12), (6, 6.5), (12, 5), (18, 6.5), (22, 12), (18, 17), (12, 18.5), (6, 17)], "terre_3")
    t.poly([(3, 12), (7, 8.5), (12, 7), (17, 8.5), (20, 12), (17, 15.5), (12, 17), (7, 15.5)], "gris_5")
    t.ellipse(11.5, 11.8, 4.4, 4.4, "eau_1")
    t.ellipse(11.5, 11.8, 3.3, 3.3, "eau_2")
    t.ellipse(11.5, 11.8, 1.6, 1.6, "roche_ombre")
    t.rect(9, 9, 10, 10, "gris_5")


def ic_camera(t):
    """Caméra libre : un oiseau qui plane au-dessus des collines."""
    t.poly([(1, 22), (7, 15), (12, 19), (17, 14), (22, 22)], "vegetation_3")
    t.poly([(4, 22), (8, 17), (13, 22)], "vegetation_4")
    t.poly([(1, 5), (6, 4), (11, 8), (16, 3), (22, 3), (16, 8), (12, 12), (8, 9)], "sable_3")
    t.poly([(11, 8), (16, 3), (22, 3), (16, 7)], "gris_5")


def ic_plume(t):
    """La plume d'un joueur, claire : le jeu la teinte à sa couleur."""
    t.poly([(8, 1), (11, 5), (10, 10), (8, 12), (6, 10), (5, 5)], "gris_5")
    t.ligne((8, 4), (8, 14), "gris_3")


def tout():
    icone("ui/icone_reglages.png", ic_reglages)
    icone("ui/reglages/sauver.png", ic_sauver)
    icone("ui/reglages/charger.png", ic_charger)
    icone("ui/reglages/nouvelle.png", ic_nouvelle)
    icone("ui/reglages/commandes.png", ic_commandes)
    icone("ui/reglages/plein_ecran.png", ic_plein_ecran)
    icone("ui/reglages/quitter.png", ic_quitter)
    icone("ui/reglages/musique.png", ic_musique)
    icone("ui/reglages/bruits.png", ic_bruits)
    icone("ui/reglages/voix.png", ic_voix)
    icone("ui/reglages/son.png", ic_son)
    icone("ui/reglages/son_coupe.png", ic_son_coupe)
    icone("ui/reglages/ensemble.png", ic_ensemble)
    icone("ui/reglages/inviter.png", ic_inviter)
    icone("ui/reglages/chercher.png", ic_chercher)
    icone("ui/reglages/copier.png", ic_copier)
    icone("ui/reglages/fluidite.png", ic_fluidite)
    icone("ui/reglages/stats.png", ic_stats)
    icone("ui/reglages/langue.png", ic_langue)
    icone("ui/reglages/yeux.png", ic_yeux)
    icone("ui/reglages/camera.png", ic_camera)
    icone("ui/reglages/plume.png", ic_plume, 16)
    print("Icônes des réglages générées.")


if __name__ == "__main__":
    tout()
