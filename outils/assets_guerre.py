#!/usr/bin/env python3
"""Voisins, casernes et guerre (demande d'Axel du 24/12, docs/diplomatie.md) : la caserne (murs de briques
crénelés, porte à deux tours, cour avec râteliers de lances), les blasons des voisins et leurs boucliers
portés, les visages de l'humeur d'un voisin, et les icônes des gestes.

PixelLab étant épuisé, la caserne est dessinée avec le moteur de outils/assets_age_bronze.py ; les icônes,
avec celui de outils/assets_mises_a_jour.py. À refaire avec PixelLab quand le crédit revient.

Usage : python3 outils/assets_guerre.py   puis assets_chantiers.py et emprises.py (dans cet ordre).
"""
import json
import os

import numpy as np

from assets_age_bronze import AQ, ASSETS, Iso, _porte_gauche, _touffes, briques, planches, terrasse, uni
from assets_mises_a_jour import P, Toile, icone, sauver

ECRITS = []

# fond du bouclier, son ombre, sa figure et la couleur de la figure ; le premier est celui du joueur
BLASONS = [
    ("garance_2", "garance_1", "soleil", "sable_3"),
    ("guede_3", "guede_2", "croissant", "lin_4"),
    ("vegetation_3", "vegetation_2", "chevron", "sable_3"),
    ("lin_4", "lin_2", "taureau", "brun_2"),
    ("patine_2", "patine_1", "vague", "lin_4"),
    ("sable_2", "sable_1", "barres", "garance_1"),
    ("fruit_2", "fruit_1", "etoile", "lin_4"),
    ("terre_4", "terre_3", "arbre", "vegetation_1"),
    ("guede_2", "guede_1", "losange", "bronze_5"),
    ("gris_4", "gris_3", "lance", "nuit_1"),
]


# ------------------------------------------------------------------ la caserne
def merlons(t, face, plan, a0, a1, z, mur, pas=10):
    """Créneaux au-dessus d'un mur."""
    for a in range(a0, a1 - 4, pas):
        face(plan, a, a + 6, z, z + 6, mur)


def ecus(t, face, plan, places, z):
    """Boucliers ronds pendus au mur, aux couleurs de la cité."""
    for a in places:
        def peindre(u, h, r=6.0):
            d = np.hypot(u - r, h - r)
            c = np.where((d < 2)[..., None], np.array((226, 201, 147.)), np.array((156, 58, 46.)))
            return np.where((d > 4.6)[..., None], np.array((227, 199, 126.)), c)
        n = t.n
        masque_op, masque_c, masque_p = t.op.copy(), t.c.copy(), t.piece.copy()
        face(plan, a, a + 12, z, z + 12, peindre)
        u = t.x - t.cx + plan if face == t.gauche else plan - (t.x - t.cx)
        v = plan if face == t.gauche else u
        h = t.cy + ((u + plan) / 2) - t.y
        rond = np.hypot(u - a - 6, h - z - 6) < 6
        neuf = (t.piece == t.n) & ~rond if t.n > n else np.zeros_like(t.op)
        t.op[neuf], t.c[neuf], t.piece[neuf] = masque_op[neuf], masque_c[neuf], masque_p[neuf]


def ratelier(t, u0, v, n):
    """Lances dressées contre une barre."""
    long = n * 5 + 4
    t.gauche(v, u0, u0 + long, 12, 14, uni((132, 88, 58)))
    for i in range(n):
        u = u0 + 3 + i * 5
        t.gauche(v + 1, u, u + 2, 3, 27, uni((166, 122, 78)))
        t.gauche(v + 1, u, u + 2, 27, 32, uni((214, 160, 90)))


K = 1.5     # l'échelle commune des bâtiments : la porte dépasse un homme, le logis a deux niveaux


class Grand:
    """La même toile, plans et bornes agrandis K fois ; briques, lances et boucliers gardent leur taille."""

    def __init__(self, t):
        self.t = t

    def gauche(self, *a):
        self.t.gauche(*(round(x * K) for x in a[:5]), a[5])

    def droite(self, *a):
        self.t.droite(*(round(x * K) for x in a[:5]), a[5])

    def dessus(self, *a):
        self.t.dessus(*(round(x * K) for x in a[:5]), a[5])

    def boite(self, *a):
        self.t.boite(*(round(x * K) for x in a[:6]), a[6], a[7])


def caserne():
    """Enceinte crénelée : logis au fond, cour d'exercice, porte entre deux tours, étendard."""
    brut = Iso(306, 276, 147, 132)
    t = Grand(brut)
    k = lambda x: round(x * K)
    U, V, bas, logis = 96, 84, 22, 38
    brique = lambda g: briques((186, 122, 84), g, usure=0.16)
    t.boite(-3, U + 3, -3, V + 3, 0, 3, briques((150, 94, 68), 51), uni((168, 120, 86)))
    t.dessus(4, U - 4, 4, V - 4, 3, lambda u, v: terrasse(u, v) * 0.96)
    # murs du fond vus de la cour, puis le logis des soldats contre celui de gauche au fond
    D = 30
    t.gauche(D, 0, U, 3, logis, brique(81))
    for u in (12, 38, 64):
        t.gauche(D, u, u + 11, 3, 23, uni((44, 34, 42)))
        t.gauche(D, u - 1, u + 12, 23, 26, uni((206, 134, 92)))
    for u in range(6, U, 13):
        t.gauche(D, u, u + 4, logis - 9, logis - 5, uni((116, 76, 50)))
    t.droite(U, 0, D, 3, logis, brique(82))
    t.droite(U, 10, 18, 17, 27, uni((44, 34, 42)))
    t.dessus(0, U, 0, D, logis, uni((214, 156, 112)))
    t.dessus(4, U - 4, 4, D - 4, logis, terrasse)
    merlons(brut, brut.gauche, k(D), k(0), k(U), k(logis), uni((214, 156, 112)))
    merlons(brut, brut.droite, k(U), k(0), k(D), k(logis), brique(83))
    # la cour : râteliers et mannequin d'exercice
    ratelier(brut, k(10), k(42), 7)
    ratelier(brut, k(60), k(40), 6)
    t.gauche(52, 46, 48, 3, 25, uni((132, 88, 58)))
    t.gauche(52, 40, 54, 15, 17, uni((132, 88, 58)))
    t.gauche(53, 43, 51, 9, 20, uni((206, 170, 104)))
    # mur de droite, bas, crénelé
    t.droite(U, D, V, 3, bas, brique(84))
    t.dessus(U - 5, U, D, V, bas, uni((214, 156, 112)))
    merlons(brut, brut.droite, k(U), k(D), k(V), k(bas), brique(85))
    t.gauche(V, 0, U, 3, bas, brique(86))
    t.dessus(0, U, V - 5, V, bas, uni((214, 156, 112)))
    merlons(brut, brut.gauche, k(V), k(0), k(28), k(bas), uni((206, 146, 102)))
    merlons(brut, brut.gauche, k(V), k(72), k(U), k(bas), uni((206, 146, 102)))
    # porte entre deux tours
    for u in (28, 58):
        t.boite(u, u + 14, V - 10, V + 4, 0, 40, brique(87 + u), terrasse)
        merlons(brut, brut.gauche, k(V + 4), k(u), k(u + 16), k(40), uni((206, 146, 102)), 8)
        merlons(brut, brut.droite, k(u + 14), k(V - 10), k(V + 6), k(40), brique(88), 8)
        t.gauche(V + 4, u + 5, u + 9, 22, 32, uni((44, 34, 42)))
    t.gauche(V, 42, 58, 3, 31, brique(90))
    _porte_gauche(brut, k(V), k(50), 20, 24)
    t.dessus(42, 58, V - 6, V, 31, uni((214, 156, 112)))
    ecus(brut, brut.gauche, k(V), (8, 26, 118), 10)
    ecus(brut, brut.droite, k(U), (56, 78, 100), 12)
    # l'étendard, au-dessus de la tour de gauche
    hampe = 78
    t.gauche(V - 2, 34, 36, 40, hampe, uni((120, 80, 52)))
    toile = lambda u, z: np.where((np.hypot(u - 13, (z - 12)) < 6)[..., None], np.array((226, 201, 147.)), np.array((156, 58, 46.))) * (
        0.92 + 0.12 * np.sin(u * 0.47))[..., None]
    t.gauche(V - 2, 36, 54, hampe - 18, hampe - 1, toile)
    t.gauche(V + 15, 41, 59, 0, 2, uni((190, 140, 100)))                  # seuil
    t.dessus(41, 59, V + 3, V + 15, 2, uni((214, 164, 120)))
    _touffes(brut, [(24, 219), (279, 213), (225, 243), (90, 258), (40, 228), (250, 230)])
    return AQ.recadrer(brut.image(), 4)


# ------------------------------------------------------------------ blasons
def figure(t, nom, cx, cy, c, k=1.0):
    p = lambda x, y: (cx + x * k, cy + y * k)
    if nom == "soleil":
        t.ellipse(cx, cy, 3.2 * k, 3.2 * k, c)
        for x, y in ((0, -7), (5, -5), (7, 0), (5, 5), (0, 7), (-5, 5), (-7, 0), (-5, -5)):
            t.ligne(p(x * 0.7, y * 0.7), p(x, y), c)
    elif nom == "croissant":
        return "croissant"
    elif nom == "chevron":
        for d in (-4, 1):
            t.poly([p(-7, 4 + d), p(0, -3 + d), p(7, 4 + d), p(7, 7 + d), p(0, 0 + d), p(-7, 7 + d)], c)
    elif nom == "taureau":
        t.poly([p(-3, -2), p(3, -2), p(2, 6), p(-2, 6)], c)
        t.poly([p(-3, -1), p(-7, -3), p(-7, -7), p(-5, -4), p(3, -3), p(5, -4), p(7, -7), p(7, -3), p(3, -1)], c)
    elif nom == "vague":
        for d in (-4, 1, 6):
            t.poly([p(-8, d), p(-4, d - 3), p(0, d), p(4, d - 3), p(8, d), p(8, d + 1.6), p(4, d - 1), p(0, d + 1.6), p(-4, d - 1), p(-8, d + 1.6)], c)
    elif nom == "barres":
        for x in (-6, -1, 4):
            t.rect(int(cx + x * k), int(cy - 9 * k), int(cx + (x + 1.6) * k), int(cy + 9 * k), c)
    elif nom == "etoile":
        pts = [p(np.sin(i * np.pi / 5) * (8 if i % 2 == 0 else 3.4), -np.cos(i * np.pi / 5) * (8 if i % 2 == 0 else 3.4)) for i in range(10)]
        t.poly(pts, c)
    elif nom == "arbre":
        t.rect(int(cx - 1), int(cy), int(cx + 0.6), int(cy + 7 * k), c)
        t.ellipse(cx, cy - 2.4 * k, 5.4 * k, 4.6 * k, c)
    elif nom == "losange":
        t.poly([p(0, -8), p(6, 0), p(0, 8), p(-6, 0)], c)
        t.poly([p(0, -3.4), p(2.6, 0), p(0, 3.4), p(-2.6, 0)], "guede_2")
    elif nom == "lance":
        t.rect(int(cx - 0.6), int(cy - 3 * k), int(cx + 0.6), int(cy + 9 * k), c)
        t.poly([p(0, -10), p(3, -4), p(0, -1), p(-3, -4)], c)
    return ""


def blason(i):
    fond, ombre, nom, c = BLASONS[i]

    def dessin(t):
        t.ellipse(15.5, 15.5, 13.4, 13.4, "bronze_2")
        t.ellipse(15.5, 15, 13, 12.8, "bronze_4")
        t.ellipse(15.5, 15.5, 11, 11, ombre)
        t.ellipse(15, 14.6, 10.4, 10.2, fond)
        if figure(t, nom, 15.5, 15.5, c) == "croissant":
            t.ellipse(15.5, 15.5, 7, 7, c)
            t.ellipse(18.5, 13.5, 5.8, 5.8, fond)
        for x, y in ((8, 5), (6, 8), (10, 4)):
            t.px(x, y, "bronze_5")
    return dessin


def bouclier(i):
    """Le même, porté au bras : 16 pixels, sa figure réduite à une tache."""
    fond, ombre, nom, c = BLASONS[i]

    def dessin(t):
        t.ellipse(7.5, 7.5, 6.4, 6.4, "bronze_3")
        t.ellipse(7.5, 7.5, 5.2, 5.2, ombre)
        t.ellipse(7, 7, 4.8, 4.8, fond)
        if figure(t, nom, 7.5, 7.5, c, 0.44) == "croissant":
            t.ellipse(7.5, 7.5, 3, 3, c)
            t.ellipse(9, 6.4, 2.3, 2.3, fond)
        t.px(4, 3, "bronze_5")
        t.px(3, 4, "bronze_5")
    return dessin


# ------------------------------------------------------------------ icônes
def visage(humeur):
    """Humeur d'un voisin, de 0 (hostile) à 4 (ami)."""
    peau = ["ocre_rouge_3", "roux_4", "sable_2", "vegetation_4", "vegetation_5"][humeur]
    ombre = ["ocre_rouge_2", "roux_3", "sable_1", "vegetation_3", "vegetation_4"][humeur]

    def dessin(t):
        t.ellipse(9.5, 10, 8, 8, ombre)
        t.ellipse(9, 9.4, 7.4, 7.2, peau)
        for x in (6, 12):
            t.rect(x, 7, x + 1, 9, "nuit_1")
        if humeur == 0:
            t.ligne((4, 4), (8, 6), "nuit_1")
            t.ligne((15, 4), (11, 6), "nuit_1")
        y = [15, 14, 13, 13, 12][humeur]
        c = [-3, -1.5, 0, 1.6, 3][humeur]
        for x in range(-4, 5):
            t.px(int(9.5 + x), int(round(y + c * (1 - (x / 4.0) ** 2))), "nuit_1")
    return dessin


def lame(t, x0, y0, x1, y1):
    t.membre((x0, y0), (x1, y1), 0.9, 0.9, "terre_3")
    dx, dy = np.sign(x1 - x0), np.sign(y1 - y0)
    t.poly([(x1 - dx * 1, y1 - dy * 3), (x1 + dx * 4, y1 + dy * 4), (x1 - dx * 3, y1 - dy * 1)], "bronze_4")
    t.ligne((x1, y1), (x1 + dx * 3, y1 + dy * 3), "bronze_5")


def ic_guerre(t):
    """Deux lances croisées derrière un bouclier."""
    lame(t, 5, 28, 24, 6)
    lame(t, 26, 28, 7, 6)
    t.ellipse(15.5, 19, 7, 7, "bronze_4")
    t.ellipse(15.5, 19, 5.4, 5.4, "garance_2")
    t.ellipse(15.5, 19, 1.8, 1.8, "bronze_5")


def ic_attaque(t):
    """Une troupe en marche : trois lances et trois boucliers, un étendard."""
    for x, y in ((7, 7), (25, 7), (16, 4)):                     # celui du milieu est devant
        cx = x - 1
        t.membre((x + 5, 30), (x + 5, y + 2), 0.6, 0.6, "terre_3")
        t.poly([(x + 3.6, y + 3), (x + 5, y - 3), (x + 6.4, y + 3)], "bronze_5")
        t.poly([(cx - 4, y + 10), (cx + 4, y + 10), (cx + 5, 31), (cx - 5, 31)], "lin_2")
        t.ellipse(cx, y + 7, 3.4, 3.8, "peau_3")
        t.poly([(cx - 4, y + 7), (cx - 4, y + 4), (cx - 2, y + 2), (cx + 2, y + 2), (cx + 4, y + 4), (cx + 4, y + 7), (cx + 2, y + 5.6), (cx - 2, y + 5.6)], "bronze_4")
        t.poly([(cx - 3, y + 2), (cx, y), (cx + 3, y + 2)], "garance_2")
        t.ellipse(cx - 1, y + 17, 4.8, 5, "bronze_3")
        t.ellipse(cx - 1, y + 17, 3.6, 3.8, "garance_2")
        t.px(round(cx - 1), y + 17, "bronze_5")


def ic_soldat(t):
    """Un casque et une lance."""
    t.membre((16, 18), (16, 4), 0.8, 0.8, "terre_3")
    t.poly([(14, 5), (16, 0), (18, 5)], "bronze_5")
    t.ellipse(7.5, 10, 5.6, 6, "peau_4")
    t.poly([(2, 10), (2, 6), (5, 2), (10, 2), (13, 6), (13, 10), (10, 8), (5, 8)], "bronze_4")
    t.poly([(4, 2), (7, 0), (11, 2), (8, 3)], "garance_2")
    t.rect(5, 10, 5, 11, "nuit_1")
    t.rect(9, 10, 9, 11, "nuit_1")
    t.rect(3, 15, 12, 18, "garance_2")


def ic_voisins(t):
    """Deux toits, deux fumées, un chemin entre eux."""
    for x, y, m, r in ((1, 4, "terre_4", "terre_2"), (11, 7, "sable_2", "garance_2")):
        t.rect(x + 1, y + 5, x + 7, y + 10, m)
        t.poly([(x - 1, y + 5), (x + 4, y), (x + 9, y + 5)], r)
        t.rect(x + 3, y + 7, x + 5, y + 10, "nuit_1")
    t.poly([(4, 15), (7, 15), (12, 18), (16, 17), (16, 19), (9, 19)], "sable_3")


def main_(t, x, y, sens, manche):
    t.membre((x, y), (x + sens * 9, y - 3), 3.2, 3.2, manche)
    t.ellipse(x + sens * 12, y - 4, 4.4, 3.8, "peau_4")
    t.ellipse(x + sens * 12, y - 5, 3.4, 2.6, "peau_5")


def ic_alliance(t):
    """Deux mains serrées."""
    main_(t, 2, 21, 1, "garance_2")
    main_(t, 29, 21, -1, "guede_2")
    for x in (13, 15, 17):
        t.ligne((x, 15), (x + 1, 19), "peau_2")
    for x, y in ((15, 5), (9, 7), (22, 7)):
        t.ligne((x, y), (x + (x - 15) // 5, y - 3), "bronze_5")


def ic_cadeau(t):
    """Un coffret noué."""
    t.rect(5, 13, 26, 27, "terre_3")
    t.rect(5, 13, 26, 15, "terre_4")
    t.rect(14, 13, 17, 27, "garance_2")
    t.rect(5, 19, 26, 21, "garance_2")
    t.ellipse(11, 9, 4, 3, "garance_2")
    t.ellipse(20, 9, 4, 3, "garance_2")
    t.ellipse(11, 9, 1.6, 1, "garance_1")
    t.ellipse(20, 9, 1.6, 1, "garance_1")


def ic_commerce(t):
    """Une balance à deux plateaux."""
    t.rect(15, 4, 16, 26, "bronze_3")
    t.rect(10, 26, 21, 28, "bronze_2")
    t.rect(4, 7, 27, 8, "bronze_4")
    for x, c in ((6, "sable_3"), (25, "patine_2")):
        t.ligne((x, 8), (x - 4, 18), "lin_2")
        t.ligne((x, 8), (x + 4, 18), "lin_2")
        t.ellipse(x, 17, 3.4, 2.4, c)
        t.poly([(x - 5, 18), (x + 5, 18), (x + 3, 21), (x - 3, 21)], "bronze_4")


def ic_tribut(t):
    """Une main ouverte où tombent des pièces."""
    t.poly([(3, 20), (12, 19), (26, 17), (28, 19), (19, 26), (8, 27), (3, 26)], "peau_4")
    t.poly([(3, 20), (12, 19), (17, 21), (12, 23), (3, 23)], "peau_5")
    t.rect(0, 19, 4, 28, "garance_2")
    for x, y in ((14, 14), (19, 9), (12, 6)):
        t.ellipse(x, y, 3.4, 3, "bronze_3")
        t.ellipse(x, y - 0.6, 2.6, 2, "bronze_5")


def ic_paix(t):
    """Un rameau d'olivier."""
    t.membre((5, 27), (25, 5), 0.9, 0.7, "terre_2")
    for i in range(5):
        x, y = 8 + i * 4, 23 - i * 4.4
        t.ellipse(x - 3, y - 2, 3.4, 2, "vegetation_4")
        t.ellipse(x + 4, y + 2, 3.4, 2, "vegetation_3")
    t.ellipse(18, 19, 2, 2.4, "vegetation_1")


def ic_piller(t):
    """Un sac de grain qu'on emporte."""
    lame(t, 27, 29, 21, 5)
    t.poly([(6, 12), (18, 12), (23, 20), (21, 28), (4, 28), (2, 20)], "sable_2")
    t.poly([(6, 12), (12, 12), (9, 20), (10, 28), (4, 28), (2, 20)], "sable_3")
    t.rect(8, 9, 16, 11, "terre_2")
    t.poly([(7, 4), (12, 7), (17, 4), (16, 9), (8, 9)], "sable_2")


def ic_soumettre(t):
    """Une ville sous un étendard."""
    t.rect(3, 19, 28, 28, "terre_4")
    for x in (3, 10, 17, 24):
        t.rect(x, 16, x + 4, 19, "terre_4")
    t.rect(13, 22, 18, 28, "nuit_1")
    t.rect(15, 2, 16, 18, "terre_2")
    t.poly([(17, 3), (28, 5), (24, 8), (28, 12), (17, 12)], "garance_2")
    t.ellipse(21, 7.6, 1.6, 1.6, "bronze_5")


def ic_milice(t):
    """Une fourche et un gourdin brandis : le peuple se lève."""
    t.membre((9, 29), (9, 12), 1, 1, "terre_3")
    for x in (5, 9, 13):
        t.rect(x, 3, x + 1, 11, "gris_4")
    t.rect(5, 11, 14, 12, "gris_4")
    t.membre((22, 28), (24, 8), 1.4, 3.2, "terre_3")
    t.ellipse(9, 22, 3.6, 3.2, "peau_4")
    t.ellipse(22.6, 22, 3.6, 3.2, "peau_3")


ICONES = {"guerre": ic_guerre, "attaque": ic_attaque, "alliance": ic_alliance, "cadeau": ic_cadeau, "commerce": ic_commerce,
          "tribut": ic_tribut, "paix": ic_paix, "piller": ic_piller, "soumettre": ic_soumettre, "milice": ic_milice}


def ecrire(img, rel):
    os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
    img.save(os.path.join(ASSETS, rel))
    ECRITS.append(rel)


def main():
    P.update(json.load(open(AQ.AB.PAL_ANTIQ, encoding="utf-8")) and {
        k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
        for k, v in json.load(open(AQ.AB.PAL_ANTIQ, encoding="utf-8"))["couleurs"].items()})
    for d in ("ui/voisins", "sprites/guerre"):
        os.makedirs(os.path.join(ASSETS, d), exist_ok=True)
    ecrire(caserne(), "sprites/antiquite/caserne.png")
    for i in range(len(BLASONS)):
        for rel, f, cote in (("ui/voisins/blason_%d.png" % i, blason(i), 32), ("sprites/guerre/bouclier_%d.png" % i, bouclier(i), 16)):
            icone(rel, f, cote)
            ECRITS.append(rel)
    for n in range(5):
        icone("ui/voisins/humeur_%d.png" % n, visage(n))
        ECRITS.append("ui/voisins/humeur_%d.png" % n)
    for nom, f, cote in [(n, f, 32) for n, f in ICONES.items()] + [("soldat", ic_soldat, 20), ("voisins", ic_voisins, 20)]:
        icone("ui/voisins/%s.png" % nom, f, cote)
        ECRITS.append("ui/voisins/%s.png" % nom)
    for f in (AQ.PAL_PL, AQ.AB.PAL_ANTIQ):               # déclarées aux palettes de l'âge (tests/test_assets.gd)
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(ECRITS))
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(ECRITS), "images")


if __name__ == "__main__":
    main()
