#!/usr/bin/env python3
"""Assets des bâtiments de la préhistoire : façade, intérieur et postes de travail.

Chaque bâtiment a deux images de même taille, ancrées en bas au centre : la façade (vue de
dehors) et l'intérieur (révélé quand le personnage entre, la façade devenant transparente).
Les postes (couche, foyer, établi) sont des objets interactifs à part, posés dedans.

Ordre réel : abri de branches (~400 000 ans), tente de peaux sur armature (~18 000 ans,
Mezhyrich), maison en torchis (~7 500 ans, maisons longues du Néolithique).

Usage : python3 outils/assets_batiments.py   (depuis la racine du projet)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import BAYER, contour, disque, nouvelle, px, rect, sauver  # noqa: E402


def _sol_interieur(img, w, h, c1="terre_1", c2="terre_2"):
    """Sol de terre battue, deux lignes en bas de l'image."""
    rect(img, 2, h - 2, w - 3, h - 1, c1)
    for x in range(2, w - 2, 3):
        px(img, x, h - 2, c2)


def _branche(img, x0, y0, x1, y1, c):
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    for k in range(n + 1):
        px(img, round(x0 + (x1 - x0) * k / n), round(y0 + (y1 - y0) * k / n), c)


# ---------------------------------------------------------------- abri de branches
def abri_branches():
    w, h = 56, 40
    cx, base = w // 2, h - 1
    rng = random.Random(4001)

    def armature(img, c):
        for k in range(-6, 7, 2):
            _branche(img, cx + k * 3, base, cx + k // 2, 6, c)

    # façade : dôme de branches couvert de feuillage, entrée sombre
    img = nouvelle(w, h)
    for y in range(8, h):
        t = (y - 6) / (h - 6)
        demi = int(4 + t ** 0.6 * 22)
        for x in range(cx - demi, cx + demi + 1):
            c = "vegetation_1" if BAYER[y % 4][x % 4] < 8 else "vegetation_2"
            if (x + y) % 7 == 0:
                c = "vegetation_3"
            px(img, x, y, c)
    armature(img, "terre_1")
    for _ in range(40):
        x, y = rng.randint(cx - 18, cx + 18), rng.randint(12, h - 4)
        if img.getpixel((x, y))[3]:
            px(img, x, y, "vegetation_3" if rng.random() < 0.5 else "vegetation_0")
    disque(img, cx, base, 6, 13, "nuit_1")
    rect(img, cx - 6, base - 1, cx + 6, base, "nuit_1")
    _branche(img, cx - 2, 2, cx + 1, 9, "terre_2")
    _branche(img, cx + 3, 3, cx, 9, "terre_2")
    contour(img, 0, 0, w, h)
    sauver(img, "sprites/abri_branches.png")

    # intérieur : la même voûte vue du dedans, ombre et lumière filtrée
    img = nouvelle(w, h)
    for y in range(8, h):
        t = (y - 6) / (h - 6)
        demi = int(4 + t ** 0.6 * 22)
        for x in range(cx - demi, cx + demi + 1):
            px(img, x, y, "nuit_2" if BAYER[y % 4][x % 4] < 12 else "vegetation_0")
    armature(img, "terre_2")
    for _ in range(18):
        x, y = rng.randint(cx - 16, cx + 16), rng.randint(14, h - 6)
        if img.getpixel((x, y))[3]:
            px(img, x, y, "vegetation_4")
    _sol_interieur(img, w, h)
    contour(img, 0, 0, w, h)
    sauver(img, "sprites/abri_branches_interieur.png")


# ---------------------------------------------------------------- tente de peaux
def tente_peaux():
    w, h = 64, 48
    cx, base = w // 2, h - 1

    def perches(img, c):
        for k in (-3, -1, 1, 3):
            _branche(img, cx + k * 9, base, cx - k, 1, c)

    img = nouvelle(w, h)
    # cône de peaux cousues : bandes de teintes différentes, coutures claires
    for y in range(6, h):
        t = (y - 5) / (h - 5)
        demi = int(2 + t * 27)
        bande = (y // 7) % 3
        for x in range(cx - demi, cx + demi + 1):
            c = ("terre_3", "sable_1", "terre_2")[bande]
            if x < cx - demi + 3:
                c = "terre_1"
            elif x > cx + demi - 2:
                c = "terre_2"
            px(img, x, y, c)
        if y % 7 == 0:
            for x in range(cx - demi + 1, cx + demi, 2):
                px(img, x, y, "sable_3")
    perches(img, "terre_1")
    # porte : rabat relevé, entrée sombre
    for y in range(base - 18, base + 1):
        demi = max(1, (y - (base - 18)) // 3)
        rect(img, cx - demi, y, cx + demi, y, "nuit_1")
    for y in range(base - 14, base - 4):
        px(img, cx + 7 + (base - y) // 5, y, "terre_4")
    # lest de pierres au pied
    for x in range(cx - 26, cx + 27, 5):
        rect(img, x, base - 1, x + 2, base, "pierre_1")
        px(img, x + 1, base - 1, "pierre_2")
    contour(img, 0, 0, w, h)
    sauver(img, "sprites/tente_peaux.png")

    img = nouvelle(w, h)
    for y in range(6, h):
        t = (y - 5) / (h - 5)
        demi = int(2 + t * 27)
        for x in range(cx - demi, cx + demi + 1):
            px(img, x, y, "terre_1" if BAYER[y % 4][x % 4] < 10 else "nuit_2")
        if y % 7 == 0:
            for x in range(cx - demi + 1, cx + demi, 3):
                px(img, x, y, "terre_2")
    perches(img, "terre_3")
    # trou de fumée : un peu de ciel au sommet
    rect(img, cx - 1, 6, cx + 1, 8, "ciel_3")
    _sol_interieur(img, w, h)
    contour(img, 0, 0, w, h)
    sauver(img, "sprites/tente_peaux_interieur.png")


# ---------------------------------------------------------------- maison en torchis
def maison_torchis():
    w, h = 96, 64
    cx, base = w // 2, h - 1
    toit_bas = 30          # bas du toit (haut des murs)
    rng = random.Random(4003)

    def toit(img, couleurs):
        for y in range(2, toit_bas + 1):
            t = (y - 2) / (toit_bas - 2)
            demi = int(6 + t * 44)
            for x in range(cx - demi, cx + demi + 1):
                c = couleurs[0] if (x + (y // 2)) % 4 else couleurs[1]
                if y >= toit_bas - 1:
                    c = couleurs[2]
                px(img, x, y, c)
        # faîtage
        rect(img, cx - 6, 1, cx + 6, 2, couleurs[2])

    img = nouvelle(w, h)
    # murs de torchis sur clayonnage : argile claire, traces des branches tressées dessous
    rect(img, 8, toit_bas, w - 9, base, "sable_2")
    for _ in range(140):
        x, y = rng.randint(9, w - 10), rng.randint(toit_bas + 1, base - 1)
        px(img, x, y, "sable_1" if rng.random() < 0.6 else "terre_3")
    for y in range(toit_bas + 4, base - 2, 6):
        for x in range(10, w - 10, 2):
            if rng.random() < 0.18:
                px(img, x, y, "terre_3")
    # poteaux d'angle et sablière
    for x in (8, 9, w - 10, w - 9, cx - 22, cx + 22):
        rect(img, x, toit_bas, x, base, "terre_1")
    # porte et petite ouverture
    rect(img, cx - 5, base - 18, cx + 5, base, "nuit_1")
    rect(img, cx - 6, base - 19, cx + 6, base - 19, "terre_1")
    rect(img, cx + 28, toit_bas + 8, cx + 32, toit_bas + 11, "nuit_1")
    # soubassement de pierres
    for x in range(8, w - 8, 4):
        rect(img, x, base - 1, x + 2, base, "pierre_1")
    toit(img, ("sable_3", "terre_3", "terre_2"))
    contour(img, 0, 0, w, h)
    sauver(img, "sprites/maison_torchis.png")

    img = nouvelle(w, h)
    rect(img, 8, toit_bas, w - 9, base, "terre_2")
    for y in range(toit_bas + 1, base):
        for x in range(9, w - 9):
            if BAYER[y % 4][x % 4] < 4:
                px(img, x, y, "terre_1")
    toit(img, ("terre_1", "nuit_2", "terre_1"))
    # charpente : poteaux, entrait, chevrons
    for x in (8, w - 9, cx - 22, cx + 22, cx):
        rect(img, x, toit_bas - (24 if x == cx else 0), x + 1, base, "terre_3")
    rect(img, 10, toit_bas, w - 11, toit_bas + 1, "terre_3")
    for k in range(-40, 41, 10):
        _branche(img, cx + k, toit_bas - 1, cx + k // 6, 4, "terre_2")
    # petite fenêtre : la lumière du dehors
    rect(img, cx + 28, toit_bas + 8, cx + 32, toit_bas + 11, "ciel_3")
    # étagère avec pots... pas encore : poterie non découverte ; paniers tressés
    for x in (14, 20):
        rect(img, x, base - 7, x + 4, base - 2, "sable_3")
        rect(img, x, base - 7, x + 4, base - 7, "terre_3")
    _sol_interieur(img, w, h)
    contour(img, 0, 0, w, h)
    sauver(img, "sprites/maison_torchis_interieur.png")


# ---------------------------------------------------------------- postes de travail
def postes():
    # couche de feuilles et d'herbes sèches
    img = nouvelle(24, 8)
    for x in range(1, 23):
        top = 3 + (1 if x in (1, 2, 21, 22) else 0) + (x % 3 == 0)
        rect(img, x, top, x, 7, "vegetation_1" if x % 2 else "sable_3")
        px(img, x, top, "vegetation_3" if x % 4 else "sable_2")
    contour(img, 0, 0, 24, 8)
    sauver(img, "sprites/couche_feuilles.png")
    # couche de fourrures
    img = nouvelle(24, 8)
    for x in range(1, 23):
        top = 3 + (1 if x in (1, 22) else 0)
        rect(img, x, top, x, 7, "terre_2" if x < 13 else "sable_1")
        if x % 3 == 0:
            px(img, x, top, "terre_4")
    rect(img, 2, 6, 21, 7, "terre_1")
    contour(img, 0, 0, 24, 8)
    sauver(img, "sprites/couche_peaux.png")
    # foyer intérieur : cercle de pierres, braises et petites flammes (3 images)
    img = nouvelle(16 * 3, 16)
    for f in range(3):
        ox = f * 16
        rect(img, 2, 13, 13, 15, "pierre_1", ox)
        for x in (2, 5, 9, 12):
            rect(img, x, 12, x + 1, 13, "pierre_2", ox)
        rect(img, 4, 12, 11, 12, "terre_1", ox)
        for (fx, fy) in [(7 + f % 2, 6 + f), (5, 9 - f % 2), (10, 8 + (f + 1) % 2)]:
            for y in range(fy, 12):
                ln = (y - fy) // 3
                for x in range(fx - ln, fx + ln + 1):
                    px(img, x, y, "feu_2" if y > 9 else "feu_1", ox)
        px(img, 6 + f, 11, "feu_3", ox)
    sauver(img, "sprites/foyer_hutte.png")
    # établi de taille : bloc de pierre plate, percuteur et éclats
    img = nouvelle(24, 16)
    rect(img, 2, 8, 21, 15, "pierre_1")
    rect(img, 2, 8, 21, 9, "pierre_2")
    rect(img, 4, 6, 7, 7, "pierre_2")       # percuteur
    for x in (12, 15, 18):
        px(img, x, 7, "ciel_4")             # éclats de silex
        px(img, x + 1, 7, "nuit_2")
    contour(img, 0, 0, 24, 16)
    sauver(img, "sprites/etabli_taille.png")
    # argile au bord de l'eau
    img = nouvelle(16, 8)
    disque(img, 8, 7, 6, 3, "terre_3")
    disque(img, 7, 6, 3, 1, "sable_1")
    px(img, 11, 5, "sable_2")
    contour(img, 0, 0, 16, 8)
    sauver(img, "sprites/argile_sol.png")
    # picto de la branche « Habitat » : une hutte
    img = nouvelle(12, 12)
    for y in range(2, 11):
        demi = (y - 1) // 2 + 1
        rect(img, 6 - demi, y, 5 + demi, y, "sable_1")
    rect(img, 5, 7, 6, 10, "nuit_1")
    _branche(img, 4, 0, 6, 3, "terre_3")
    _branche(img, 7, 0, 5, 3, "terre_3")
    sauver(img, "ui/branche_habitat.png")


def tout():
    abri_branches()
    tente_peaux()
    maison_torchis()
    postes()
    print("Assets des bâtiments générés.")


if __name__ == "__main__":
    tout()
