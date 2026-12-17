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

from affinage import ECHELLE, affiner
import art_fin

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(RACINE, "assets")

with open(os.path.join(RACINE, "data", "palettes", "prehistoire.json"), encoding="utf-8") as f:
    _pal = json.load(f)["couleurs"]
P = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in _pal.items()}
VIDE = (0, 0, 0, 0)


def nouvelle(w, h):
    """Image en taille logique (unités du monde) : sauver() l'affinera en résolution d'art."""
    return Image.new("RGBA", (w, h), VIDE)


def nouvelle_fine(w, h):
    """Image dessinée directement en résolution d'art : w, h en taille logique, image ECHELLE fois
    plus grande, coordonnées de dessin en pixels fins. sauver() l'enregistre telle quelle."""
    img = Image.new("RGBA", (w * ECHELLE, h * ECHELLE), VIDE)
    img.info["fine"] = True
    return img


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


_LOGIQUES = {}


def ouvrir_logique(chemin):
    """Image en taille logique d'un asset déjà généré dans cette exécution (pour le recomposer)."""
    return _LOGIQUES[chemin].copy()


def graine_de(texte):
    """Graine stable tirée d'un texte (le hash() de Python change à chaque lancement)."""
    return sum((i + 1) * ord(c) for i, c in enumerate(texte)) & 0xFFFFFF


def sauver(img, chemin, grain=True, modele=True):
    """Enregistre un asset en résolution d'art. Une image en taille logique est affinée
    (outils/affinage.py) ; une image de nouvelle_fine() est gardée telle quelle."""
    _LOGIQUES[chemin] = img.copy()
    if not img.info.get("fine"):
        img = affiner(img, P, graine_de(chemin), grain=grain, modele=modele)
    chemin = os.path.join(ASSETS, chemin)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    img.save(chemin)


# ---------------------------------------------------------------- personnage
def humain(fichier="sprites/humain.png", cheveux="nuit_2", tunique="terre_2", ombre="terre_1", bas_tunique="terre_3", enfant=False):
    """Personnage dessiné en pixels fins avec un squelette articulé (outils/art_fin.py) :
    repos 4 images, marche 8 images, action 4 images."""
    sauver(art_fin.humain(P, cheveux, tunique, ombre, bas_tunique, enfant), fichier)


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
    """Point où boire : invisible (demande d'Axel), on boit au bord de l'eau elle-même.
    L'image vide garde une zone à toucher de 32×16 sur la rive."""
    img = nouvelle(32, 16)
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


def feu_tribu():
    """Feu de la tribu : un grand foyer cerclé de pierres, là où la tribu se fixe.
    Plus large que le feu de camp (48×32), langues de flammes hautes, bûches en tipi, braises."""
    w = 48
    img = nouvelle(w * 3, 32)
    # cercle de pierres : rang arrière (plus haut, en partie caché) puis rang avant
    arriere = [(8, 22), (14, 21), (34, 21), (40, 22)]
    avant = [(4, 27, 4), (12, 28, 4), (20, 29, 3), (27, 29, 3), (35, 28, 4), (43, 27, 4)]
    # langues de flammes : (x de la pointe, y de la pointe, demi-largeur à la base)
    langues = [
        [(24, 3, 5), (19, 9, 4), (29, 7, 4), (15, 14, 3), (33, 13, 3)],
        [(23, 5, 5), (28, 4, 4), (18, 10, 4), (32, 12, 3), (14, 15, 3)],
        [(25, 2, 5), (20, 7, 4), (30, 9, 4), (16, 12, 3), (34, 15, 3)],
    ]

    def pierre(cx, cy, rx, ox):
        ry = 2
        for y in range(cy - ry, cy + ry + 1):
            for x in range(cx - rx, cx + rx + 1):
                d = ((x - cx) / (rx + 0.4)) ** 2 + ((y - cy) / (ry + 0.4)) ** 2
                if d <= 1:
                    c = "pierre_2" if y < cy else ("pierre_1" if y == cy else "roche_ombre")
                    if d > 0.75:
                        c = "nuit_2"   # joint sombre : chaque pierre se lit seule
                    px(img, x, y, c, ox)
        px(img, cx - 1, cy - 1, "gris_5" if "gris_5" in P else "pierre_2", ox)

    for f in range(3):
        ox = f * w
        for (cx, cy) in arriere:
            pierre(cx, cy, 3, ox)
        # lit de braises
        rect(img, 9, 24, 39, 26, "nuit_2", ox)
        for x in range(10, 39, 3):
            px(img, x + f, 25, "feu_3", ox)
            px(img, x + f + 1, 24, "feu_2", ox)
        # flammes : chaque langue a un coeur clair
        for (fx, fy, lb) in langues[f]:
            h = 24 - fy
            for y in range(fy, 25):
                t = (y - fy) / max(1, h)
                lg = round(lb * t)
                for x in range(fx - lg, fx + lg + 1):
                    coeur = abs(x - fx) <= lg // 2 and t > 0.45
                    px(img, x, y, "feu_2" if coeur else "feu_1", ox)
        # bûches en tipi, devant le pied des flammes
        for (x0, x1) in [(13, 21), (35, 27), (17, 23), (31, 25)]:
            n = 9
            for k in range(n + 1):
                x = round(x0 + (x1 - x0) * k / n)
                y = 25 - k
                px(img, x, y, "terre_1", ox)
                px(img, x + 1, y, "terre_2", ox)
        # étincelles qui montent
        for k in range(3):
            px(img, 17 + ((k * 7 + f * 5) % 15), 1 + ((k * 4 + f * 3) % 7), "feu_2", ox)
        for (cx, cy, rx) in avant:
            pierre(cx, cy, rx, ox)
        contour(img, ox, 0, w, 32)
    sauver(img, "sprites/feu_tribu.png")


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

    img = nouvelle(16, 8)
    rect(img, 2, 5, 13, 7, "terre_2")
    rect(img, 4, 4, 11, 4, "terre_3")
    rect(img, 5, 5, 10, 7, "nuit_1")
    sauver(img, "props/terrier.png")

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
    """Ciel d'aube dessiné en pixels fins (outils/art_fin.py) : sans trame en damier."""
    sauver(art_fin.ciel(P), "backgrounds/ciel_aube.png")
    sauver(art_fin.nuages(P), "backgrounds/nuages.png")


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

    # chaînes lointaines : plans de sommets détaillés (art_fin.plan_montagnes), de plus en plus
    # fondus dans l'air avec la distance. Tous se raccordent aux mêmes hauteurs de bord.
    for i, nom in enumerate(["loin_montagnes_a", "loin_montagnes_b", "loin_plateau_a"]):
        rng = random.Random(200 + i)
        t = art_fin.Toile(P, 960, 540)
        if nom == "loin_plateau_a":
            art_fin.plan_montagnes(t, rng, 320, 300, 70, 3, "brume", neige=0.2, prairie=0.9, foret=1.3, bas=430)
            art_fin.plan_montagnes(t, rng, 340, 316, 40, 7, "loin", neige=0.0, prairie=0.15, foret=0.5, bas=430)
        else:
            art_fin.plan_montagnes(t, rng, 322, 300, 170 - i * 20, 4 + i, "brume", neige=0.34, prairie=0.95, foret=1.3, bas=430)
            art_fin.plan_montagnes(t, rng, 346, 316, 120, 5 + i, "loin", neige=0.24, prairie=0.55, foret=0.7, bas=430)
        t.img.info["fine"] = True
        sauver(t.img, "backgrounds/%s.png" % nom)

    img = nouvelle(32, 270)
    for y in range(140, 270):
        for x in range(32):
            densite = 1 - abs(x - 15.5) / 16
            if densite * 9 > BAYER[y % 4][x % 4] + 3:
                img.putpixel((x, y), P["ciel_2"])
    sauver(img, "backgrounds/brume.png")


def lointains_biomes():
    """Arrière-plans lointains propres à chaque biome : le fond suit le biome où l'on se trouve."""
    # désert : mesas tabulaires dans la brume de chaleur, puis une ligne de dunes
    rng = random.Random(310)
    img = nouvelle(480, 270)
    h = [178] * 480
    x = rng.randint(10, 60)
    while x < 470:
        plat = rng.randint(14, 46)          # table sommitale
        haut = rng.randint(148, 162)
        for k in range(-30, plat + 30):
            xx = x + k
            if 0 <= xx < 480:
                if 0 <= k < plat:
                    v = haut
                else:
                    e = -k if k < 0 else k - plat + 1
                    v = haut + (e * 3 if e < 4 else 9 + (e - 3))   # falaise, puis talus
                h[xx] = min(h[xx], v)
        x += plat + rng.randint(60, 140)
    silhouette(img, h, "pierre_2", lumiere="sable_3", bas=215)
    d = profil(rng, 188, 6, [(2, 0.6), (5, 0.4)], bord=188)
    silhouette(img, d, "sable_2", crete="sable_3", lumiere="sable_3", bas=215)
    sauver(img, "backgrounds/loin_desert_a.png")

    # forêt : collines boisées en deux plans, cimes arrondies
    rng = random.Random(320)
    img = nouvelle(480, 270)
    h1 = profil(rng, 160, 14, [(1, 0.6), (3, 0.4)], bord=158)
    silhouette(img, h1, "ciel_2", lumiere="ciel_3", bas=215)
    arbres_lointains(img, rng, h1, 120, "ciel_2", (3, 5))
    h2 = profil(rng, 182, 8, [(2, 0.7), (6, 0.3)], bord=180)
    silhouette(img, h2, "vegetation_1", bas=215)
    arbres_lointains(img, rng, h2, 160, "vegetation_1", (4, 7))
    sauver(img, "backgrounds/loin_foret_a.png")

    # collines : haute chaîne enneigée au loin, contreforts boisés devant
    rng = random.Random(330)
    t = art_fin.Toile(P, 960, 540)
    art_fin.plan_montagnes(t, rng, 300, 300, 160, 5, "brume", neige=0.33, prairie=0.95, foret=1.3, bas=430)
    art_fin.plan_montagnes(t, rng, 360, 352, 60, 7, "loin", neige=0.0, prairie=0.25, foret=0.45, bas=430)
    t.img.info["fine"] = True
    sauver(t.img, "backgrounds/loin_collines_a.png")


def grottes():
    """Entrée de grotte dans un escarpement, ocre au sol, peinture pariétale (trace)."""
    rng = random.Random(400)
    # Flanc de montagne en arrière-plan, derrière le chemin : une masse rocheuse qui monte vers
    # un sommet hors du cadre à droite, strates obliques, touffes d'herbe et arbustes sur les
    # replats, et la bouche de la grotte creusée dans le flanc, au niveau du sol. Le pied est
    # enfoncé sous le sol (« ancrage_sol ») ; l'objet est dessiné derrière le décor (« derriere »).
    W, H = 160, 112
    PIED = 10
    img = nouvelle(W, H)
    hauts = []
    sol = H - PIED
    for x in range(W):
        t = x / (W - 1)
        # épaule de montagne : longue pente à gauche, sommet aux deux tiers, retombée à droite
        if t < 0.66:
            prof = (t / 0.66) ** 0.85
        else:
            prof = 1.0 - ((t - 0.66) / 0.34) ** 1.4
        haut = sol - 2 - (sol - 10) * prof + 5 * math.sin(11.0 * t + 0.5) * prof + 2 * math.sin(29.0 * t)
        hauts.append(int(max(4, min(sol - 1, haut))) + rng.randint(0, 1))
    for x in range(W):
        haut = hauts[x]
        for y in range(haut, H):
            c = "pierre_1"
            if (y * 3 + x * 2) % 29 == 0:
                c = "pierre_2"
            if y >= H - PIED - 3 + (x * 5) % 3:
                c = "terre_1"
            img.putpixel((x, y), P[c])
        pente = abs(hauts[min(W - 1, x + 1)] - hauts[max(0, x - 1)])
        img.putpixel((x, haut), P["vegetation_2" if pente < 3 else "pierre_2"])
        if pente < 2 and rng.random() < 0.3:
            px(img, x, haut - 1, "vegetation_3")
    # fissures sombres irrégulières
    for k in range(14):
        x, y = rng.randint(8, W - 8), rng.randint(20, H - PIED - 6)
        for _ in range(rng.randint(3, 7)):
            if img.getpixel((x, y))[3] and img.getpixel((x, y)) != P["nuit_1"]:
                img.putpixel((x, y), P["nuit_2"])
            x += rng.choice((-1, 0, 1)); y += 1
    # arbustes accrochés aux replats
    for x0 in (22, 61, 120):
        y0 = hauts[x0]
        for (dx, dy) in ((0, 0), (1, 0), (-1, 0), (0, -1), (1, -1), (-1, -1), (0, -2), (2, 0), (-2, 0)):
            px(img, x0 + dx, y0 + dy - 1, "vegetation_1" if dy < -1 else "vegetation_2")
    # bouche de la grotte, au pied du flanc
    cx, base = 72, H - PIED
    for y in range(base - 26, base + 1):
        h = base - y
        r = 14 if h < 13 else int(14 * math.sqrt(max(0.0, 1 - ((h - 13) / 13) ** 2)))
        r += (y * 3) % 2
        for x in range(cx - r, cx + r + 1):
            if 0 <= x < W and img.getpixel((x, y))[3]:
                img.putpixel((x, y), P["nuit_2" if abs(x - cx) > r - 4 else "nuit_1"])
    for x in range(cx - 15, cx + 16):
        y = base - 27 + (abs(x - cx) * abs(x - cx)) // 70
        if 0 <= y < H and img.getpixel((x, y))[3]:
            img.putpixel((x, y), P["pierre_2"])
    for (x, y) in ((cx - 18, base - 1), (cx - 17, base - 2), (cx + 17, base - 1), (cx + 18, base - 2), (cx + 21, base - 1), (cx - 22, base)):
        px(img, x, y, "pierre_2")
    contour(img, 0, 0, W, H)
    sauver(img, "sprites/grotte.png")

    # ocre : mottes de terre rouge
    img = nouvelle(16, 8)
    for (x0, x1, y0, c) in ((2, 6, 4, "fruit_1"), (6, 11, 3, "terre_3"), (10, 13, 5, "fruit_1")):
        rect(img, x0, y0, x1, 7, c)
    px(img, 4, 4, "terre_4"); px(img, 8, 3, "sable_2")
    contour(img, 0, 0, 16, 8)
    sauver(img, "sprites/ocre_sol.png")

    # peinture pariétale : un aurochs, un cerf et une main négative, sur 28 x 12
    img = nouvelle(28, 12)
    rect(img, 2, 4, 9, 7, "fruit_1"); rect(img, 9, 3, 11, 5, "fruit_1")
    for xx in (3, 4, 8, 9):
        rect(img, xx, 8, xx, 10, "fruit_1")
    px(img, 11, 2, "nuit_1"); px(img, 10, 1, "nuit_1")
    rect(img, 14, 5, 19, 7, "nuit_1"); rect(img, 19, 3, 20, 5, "nuit_1")
    for xx in (15, 18):
        rect(img, xx, 8, xx, 10, "nuit_1")
    for (a, b) in ((20, 2), (21, 1), (19, 1), (22, 2)):
        px(img, a, b, "nuit_1")
    rect(img, 23, 6, 25, 9, "terre_3")
    for k in range(4):
        px(img, 23 + k * 2 // 3, 4 + (k % 2), "terre_3")
    sauver(img, "props/peinture_rupestre.png")


# ---------------------------------------------------------------- biomes riches
def disque(img, cx, cy, rx, ry, c, ox=0):
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            if ((x - cx) / max(rx, 0.5)) ** 2 + ((y - cy) / max(ry, 0.5)) ** 2 <= 1:
                px(img, x, y, c, ox)


def houppier(img, rng, cx, cy, r, sombre, moyen, clair, ox=0):
    """Couronne d'arbre feuillue : grappes de disques, éclairées en haut à droite."""
    grappes = [(cx + rng.randint(-r, r), cy + rng.randint(-r // 2, r // 2), rng.randint(r // 2, r // 2 + 4)) for _ in range(9)]
    for (gx, gy, gr) in grappes:
        disque(img, gx, gy, gr, gr * 0.8, sombre, ox)
    for (gx, gy, gr) in grappes:
        disque(img, gx + 1, gy - 2, gr - 2, (gr - 2) * 0.7, moyen, ox)
    for (gx, gy, gr) in grappes:
        if gy < cy:
            disque(img, gx + 2, gy - 3, max(1, gr // 3), max(1, gr // 4), clair, ox)


def tramer(img, x, y, c, seuil):
    if BAYER[y % 4][x % 4] < seuil:
        px(img, x, y, c)


def fond_desert(nom, graine, decal=None, img=None):
    """Désert de dunes. decal(x) : enfoncement (px) des dunes sous l'horizon, pour les faire
    monter peu à peu depuis un autre biome (img) dans les fonds de transition."""
    rng = random.Random(graine)
    if decal is None:
        decal = lambda x: 0
    if img is None:
        img = nouvelle(480, 270)
    dec = [int(decal(x)) for x in range(480)]
    # dunes lointaines, claires et rosées
    h1 = [h + dec[x] for x, h in enumerate(profil(rng, 176, 10, [(1, 0.5), (2, 0.5)], bord=178))]
    silhouette(img, h1, "ciel_3", lumiere="ciel_4")
    # dunes moyennes : crête vive, versant au soleil clair, versant à l'ombre plus sombre
    h2 = [h + dec[x] for x, h in enumerate(profil(rng, 192, 12, [(2, 0.6), (3, 0.4)], bord=196))]
    n = len(h2)
    au_soleil = True
    for x, h in enumerate(h2):
        pente = h2[min(x + 8, n - 1)] - h2[max(x - 8, 0)]
        if abs(pente) > 2:  # hystérésis : pas de rayures sur les replats
            au_soleil = pente > 0
        for y in range(h, 270):
            c = "sable_2" if au_soleil else "sable_1"
            if y - h < 2:
                c = "sable_3"
            px(img, x, y, c)
    # acacias en silhouette
    for _ in range(4):
        x = rng.randint(20, 460)
        base = h2[x]
        if dec[x] > 20:
            continue
        rect(img, x, base - 16, x + 1, base, "vegetation_1")
        rect(img, x - 3, base - 12, x - 2, base - 9, "vegetation_1")
        for k in range(-11, 12):
            ep = 3 if abs(k) < 8 else 2
            rect(img, x + k, base - 19 - (1 if abs(k) < 5 else 0), x + k, base - 19 + ep, "vegetation_1")
    # rides de sable au pied
    h3 = [h + dec[x] for x, h in enumerate(profil(rng, 206, 3, [(4, 0.6), (9, 0.4)], bord=208))]
    for x, h in enumerate(h3):
        raide = abs(h3[min(x + 1, 479)] - h3[max(x - 1, 0)]) > 2
        for y in range(h, 270):
            px(img, x, y, "sable_1" if (y - h) > 1 or raide else "sable_2")
    # touffes d'herbe sèche sur le sable, plus nombreuses près de la prairie
    for x in range(0, 480, 3):
        if 0 < dec[x] and rng.random() < dec[x] / 90:
            y = min(h2[x], h3[x]) + rng.randint(1, 6)
            for k in range(rng.randint(2, 5)):
                px(img, x, y - k, "vegetation_2" if k else "vegetation_1")
                px(img, x - 1 + (k > 2) * 2, y - k - 1, "vegetation_3")
    sauver(img, "backgrounds/%s.png" % nom)


def fond_foret(nom, graine, dens=None, img=None):
    """Forêt luxuriante. dens(x) in [0, 1] : densité des arbres par colonne, pour dessiner
    une lisière (arbres qui s'espacent, sous-bois qui s'abaisse) par-dessus un autre biome."""
    rng = random.Random(graine)
    if dens is None:
        dens = lambda x: 1.0
    if img is None:
        img = nouvelle(480, 270)

    def d(x):
        return dens(max(0, min(479, x)))

    # Chaque arbre est dessiné entier, tronc et couronne ensemble, avec une forme tirée parmi
    # plusieurs (feuillu rond, feuillu haut, conifère, arbre penché) : pas de tronc sans feuillage
    # ni de motif qui se répète à intervalle fixe.
    def arbre_fond(tx, pied, hauteur, r, forme, couleurs, tronc_c, tronc_clair):
        sombre, moyen, clair = couleurs
        haut_couronne = pied - hauteur
        if forme == "conifere":
            larg = r * 0.75
            rect(img, tx - 1, haut_couronne + r // 2, tx + 1, pied, tronc_c)
            # étages de branches : chaque étage s'évase vers le bas et déborde sur le suivant
            etages = 4 + r // 5
            haut_total = int(hauteur * 0.8)
            for k in range(etages):
                y0 = haut_couronne + int(k * haut_total / etages)
                h_et = max(4, int(haut_total / etages) + 3)
                lk = 2 + larg * (k + 1) / etages
                for dy in range(h_et):
                    w = max(1, int(round(lk * (0.35 + 0.65 * dy / h_et))))
                    rect(img, tx - w, y0 + dy, tx + w, y0 + dy, sombre)
                    rect(img, tx + 1, y0 + dy, tx + max(1, w // 2), y0 + dy, moyen)
                rect(img, tx - int(lk) + 1, y0 + h_et - 1, tx + int(lk) - 1, y0 + h_et - 1, sombre)
            px(img, tx, haut_couronne - 1, moyen)
            return
        penche = rng.choice((-1, 0, 0, 1)) if forme == "penche" else 0
        cy = haut_couronne + r
        cx = tx + penche * r // 2
        # tronc jusqu'au coeur de la couronne (il disparaît dedans), avec une ou deux branches
        for y in range(cy, pied + 1):
            t = (pied - y) / max(1, pied - cy)
            x = int(round(tx + (cx - tx) * t))
            ep = 2 if pied - y > 6 else 3
            rect(img, x - ep // 2 - 1, y, x + ep // 2, y, tronc_c)
            px(img, x + ep // 2, y, tronc_clair)
        for sens in (-1, 1):
            if rng.random() < 0.6:
                for k in range(r // 2):
                    px(img, cx + sens * k, cy + r // 3 - k // 2, tronc_c)
        if forme == "haut":
            houppier(img, rng, cx, cy - r // 3, max(6, r - 4), sombre, moyen, clair)
            houppier(img, rng, cx, cy + r // 3, r - 2, sombre, moyen, clair)
        else:
            houppier(img, rng, cx, cy, r, sombre, moyen, clair)

    # rangée lointaine : petits arbres bleutés, espacement irrégulier
    x = -8
    while x < 490:
        if rng.random() < d(x) * 1.4 - 0.3:
            r = rng.randint(6, 11)
            forme = rng.choice(("rond", "rond", "conifere", "haut"))
            arbre_fond(x, 196, r * 2 + rng.randint(10, 22) + int((1 - d(x)) * -10), r, forme,
                       ("ciel_1", "ciel_2", "ciel_2"), "ciel_1", "ciel_2")
        x += rng.randint(9, 19)
    for x in range(480):
        if d(x) > 0.45:
            haut = 178 + int((max(0.0, 0.8 - d(x)) / 0.35) ** 2 * 92) + (x * 7 % 5)
            for y in range(haut, 270):
                px(img, x, y, "ciel_1")
    # rangée médiane : grands arbres entiers ; plus petits et plus rares vers la lisière
    x = -6
    while x < 500:
        if rng.random() < d(x) * 1.3 - 0.15:
            r = (13 if d(x) > 0.7 else 9) + rng.randint(0, 6)
            forme = rng.choice(("rond", "rond", "haut", "penche", "conifere"))
            hauteur = r * 2 + rng.randint(30, 62) - int((1 - d(x)) * 20)
            arbre_fond(x, 269, hauteur + 60, r, forme, ("vegetation_0", "vegetation_1", "vegetation_2"), "nuit_2", "ciel_1")
        x += rng.randint(19, 41)
    # sous-bois sombre : son bord supérieur ondule et s'abaisse jusqu'à l'herbe de la plaine
    for x in range(480):
        if d(x) < 0.45:
            continue
        haut = 186 + int((max(0.0, 0.85 - d(x)) / 0.4) ** 2 * 86 + 2 * math.sin(x / 6.0) + 2 * math.sin(x / 2.3))
        for y in range(haut, 270):
            px(img, x, y, "vegetation_0")
    # buissons de lisière : là où la forêt s'éclaircit, le sous-bois se défait en massifs
    for x in range(0, 480, 5):
        dx = d(x)
        if 0.08 < dx < 0.75 and rng.random() < dx * 1.6:
            r = 4 + int(dx * 9) + rng.randint(0, 3)
            cy = 200 - int(dx * 8)
            disque(img, x, cy, r, r * 0.7, "vegetation_0")
            disque(img, x - 1, cy - 2, max(1, r - 3), max(1, (r - 3) * 0.5), "vegetation_1")
            for k in range(r // 2):
                px(img, x - r // 2 + k * 2, cy - int(r * 0.7) + 2, "vegetation_2")
    for x in range(0, 480, 9):
        if rng.random() > d(x) * 1.2:
            continue
        base = 186 + int((1 - d(x)) * 16)
        hx = base - rng.randint(4, 12)
        for k in range(hx, base + 1):
            px(img, x + (k - hx) // 3, k, "vegetation_1")
            px(img, x - (k - hx) // 3, k, "vegetation_1")
    # pas de ciel sous la voûte : là où la forêt est encore dense, un trou sous un houppier est
    # comblé par la masse bleutée des arbres du fond (le ciel ne se voit qu'entre les arbres isolés)
    feuillage = {P[c] for c in ("vegetation_0", "vegetation_1", "vegetation_2")}
    for x in range(480):
        if d(x) <= 0.35:
            continue
        sous_voute = False
        for y in range(110, 270):
            c = img.getpixel((x, y))
            if c in feuillage:
                sous_voute = True
            elif c[3] == 0 and sous_voute:
                img.putpixel((x, y), P["ciel_1"])
    sauver(img, "backgrounds/%s.png" % nom)


def fond_prairie(nom, graine):
    rng = random.Random(graine)
    img = nouvelle(480, 270)
    h1 = profil(rng, 184, 8, [(1, 0.6), (2, 0.4)], bord=188)
    silhouette(img, h1, "ciel_2", lumiere="ciel_3")
    arbres_lointains(img, rng, h1, 6, "ciel_2", (3, 5))
    h2 = profil(rng, 198, 6, [(2, 0.6), (5, 0.4)], bord=200)
    for x, h in enumerate(h2):
        for y in range(h, 270):
            c = "vegetation_1"
            if y - h < 1:
                c = "vegetation_3"
            elif y - h < 5 and BAYER[y % 4][x % 4] < 16 - (y - h) * 3:
                c = "vegetation_2"
            px(img, x, y, c)
    # arbres isolés et troupeau au loin
    for _ in range(2):
        x = rng.randint(30, 450)
        rect(img, x, h2[x] - 12, x + 1, h2[x], "nuit_2")
        houppier(img, rng, x, h2[x] - 16, 7, "vegetation_1", "vegetation_2", "vegetation_3")
    hx = rng.randint(60, 380)
    for k in range(rng.randint(5, 9)):
        x = hx + k * rng.randint(5, 9)
        y = h1[min(x, 479)] + 3
        rect(img, x, y - 3, x + 3, y - 2, "ciel_1")
        px(img, x + 4, y - 4, "ciel_1")
        px(img, x, y - 1, "ciel_1")
        px(img, x + 3, y - 1, "ciel_1")
    # fleurs dans l'herbe proche
    for _ in range(140):
        x = rng.randint(0, 479)
        y = rng.randint(h2[x] + 3, 214)
        px(img, x, y, rng.choice(["ciel_3", "ciel_4", "vegetation_4", "ciel_2"]))
    sauver(img, "backgrounds/%s.png" % nom)


def _rampe(x, vers_droite):
    """0 côté gauche, 1 côté droit (lissée) ; inversée si vers_droite est faux."""
    t = max(0.0, min(1.0, (x - 30) / 420))
    t = t * t * (3 - 2 * t)
    return t if vers_droite else 1 - t


def fond_transition(nom, gauche, droite, graine):
    """Fond de transition dessiné comme un vrai paysage, sans brume :
    - forêt : lisière, les arbres s'espacent et rapetissent jusqu'à la plaine ;
    - désert : les dunes montent peu à peu de la prairie, l'herbe se raréfie."""
    vers_droite = droite != "prairie"
    autre = droite if vers_droite else gauche
    fond_prairie("_tmp_p", graine)
    base = ouvrir_logique("backgrounds/_tmp_p.png")
    os.remove(os.path.join(ASSETS, "backgrounds/_tmp_p.png"))
    if autre == "foret":
        fond_foret(nom, graine + 1, dens=lambda x: _rampe(x, vers_droite), img=base)
        return
    fond_desert(nom, graine + 1, decal=lambda x: (1 - _rampe(x, vers_droite)) * 90, img=base)


def biomes():
    fond_desert("desert_a", 301)
    fond_desert("desert_b", 302)
    fond_foret("foret_a", 311)
    fond_foret("foret_b", 312)
    fond_prairie("prairie_a", 321)
    fond_prairie("prairie_b", 322)
    fond_transition("prairie_vers_desert", "prairie", "desert", 331)
    fond_transition("desert_vers_prairie", "desert", "prairie", 333)
    fond_transition("prairie_vers_foret", "prairie", "foret", 335)
    fond_transition("foret_vers_prairie", "foret", "prairie", 337)

    # acacia (arbre du désert, interactif)
    W, H = 64, 56
    img = nouvelle(W * 2, H)
    for f in range(2):
        ox = f * W
        rect(img, 30, 26, 33, 55, "terre_1", ox)
        rect(img, 32, 26, 33, 55, "terre_2", ox)
        for k in range(8):
            px(img, 29 - k, 26 - k // 2, "terre_1", ox)
            px(img, 34 + k, 27 - k // 2, "terre_1", ox)
        for x in range(6, 58):
            dx = (1 if f and x % 7 < 3 else 0)
            ep = 6 if 14 < x < 50 else 4
            rect(img, x, 14 + dx, x, 14 + ep + dx, "vegetation_1", ox)
            rect(img, x, 14 + dx, x, 15 + dx, "vegetation_2", ox)
            if x % 5 == 0:
                px(img, x, 13 + dx, "vegetation_3", ox)
        contour(img, ox, 0, W, H)
    sauver(img, "sprites/acacia.png")

    # grand arbre de forêt (interactif)
    W, H = 64, 80
    img = nouvelle(W * 2, H)
    rng = random.Random(41)
    taches = [(rng.randint(12, 51), rng.randint(8, 40), rng.randint(7, 11)) for _ in range(16)]
    for f in range(2):
        ox = f * W
        rect(img, 28, 40, 35, 79, "terre_1", ox)
        rect(img, 28, 40, 30, 79, "terre_2", ox)
        rect(img, 24, 76, 39, 79, "terre_1", ox)
        rect(img, 33, 58, 33, 66, "vegetation_2", ox)  # mousse
        for (cx, cy, r) in taches:
            dx = (1 if f and cy < 24 else 0)
            disque(img, cx + dx, cy, r, r * 0.85, "vegetation_0" if cy > 30 else "vegetation_1", ox)
        for (cx, cy, r) in taches:
            if cy < 32:
                dx = (1 if f and cy < 24 else 0)
                disque(img, cx + dx + 2, cy - 2, r // 2, r // 3, "vegetation_2", ox)
        contour(img, ox, 0, W, H)
    sauver(img, "sprites/arbre_foret.png")

    # décor (désaturé, sans contour)
    img = nouvelle(24 * 2, 16)
    for f in range(2):
        for k in range(5):
            base = 4 + k * 4
            for y in range(4, 16):
                xx = base + (y - 4) // 3 * (1 if k % 2 else -1) + (1 if f and y < 9 else 0)
                px(img, xx, 20 - y, "vegetation_1" if k % 2 else "vegetation_2", f * 24)
    sauver(img, "props/fougere.png")

    img = nouvelle(16, 8)
    for (x, c) in [(3, "ciel_4"), (8, "terre_3"), (12, "ciel_3")]:
        rect(img, x, 5, x, 7, "ciel_4")
        rect(img, x - 1, 3, x + 1, 4, c)
    sauver(img, "props/champignons.png")

    img = nouvelle(32 * 2, 16)
    rng = random.Random(9)
    brins = [(rng.randint(1, 30), rng.randint(6, 14)) for _ in range(16)]
    for f in range(2):
        for (x, h) in brins:
            for y in range(16 - h, 16):
                pench = ((16 - y) // 5) * (1 if f else 0)
                px(img, x + pench, y, "vegetation_3" if y < 16 - h + 2 else "vegetation_2", f * 32)
    sauver(img, "props/hautes_herbes.png")

    img = nouvelle(24, 12)
    for k in range(9):
        x = 3 + k * 2
        for y in range(4 + k % 3, 12):
            px(img, x + (y % 3 == 0), y, "terre_3" if k % 2 else "sable_1")
    sauver(img, "props/buisson_sec.png")

    img = nouvelle(16, 8)
    rect(img, 2, 5, 12, 6, "ciel_4")
    rect(img, 1, 4, 2, 7, "ciel_4")
    rect(img, 12, 4, 13, 7, "ciel_4")
    sauver(img, "props/os_blanchi.png")

    # premier plan de cadrage : silhouettes très sombres, devant le jeu
    img = nouvelle(64 * 2, 48)
    rng = random.Random(17)
    brins = [(rng.randint(0, 63), rng.randint(14, 44)) for _ in range(26)]
    for f in range(2):
        for (x, h) in brins:
            for y in range(48 - h, 48):
                pench = ((48 - y) // 9) * (1 if f else -1) * (1 if x % 2 else 0)
                px(img, x + pench, y, "nuit_1", f * 64)
    sauver(img, "props/cadrage_herbes.png")

    img = nouvelle(96, 64)
    rng = random.Random(23)
    for _ in range(12):
        disque(img, rng.randint(10, 86), rng.randint(36, 63), rng.randint(8, 14), rng.randint(6, 10), "nuit_1")
    for _ in range(4):
        x = rng.randint(4, 90)
        rect(img, x, 20 + rng.randint(0, 10), x, 63, "nuit_1")
    sauver(img, "props/cadrage_feuillage.png")

    img = nouvelle(48, 24)
    disque(img, 24, 24, 22, 16, "nuit_1")
    sauver(img, "props/cadrage_rocher.png")


# ---------------------------------------------------------------- biomes : savane, marais, toundra
def fond_savane(nom, graine, img=None):
    rng = random.Random(graine)
    img = img or nouvelle(480, 270)
    h1 = profil(rng, 186, 4, [(1, 0.7), (3, 0.3)], bord=186)
    silhouette(img, h1, "ciel_3", lumiere="ciel_4")
    # troupeau lointain et acacias en silhouette sur l'horizon
    for _ in range(rng.randint(1, 2)):
        hx = rng.randint(40, 420)
        for k in range(rng.randint(4, 8)):
            x = hx + k * rng.randint(4, 7)
            y = h1[min(x, 479)] + 2
            rect(img, x, y - 3, x + 3, y - 2, "ciel_2")
            px(img, x + 4, y - 4, "ciel_2"); px(img, x, y - 1, "ciel_2"); px(img, x + 3, y - 1, "ciel_2")
    h2 = profil(rng, 198, 3, [(2, 0.6), (7, 0.4)], bord=198)
    for x, h in enumerate(h2):
        for y in range(h, 270):
            px(img, x, y, "sable_3" if y - h < 1 else "sable_2")
    # brins d'herbe dorée : petits traits verticaux, plus denses au premier plan
    for _ in range(1400):
        x = rng.randint(0, 479)
        y = rng.randint(h2[x] + 1, 269)
        c = rng.choice(["sable_3", "sable_3", "sable_1"])
        for k in range(1 + (y - h2[x]) // 25):
            px(img, x, y - k, c)
    for _ in range(rng.randint(3, 5)):
        x = rng.randint(20, 460)
        base = h2[x]
        haut = rng.randint(14, 22)
        rect(img, x, base - haut, x + 1, base, "terre_1")
        larg = rng.randint(9, 15)
        for k in range(-larg, larg + 1):
            ep = 3 if abs(k) < larg - 3 else 2
            rect(img, x + k, base - haut - 2, x + k, base - haut - 2 + ep, "vegetation_1")
            if k % 3 == 0:
                px(img, x + k, base - haut - 3, "vegetation_2")
    # termitières
    for _ in range(rng.randint(1, 3)):
        x = rng.randint(20, 460)
        b = h2[x] + rng.randint(4, 10)
        for k in range(10):
            rect(img, x - (10 - k) // 4, b - k, x + (10 - k) // 4, b - k, "terre_3")
    sauver(img, "backgrounds/%s.png" % nom)


def fond_marais(nom, graine, img=None):
    rng = random.Random(graine)
    img = img or nouvelle(480, 270)
    h1 = profil(rng, 182, 6, [(1, 0.6), (3, 0.4)], bord=184)
    silhouette(img, h1, "ciel_2", lumiere="ciel_3")
    arbres_lointains(img, rng, h1, 30, "ciel_2", (3, 6))
    h2 = profil(rng, 196, 3, [(3, 0.6), (8, 0.4)], bord=196)
    for x, h in enumerate(h2):
        for y in range(h, 270):
            px(img, x, y, "vegetation_1" if y - h > 0 else "vegetation_2")
    # mares : bandes d'eau calme avec reflets
    for _ in range(rng.randint(3, 5)):
        x0 = rng.randint(0, 420)
        larg = rng.randint(30, 80)
        y = rng.randint(202, 212)
        for x in range(x0, min(479, x0 + larg)):
            bord = 1 if x in (x0, x0 + larg - 1) else 0
            rect(img, x, y + bord, x, y + 3 - bord, "eau_1")
            if (x + y) % 5 == 0:
                px(img, x, y + 1, "eau_2")
    # arbres morts dressés
    for _ in range(rng.randint(2, 4)):
        x = rng.randint(20, 460)
        base = h2[x] + 2
        haut = rng.randint(18, 34)
        rect(img, x, base - haut, x + 1, base, "pierre_1")
        for k in range(3):
            y = base - haut + 4 + k * 6
            d = 1 if k % 2 else -1
            for j in range(rng.randint(3, 7)):
                px(img, x + d * j + (1 if d > 0 else 0), y - j // 2, "pierre_1")
    # roseaux et massettes
    for x in range(0, 480, 2):
        if rng.random() < 0.45:
            b = h2[x] + rng.randint(2, 14)
            hh = rng.randint(5, 12)
            for k in range(hh):
                px(img, x, b - k, "vegetation_2" if k < hh - 1 else "vegetation_3")
            if rng.random() < 0.15:
                rect(img, x, b - hh - 2, x, b - hh, "terre_2")
    sauver(img, "backgrounds/%s.png" % nom)


def fond_toundra(nom, graine, img=None):
    rng = random.Random(graine)
    img = img or nouvelle(480, 270)
    h1 = profil(rng, 172, 12, [(1, 0.5), (2, 0.3), (5, 0.2)], bord=176)
    silhouette(img, h1, "ciel_2", lumiere="ciel_3")
    for x, hx in enumerate(h1):
        if hx < 172:
            for y in range(hx, min(hx + 3 + (172 - hx) // 2, 270)):
                px(img, x, y, "ciel_4")
    h2 = profil(rng, 196, 5, [(2, 0.6), (5, 0.4)], bord=196)
    for x, h in enumerate(h2):
        for y in range(h, 270):
            px(img, x, y, "ciel_4" if y - h < 2 else "pierre_2")
    # mousses et lichens en taches, arbrisseaux roux, cailloux
    for _ in range(40):
        x = rng.randint(0, 479)
        y = rng.randint(h2[x] + 4, 266)
        disque(img, x, y, rng.randint(4, 12), rng.randint(1, 3), rng.choice(["vegetation_3", "vegetation_3", "terre_3", "pierre_1"]))
    for _ in range(700):
        x = rng.randint(0, 479)
        y = rng.randint(h2[x] + 2, 269)
        px(img, x, y, rng.choice(["vegetation_4", "terre_3", "pierre_1", "ciel_4"]))
    # plaques de neige
    for _ in range(rng.randint(5, 8)):
        x0 = rng.randint(0, 450)
        y = rng.randint(h2[x0] + 3, 214)
        larg = rng.randint(10, 34)
        for x in range(x0, min(479, x0 + larg)):
            e = 1 if x - x0 in (0, larg - 1) else 2
            rect(img, x, y, x, y + e, "ciel_4")
    # épicéas nains épars
    for _ in range(rng.randint(3, 6)):
        x = rng.randint(10, 470)
        base = h2[x] + rng.randint(0, 6)
        hh = rng.randint(8, 16)
        for k in range(hh):
            larg = max(0, (k * 3) // hh)
            rect(img, x - larg, base - hh + k, x + larg, base - hh + k, "vegetation_0")
        px(img, x, base - hh - 1, "ciel_4")
    # blocs erratiques
    for _ in range(rng.randint(1, 3)):
        x = rng.randint(20, 460)
        disque(img, x, h2[x] + 4, rng.randint(4, 7), 3, "pierre_1")
        px(img, x - 1, h2[x] + 1, "ciel_4")
    sauver(img, "backgrounds/%s.png" % nom)


def fond_melange(nom, gauche, droite, graine):
    """Transition sans brume : à gauche le biome de gauche, à droite celui de droite, la limite
    est une lisière irrégulière (colonnes mêlées, plus serrées vers chaque bord)."""
    rng = random.Random(graine)
    fabriques = {"prairie": fond_prairie, "savane": fond_savane, "marais": fond_marais, "toundra": fond_toundra}
    imgs = []
    for k, b in enumerate((gauche, droite)):
        fabriques[b]("_tmp_%d" % k, graine + k)
        chemin = os.path.join(ASSETS, "backgrounds/_tmp_%d.png" % k)
        imgs.append(ouvrir_logique("backgrounds/_tmp_%d.png" % k))
        os.remove(chemin)
    img = nouvelle(480, 270)
    # limite organique : une ligne qui ondule, puis des massifs qui couvrent la jointure au sol
    def limite(y):
        return 240 + 14 * math.sin(y / 9.0 + graine) + 6 * math.sin(y / 3.7)
    for y in range(270):
        b = limite(y)
        for x in range(480):
            src = imgs[1] if x > b else imgs[0]
            img.putpixel((x, y), src.getpixel((x, y)))
    for _ in range(14):
        y = rng.randint(196, 262)
        x = int(limite(y)) + rng.randint(-6, 6)
        r = rng.randint(4, 8)
        disque(img, x, y, r, r * 0.6, "vegetation_1")
        disque(img, x - 1, y - 2, max(1, r - 3), max(1, (r - 3) * 0.5), "vegetation_2")
    sauver(img, "backgrounds/%s.png" % nom)


def biomes_2():
    fond_savane("savane_a", 501)
    fond_savane("savane_b", 502)
    fond_marais("marais_a", 511)
    fond_marais("marais_b", 512)
    fond_toundra("toundra_a", 521)
    fond_toundra("toundra_b", 522)
    for b, g in (("savane", 531), ("marais", 541), ("toundra", 551)):
        fond_melange("prairie_vers_" + b, "prairie", b, g)
        fond_melange(b + "_vers_prairie", b, "prairie", g + 2)


def fond_cote(nom, large_gauche, graine):
    """Côte : la mer jusqu'à l'horizon du côté du large, plage et dunes vers la terre."""
    rng = random.Random(graine)
    img = nouvelle(480, 270)
    def vers_terre(x):
        # 0 côté large, 1 côté terre
        t = x / 479 if large_gauche else 1 - x / 479
        return max(0.0, min(1.0, (t - 0.25) / 0.6))
    # mer jusqu'à l'horizon, sur toute la largeur (la terre la cache côté terre)
    for y in range(180, 270):
        for x in range(480):
            c = "eau_2" if y < 184 else "eau_1"
            if (x * 7 + y * 13) % 37 == 0 and y > 186:
                c = "eau_2"
            px(img, x, y, c)
    for x in range(480):
        px(img, x, 180, "ciel_4")
    # vagues : traits d'écume
    for _ in range(60):
        x = rng.randint(0, 470)
        y = rng.randint(186, 214)
        for k in range(rng.randint(3, 8)):
            px(img, x + k, y, "ciel_4" if k % 3 else "eau_2")
    # dunes et oyats côté terre
    h = profil(rng, 192, 6, [(2, 0.6), (5, 0.4)], bord=192)
    for x in range(480):
        t = vers_terre(x)
        if t <= 0.0:
            continue
        haut = int(h[x] + (1 - t) ** 1.5 * 90)     # la plage descend sous l'eau, sans falaise
        for y in range(haut, 270):
            px(img, x, y, "sable_3" if y - haut < 2 else "sable_2")
        if t > 0.4 and rng.random() < 0.35:
            for k in range(rng.randint(3, 8)):
                px(img, x + (k // 3) * (1 if x % 2 else -1), haut - k, "vegetation_3" if k > 1 else "vegetation_2")
    # rochers côtiers dans l'eau
    for _ in range(3):
        x = rng.randint(20, 460)
        if vers_terre(x) > 0.1:
            continue
        disque(img, x, 200, rng.randint(5, 9), 4, "pierre_1")
        px(img, x - 2, 197, "pierre_2")
    # la mer fuit vers l'horizon : rides resserrées au loin (outils/art_fin.py)
    sauver(art_fin.eau_en_perspective(img, P, 180, graine), "backgrounds/%s.png" % nom)


def littoral():
    fond_cote("cote_ouest", True, 601)
    fond_cote("cote_est", False, 602)
    oiseau("sprites/goeland.png", 16, 12, corps=(8, 4), patte=1, cou=0, dos="pierre_2", ventre="ciel_4",
           tete="ciel_4", bec="sable_3", bec_l=2, aile=6, aile_c="pierre_1", queue=2, pattes="sable_2")
    # moules sur un rocher (interactif)
    img = nouvelle(24, 12)
    disque(img, 12, 9, 10, 5, "pierre_1")
    disque(img, 10, 7, 6, 3, "pierre_2")
    for (x, y) in ((5, 9), (8, 10), (11, 9), (14, 10), (17, 9), (7, 7), (15, 7)):
        rect(img, x, y, x + 1, y, "nuit_2")
        px(img, x, y - 1, "ciel_1")
    contour(img, 0, 0, 24, 12)
    sauver(img, "sprites/moules.png")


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
    img = nouvelle(16, 16)
    rect(img, 4, 7, 11, 13, "ciel_4")          # paume
    for k, h in enumerate([2, 1, 1, 2]):        # doigts
        rect(img, 4 + k * 2, 2 + h, 4 + k * 2, 7, "ciel_4")
    rect(img, 2, 6, 3, 9, "ciel_4")             # pouce
    rect(img, 6, 13, 9, 14, "ciel_3")
    sauver(img, "ui/icone_agir.png")
    # pictogrammes 10x10 des branches de l'arbre des savoirs (dans les bulles)
    def picto(nom, dessin):
        img = nouvelle(12, 12)
        dessin(img)
        sauver(img, "ui/branche_%s.png" % nom)
    picto("outils", lambda i: [rect(i, 4, 2, 6, 3, "ciel_4"), rect(i, 3, 4, 7, 6, "ciel_4"), rect(i, 4, 7, 6, 8, "ciel_4"), px(i, 5, 9, "ciel_4"), rect(i, 5, 4, 6, 5, "pierre_1")])
    picto("feu", lambda i: [rect(i, 4, 5, 7, 9, "feu_2"), rect(i, 5, 2, 6, 4, "feu_2"), rect(i, 5, 6, 6, 9, "feu_3"), rect(i, 3, 9, 8, 9, "terre_2")])
    picto("vetements", lambda i: [rect(i, 3, 3, 8, 9, "ciel_4"), rect(i, 1, 3, 2, 5, "ciel_4"), rect(i, 9, 3, 10, 5, "ciel_4"), rect(i, 5, 3, 6, 3, VIDE)])
    picto("art", lambda i: [rect(i, 3, 5, 8, 10, "fruit_2"), [rect(i, 3 + k * 2 - (1 if k == 3 else 0), 1 + (k % 2), 3 + k * 2 - (1 if k == 3 else 0), 5, "fruit_2") for k in range(3)], rect(i, 1, 4, 2, 7, "fruit_2")])
    picto("chasse", lambda i: [[px(i, 1 + k, 10 - k, "ciel_4") for k in range(8)], rect(i, 8, 1, 10, 2, "ciel_4"), rect(i, 9, 3, 10, 3, "ciel_4")])
    # bulle « aide et astuces » : bulle de dialogue avec un point d'exclamation
    icone("aide", lambda i: [rect(i, 1, 1, 10, 7, "ciel_4"), rect(i, 2, 8, 4, 8, "ciel_4"), rect(i, 2, 9, 2, 10, "ciel_4"),
                             rect(i, 5, 2, 6, 4, "nuit_2"), rect(i, 5, 6, 6, 6, "nuit_2")])
    icone("savoirs", lambda i: [rect(i, 2, 2, 9, 9, "terre_3"), rect(i, 3, 3, 8, 8, "ciel_4"), rect(i, 4, 4, 7, 4, "nuit_2"), rect(i, 4, 6, 7, 6, "nuit_2")])
    # pictogrammes des besoins et du ressenti, pièces de cuir des boutons et panneaux (pixels fins)
    for nom in art_fin.ICONES_INTERFACE:
        sauver(art_fin.icone_interface(P, nom), "ui/%s.png" % nom)
    sauver(art_fin.peau(P), "ui/cuir_bouton.png")
    sauver(art_fin.peau(P, presse=True), "ui/cuir_bouton_presse.png")
    sauver(art_fin.peau(P, panneau=True), "ui/cuir_panneau.png")
    # sac à dos et inventaire ornementé (outils/assets_inventaire.py)
    import assets_inventaire
    assets_inventaire.main()



# ---------------------------------------------------------------- faune
def quadrupede(fichier, W, H, L, hc, hp, robe, ombre, ventre, tete=(5, 4), cou=3,
               queue=None, extra=None, sombre_pattes=None, epaisseur_patte=1):
    """Quadrupède de profil tourné vers la droite, dessiné en pixels fins (outils/art_fin.py) :
    ligne 0 au repos (4 images, la tête descend brouter), ligne 1 en marche (8 images).
    L, hc : longueur et hauteur du corps ; hp : longueur des pattes (unités logiques).
    extra(img, ox, oy, hx, hy, x0, top, ligne, f) ajoute bois, cornes, crinière en unités logiques."""
    def calque(ligne, f, hx, hy, x0, top):
        if not extra:
            return None
        img = nouvelle(W, H)
        extra(img, 0, 0, hx, hy, x0, top, ligne, f)
        return img
    sauver(art_fin.quadrupede(P, W, H, L, hc, hp, robe, ombre, ventre, tete, cou, queue,
                              sombre_pattes, epaisseur_patte, calque), fichier)


def faune():
    # cerf élaphe (plaines, forêts) : bois ramifiés
    def bois(img, ox, oy, hx, hy, x0, top, ligne, f):
        for k in range(5):
            px(img, hx + 1, hy - 1 - k, "terre_4", ox, oy)
        for (a, b) in [(0, -2), (-1, -3), (2, -3), (3, -4), (-2, -5), (1, -6)]:
            px(img, hx + 1 + a, hy + b, "terre_4", ox, oy)
        px(img, x0 - 1, top, "ciel_4", ox, oy)
    quadrupede("sprites/cerf.png", 32, 28, 15, 7, 9, "terre_3", "terre_1", "terre_4", (5, 4), 5, None, bois)

    # biche : même espèce, sans bois
    quadrupede("sprites/biche.png", 32, 24, 13, 6, 8, "terre_3", "terre_1", "terre_4", (5, 3), 4,
               None, lambda img, ox, oy, hx, hy, x0, top, l, f: px(img, x0 - 1, top, "ciel_4", ox, oy))

    # aurochs (plaines) : massif, sombre, cornes en lyre claires
    def cornes(img, ox, oy, hx, hy, x0, top, ligne, f):
        for (a, b) in [(1, -1), (0, -2), (0, -3), (1, -4), (2, -4)]:
            px(img, hx + a, hy + b, "ciel_4", ox, oy)
        rect(img, x0 + 2, top - 2, x0 + 8, top - 1, "nuit_2", ox, oy)  # garrot
        rect(img, x0 + 6, top + 1, x0 + 6, top + 3, "terre_3", ox, oy)  # raie dorsale claire
    quadrupede("sprites/aurochs.png", 40, 28, 20, 10, 7, "nuit_2", "nuit_1", "terre_1", (6, 5), 1,
               4, cornes, None, 2)

    # cheval sauvage (plaines) : robe isabelle, crinière sombre
    def criniere(img, ox, oy, hx, hy, x0, top, ligne, f):
        for k in range(4):
            px(img, hx - 1, hy + k, "terre_1", ox, oy)
        px(img, hx, hy - 1, "terre_1", ox, oy)
        for k in range(5):
            px(img, x0 - 1, top + 1 + k, "terre_1", ox, oy)
    quadrupede("sprites/cheval.png", 32, 28, 16, 7, 9, "terre_4", "terre_2", "ciel_4", (6, 3), 5,
               None, criniere, "terre_1")

    # sanglier (forêts) : bas sur pattes, poil sombre, défenses
    def defenses(img, ox, oy, hx, hy, x0, top, ligne, f):
        px(img, hx + 4, hy + 2, "ciel_4", ox, oy)
        for k in range(0, 10, 2):
            px(img, x0 + 2 + k, top - 1, "terre_1", ox, oy)  # soies dorsales
    quadrupede("sprites/sanglier.png", 28, 16, 13, 6, 4, "terre_1", "nuit_2", "terre_2", (5, 4), 0,
               2, defenses, None, 2)

    # gazelle (désert) : fine, robe sable, flanc souligné, cornes annelées
    def gazelle(img, ox, oy, hx, hy, x0, top, ligne, f):
        rect(img, x0 + 1, top + 3, x0 + 11, top + 3, "terre_1", ox, oy)
        for k in range(4):
            px(img, hx + (1 if k > 2 else 0), hy - 1 - k, "nuit_2", ox, oy)
        px(img, x0 - 1, top + 1, "nuit_2", ox, oy)
    quadrupede("sprites/gazelle.png", 28, 24, 12, 5, 9, "sable_2", "sable_1", "ciel_4", (5, 3), 5,
               None, gazelle, "sable_1")

    # bouquetin (collines, en altitude) : trapu, grandes cornes recourbées
    def bouquetin(img, ox, oy, hx, hy, x0, top, ligne, f):
        for (a, b) in [(0, -1), (-1, -2), (-2, -3), (-3, -3), (-4, -2), (-4, -1)]:
            px(img, hx + a + 1, hy + b, "terre_3", ox, oy)
        px(img, hx + 3, hy + 4, "pierre_1", ox, oy)  # barbiche
    quadrupede("sprites/bouquetin.png", 28, 24, 12, 7, 6, "pierre_1", "terre_1", "pierre_2", (4, 4), 3,
               1, bouquetin, "terre_1", 1)

    # races de petits rongeurs : lièvre du désert (sable, grandes oreilles), marmotte (collines)
    for fichier, robe, clair, oreille in [("sprites/lievre_desert.png", "sable_1", "sable_3", 2),
                                          ("sprites/marmotte.png", "terre_2", "terre_4", 0)]:
        img = nouvelle(16 * 2, 16 * 2)
        poses = [(0, 0), (0, 1), (1, 0), (-1, 1)]
        for i, (saut, o) in enumerate(poses):
            ox, oy = (i % 2) * 16, (i // 2) * 16
            if oreille:
                rect(img, 4, 10 - saut, 10, 14 - saut, robe, ox, oy)
                rect(img, 9, 8 - saut, 12, 11 - saut, robe, ox, oy)
                rect(img, 10, 3 - saut + o, 10, 7 - saut, clair, ox, oy)
                rect(img, 11, 4 - saut + o, 11, 7 - saut, robe, ox, oy)
            else:
                rect(img, 3, 9 - saut, 10, 14 - saut, robe, ox, oy)
                rect(img, 9, 8 - saut, 12, 12 - saut, robe, ox, oy)
                rect(img, 4, 13 - saut, 9, 14 - saut, clair, ox, oy)
                px(img, 12, 11 - saut, clair, ox, oy)
            px(img, 11, 9 - saut, "nuit_1", ox, oy)
            px(img, 3, 11 - saut, clair, ox, oy)
            rect(img, 5, 14 - saut, 6, 15 - saut, robe, ox, oy)
            contour(img, ox, oy, 16, 16)
        sauver(img, fichier)


def predateurs():
    # loup : gris, oreilles dressées, queue touffue basse
    def loup(img, ox, oy, hx, hy, x0, top, ligne, f):
        px(img, hx, hy - 1, "pierre_1", ox, oy)
        px(img, hx + 1, hy - 2, "pierre_1", ox, oy)
        px(img, hx + 5, hy + 2, "nuit_1", ox, oy)  # truffe
        for k in range(4):
            px(img, x0 - 1 - k // 2, top + 1 + k, "pierre_1", ox, oy)
            px(img, x0 - 2 - k // 2, top + 2 + k, "nuit_2", ox, oy)
        rect(img, x0 + 2, top, x0 + 8, top, "nuit_2", ox, oy)  # dos sombre
    quadrupede("sprites/loup.png", 32, 20, 13, 5, 6, "pierre_1", "nuit_2", "pierre_2", (6, 3), 2, None, loup)

    # ours des cavernes : massif, brun sombre, bosse, oreilles rondes
    def ours(img, ox, oy, hx, hy, x0, top, ligne, f):
        rect(img, x0 + 3, top - 2, x0 + 9, top - 1, "terre_1", ox, oy)  # bosse
        px(img, hx + 1, hy - 1, "terre_1", ox, oy)
        px(img, hx + 5, hy + 2, "nuit_1", ox, oy)
    quadrupede("sprites/ours.png", 40, 28, 20, 10, 6, "terre_1", "nuit_2", "terre_2", (6, 5), 1, None, ours, "nuit_2", 2)

    # lion des cavernes : fauve, sans crinière, queue à pompon
    def lion(img, ox, oy, hx, hy, x0, top, ligne, f):
        for k in range(6):
            px(img, x0 - 1 - k // 2, top + 1 + k // 2, "sable_1", ox, oy)
        px(img, x0 - 4, top + 4, "terre_1", ox, oy)
        px(img, x0 - 4, top + 5, "terre_1", ox, oy)
        px(img, hx + 1, hy - 1, "sable_1", ox, oy)
        px(img, hx + 5, hy + 3, "terre_1", ox, oy)
    quadrupede("sprites/lion_cavernes.png", 40, 24, 18, 7, 8, "sable_2", "sable_1", "sable_3", (6, 4), 2, None, lion, "terre_2")

    # hyène : dos fuyant, robe tachetée, crinière courte
    def hyene(img, ox, oy, hx, hy, x0, top, ligne, f):
        for (a, b) in [(2, 2), (5, 1), (8, 3), (4, 4), (10, 2)]:
            px(img, x0 + a, top + b, "terre_1", ox, oy)
        for k in range(5):
            px(img, x0 + 8 + k, top - 1, "terre_1", ox, oy)
        px(img, hx + 1, hy - 1, "terre_1", ox, oy)
    quadrupede("sprites/hyene.png", 32, 24, 13, 6, 8, "sable_1", "terre_2", "sable_2", (5, 4), 3, 2, hyene, "terre_1")


def faune_biomes():
    # renne (toundra) : robe gris-brun, cou clair, bois en arc
    def renne(img, ox, oy, hx, hy, x0, top, ligne, f):
        for (a, b) in [(0, -1), (-1, -2), (-1, -3), (0, -4), (1, -5), (2, -5), (-2, -4), (3, -4)]:
            px(img, hx + a + 1, hy + b, "terre_4", ox, oy)
        rect(img, hx - 2, top - 1, hx - 1, top + 3, "ciel_4", ox, oy)
        px(img, x0 - 1, top + 1, "ciel_4", ox, oy)
    quadrupede("sprites/renne.png", 32, 28, 14, 6, 8, "pierre_1", "terre_1", "pierre_2", (5, 4), 4, None, renne, "terre_1")

    # mammouth laineux (toundra) : énorme, bosse, défenses recourbées, trompe
    def mammouth(img, ox, oy, hx, hy, x0, top, ligne, f):
        rect(img, x0 + 4, top - 4, x0 + 16, top - 1, "terre_1", ox, oy)
        rect(img, x0 + 18, top - 3, x0 + 22, top, "terre_1", ox, oy)
        for k in range(6):
            px(img, hx + 5, hy + 4 + k, "terre_1", ox, oy)      # trompe
        for (a, b) in [(4, 6), (5, 7), (6, 7), (7, 6), (8, 5)]:
            px(img, hx + a, hy + b, "ciel_4", ox, oy)            # défense
        for k in range(0, 22, 3):
            px(img, x0 + k, top + 11 + (k % 2), "terre_2", ox, oy)  # longs poils
    quadrupede("sprites/mammouth.png", 48, 40, 24, 12, 10, "terre_1", "nuit_2", "terre_2", (7, 7), 0, None, mammouth, "nuit_2", 3)

    # buffle (savane) : massif, sombre, cornes en casque
    def buffle(img, ox, oy, hx, hy, x0, top, ligne, f):
        for (a, b) in [(0, -1), (-1, -1), (-2, 0), (2, -1), (3, -1), (4, 0)]:
            px(img, hx + a, hy + b, "pierre_2", ox, oy)
    quadrupede("sprites/buffle.png", 40, 28, 19, 9, 7, "nuit_2", "nuit_1", "nuit_2", (6, 5), 1, 3, buffle, "nuit_1", 2)


# ---------------------------------------------------------------- nuit
def etoiles():
    """Ciel étoilé (480 x 160), affiché la nuit par-dessus le ciel d'aube."""
    img = nouvelle(480, 160)
    rng = random.Random(77)
    for _ in range(200):
        x, y = rng.randint(0, 479), rng.randint(0, 150)
        c = "ciel_4" if rng.random() < 0.75 else "ciel_3"
        px(img, x, y, c)
        if rng.random() < 0.06:  # quelques étoiles en croix, plus brillantes
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                px(img, x + dx, y + dy, "ciel_3")
    # voie lactée : bande diagonale de poussière d'étoiles
    for _ in range(260):
        t = rng.random()
        x = int(t * 480)
        y = int(20 + t * 70 + rng.gauss(0, 7))
        if 0 <= y < 160:
            px(img, x, y, "ciel_3")
    sauver(img, "backgrounds/etoiles.png")


def nocturnes():
    # chauve-souris : 16 x 8, 2 frames (ailes hautes, ailes basses)
    img = nouvelle(16 * 2, 8)
    for f in range(2):
        ox = f * 16
        rect(img, 7, 3, 8, 5, "nuit_2", ox)
        px(img, 7, 2, "nuit_2", ox)
        px(img, 8, 2, "nuit_2", ox)
        for k in range(5):
            dy = (-k // 2) if f == 0 else (k // 2)
            px(img, 6 - k, 4 + dy, "nuit_2", ox)
            px(img, 9 + k, 4 + dy, "nuit_2", ox)
        px(img, 7, 3, "fruit_2", ox)
        px(img, 8, 3, "fruit_2", ox)
    sauver(img, "sprites/chauve_souris.png")

    # hibou grand-duc perché : 12 x 16, 2 frames (yeux ouverts, clignement)
    img = nouvelle(12 * 2, 16)
    for f in range(2):
        ox = f * 12
        rect(img, 3, 4, 8, 13, "terre_2", ox)
        rect(img, 4, 9, 7, 13, "terre_4", ox)
        px(img, 3, 3, "terre_1", ox)
        px(img, 8, 3, "terre_1", ox)  # aigrettes
        for (x, y) in ((4, 9), (6, 11), (5, 12)):
            px(img, x, y, "terre_2", ox)
        if f == 0:
            px(img, 4, 6, "sable_3", ox)
            px(img, 7, 6, "sable_3", ox)
        else:
            px(img, 4, 6, "terre_1", ox)
            px(img, 7, 6, "terre_1", ox)
        px(img, 5, 7, "nuit_2", ox)
        px(img, 6, 7, "nuit_2", ox)
        rect(img, 4, 14, 7, 14, "nuit_2", ox)  # serres
        rect(img, 0, 15, 11, 15, "terre_1", ox)  # branche
        contour(img, ox, 0, 12, 16)
    sauver(img, "sprites/hibou.png")


# ---------------------------------------------------------------- oiseaux et poissons
def _oiseau_cadre(W, H, o, pose):
    """Un oiseau de profil tourné vers la droite. pose : debout, picore, saut, ailes_hautes, ailes_basses."""
    img = nouvelle(W, H)
    bl, bh = o["corps"]
    patte = 0 if pose in ("ailes_hautes", "ailes_basses") else o["patte"]
    vol = patte == 0
    sol = H - 1 - (1 if pose == "saut" else 0)
    cy = (H // 2) if vol else sol - patte - bh // 2
    cx = W // 2 - 1
    # queue
    for k in range(o["queue"]):
        px(img, cx - bl // 2 - k, cy - (k // 2 if not vol else 0), o["dos"])
    # corps
    disque(img, cx, cy, bl // 2, max(1, bh // 2), o["dos"])
    disque(img, cx + 1, cy + max(1, bh // 2) // 2 + (0 if bh < 4 else 1), max(1, bl // 2 - 2), max(1, bh // 4), o["ventre"])
    if o.get("marque"):
        for (dx, dy) in o["marque"][1]:
            px(img, cx + dx, cy + dy, o["marque"][0])
    # cou et tête
    cou = o["cou"]
    if pose == "picore":
        hx, hy = cx + bl // 2 + 1, cy + bh // 2
        for k in range(cou):
            px(img, cx + bl // 2, cy + k, o["cou_c"] if "cou_c" in o else o["tete"])
    else:
        hx, hy = cx + bl // 2, cy - bh // 2 - cou
        for k in range(cou + 1):
            px(img, hx - 1, cy - bh // 2 - k + 1, o.get("cou_c", o["tete"]))
    rect(img, hx - 1, hy - 1, hx + 1, hy, o["tete"])
    if o.get("calotte"):
        rect(img, hx - 1, hy - 1, hx + 1, hy - 1, o["calotte"])
    px(img, hx + 1, hy - 1, "nuit_1")  # œil
    for k in range(o["bec_l"]):
        px(img, hx + 2 + k, hy if pose != "picore" else hy + k // 2, o["bec"])
    # ailes en vol
    if pose == "ailes_hautes":
        for k in range(o["aile"]):
            px(img, cx - 1 - k // 3, cy - 1 - k, o["aile_c"])
            px(img, cx - k // 3, cy - 1 - k, o["aile_c"])
    elif pose == "ailes_basses":
        for k in range(o["aile"]):
            px(img, cx - 1 - k // 3, cy + 1 + k // 2, o["aile_c"])
            px(img, cx - k // 3, cy + 1 + k // 2, o["aile_c"])
    else:
        rect(img, cx - bl // 2 + 1, cy - bh // 2 + 1, cx + 1, cy - bh // 2 + 1, o["aile_c"])
    contour(img, 0, 0, W, H)
    # pattes fines, sans contour
    if not vol:
        for k in range(patte):
            px(img, cx - 1, sol - k, o["pattes"])
            if pose != "saut":
                px(img, cx + 1, sol - k, o["pattes"])
    return img


def oiseau(fichier, W, H, **o):
    """Feuille 2 x 3 : idle (debout, picore), marche (debout, saut), vol (ailes hautes, basses)."""
    o.setdefault("aile_c", o["dos"])
    o.setdefault("queue", 2)
    o.setdefault("bec_l", 1)
    o.setdefault("pattes", "terre_1")
    feuille = nouvelle(W * 2, H * 3)
    for ligne, poses in enumerate((("debout", "picore"), ("debout", "saut"), ("ailes_hautes", "ailes_basses"))):
        for f, pose in enumerate(poses):
            feuille.paste(_oiseau_cadre(W, H, o, pose), (f * W, ligne * H))
    sauver(feuille, fichier)


def rapace(fichier, W, H, dos, ventre, tete, envergure, queue_c):
    """Grand oiseau qui plane, vu de dessous en vol : 2 frames (plané, battement)."""
    feuille = nouvelle(W * 2, H)
    for f in range(2):
        img = nouvelle(W, H)
        cx, cy = W // 2, H // 2
        for k in range(envergure):
            dy = (k // 4) if f == 0 else -(k // 3)
            px(img, cx - 2 - k, cy + dy, dos)
            px(img, cx + 2 + k, cy + dy, dos)
            if k < envergure - 2:
                px(img, cx - 2 - k, cy + dy + 1, ventre)
                px(img, cx + 2 + k, cy + dy + 1, ventre)
        rect(img, cx - 2, cy - 1, cx + 2, cy + 2, dos)
        rect(img, cx - 1, cy, cx + 1, cy + 1, ventre)
        rect(img, cx - 1, cy + 3, cx + 1, cy + 4, queue_c)
        rect(img, cx - 1, cy - 3, cx + 1, cy - 2, tete)
        contour(img, 0, 0, W, H)
        feuille.paste(img, (f * W, 0))
    sauver(feuille, fichier)


def oiseaux():
    oiseau("sprites/corbeau.png", 14, 12, corps=(7, 4), patte=2, cou=0, dos="nuit_1", ventre="nuit_2",
           tete="nuit_1", bec="nuit_2", bec_l=2, aile=5, aile_c="nuit_2", queue=3)
    oiseau("sprites/perdrix.png", 12, 12, corps=(7, 5), patte=1, cou=0, dos="terre_3", ventre="pierre_2",
           tete="terre_4", bec="terre_1", aile=4, queue=1, calotte="fruit_2",
           marque=("terre_1", [(-1, 0), (1, 1), (-2, 1)]))
    oiseau("sprites/pigeon_ramier.png", 12, 12, corps=(7, 4), patte=1, cou=1, dos="pierre_1", ventre="pierre_2",
           tete="pierre_1", cou_c="vegetation_2", bec="sable_3", aile=5, queue=2, marque=("ciel_4", [(0, -1)]))
    oiseau("sprites/outarde.png", 18, 16, corps=(10, 6), patte=4, cou=3, dos="sable_2", ventre="ciel_4",
           tete="pierre_2", bec="terre_3", bec_l=2, aile=7, queue=2, marque=("terre_2", [(-2, -1), (0, -2), (2, -1), (-1, 0)]))
    oiseau("sprites/ganga.png", 12, 12, corps=(7, 4), patte=1, cou=0, dos="sable_1", ventre="sable_3",
           tete="sable_2", bec="terre_2", aile=4, queue=3, marque=("terre_2", [(-2, 0), (0, -1)]))
    oiseau("sprites/heron.png", 16, 24, corps=(8, 5), patte=7, cou=6, dos="pierre_1", ventre="ciel_4",
           tete="ciel_4", cou_c="ciel_4", calotte="nuit_1", bec="sable_2", bec_l=4, aile=7, queue=2)
    oiseau("sprites/choucas.png", 12, 12, corps=(6, 4), patte=1, cou=0, dos="nuit_2", ventre="pierre_1",
           tete="nuit_1", calotte="pierre_2", bec="nuit_1", aile=4, queue=2)
    rapace("sprites/buse.png", 24, 12, "terre_2", "terre_4", "terre_3", 9, "terre_3")
    rapace("sprites/vautour.png", 32, 12, "nuit_2", "terre_2", "sable_3", 12, "nuit_2")


def poisson():
    """Poisson qui saute hors de l'eau : 6 frames de 16 x 16 (calme, rides, saut, retombée, gerbe)."""
    W = H = 16
    feuille = nouvelle(W * 6, H)
    eau, ecume = "eau_2", "ciel_4"
    for f in range(6):
        img = nouvelle(W, H)
        base = H - 2
        if f in (0, 1):
            rect(img, 5 + f, base, 10 - f, base, eau)
            if f == 1:
                px(img, 4, base, ecume)
                px(img, 11, base, ecume)
        elif f in (2, 3):
            y = base - (4 if f == 2 else 7)
            rect(img, 5, y, 9, y + 1, "pierre_2")
            px(img, 10, y, "pierre_2")
            rect(img, 6, y + 1, 8, y + 1, "ciel_3")
            px(img, 4, y - 1, "pierre_1")
            px(img, 4, y + 2, "pierre_1")
            px(img, 9, y, "nuit_1")
            if f == 2:
                rect(img, 6, base, 9, base, ecume)
        elif f == 4:
            rect(img, 6, base - 2, 9, base - 1, "pierre_2")
            px(img, 10, base - 1, "pierre_1")
            rect(img, 4, base, 11, base, eau)
        else:
            for (x, y) in ((4, base - 2), (7, base - 3), (10, base - 2), (5, base - 1), (9, base - 1)):
                px(img, x, y, ecume)
            rect(img, 3, base, 12, base, eau)
        contour(img, 0, 0, W, H)
        feuille.paste(img, (f * W, 0))
    sauver(feuille, "sprites/poisson.png")


# Espèces de poissons qui nagent sous l'eau : (fichier, longueur, hauteur, dos, ventre, motif, nageoire)
ESPECES_POISSONS = {
    "truite":    (12, 4, "pierre_1", "ciel_3", "taches_rouges", "pierre_1"),
    "saumon":    (14, 4, "eau_1", "fruit_2", "ventre_rose", "pierre_1"),
    "brochet":   (16, 3, "vegetation_2", "sable_2", "barres", "vegetation_1"),
    "carpe":     (12, 5, "terre_3", "sable_2", "ecailles", "terre_2"),
    "tanche":    (10, 4, "vegetation_1", "vegetation_3", "uni", "vegetation_1"),
    "bar":       (14, 4, "pierre_2", "ciel_4", "ligne", "pierre_1"),
    "maquereau": (12, 3, "eau_1", "ciel_4", "rayures", "eau_1"),
    "dorade":    (10, 5, "ciel_2", "ciel_4", "front_dore", "pierre_1"),
}


def poissons_nageurs():
    """Poissons vus de côté sous l'eau, tête à droite : 4 images de nage (la queue bat)."""
    for nom, (L, H, dos, ventre, motif, nageoire) in ESPECES_POISSONS.items():
        W, Hc = 24, 12
        feuille = nouvelle(W * 4, Hc)
        for f in range(4):
            img = nouvelle(W, Hc)
            x0 = (W - L - 4) // 2 + 3
            yc = Hc // 2
            # corps fuselé : plus haut au premier tiers
            for i in range(L):
                t = i / max(1, L - 1)
                import math
                prof = math.sin(math.pi * min(1.0, 0.15 + t * 0.85) ** 0.9)
                haut = max(0, round(H / 2 * prof + 0.3))
                bas = max(0, round((H - 1) / 2 * prof))
                for dy in range(-haut, bas + 1):
                    c = dos if dy < 0 else ventre
                    if dy == 0 and motif == "ligne":
                        c = "pierre_1"
                    px(img, x0 + i, yc + dy, c)
                if motif == "taches_rouges" and i % 3 == 1 and 1 < i < L - 2:
                    px(img, x0 + i, yc - 1, "fruit_2")
                if motif == "barres" and i % 3 == 0 and 1 < i < L - 3:
                    px(img, x0 + i, yc - 1, "vegetation_3")
                    px(img, x0 + i, yc, "vegetation_3")
                if motif == "rayures" and i % 2 == 0 and 1 < i < L - 2:
                    px(img, x0 + i, yc - 1, "nuit_2")
                if motif == "ecailles" and (i + f // 2) % 2 == 0 and 1 < i < L - 2:
                    px(img, x0 + i, yc, "terre_2")
                if motif == "ventre_rose" and 2 < i < L - 2:
                    px(img, x0 + i, yc + 1, "fruit_2")
            if motif == "front_dore":
                px(img, x0 + L - 3, yc - 1, "sable_3")
                px(img, x0 + L - 4, yc - 1, "sable_3")
            # oeil
            px(img, x0 + L - 2, yc - 1, "nuit_1")
            # nageoire dorsale
            px(img, x0 + L // 2, yc - H // 2 - 1, nageoire)
            px(img, x0 + L // 2 - 1, yc - H // 2 - 1, nageoire)
            # queue qui bat : haut, milieu, bas, milieu
            dq = (-1, 0, 1, 0)[f]
            px(img, x0 - 1, yc + (dq if f else 0) // 2, nageoire)
            for k in (2, 3):
                px(img, x0 - k, yc + dq - (k - 1), nageoire)
                px(img, x0 - k, yc + dq + (k - 1), nageoire)
            px(img, x0 - 4, yc + dq - 2, nageoire)
            px(img, x0 - 4, yc + dq + 2, nageoire)
            contour(img, 0, 0, W, Hc)
            feuille.paste(img, (f * W, 0))
        sauver(feuille, "sprites/poissons/%s.png" % nom)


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
    feu_tribu()
    props()
    ciel()
    fonds()
    interface()
    biomes()
    faune()
    etoiles()
    nocturnes()
    oiseaux()
    poisson()
    predateurs()
    lointains_biomes()
    grottes()
    biomes_2()
    faune_biomes()
    littoral()
    poissons_nageurs()
    # les êtres vivants détaillés (outils/generer_etres.py) remplacent les dessins provisoires
    import generer_etres
    generer_etres.main()
    # Les dessins PixelLab (héros, aurochs, cerf, biche, loup) remplacent les versions dessinées ici.
    import integrer_pixellab
    for chemin, decl in integrer_pixellab.PERSONNAGES.items():
        integrer_pixellab.feuille(chemin, decl)
    print("Assets générés dans", ASSETS)
