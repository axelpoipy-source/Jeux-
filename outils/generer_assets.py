#!/usr/bin/env python3
"""Génère les assets provisoires de la tranche 0 à partir de la palette de l'âge.

Ces images remplacent les vrais assets en attendant la production artistique
(voir docs/direction-artistique.md, « Production des assets »). Toutes les
couleurs viennent de data/palettes/prehistoire.json ; la génération est
déterministe (graine fixe) pour que le dépôt reste stable.

Usage : python3 outils/generer_assets.py   (depuis la racine du projet)
Dépendance : Pillow (outil de développement seulement, pas embarqué dans le jeu).
"""
import json
import math
import os
import random

from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(RACINE, "assets")

with open(os.path.join(RACINE, "data", "palettes", "prehistoire.json"), encoding="utf-8") as f:
    _pal = json.load(f)["couleurs"]
P = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in _pal.items()}
VIDE = (0, 0, 0, 0)


def nouvelle(w, h):
    return Image.new("RGBA", (w, h), VIDE)


def px(img, x, y, c, ox=0, oy=0):
    x += ox
    y += oy
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), P[c] if isinstance(c, str) else c)


def rect(img, x0, y0, x1, y1, c, ox=0, oy=0):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px(img, x, y, c, ox, oy)


def contour(img, x0, y0, w, h, c="nuit_1"):
    """Ajoute un contour de 1 px autour des pixels opaques d'un cadre."""
    src = img.copy()
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            if src.getpixel((x, y))[3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if x0 <= nx < x0 + w and y0 <= ny < y0 + h and src.getpixel((nx, ny))[3] != 0:
                    img.putpixel((x, y), P[c])
                    break


def sauver(img, chemin):
    chemin = os.path.join(ASSETS, chemin)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    img.save(chemin)


# ---------------------------------------------------------------- personnage
def humain(fichier="sprites/humain.png", cheveux="nuit_2", tunique="terre_2", ombre="terre_1", bas_tunique="terre_3", enfant=False):
    W = 32
    img = nouvelle(W * 6, W * 3)
    # (décalage jambe avant, jambe arrière, balancement bras, rebond)
    marche = [(2, -2, 2, 0), (1, -1, 1, -1), (0, 0, 0, 0), (-2, 2, -2, 0), (-1, 1, -1, -1), (0, 0, 0, 0)]
    # un enfant : jambes et buste plus courts, tête de même taille
    dj = 3 if enfant else 0      # raccourcit les jambes
    dt = 3 if enfant else 0      # raccourcit le buste
    dy = dj + dt                 # abaisse le haut du corps

    def corps(ox, oy, ja, jb, bras, rebond, penche=0, bras_avant=0):
        b = rebond
        rect(img, 13 + jb, 24 + b + dj, 14 + jb, 30, ombre if enfant else "terre_1", ox, oy)
        rect(img, 17 + ja, 24 + b + dj, 18 + ja, 30, "terre_2", ox, oy)
        px(img, 19 + ja, 30, "terre_2", ox, oy)
        px(img, 15 + jb, 30, "terre_1", ox, oy)
        t = 14 + b + penche + dy
        rect(img, 12, t, 19, 23 + b + dj, tunique, ox, oy)
        rect(img, 18, t, 19, 23 + b + dj, ombre, ox, oy)
        rect(img, 12, 22 + b + dj, 19, 23 + b + dj, bas_tunique, ox, oy)
        rect(img, 11, t + 1 - bras // 2, 11, t + 5 - bras // 2 - (1 if enfant else -1), "terre_3", ox, oy)
        if bras_avant:
            rect(img, 20, t + 2, 20 + bras_avant, t + 3, "terre_4", ox, oy)
        else:
            rect(img, 20, t + 1 + bras // 2, 20, t + 5 + bras // 2 - (1 if enfant else -1), "terre_4", ox, oy)
        h = 6 + b + penche + dy
        rect(img, 13, h, 19, h + 7, "terre_4", ox, oy)
        rect(img, 12, h, 19, h + 2, cheveux, ox, oy)
        rect(img, 12, h, 13, h + 6, cheveux, ox, oy)
        px(img, 18, h + 4, "nuit_1", ox, oy)
        px(img, 19, h + 6, "terre_3", ox, oy)

    for i in range(2):
        corps(i * W, 0, 0, 0, 0, i)
    for i, (ja, jb, bras, reb) in enumerate(marche):
        corps(i * W, W, ja, jb, bras, reb)
    for i, (penche, avant) in enumerate([(0, 4), (3, 6), (1, 2)]):
        corps(i * W, 2 * W, 0, 0, 0, 0, penche, avant)
    for ligne in range(3):
        for col in range(6):
            contour(img, col * W, ligne * W, W, W)
    sauver(img, fichier)


def tribu():
    humain()
    humain("sprites/humain_b.png", cheveux="terre_3", tunique="terre_3", ombre="terre_2", bas_tunique="terre_4")
    humain("sprites/humain_c.png", cheveux="terre_1", tunique="vegetation_2", ombre="vegetation_1", bas_tunique="terre_2")
    humain("sprites/enfant.png", cheveux="nuit_2", tunique="terre_3", ombre="terre_2", bas_tunique="terre_4", enfant=True)


def etranger():
    """L'inconnu rencontré en exploration : silhouette assise près d'un petit feu de braises."""
    W = 32
    img = nouvelle(W * 2, W)
    for f in range(2):
        ox = f * W
        rect(img, 10, 24, 19, 30, "terre_1", ox)          # jambes repliées
        rect(img, 11, 15, 18, 24, "pierre_1", ox)         # cape grise
        rect(img, 17, 15, 18, 24, "nuit_2", ox)
        rect(img, 12, 7 + f, 18, 14, "terre_4", ox)       # tête qui oscille
        rect(img, 11, 7 + f, 18, 9 + f, "terre_1", ox)
        px(img, 17, 11 + f, "nuit_1", ox)
        rect(img, 22, 29, 27, 30, "terre_1", ox)          # bâton posé
        px(img, 24 + f, 28, "pierre_2", ox)               # fumée froide
        contour(img, ox, 0, W, W)
    sauver(img, "sprites/etranger.png")


# ---------------------------------------------------------------- objets
def silex():
    img = nouvelle(16, 16)
    rect(img, 5, 11, 11, 14, "pierre_1")
    rect(img, 6, 10, 9, 10, "pierre_2")
    rect(img, 6, 11, 8, 12, "pierre_2")
    px(img, 10, 13, "nuit_2")
    contour(img, 0, 0, 16, 16)
    sauver(img, "sprites/silex_sol.png")


def branches():
    img = nouvelle(16, 16)
    for x in range(2, 14):
        px(img, x, 13 - (x - 2) // 5, "terre_2")
    for x in range(4, 12):
        px(img, x, 14, "terre_1")
    px(img, 8, 11, "terre_3")
    px(img, 9, 10, "terre_3")
    contour(img, 0, 0, 16, 16)
    sauver(img, "sprites/branches_sol.png")


def arbre():
    W, H = 48, 64
    img = nouvelle(W * 2, H)
    rng = random.Random(7)
    taches = [(rng.randint(8, 39), rng.randint(6, 36), rng.randint(5, 9)) for _ in range(14)]
    for f in range(2):
        ox = f * W
        rect(img, 21, 36, 26, 62, "terre_1", ox)
        rect(img, 21, 36, 22, 62, "terre_2", ox)
        rect(img, 18, 61, 29, 63, "terre_1", ox)
        for (cx, cy, r) in taches:
            dx = (1 if f else 0) if cy < 20 else 0
            for y in range(cy - r, cy + r + 1):
                for x in range(cx - r, cx + r + 1):
                    if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                        teinte = "vegetation_2" if y > cy - r // 3 else "vegetation_3"
                        if y > 30:
                            teinte = "vegetation_1"
                        px(img, x + dx, y, teinte, ox)
        contour(img, ox, 0, W, H)
    sauver(img, "sprites/arbre.png")


def buisson():
    img = nouvelle(32 * 2, 32)
    for f in range(2):
        ox = f * 32
        for y in range(14, 31):
            for x in range(4, 28):
                d = ((x - 16) / 12) ** 2 + ((y - 24) / 9) ** 2
                if d <= 1:
                    px(img, x + (1 if f and y < 20 else 0), y, "vegetation_2" if y > 21 else "vegetation_3", ox)
        for (bx, by) in [(9, 20), (14, 18), (20, 21), (12, 25), (22, 26), (17, 24)]:
            px(img, bx, by, "ciel_1", ox)
            px(img, bx + 1, by, "ciel_2", ox)
        contour(img, ox, 0, 32, 32)
    sauver(img, "sprites/buisson_baies.png")


def lapin():
    img = nouvelle(16 * 2, 16 * 2)
    poses = [(0, 0), (0, 1), (1, 0), (-1, 1)]
    for i, (saut, oreille) in enumerate(poses):
        ox, oy = (i % 2) * 16, (i // 2) * 16
        rect(img, 4, 10 - saut, 10, 14 - saut, "pierre_1", ox, oy)
        rect(img, 9, 8 - saut, 12, 11 - saut, "pierre_1", ox, oy)
        rect(img, 10, 4 - saut + oreille, 10, 7 - saut, "pierre_2", ox, oy)
        px(img, 11, 9 - saut, "nuit_1", ox, oy)
        px(img, 3, 11 - saut, "ciel_4", ox, oy)
        rect(img, 5, 14 - saut, 6, 15 - saut, "pierre_2", ox, oy)
        contour(img, ox, oy, 16, 16)
    sauver(img, "sprites/lapin.png")


def point_eau():
    img = nouvelle(32 * 2, 16)
    for f in range(2):
        ox = f * 32
        rect(img, 0, 10, 31, 15, "eau_1", ox)
        for x in range(0, 32, 6):
            rect(img, x + f * 3, 11, x + f * 3 + 2, 11, "eau_2", ox)
        for x in (3, 27):
            rect(img, x, 3, x, 10, "vegetation_3", ox)
            px(img, x + (1 if f else -1), 2, "vegetation_4", ox)
    sauver(img, "sprites/point_eau.png")


def feu():
    img = nouvelle(32 * 3, 32)
    flammes = [
        [(15, 14), (16, 12), (17, 15), (13, 17), (19, 17)],
        [(16, 13), (15, 11), (18, 16), (14, 16), (18, 18)],
        [(16, 12), (17, 14), (14, 15), (19, 16), (12, 18)],
    ]
    for f in range(3):
        ox = f * 32
        # bûches
        rect(img, 8, 27, 23, 29, "terre_1", ox)
        rect(img, 11, 25, 20, 26, "terre_2", ox)
        rect(img, 7, 30, 24, 31, "pierre_1", ox)
        # flammes
        for (fx, fy) in flammes[f]:
            for y in range(fy, 26):
                largeur = max(0, (y - fy) // 3)
                for x in range(fx - largeur, fx + largeur + 1):
                    c = "feu_2" if y > 21 and abs(x - 16) < 3 else "feu_1"
                    px(img, x, y, c, ox)
        for (bx, by) in [(10, 26), (21, 26), (15 + f, 27)]:
            px(img, bx, by, "feu_3", ox)
        # fumée
        for k in range(3):
            px(img, 16 + ((k + f) % 2), 9 - k * 3 + f, "pierre_2", ox)
    sauver(img, "sprites/feu_camp.png")


# ---------------------------------------------------------------- traces et décor
def props():
    img = nouvelle(32, 16)
    rect(img, 10, 9, 21, 15, "terre_1")
    rect(img, 10, 9, 21, 9, "terre_3")
    rect(img, 12, 10, 13, 10, "terre_2")
    contour(img, 0, 0, 32, 16)
    sauver(img, "props/souche.png")

    img = nouvelle(32, 8)
    rect(img, 6, 5, 25, 7, "pierre_1")
    for x in (8, 13, 18, 23):
        px(img, x, 4, "pierre_2")
    px(img, 15, 6, "nuit_2")
    sauver(img, "props/cendres.png")

    img = nouvelle(32, 16)
    for y in range(10, 16):
        for x in range(6, 26):
            if ((x - 16) / 10) ** 2 + ((y - 15) / 5) ** 2 <= 1:
                px(img, x, y, "vegetation_1" if y > 12 else "vegetation_2")
    contour(img, 0, 0, 32, 16)
    sauver(img, "props/buisson_cueilli.png")

    img = nouvelle(16, 8)
    for (x, y) in [(2, 6), (5, 7), (7, 5), (10, 7), (13, 6), (8, 7)]:
        px(img, x, y, "pierre_2")
        px(img, x + 1, y, "pierre_1")
    sauver(img, "props/eclats_debitage.png")

    img = nouvelle(32, 8)
    for x in range(3, 29, 4):
        rect(img, x, 4, x + 2, 7, "pierre_1")
        px(img, x, 4, "pierre_2")
    sauver(img, "props/foyer_pierres.png")

    img = nouvelle(32, 8)
    rect(img, 6, 4, 21, 6, "terre_2")
    rect(img, 22, 3, 26, 6, "terre_4")
    rect(img, 22, 3, 26, 4, "nuit_2")
    rect(img, 3, 6, 6, 7, "terre_1")
    contour(img, 0, 0, 32, 8)
    sauver(img, "props/corps.png")

    # décor : versions désaturées, sans contour (règle du plan d'interaction)
    img = nouvelle(32, 24)
    for y in range(6, 24):
        for x in range(2, 30):
            if ((x - 16) / 14) ** 2 + ((y - 24) / 17) ** 2 <= 1:
                px(img, x, y, "pierre_1" if y > 12 else "ciel_2")
    rect(img, 8, 7, 18, 9, "vegetation_2")
    sauver(img, "props/rocher.png")

    img = nouvelle(16, 8)
    for (x, c) in [(2, "ciel_3"), (6, "ciel_4"), (10, "ciel_3"), (13, "ciel_2")]:
        rect(img, x, 4, x, 7, "vegetation_2")
        px(img, x, 3, c)
    sauver(img, "props/fleurs.png")

    img = nouvelle(16 * 2, 24)
    for f in range(2):
        for x in (3, 7, 11):
            for y in range(6 + x % 4, 24):
                dx = (1 if f and y < 12 else 0)
                px(img, x + dx, y, "vegetation_2", f * 16)
            px(img, x + (1 if f else 0), 5 + x % 4, "terre_2", f * 16)
    sauver(img, "props/roseaux.png")


# ---------------------------------------------------------------- fonds
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def silhouette(img, hauteurs, couleur, crete=None, lumiere=None, bas=270):
    """Remplit sous un profil. lumiere : couleur des pentes tournées vers le soleil levant (à droite)."""
    n = len(hauteurs)
    for x, h in enumerate(hauteurs):
        pente = hauteurs[min(x + 8, n - 1)] - hauteurs[max(x - 8, 0)]
        for y in range(max(0, h), bas):
            c = couleur
            if lumiere and pente > 2 and y < h + min(10, pente // 2) and (y - h < 2 or BAYER[y % 4][x % 4] < 10):
                c = lumiere
            img.putpixel((x, y), P[c])
        if crete and 0 <= h < img.height:
            img.putpixel((x, h), P[crete])


def arbres_lointains(img, rng, hauteurs, densite, couleur, taille=(4, 8)):
    for _ in range(densite):
        x = rng.randint(4, 475)
        h = hauteurs[x]
        r = rng.randint(*taille)
        for y in range(h - 2 * r, h + 2):
            for xx in range(x - r, x + r + 1):
                if 0 <= xx < 480 and 0 <= y < 270 and ((xx - x) / r) ** 2 + ((y - h + r) / (r * 1.4)) ** 2 <= 1:
                    img.putpixel((xx, y), P[couleur])


def ciel():
    W, H = 480, 270
    img = nouvelle(W, H)
    bandes = ["ciel_1", "ciel_2", "ciel_3", "ciel_4"]
    limites = [0, 70, 125, 165, 270]
    for y in range(H):
        for i in range(4):
            if limites[i] <= y < limites[i + 1]:
                bande = i
        t = (y - limites[bande]) / (limites[bande + 1] - limites[bande])
        for x in range(W):
            c = bandes[bande]
            if bande < 3 and t > 0.55 and (t - 0.55) * 36 > BAYER[y % 4][x % 4]:
                c = bandes[bande + 1]
            img.putpixel((x, y), P[c])
    # soleil levant, à moitié sous l'horizon lointain
    cx, cy, r = 372, 168, 14
    for y in range(cy - r, cy + r):
        for x in range(cx - r, cx + r):
            d = (x - cx) ** 2 + (y - cy) ** 2
            if d <= r * r:
                img.putpixel((x, y), P["ciel_4"])
    # nuages étirés, éclairés par en dessous
    rng = random.Random(3)
    for _ in range(7):
        x0, y0, l = rng.randint(0, 440), rng.randint(30, 120), rng.randint(30, 90)
        for k in range(3):
            for x in range(x0 + k * 6, x0 + l - k * 5):
                if 0 <= x < W:
                    img.putpixel((x, y0 + k), P["ciel_3" if k == 2 else "ciel_2"])
    sauver(img, "backgrounds/ciel_aube.png")


def profil(rng, base, amplitude, freqs, largeur=480, bord=None):
    """Profil de crête. bord : hauteur imposée aux deux extrémités, pour que les segments
    d'une même couche se raccordent sans marche (bords compatibles)."""
    phases = [rng.random() * math.tau for _ in freqs]
    pts = []
    for x in range(largeur):
        v = 0
        for (f, a), ph in zip(freqs, phases):
            v += a * math.sin(x * math.tau * f / largeur + ph)
        pts.append(int(base - amplitude * v))
    if bord is None:
        bord = pts[0]
    d0, d1 = pts[0] - bord, pts[-1] - bord
    return [p - int(d0 + (d1 - d0) * x / (largeur - 1)) for x, p in enumerate(pts)]


def fonds():
    config = {
        "plaine_a": (196, 5, 4),
        "plaine_b": (194, 6, 6),
        "collines_a": (176, 18, 3),
        "collines_b": (172, 20, 4),
        "riviere_a": (198, 4, 5),
        "plaine_vers_collines": (186, 12, 4),
        "collines_vers_plaine": (184, 12, 4),
    }
    for i, (nom, (base, amp, arbres)) in enumerate(config.items()):
        rng = random.Random(100 + i)
        img = nouvelle(480, 270)
        h1 = profil(rng, base, amp, [(1, 0.6), (3, 0.3), (7, 0.1)], bord=188)
        silhouette(img, h1, "ciel_2", lumiere="ciel_3")
        arbres_lointains(img, rng, h1, arbres * 4, "ciel_2", (3, 6))
        h2 = profil(rng, base + 12, amp * 0.6, [(2, 0.7), (5, 0.3)], bord=200)
        silhouette(img, h2, "ciel_1", "ciel_2")
        arbres_lointains(img, rng, h2, arbres * 3, "ciel_1", (4, 9))
        h3 = profil(rng, base + 22, 3, [(3, 0.6), (9, 0.4)], bord=210)
        silhouette(img, h3, "vegetation_1", "vegetation_2")
        sauver(img, "backgrounds/%s.png" % nom)

    for i, nom in enumerate(["loin_montagnes_a", "loin_montagnes_b", "loin_plateau_a"]):
        rng = random.Random(200 + i)
        img = nouvelle(480, 270)
        if nom == "loin_plateau_a":
            h = profil(rng, 160, 7, [(1, 0.8), (4, 0.2)], bord=158)
        else:
            h = profil(rng, 150 + i * 4, 26, [(1, 0.5), (2, 0.3), (5, 0.2)], bord=158)
        silhouette(img, h, "ciel_2", lumiere="ciel_3", bas=215)
        for x, hx in enumerate(h):
            if hx < 136:
                for y in range(hx, min(hx + 3 + (136 - hx) // 4, 270)):
                    if (x + y) % 4:
                        img.putpixel((x, y), P["ciel_4"])
        sauver(img, "backgrounds/%s.png" % nom)

    img = nouvelle(32, 270)
    for y in range(140, 270):
        for x in range(32):
            densite = 1 - abs(x - 15.5) / 16
            if densite * 9 > BAYER[y % 4][x % 4] + 3:
                img.putpixel((x, y), P["ciel_2"])
    sauver(img, "backgrounds/brume.png")


# ---------------------------------------------------------------- interface
def interface():
    # icônes 12x12 pour les boutons tactiles
    icones = {}

    def icone(nom, dessin):
        img = nouvelle(12, 12)
        dessin(img)
        icones[nom] = img
        sauver(img, "ui/icone_%s.png" % nom)

    icone("arbre", lambda i: [rect(i, 5, 1, 6, 10, "ciel_4"), rect(i, 2, 4, 9, 5, "ciel_4"), rect(i, 1, 8, 3, 10, "ciel_4"), rect(i, 8, 8, 10, 10, "ciel_4")])
    icone("fabriquer", lambda i: [rect(i, 2, 7, 6, 10, "pierre_2"), rect(i, 6, 2, 7, 8, "terre_4"), rect(i, 5, 1, 9, 3, "pierre_2")])
    icone("manger", lambda i: [rect(i, 3, 3, 8, 8, "terre_3"), rect(i, 4, 4, 7, 7, "terre_4"), rect(i, 8, 8, 10, 10, "ciel_4")])
    icone("menu", lambda i: [rect(i, 2, 2, 9, 3, "ciel_4"), rect(i, 2, 5, 9, 6, "ciel_4"), rect(i, 2, 8, 9, 9, "ciel_4")])
    icone("vitesse", lambda i: [[rect(i, 2 + k, 2 + k, 2 + k, 9 - k, "ciel_4") for k in range(4)], [rect(i, 6 + k, 2 + k, 6 + k, 9 - k, "ciel_4") for k in range(4)]])
    icone("savoirs", lambda i: [rect(i, 2, 2, 9, 9, "terre_3"), rect(i, 3, 3, 8, 8, "ciel_4"), rect(i, 4, 4, 7, 4, "nuit_2"), rect(i, 4, 6, 7, 6, "nuit_2")])


if __name__ == "__main__":
    tribu()
    etranger()
    silex()
    branches()
    arbre()
    buisson()
    lapin()
    point_eau()
    feu()
    props()
    ciel()
    fonds()
    interface()
    print("Assets générés dans", ASSETS)
