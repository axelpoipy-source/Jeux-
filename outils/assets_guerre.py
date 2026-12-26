#!/usr/bin/env python3
"""Voisins, casernes et guerre (demande d'Axel du 24/12, docs/diplomatie.md) : la caserne (murs de briques
crénelés, porte à deux tours, cour avec râteliers de lances) et les boucliers portés par les
voisins. Les images de leurs fenêtres (blasons, visages, icônes) : outils/assets_voisins.py.

PixelLab étant épuisé, la caserne est dessinée avec le moteur de outils/assets_age_bronze.py. À refaire avec PixelLab quand le crédit revient.

Usage : python3 outils/assets_guerre.py   puis assets_chantiers.py et emprises.py (dans cet ordre).
"""
import json
import os

import numpy as np

from assets_age_bronze import AQ, ASSETS, Iso, _porte_gauche, _touffes, briques, planches, terrasse, uni
from assets_mises_a_jour import P, Toile, icone

ECRITS = []

# fond du bouclier, son ombre, sa figure et la couleur de la figure ; le premier est celui du joueur
BLASONS = [
    ("garance_2", "garance_1", "soleil", "sable_3"),
    ("guede_3", "guede_2", "croissant", "lin_4"),
    ("vegetation_3", "vegetation_2", "chevron", "sable_3"),
    ("lin_4", "lin_2", "taureau", "brun_2"),
    ("patine_2", "patine_1", "vague", "lin_4"),
    ("sable_2", "sable_1", "barres", "garance_1"),
    ("guede_1", "nuit_1", "etoile", "lin_4"),
    ("terre_4", "terre_3", "arbre", "vegetation_1"),
    ("guede_2", "guede_1", "losange", "bronze_5"),
    ("gris_4", "gris_3", "lance", "nuit_1"),
]


SUR_LIN = (2, 4, 7, 9)      # étendards de lin (data/diplomatie.json « troupe » « couleurs » : ces camps se battent en blanc)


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


# ------------------------------------------------------------------ boucliers portés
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


def bouclier(i):
    """Le bouclier d'un voisin, porté au bras : 16 pixels, sa figure réduite à une tache."""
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


def etendard(i):
    """L'étendard d'un camp : une hampe, une étoffe frangée à son blason, quatre images où elle flotte."""
    fond, ombre, nom, c = BLASONS[i]
    if i in SUR_LIN:                      # vert, brun ou gris se perdraient dans l'herbe : l'étoffe est de lin, comme leurs habits
        fond, ombre, c = "lin_4", "lin_2", ombre
    l, h, n = 32, 88, 4
    t = Toile(P, 26, 28)
    t.rect(0, 0, 25, 27, fond)
    t.rect(0, 0, 25, 1, ombre)
    t.rect(0, 25, 25, 27, ombre)
    if figure(t, nom, 12.5, 13, c, 1.0) == "croissant":
        t.ellipse(12, 13, 7, 7, c)
        t.ellipse(15.5, 10.5, 5.6, 5.6, fond)
    etoffe = np.array(t.img.convert("RGBA"))[:28, :26]
    feuille = np.zeros((h, l * n, 4), np.uint8)
    for k in range(n):
        im = np.zeros((h, l, 4), np.uint8)
        im[4:, 3:5] = P["terre_4"]
        im[4:, 3] = P["terre_2"]
        im[0:5, 2:6] = P["bronze_4"]
        im[1:4, 3:5] = P["bronze_5"]
        for x in range(26):
            phase = x * 0.42 - k * np.pi / 2
            dy = int(round(np.sin(phase) * 2.4 * min(1.0, x / 12)))
            col = etoffe[:, x].copy()
            if np.cos(phase) < -0.35:                 # le creux du pli
                col[:, :3] = np.where((col[:, :3] == np.array(P[fond][:3])).all(1)[:, None], np.array(P[ombre][:3]), col[:, :3])
            im[8 + dy:36 + dy, 5 + x] = col
        op = im[..., 3] > 0
        bord = np.zeros_like(op)
        bord[1:] |= op[:-1]; bord[:-1] |= op[1:]; bord[:, 1:] |= op[:, :-1]; bord[:, :-1] |= op[:, 1:]
        im[bord & ~op] = P["nuit_1"]
        feuille[:, k * l:(k + 1) * l] = im
    from PIL import Image
    return Image.fromarray(feuille)


def ecrire(img, rel):
    os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
    img.save(os.path.join(ASSETS, rel))
    ECRITS.append(rel)


def main():
    P.update(json.load(open(AQ.AB.PAL_ANTIQ, encoding="utf-8")) and {
        k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
        for k, v in json.load(open(AQ.AB.PAL_ANTIQ, encoding="utf-8"))["couleurs"].items()})
    os.makedirs(os.path.join(ASSETS, "sprites/guerre"), exist_ok=True)
    ecrire(caserne(), "sprites/antiquite/caserne.png")
    for i in range(len(BLASONS)):
        icone("sprites/guerre/bouclier_%d.png" % i, bouclier(i), 16)
        ECRITS.append("sprites/guerre/bouclier_%d.png" % i)
        ecrire(etendard(i), "sprites/guerre/etendard_%d.png" % i)
    for f in (AQ.PAL_PL, AQ.AB.PAL_ANTIQ):               # déclarées aux palettes de l'âge (tests/test_assets.gd)
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] = sorted(set(d["assets"]) | set(ECRITS))
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    print(len(ECRITS), "images")


if __name__ == "__main__":
    main()
