#!/usr/bin/env python3
"""Bibliothèque d'éléments où le jeu pioche pour construire ses paysages : arbres, arbres
fruitiers, buissons à baies, rochers, herbes, buissons, fleurs, bois morts.

Chaque élément est dessiné ici (pixel art à la palette de l'âge), rangé dans
assets/bibliotheque/<categorie>/<id>.png et déclaré dans data/objets/bibliotheque.json avec
sa catégorie et ses biomes. Les règles de peuplement (data/peuplement/) demandent une
catégorie (« un rocher ») et le seed tire une variante adaptée au biome.

Toute la végétation (arbres, fruitiers, buissons, herbes, fleurs, champignons, cactus, plantes
d'eau) est dessinée en pixels fins par outils/vegetation_fine.py : charpente ramifiée, feuillage
en multiples touffes ombrées accrochées aux branches (jamais de feuillage dans le vide), écorce
texturée, contour sélectif. Rochers, bois morts et coquillages restent dessinés en taille
logique puis affinés (outils/affinage.py).

Ajouter une espèce : une entrée dans ARBRES, FRUITIERS, BAIES, CHAMPIGNONS, ROCHERS, VEGETAUX
ou DECORS, relancer.
Usage : python3 outils/bibliotheque.py   (depuis la racine du projet)
Sortie annexe : outils/planche_bibliotheque.png, planche de toutes les variantes.
"""
import copy, json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import ASSETS, P, RACINE, contour, nouvelle, px, rect, sauver  # noqa: E402
from affinage import ECHELLE  # noqa: E402
import vegetation_fine as V  # noqa: E402

from PIL import Image  # noqa: E402

PLAINE = ["plaine", "transition", "collines", "riviere"]
PRAIRIE = ["plaine", "transition", "riviere"]
FORET = ["foret"]
DESERT = ["desert"]
HAUTS = ["collines"]
EAU = ["riviere"]
SAVANE = ["savane"]
MARAIS = ["marais"]
TOUNDRA = ["toundra"]
COTE = ["cote"]

# ------------------------------------------------------------------ outils de dessin
def disque(img, cx, cy, rx, ry, c, ox=0, oy=0):
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if ((x - cx) / max(rx, 0.5)) ** 2 + ((y - cy) / max(ry, 0.5)) ** 2 <= 1:
                px(img, x, y, c, ox, oy)


def ligne(img, x0, y0, x1, y1, ep, c, ox=0):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for k in range(n + 1):
        t = k / max(1, n)
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        e = max(1, round(ep * (1 - 0.5 * t)))
        for d in range(e):
            px(img, int(round(x)) - e // 2 + d, int(round(y)), c, ox)


def opaque(img, x, y):
    return 0 <= x < img.width and 0 <= y < img.height and img.getpixel((x, y))[3] != 0


# ------------------------------------------------------------------ rochers
def rocher(W, H, graine, couleurs=("pierre_1", "pierre_2", "nuit_2"), forme="bloc", mousse=False):
    img = nouvelle(W, H)
    rng = random.Random(graine)
    c1, c2, c3 = couleurs
    if forme == "galets":
        for _ in range(5):
            x, r = rng.randint(4, W - 5), rng.randint(2, max(3, H // 3))
            disque(img, x, H - r, r, r * 0.7, c1)
            disque(img, x - 1, H - r - 1, r * 0.5, r * 0.35, c2)
    elif forme == "aiguille":
        for y in range(2, H):
            demi = 2 + (y - 2) * (W // 2 - 3) // max(1, H - 2) + (1 if (y // 5) % 2 else 0)
            rect(img, W // 2 - demi, y, W // 2 + demi - 1, y, c1)
            rect(img, W // 2 - demi, y, W // 2 - demi + 1, y, c2)
    else:
        # bloc : union de quelques ellipses posées au sol, faces éclairées en haut à gauche
        masses = []
        for k in range(rng.randint(2, 3)):
            rx = W / 2 * rng.uniform(0.45, 0.8)
            ry = (H * rng.uniform(0.5, 0.9)) if forme == "bloc" else H * 0.45
            cx = rng.uniform(rx, W - rx)
            masses.append((cx, H - 1, rx, ry))
        for (cx, cy, rx, ry) in masses:
            disque(img, cx, cy, rx, ry, c1)
        for (cx, cy, rx, ry) in masses:
            disque(img, cx - rx * 0.2, cy - ry * 0.25, rx * 0.6, ry * 0.55, c2)
        for y in range(H):
            for x in range(W):
                if opaque(img, x, y) and (x - W * 0.55) + (y - H * 0.6) * 1.5 > W * 0.25:
                    px(img, x, y, c3)
        x = rng.randint(W // 3, W // 2)
        for k in range(min(4, H // 3)):
            if opaque(img, x + k // 2, H - H // 2 + k):
                px(img, x + k // 2, H - H // 2 + k, c3)
    if mousse:
        for x in range(W):
            for y in range(H):
                if opaque(img, x, y):
                    if (x * 5 + graine) % 7 < 4:
                        px(img, x, y, "vegetation_2")
                        if x % 3 == 0:
                            px(img, x, y + 1, "vegetation_1")
                    break
    contour(img, 0, 0, W, H)
    return img


# ------------------------------------------------------------------ bois mort
def bois_mort(W, H, graine, forme):
    img = nouvelle(W, H)
    rng = random.Random(graine)
    if forme == "tronc":
        rect(img, 2, H - 7, W - 5, H - 1, "terre_1")
        rect(img, 2, H - 7, W - 5, H - 6, "terre_2")
        disque(img, W - 5, H - 4, 3, 3, "terre_3")
        px(img, W - 5, H - 4, "terre_1")
        for x in range(4, W - 8, rng.randint(4, 6)):
            px(img, x, H - 8, "vegetation_2")
    elif forme == "souche":
        rect(img, W // 2 - 6, H - 10, W // 2 + 5, H - 1, "terre_1")
        rect(img, W // 2 - 6, H - 10, W // 2 + 5, H - 10, "terre_3")
        rect(img, W // 2 - 8, H - 2, W // 2 + 7, H - 1, "terre_1")
        for x in range(W // 2 - 6, W // 2 + 6, 2):
            px(img, x, H - 9 + (x % 3), "vegetation_2")
    else:  # branches tombées
        for k in range(3):
            y = H - 2 - k * 2
            x0, x1 = rng.randint(1, 6), rng.randint(W - 8, W - 2)
            ligne(img, x0, y, x1, y - rng.randint(0, 2), 1, "terre_2" if k % 2 else "terre_1")
    contour(img, 0, 0, W, H)
    return img


# ------------------------------------------------------------------ coquillages, termitières
def coquilles(W, H, graine):
    rng = random.Random(graine)
    img = nouvelle(W, H)
    for _ in range(rng.randint(3, 5)):
        x = rng.randint(1, W - 4)
        y = rng.randint(H - 3, H - 2)
        c = rng.choice(["ciel_4", "ciel_3", "sable_3", "fruit_2"])
        rect(img, x, y, x + 2, y + 1, c)
        px(img, x + 1, y - 1, c)
        px(img, x + 1, y, "pierre_2")
    return img


def etoile_mer(W, H, graine):
    img = nouvelle(W, H)
    cx, cy = W // 2, H - 3
    for (dx, dy) in ((0, -2), (-2, -1), (2, -1), (-1, 1), (1, 1), (0, -1), (-1, 0), (1, 0), (0, 0)):
        px(img, cx + dx, cy + dy, "terre_3")
    px(img, cx, cy, "fruit_2")
    return img


def termitiere(W, H, graine, forme):
    img = nouvelle(W, H)
    rng = random.Random(graine)
    if forme == "termitiere":
        for k, (dx, h) in enumerate([(0, H - 1), (-4, H - 8), (5, H - 12)]):
            x = W // 2 + dx
            for y in range(H - h, H):
                demi = 2 + (y - (H - h)) * 5 // max(1, h)
                rect(img, x - demi, y, x + demi, y, "terre_3")
                px(img, x - demi, y, "terre_4")
            for y in range(H - h + 3, H - 1, 5):
                px(img, x + 1, y, "terre_1")
    else:  # fourmilière d'aiguilles
        disque(img, W // 2, H - 1, W // 2 - 2, H - 2, "terre_2")
        for _ in range(40):
            x, y = rng.randint(3, W - 4), rng.randint(2, H - 1)
            if opaque(img, x, y):
                px(img, x, y, rng.choice(["terre_1", "terre_3", "sable_1"]))
    contour(img, 0, 0, W, H)
    return img


# Rochers (décor) : id, nom, biomes, couleurs, forme, mousse, taille, variantes
ROCHERS = [
    ("granit", "rocher de granit", PLAINE + HAUTS, ("pierre_1", "pierre_2", "nuit_2"), "bloc", False, (32, 20), 4),
    ("calcaire", "rocher calcaire", PLAINE + HAUTS, ("pierre_2", "ciel_4", "pierre_1"), "bloc", False, (28, 20), 3),
    ("rocher_moussu", "rocher moussu", FORET + EAU, ("pierre_1", "pierre_2", "nuit_2"), "bloc", True, (36, 24), 4),
    ("roche_plate", "roche plate", PLAINE + HAUTS + EAU, ("pierre_1", "pierre_2", "nuit_2"), "plat", False, (40, 12), 3),
    ("gres", "bloc de grès", DESERT, ("sable_1", "sable_2", "terre_2"), "bloc", False, (32, 24), 4),
    ("basalte", "basalte", HAUTS, ("nuit_2", "pierre_1", "nuit_1"), "bloc", False, (28, 24), 2),
    ("aiguille", "aiguille rocheuse", HAUTS + DESERT, ("pierre_1", "pierre_2", "nuit_2"), "aiguille", False, (20, 36), 2),
    ("bloc_erratique", "bloc erratique", TOUNDRA, ("pierre_1", "pierre_2", "nuit_2"), "bloc", False, (40, 28), 3),
    ("dalle_givree", "dalle givrée", TOUNDRA + HAUTS, ("pierre_2", "ciel_4", "pierre_1"), "plat", False, (36, 12), 2),
    ("kopje", "kopje de granit", SAVANE, ("terre_3", "sable_2", "terre_1"), "bloc", False, (44, 28), 2),
    ("galets", "pierres", EAU + HAUTS + MARAIS, ("pierre_1", "pierre_2", "nuit_2"), "galets", False, (32, 12), 3),
]


def _lierre(img):
    rng = random.Random(img.width * 7 + img.height)
    for x in range(img.width):
        for y in range(img.height):
            if opaque(img, x, y) and img.getpixel((x, y))[:3] != P["nuit_1"][:3] and rng.random() < 0.35 and y < img.height * 0.8:
                px(img, x, y, rng.choice(["vegetation_1", "vegetation_2"]))
    return img


def _lichen(img):
    rng = random.Random(img.width * 11 + img.height)
    for x in range(img.width):
        for y in range(img.height):
            if opaque(img, x, y) and img.getpixel((x, y))[:3] != P["nuit_1"][:3] and rng.random() < 0.12:
                px(img, x, y, rng.choice(["vegetation_4", "sable_3"]))
    return img


# Champignons comestibles à cueillir : id, nom, biomes, chapeau, forme, variantes


# ------------------------------------------------------------------ végétation détaillée
# Toute la végétation est dessinée en pixels fins par outils/vegetation_fine.py (V). Les tailles
# suivent l'échelle de référence (docs/direction-artistique.md) : 1 m = 16 unités, humain 26 u,
# arbre adulte 115-150 u, jeune arbre et fruitier 48-80 u, buisson 13-32 u, herbes 2-10 u.
F = ("vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4")
F_CLAIR = ("vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4", "vegetation_5")
F_SOMBRE = ("vegetation_0", "vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3")
F_AIG = ("vegetation_0", "aiguille_1", "aiguille_2", "vegetation_3", "vegetation_4")
F_AIG_SOMBRE = ("vegetation_0", "vegetation_0", "aiguille_1", "aiguille_2", "vegetation_3")
F_GRIS = ("vegetation_0", "vegetation_1", "pierre_1", "pierre_2", "ciel_4")
F_SEC = ("vegetation_0", "vegetation_1", "vegetation_2", "sable_2", "sable_3")
F_ROUX = ("terre_1", "terre_2", "terre_3", "sable_2", "sable_3")
F_CYPRES = ("vegetation_0", "terre_1", "vegetation_2", "vegetation_3", "sable_2")
E_BRUN = ("terre_1", "terre_2", "terre_3", "terre_4")
E_GRIS = ("nuit_2", "pierre_1", "pierre_2", "ciel_4")
E_BLANC = ("pierre_1", "pierre_2", "ciel_4", "ciel_4")
E_ROUGE = ("terre_1", "terre_2", "terre_3", "sable_2")
E_SOMBRE = ("nuit_1", "nuit_2", "terre_1", "terre_2")


def _f5(f3):
    """Rampe de 3 verts -> rampe de feuillage de 5 tons (liseré, ombre, base, clair, éclat)."""
    return (V.ton(f3[0], -1), f3[0], f3[1], f3[2], V.ton(f3[2], 1))


def _bouleau(**k):
    return dict(ecorce=E_BLANC, texture="bouleau", **k)


# Ce qu'un buisson à baies dépouillé donne encore : des branches (bloc « epuisement.restes »)
RESTES_BUISSON = {"libelle_action": "Ramasser des branches", "usages": 1, "duree_usage": 1.0,
                  "ressource": {"bois": 1}, "evenement": "bois_ramasse"}

# Arbres à abattre : id, nom, biomes, bois, type, (largeur, hauteur), réglages, variantes
ARBRES = [
    ("chene", "chêne", PLAINE + FORET, 5, "feuillu", (132, 144), dict(hauteur_tronc=0.34, ep=9, ecart=0.95, ratio=0.6, rayon=17, branches_tronc=2), 4),
    ("hetre", "hêtre", FORET, 5, "feuillu", (116, 150), dict(hauteur_tronc=0.4, ep=8, ecart=0.7, ratio=0.6, rayon=15, ecorce=E_GRIS, texture="aucune", branches_tronc=3), 3),
    ("frene", "frêne", PRAIRIE + FORET, 4, "feuillu", (104, 146), dict(hauteur_tronc=0.45, ep=6, ecart=0.6, ratio=0.62, rayon=12, feuilles=F_CLAIR, branches_tronc=2, densite=0.8), 3),
    ("bouleau", "bouleau", PLAINE + HAUTS, 3, "feuillu", (64, 128), _bouleau(hauteur_tronc=0.55, ep=4.5, ecart=0.45, ratio=0.5, rayon=10, montee=0.9, branches_tronc=3), 3),
    ("saule", "saule pleureur", EAU + PRAIRIE, 3, "feuillu", (124, 120), dict(hauteur_tronc=0.32, ep=8, ecart=1.0, ratio=0.6, rayon=15, pleureur=1.8, montee=0.8, n_div=(3, 3), feuilles=F_CLAIR), 3),
    ("peuplier", "peuplier", EAU + PRAIRIE, 3, "feuillu", (44, 150), dict(hauteur_tronc=0.25, ep=5, prof=2, ecart=0.18, ratio=0.8, montee=0.6, rayon=11, branches_tronc=8, aplat=1.2, n_div=(2, 2)), 3),
    ("pin", "pin sylvestre", HAUTS + FORET, 4, "feuillu", (100, 146), dict(hauteur_tronc=0.55, ep=5, prof=3, ecart=1.0, ratio=0.55, montee=1.2, rayon=17, aplat=0.5, feuilles=F_AIG, ecorce=E_ROUGE, branches_tronc=2, densite=1.3), 3),
    ("sapin", "sapin", HAUTS + FORET, 4, "conifere", (76, 148), dict(etages=10, feuilles=F_AIG_SOMBRE), 3),
    ("acacia", "acacia parasol", DESERT + SAVANE, 3, "feuillu", (136, 112), dict(hauteur_tronc=0.5, ep=5, ecart=1.0, ratio=0.65, montee=1.35, rayon=18, aplat=0.4, n_div=(2, 3), densite=1.3), 3),
    ("palmier", "palmier", DESERT, 2, "palmier", (84, 140), dict(), 3),
    ("arbre_mort", "arbre mort", DESERT + HAUTS + FORET + MARAIS, 2, "nu", (80, 116), dict(), 2),
    ("baobab", "baobab", SAVANE, 6, "feuillu", (124, 128), dict(hauteur_tronc=0.6, ep=15, prof=3, ecart=1.2, ratio=0.45, montee=1.3, rayon=12, aplat=0.55, ecorce=E_GRIS), 2),
    ("dragonnier", "dragonnier", DESERT, 3, "feuillu", (96, 100), dict(hauteur_tronc=0.4, ep=7, ecart=0.9, ratio=0.55, montee=1.1, rayon=9, aplat=0.45, n_div=(2, 2), ecorce=E_GRIS, feuilles=F_SOMBRE), 2),
    ("cedre", "cèdre", HAUTS, 5, "feuillu", (136, 140), dict(hauteur_tronc=0.35, ep=8, ecart=1.2, ratio=0.55, montee=1.3, rayon=15, aplat=0.4, feuilles=F_AIG, branches_tronc=3), 2),
    ("meleze", "mélèze", HAUTS, 4, "conifere", (64, 146), dict(etages=11, feuilles=F_CLAIR, base_larg=0.45), 2),
    ("if", "if", FORET + HAUTS, 3, "feuillu", (92, 104), dict(hauteur_tronc=0.25, ep=9, ecart=1.0, ratio=0.6, rayon=15, feuilles=F_SOMBRE, ecorce=E_ROUGE, densite=1.3), 2),
    ("acacia_epineux", "acacia épineux", SAVANE, 3, "feuillu", (96, 92), dict(hauteur_tronc=0.5, ep=3.5, ecart=1.25, ratio=0.6, montee=1.3, rayon=10, aplat=0.4, feuilles=F_SEC), 2),
    ("kigelia", "kigelia", SAVANE, 4, "feuillu", (120, 112), dict(hauteur_tronc=0.35, ep=7, ecart=1.1, ratio=0.6, rayon=15, feuilles=F_SOMBRE, ecorce=E_GRIS), 2),
    ("saule_tetard", "saule têtard", MARAIS + EAU, 3, "feuillu", (84, 92), dict(hauteur_tronc=0.3, ep=11, prof=2, ecart=1.3, ratio=0.55, rayon=12, n_div=(4, 5), feuilles=F_CLAIR), 2),
    ("cypres_chauve", "cyprès chauve", MARAIS, 5, "feuillu", (72, 148), dict(hauteur_tronc=0.45, ep=9, ecart=0.4, ratio=0.6, montee=0.8, rayon=11, branches_tronc=4, feuilles=F_CYPRES, ecorce=E_ROUGE), 2),
    ("aulne_glutineux", "aulne glutineux", MARAIS, 3, "feuillu", (76, 132), dict(hauteur_tronc=0.5, ep=4.5, ecart=0.55, ratio=0.55, rayon=11, feuilles=F_SOMBRE, ecorce=E_GRIS, branches_tronc=3), 2),
    ("epicea_nain", "épicéa rabougri", TOUNDRA, 2, "conifere", (36, 64), dict(etages=7, feuilles=F_AIG_SOMBRE), 2),
    ("meleze_dahurie", "mélèze de Dahurie", TOUNDRA, 3, "conifere", (52, 104), dict(etages=9, feuilles=F_ROUX), 2),
    ("bouleau_nain", "bouleau nain", HAUTS + TOUNDRA, 1, "feuillu", (40, 32), _bouleau(hauteur_tronc=0.2, ep=2, prof=2, ecart=1.3, ratio=0.6, rayon=6, feuilles=F_CLAIR), 2),
]

# Fruitiers à cueillir : id, nom, biomes, ressource, type, taille, réglages, fruits, variantes
FRUITIERS = [
    ("pommier", "pommier sauvage", PRAIRIE, "fruits", "feuillu", (80, 76), dict(hauteur_tronc=0.3, ep=6, ecart=1.1, ratio=0.58, rayon=13), ("fruit_1", "fruit_2"), 2),
    ("poirier", "poirier sauvage", PRAIRIE + HAUTS, "fruits", "feuillu", (64, 80), dict(hauteur_tronc=0.35, ep=5, ecart=0.55, ratio=0.6, rayon=11), ("sable_3", "vegetation_5"), 2),
    ("merisier", "merisier", PLAINE + FORET, "fruits", "feuillu", (84, 80), dict(hauteur_tronc=0.38, ep=6, ecart=0.8, ratio=0.6, rayon=12, ecorce=E_SOMBRE), ("fruit_1", "fruit_2"), 2),
    ("prunier", "prunier sauvage", PRAIRIE, "fruits", "feuillu", (68, 64), dict(hauteur_tronc=0.3, ep=5, ecart=1.0, ratio=0.6, rayon=11, n_div=(2, 2)), ("nuit_2", "ciel_2"), 2),
    ("noyer", "noyer", PRAIRIE, "noix", "feuillu", (92, 84), dict(hauteur_tronc=0.32, ep=8, ecart=1.1, ratio=0.6, rayon=14, ecorce=E_GRIS), ("vegetation_4", "vegetation_5"), 2),
    ("chataignier", "châtaignier", FORET + HAUTS, "noix", "feuillu", (92, 84), dict(hauteur_tronc=0.3, ep=9, ecart=1.0, ratio=0.6, rayon=14), ("vegetation_4", "sable_3"), 2),
    ("noisetier", "noisetier", FORET + PRAIRIE, "noix", "feuillu", (60, 56), dict(hauteur_tronc=0.12, ep=2.5, prof=2, ecart=1.2, ratio=0.7, rayon=10, n_div=(4, 5)), ("terre_3", "terre_4"), 2),
    ("figuier", "figuier", PRAIRIE, "fruits", "feuillu", (80, 60), dict(hauteur_tronc=0.3, ep=6, ecart=1.2, ratio=0.6, rayon=12, ecorce=E_GRIS, texture="aucune", feuilles=F_CLAIR), ("nuit_2", "fruit_2"), 2),
    ("olivier", "olivier", HAUTS + DESERT, "fruits", "feuillu", (76, 64), dict(hauteur_tronc=0.38, ep=8, ecart=1.1, ratio=0.55, rayon=10, ecorce=E_GRIS, feuilles=F_GRIS), ("nuit_1", "nuit_2"), 2),
    ("marula", "marula", SAVANE, "fruits", "feuillu", (100, 76), dict(hauteur_tronc=0.45, ep=6, ecart=1.0, ratio=0.6, montee=1.3, rayon=12, aplat=0.5, ecorce=E_GRIS), ("sable_3", "vegetation_5"), 2),
    ("jujubier", "jujubier", SAVANE + DESERT, "fruits", "feuillu", (64, 56), dict(hauteur_tronc=0.28, ep=4, ecart=1.3, ratio=0.6, rayon=10, feuilles=F_SEC), ("fruit_1", "terre_3"), 2),
    ("dattier", "palmier dattier", DESERT, "fruits", "palmier", (72, 112), dict(), ("terre_3", "sable_2"), 2),
    ("pistachier", "pistachier de l'Atlas", HAUTS + DESERT, "noix", "feuillu", (76, 64), dict(hauteur_tronc=0.3, ep=6, ecart=1.2, ratio=0.6, montee=1.2, rayon=11, aplat=0.6, ecorce=E_GRIS, feuilles=F_SOMBRE), ("fruit_2", "ciel_3"), 2),
    ("sorbier", "sorbier des oiseleurs", HAUTS + FORET + TOUNDRA, "fruits", "feuillu", (56, 72), dict(hauteur_tronc=0.4, ep=4, ecart=0.6, ratio=0.6, rayon=10, feuilles=F_CLAIR), ("fruit_1", "fruit_2"), 2),
]

# Buissons à baies : id, nom, biomes, taille, feuilles, fruits, forme, variantes
BAIES = [
    ("ronce", "ronce à mûres", PRAIRIE + FORET, (44, 22), ("vegetation_1", "vegetation_2", "vegetation_3"), ("nuit_2", "nuit_1"), "epineux", 2),
    ("framboisier", "framboisier", FORET + HAUTS, (36, 28), ("vegetation_2", "vegetation_3", "vegetation_4"), ("fruit_2", "fruit_1"), "rond", 2),
    ("myrtillier", "myrtillier", HAUTS + FORET, (32, 16), ("vegetation_1", "vegetation_2", "vegetation_3"), ("ciel_1", "ciel_2"), "bas", 2),
    ("sureau", "sureau", PRAIRIE + FORET, (44, 32), ("vegetation_1", "vegetation_2", "vegetation_3"), ("nuit_1", "nuit_2"), "rond", 2),
    ("groseillier", "groseillier", PRAIRIE + FORET, (32, 24), ("vegetation_2", "vegetation_3", "vegetation_4"), ("fruit_1", "fruit_2"), "rond", 2),
    ("eglantier", "églantier", PRAIRIE + HAUTS, (40, 28), ("vegetation_1", "vegetation_2", "vegetation_3"), ("fruit_1",), "epineux", 2),
    ("genevrier", "genévrier", HAUTS + DESERT, (32, 32), ("aiguille_1", "aiguille_2", "vegetation_3"), ("ciel_2", "ciel_1"), "epineux", 2),
    ("arbousier", "arbousier", FORET, (40, 32), ("vegetation_1", "vegetation_2", "vegetation_3"), ("fruit_1", "sable_3"), "rond", 2),
    ("cassissier", "cassissier", PRAIRIE, (32, 24), ("vegetation_2", "vegetation_3", "vegetation_4"), ("nuit_1", "nuit_2"), "rond", 2),
    ("airelle", "airelle rouge", TOUNDRA + HAUTS, (28, 14), ("vegetation_0", "vegetation_1", "vegetation_2"), ("fruit_1", "fruit_2"), "bas", 2),
    ("camarine", "camarine noire", TOUNDRA, (32, 14), ("vegetation_1", "vegetation_2", "terre_3"), ("nuit_1", "nuit_2"), "bas", 2),
    ("canneberge", "canneberge", MARAIS, (32, 12), ("vegetation_1", "vegetation_2", "terre_3"), ("fruit_1",), "bas", 2),
    ("plaquebiere", "plaquebière", TOUNDRA + MARAIS, (24, 14), ("vegetation_2", "vegetation_3", "vegetation_4"), ("sable_3", "sable_2"), "bas", 2),
    ("argousier", "argousier", HAUTS + ["montagne"] + TOUNDRA + COTE + EAU, (40, 32), ("pierre_1", "vegetation_2", "pierre_2"), ("sable_3", "sable_2"), "epineux", 2),
    ("fraisier", "fraisier des bois", FORET + PRAIRIE, (20, 10), ("vegetation_2", "vegetation_3", "vegetation_4"), ("fruit_1", "fruit_2"), "bas", 2),
    ("prunellier", "prunellier", PRAIRIE + HAUTS, (40, 28), ("vegetation_0", "vegetation_1", "vegetation_2"), ("ciel_1", "nuit_2"), "epineux", 2),
    ("aubepine", "aubépine", PRAIRIE + FORET, (40, 32), ("vegetation_1", "vegetation_2", "vegetation_3"), ("fruit_1",), "epineux", 2),
    ("cornouiller", "cornouiller mâle", FORET + HAUTS, (36, 30), ("vegetation_2", "vegetation_3", "vegetation_4"), ("fruit_1", "fruit_2"), "rond", 2),
    ("vigne_sauvage", "vigne sauvage", FORET + EAU, (40, 30), ("vegetation_1", "vegetation_2", "vegetation_3"), ("nuit_1", "ciel_1"), "rond", 2),
    ("grewia", "grewia", SAVANE, (36, 26), ("vegetation_1", "vegetation_2", "sable_2"), ("terre_3", "sable_1"), "epineux", 2),
    ("salvadora", "arbre-brosse", DESERT + SAVANE, (40, 28), ("vegetation_2", "vegetation_3", "vegetation_4"), ("fruit_1", "fruit_2"), "rond", 2),
]

# Ce que chaque espèce donne à la cueillette (demande d'Axel : chaque baie, chaque fruit attribué à
# sa plante) : espèce -> (ressource de data/ressources/cueillette.json, ce qu'on cueille, saisons).
CUEILLETTE = {
    # buissons à baies
    "ronce": ("mure", "les mûres", ["ete", "automne"]),
    "framboisier": ("framboise", "les framboises", ["ete"]),
    "myrtillier": ("myrtille", "les myrtilles", ["ete"]),
    "sureau": ("baie_sureau", "les baies de sureau", ["ete", "automne"]),
    "groseillier": ("groseille", "les groseilles", ["ete"]),
    "eglantier": ("cynorrhodon", "les cynorrhodons", ["automne", "hiver"]),
    "genevrier": ("baie_genievre", "les baies de genièvre", ["automne", "hiver"]),
    "arbousier": ("arbouse", "les arbouses", ["automne", "hiver"]),
    "cassissier": ("cassis", "le cassis", ["ete"]),
    "airelle": ("airelle", "les airelles", ["ete", "automne"]),
    "camarine": ("camarine", "les camarines", ["ete", "automne"]),
    "canneberge": ("canneberge", "les canneberges", ["automne", "hiver"]),
    "plaquebiere": ("plaquebiere", "les plaquebières", ["ete"]),
    "argousier": ("argouse", "les argouses", ["automne", "hiver"]),
    "fraisier": ("fraise_des_bois", "les fraises", ["printemps", "ete"]),
    "prunellier": ("prunelle", "les prunelles", ["automne", "hiver"]),
    "aubepine": ("cenelle", "les cenelles", ["automne"]),
    "cornouiller": ("cornouille", "les cornouilles", ["ete", "automne"]),
    "vigne_sauvage": ("raisin_sauvage", "le raisin", ["automne"]),
    "grewia": ("baie_grewia", "les baies", ["ete", "automne"]),
    "salvadora": ("baie_salvadora", "les baies", ["ete", "automne"]),
    # arbres fruitiers
    "pommier": ("pomme", "les pommes", ["ete", "automne"]),
    "poirier": ("poire", "les poires", ["ete", "automne"]),
    "merisier": ("merise", "les merises", ["ete"]),
    "prunier": ("prune", "les prunes", ["ete", "automne"]),
    "noyer": ("noix_commune", "les noix", ["automne"]),
    "chataignier": ("chataigne", "les châtaignes", ["automne"]),
    "noisetier": ("noisette", "les noisettes", ["automne"]),
    "figuier": ("figue", "les figues", ["ete", "automne"]),
    "olivier": ("olive", "les olives", ["automne", "hiver"]),
    "marula": ("fruit_marula", "les fruits", ["ete"]),
    "jujubier": ("jujube", "les jujubes", ["automne"]),
    "dattier": ("datte", "les dattes", ["automne"]),
    "pistachier": ("pistache", "les pistaches", ["automne"]),
    "sorbier": ("sorbe", "les sorbes", ["automne"]),
}


def _epi(W, H, couleurs, n, hmin, hmax, epi, raide=False):
    """Céréale sauvage : touffe d'herbes à épis ; une fois moissonnée, les tiges sans épis."""
    return lambda g: lambda vent, sf: V.herbes(P, W, H, g, couleurs, n, hmin, hmax, raide, None if sf else epi, vent)


def _gousses(W, H, fleur, feuilles=("vegetation_2", "vegetation_3", "vegetation_4")):
    """Légumineuse ou légume en fleurs ; une fois récolté, il ne reste que le pied feuillé."""
    return lambda g: lambda vent, sf: (V.herbes(P, W, H // 2, g, list(feuilles), 6, 2, max(3, H // 3), False, None, vent) if sf
                                       else V.fleurs(P, W, H, g, fleur, 6, vent, _f5(feuilles), False))


def _herbe_haute(W, H, couleurs, epi):
    """Plante à tige (ortie, massette) ; récoltée, elle est coupée à mi-hauteur."""
    return lambda g: lambda vent, sf: V.herbes(P, W, H, g, couleurs, 8, (H // 4 if sf else H // 2), (H // 3 if sf else H - 2), True, None if sf else epi, vent)


def _tapis(W, H, feuilles, fruits):
    """Plante rampante à gros fruits (melon sauvage, macre) ; cueillie, seulement les feuilles."""
    return lambda g: lambda vent, sf: V.buisson(P, W, H, g, _f5(feuilles), fruits, 5, "bas", sf, vent)


# Céréales, légumineuses et légumes SAUVAGES à récolter (Paléolithique) : id, catégorie, nom, biomes,
# taille, dessin, ressource, ce qu'on récolte, saisons, ressources en plus. Les formes cultivées
# (blé amidonnier, orge, lentille, pois) ne viennent que des champs, après l'agriculture.
RECOLTES = [
    ("engrain_sauvage", "grain", "engrain sauvage", PRAIRIE + HAUTS, (24, 20), _epi(24, 20, ["vegetation_3", "vegetation_4"], 10, 10, 18, "sable_3"), "engrain_sauvage", "les épis", ["ete"], {}),
    ("orge_sauvage", "grain", "orge sauvage", PRAIRIE + HAUTS + DESERT, (24, 18), _epi(24, 18, ["vegetation_3", "sable_2"], 10, 8, 16, "sable_2"), "orge_sauvage", "les épis", ["ete"], {}),
    ("avoine_sauvage", "grain", "avoine sauvage", PRAIRIE, (24, 22), _epi(24, 22, ["vegetation_3", "vegetation_4"], 8, 12, 20, "vegetation_5"), "avoine_sauvage", "les grains", ["ete"], {}),
    ("seigle_sauvage", "grain", "seigle sauvage", HAUTS + ["montagne"], (24, 22), _epi(24, 22, ["vegetation_2", "vegetation_3"], 10, 12, 20, "pierre_2", True), "seigle_sauvage", "les épis", ["ete"], {}),
    ("sorgho_sauvage", "grain", "sorgho sauvage", SAVANE, (28, 32), _epi(28, 32, ["vegetation_2", "sable_2", "sable_3"], 8, 18, 30, "terre_2", True), "sorgho_sauvage", "les grains", ["ete", "automne"], {}),
    ("riz_sauvage", "grain", "riz sauvage", MARAIS, (24, 22), _epi(24, 22, ["vegetation_2", "vegetation_3"], 12, 10, 20, "sable_2"), "riz_sauvage", "les grains", ["automne"], {}),
    ("lentille_sauvage", "legume", "lentille sauvage", HAUTS + DESERT + ["montagne"], (16, 10), _gousses(16, 10, ["ciel_2", "ciel_4"]), "lentille_sauvage", "les gousses", ["ete"], {}),
    ("pois_sauvage", "legume", "pois sauvage", PRAIRIE + FORET, (20, 12), _gousses(20, 12, ["fruit_2", "ciel_3"]), "pois_sauvage", "les gousses", ["ete"], {}),
    ("pois_chiche_sauvage", "legume", "pois chiche sauvage", HAUTS + ["montagne"], (16, 10), _gousses(16, 10, ["ciel_3", "ciel_4"], ("vegetation_2", "vegetation_3", "pierre_2")), "pois_chiche_sauvage", "les gousses", ["ete"], {}),
    ("vesce", "legume", "vesce", PRAIRIE, (20, 12), _gousses(20, 12, ["fruit_2", "ciel_2"]), "vesce", "les gousses", ["ete"], {}),
    ("carotte_sauvage", "legume", "carotte sauvage", PRAIRIE + HAUTS, (16, 16), _gousses(16, 16, ["ciel_4"]), "carotte_sauvage", "les racines", ["ete", "automne"], {}),
    ("ail_des_ours", "legume", "ail des ours", FORET, (20, 10), _gousses(20, 10, ["ciel_4"], ("vegetation_1", "vegetation_2", "vegetation_3")), "ail_des_ours", "les feuilles", ["printemps"], {}),
    ("oignon_sauvage", "legume", "oignon sauvage", HAUTS + PRAIRIE + ["montagne"], (12, 14), _gousses(12, 14, ["fruit_2", "ciel_3"]), "oignon_sauvage", "les bulbes", ["printemps", "ete"], {}),
    ("asperge_sauvage", "legume", "asperge sauvage", HAUTS + PRAIRIE, (16, 16), _herbe_haute(16, 16, ["vegetation_2", "vegetation_3", "vegetation_4"], None), "asperge_sauvage", "les pousses", ["printemps"], {}),
    ("ortie", "legume", "ortie", FORET + PRAIRIE, (20, 20), _herbe_haute(20, 20, ["vegetation_1", "vegetation_2", "vegetation_3"], "vegetation_4"), "ortie", "les orties", ["printemps", "ete"], {"fibres": 1}),
    ("chou_sauvage", "legume", "chou sauvage", COTE, (20, 16), _gousses(20, 16, ["sable_3"], ("vegetation_2", "pierre_1", "pierre_2")), "chou_sauvage", "les feuilles", ["printemps", "ete", "automne"], {}),
    ("bette_maritime", "legume", "bette maritime", COTE, (20, 10), _gousses(20, 10, ["vegetation_4"], ("vegetation_1", "vegetation_2", "vegetation_3")), "bette_maritime", "les feuilles", ["printemps", "ete"], {}),
    ("massette", "legume", "massette", MARAIS + EAU, (20, 28), _herbe_haute(20, 28, ["vegetation_2", "vegetation_3"], "terre_2"), "racine_massette", "les rhizomes", ["automne", "hiver", "printemps"], {}),
    ("macre", "legume", "macre (châtaigne d'eau)", MARAIS, (28, 10), _tapis(28, 10, ("vegetation_1", "vegetation_2", "vegetation_3"), ("terre_1", "nuit_2")), "macre", "les châtaignes d'eau", ["automne"], {}),
    ("igname_sauvage", "legume", "igname sauvage", SAVANE, (28, 20), _tapis(28, 20, ("vegetation_1", "vegetation_2", "vegetation_3"), ("terre_2", "terre_3")), "igname_sauvage", "les tubercules", ["automne", "hiver"], {}),
    ("melon_tsamma", "legume", "melon tsamma", DESERT + SAVANE, (32, 12), _tapis(32, 12, ("vegetation_2", "vegetation_3", "vegetation_4"), ("vegetation_4", "sable_3")), "melon_tsamma", "les melons", ["ete", "automne"], {}),
    ("oxyrie", "legume", "oxyrie (oseille des montagnes)", TOUNDRA + HAUTS, (16, 10), _gousses(16, 10, ["fruit_1", "fruit_2"]), "oxyrie", "les feuilles", ["ete"], {}),
]
EVENEMENT_RECOLTE = {"grain": "cereales_cueillies", "legume": "legumes_cueillis"}
LEGUMINEUSES = {"lentille_sauvage", "pois_sauvage", "pois_chiche_sauvage", "vesce"}


def _h(W, H, couleurs, n, hmin, hmax, raide=False, epi=None):
    return ("herbes", W, H, dict(couleurs=couleurs, n=n, hmin=hmin, hmax=hmax, raide=raide, epi=epi))


def _b(W, H, feuilles=("vegetation_1", "vegetation_2", "vegetation_3"), forme="rond", fruits=None, n_fruits=0, contour=False):
    return ("buisson", W, H, dict(feuilles=_f5(feuilles), forme=forme, fruits=fruits, n_fruits=n_fruits, contour=contour))


def _fl(W, H, couleurs, n=7):
    return ("fleurs", W, H, dict(couleurs=couleurs, n=n, contour=False))


def _d(W, H, forme):
    return ("plante_desert", W, H, dict(forme=forme, contour=False))


def _e(W, H, forme):
    return ("plante_eau", W, H, dict(forme=forme, contour=False))


# Décors végétaux (animés : repos + brise) : id, catégorie, nom, biomes, (fabrique, W, H, réglages), variantes
VEGETAUX = [
    ("graminees", "herbe", "graminées", PRAIRIE, _h(24, 12, ["vegetation_2", "vegetation_3"], 12, 4, 10), 3),
    ("herbe_haute", "herbe", "herbes hautes", PRAIRIE + EAU, _h(28, 20, ["vegetation_2", "vegetation_3", "vegetation_4"], 14, 8, 18), 3),
    ("ble_sauvage", "herbe", "céréales sauvages", PRAIRIE, _h(24, 20, ["vegetation_3", "vegetation_4"], 10, 10, 18, epi="sable_3"), 2),
    ("herbe_seche", "herbe", "herbe sèche", DESERT + HAUTS, _h(24, 12, ["sable_1", "sable_2", "terre_3"], 10, 3, 10), 3),
    ("fougere", "herbe", "fougère", FORET, ("fougere", 32, 20, dict(contour=False)), 3),
    ("joncs", "herbe", "joncs et massettes", EAU + MARAIS, _h(24, 24, ["vegetation_2", "vegetation_3"], 12, 8, 22, raide=True, epi="terre_2"), 2),
    ("herbe_alpine", "herbe", "herbe rase d'altitude", HAUTS, _h(20, 8, ["vegetation_2", "vegetation_3", "pierre_2"], 12, 2, 6), 2),
    ("buisson_vert", "buisson", "buisson", PLAINE + FORET, _b(40, 28), 3),
    ("genet", "buisson", "genêt", PLAINE + HAUTS, _b(36, 28, ("vegetation_2", "vegetation_3", "sable_3")), 2),
    ("bruyere", "buisson", "bruyère", HAUTS, _b(32, 14, ("vegetation_1", "vegetation_2", "fruit_2"), "bas"), 2),
    ("epineux_sec", "buisson", "buisson épineux", DESERT, _b(36, 22, ("terre_2", "sable_1", "sable_2"), "epineux"), 2),
    ("fleurs_blanches", "fleur", "fleurs blanches", PLAINE + HAUTS, _fl(16, 8, ["ciel_4"]), 1),
    ("fleurs_roses", "fleur", "fleurs roses", PRAIRIE, _fl(16, 8, ["ciel_3", "fruit_2"]), 1),
    ("fleurs_bleues", "fleur", "fleurs bleues", HAUTS + PRAIRIE, _fl(16, 8, ["ciel_2"]), 1),
    ("fleurs_melees", "fleur", "prairie fleurie", PRAIRIE, _fl(24, 8, ["ciel_4", "sable_3", "fruit_2", "ciel_2"], 11), 1),
    ("cactus_colonne", "plante_desert", "cactus cierge", DESERT, _d(36, 60, "colonne"), 3),
    ("figuier_barbarie", "plante_desert", "cactus raquette", DESERT, _d(40, 36, "raquette"), 3),
    ("aloes", "plante_desert", "aloès", DESERT, _d(28, 28, "aloes"), 2),
    ("agave", "plante_desert", "agave", DESERT, _d(36, 24, "agave"), 2),
    ("euphorbe", "plante_desert", "euphorbe candélabre", DESERT, _d(44, 56, "euphorbe"), 2),
    ("palmier_nain", "plante_desert", "palmier nain", DESERT + PRAIRIE, _d(32, 24, "palmier_nain"), 2),
    ("amanite", "champignon", "amanite (toxique)", FORET, ("champignons", 16, 12, dict(chapeau="fruit_1", points="ciel_4")), 2),
    ("vesse_loup", "champignon", "vesse-de-loup", PRAIRIE + FORET, ("champignons", 16, 8, dict(chapeau="ciel_4", pied="ciel_4")), 1),
    ("iris", "plante_eau", "iris des marais", EAU + MARAIS, _e(28, 28, "iris"), 2),
    ("papyrus", "plante_eau", "papyrus", EAU + DESERT, _e(32, 40, "papyrus"), 2),
    ("prele", "plante_eau", "prêle", EAU + FORET + MARAIS, _e(24, 24, "prele"), 2),
    ("roseau_plumet", "plante_eau", "roseaux à plumet", EAU + MARAIS, _e(28, 44, "roseau"), 2),
    ("herbe_savane", "herbe", "herbes dorées de savane", SAVANE, _h(28, 24, ["sable_2", "sable_3", "terre_3"], 16, 10, 22), 3),
    ("herbe_elephant", "herbe", "herbe à éléphant", SAVANE + MARAIS, _h(32, 48, ["vegetation_2", "vegetation_3", "sable_3"], 12, 28, 46, raide=True), 2),
    ("carex", "herbe", "laîches", MARAIS, _h(24, 16, ["vegetation_1", "vegetation_2", "sable_1"], 14, 6, 14), 2),
    ("linaigrette", "fleur", "linaigrette", TOUNDRA + MARAIS, _h(20, 16, ["vegetation_3", "pierre_2"], 8, 6, 14, raide=True, epi="ciel_4"), 2),
    ("mousse_toundra", "herbe", "mousses et lichens", TOUNDRA, _h(24, 8, ["vegetation_3", "vegetation_4", "sable_3"], 18, 1, 5), 2),
    ("saule_arctique", "buisson", "saule arctique rampant", TOUNDRA, _b(32, 12, ("vegetation_2", "vegetation_3", "pierre_2"), "bas"), 2),
    ("pavot_arctique", "fleur", "pavot arctique", TOUNDRA, _fl(12, 8, ["sable_3"], 5), 1),
    ("saxifrage", "fleur", "saxifrage", TOUNDRA + HAUTS, _fl(12, 8, ["ciel_3", "fruit_2"], 6), 1),
    ("epineux_savane", "buisson", "buisson d'épineux de savane", SAVANE, _b(36, 22, ("vegetation_1", "vegetation_2", "sable_2"), "epineux"), 2),
    ("oyat", "herbe", "oyat des dunes", COTE, _h(24, 20, ["vegetation_3", "sable_3"], 14, 8, 18, raide=True), 2),
    ("panicaut", "fleur", "panicaut maritime", COTE, _fl(16, 12, ["ciel_2", "pierre_2"], 5), 1),
    ("coquelicots", "fleur", "coquelicots", PRAIRIE, _fl(16, 12, ["fruit_1"]), 1),
    ("pissenlits", "fleur", "pissenlits", PRAIRIE + HAUTS, _fl(16, 8, ["sable_3", "ciel_4"]), 1),
    ("edelweiss", "fleur", "edelweiss", HAUTS, _fl(12, 8, ["ciel_4", "pierre_2"], 5), 1),
    ("lavande", "fleur", "lavande", DESERT + HAUTS, _h(20, 12, ["vegetation_3", "pierre_2"], 10, 5, 10, epi="ciel_2"), 2),
    ("orchidee", "fleur", "orchidée sauvage", FORET, _fl(12, 12, ["ciel_3", "fruit_2"], 4), 1),
    ("houx", "buisson", "houx", FORET, _b(32, 28, ("vegetation_0", "vegetation_1", "vegetation_2"), "epineux", ("fruit_1", "fruit_2"), 7, True), 2),
]

# Décors fixes (non végétaux ou sans brise) : id, catégorie, nom, biomes, fabrique(graine) -> image, variantes
DECORS = [
    ("bois_flotte", "bois_mort", "bois flotté", COTE, lambda g: bois_mort(32, 8, g, "branches"), 2),
    ("coquillages", "coquillage", "coquillages", COTE, lambda g: coquilles(16, 8, g), 3),
    ("etoile_de_mer", "coquillage", "étoile de mer échouée", COTE, lambda g: etoile_mer(12, 8, g), 1),
    ("algues", "coquillage", "laisse de mer", COTE, lambda g: V.herbes(P, 28, 4, g, ["vegetation_1", "terre_2"], 16, 1, 3), 2),
    ("termitiere", "termitiere", "termitière", DESERT + SAVANE, lambda g: termitiere(24, 32, g, "termitiere"), 2),
    ("fourmiliere", "termitiere", "fourmilière", FORET + HAUTS, lambda g: termitiere(24, 12, g, "fourmiliere"), 1),
    ("lierre_rocher", "rocher", "rocher couvert de lierre", FORET, lambda g: _lierre(rocher(32, 24, g)), 2),
    ("lichen_rocher", "rocher", "rocher à lichens", HAUTS + TOUNDRA, lambda g: _lichen(rocher(28, 20, g)), 2),
    ("tronc_couche", "bois_mort", "tronc couché", FORET + PLAINE + MARAIS, lambda g: bois_mort(40, 12, g, "tronc"), 2),
    ("souche", "bois_mort", "souche moussue", FORET, lambda g: bois_mort(24, 12, g, "souche"), 1),
    ("branches_tombees", "bois_mort", "branches tombées", FORET + PLAINE + DESERT + SAVANE + TOUNDRA, lambda g: bois_mort(24, 8, g, "branches"), 1),
]

# Champignons comestibles à cueillir : id, nom, biomes, chapeau, forme, variantes
CHAMPIGNONS = [
    ("cepe", "cèpe", FORET, "terre_2", "rond", 2),
    ("girolle", "girolle", FORET + HAUTS, "sable_3", "entonnoir", 2),
    ("coulemelle", "coulemelle", PRAIRIE + FORET, "terre_4", "plat", 2),
    ("pleurote", "pleurote", FORET + EAU, "pierre_2", "plat", 1),
    ("morille", "morille", FORET + PRAIRIE, "terre_1", "morille", 1),
]

FABRIQUES = {"feuillu": V.feuillu, "conifere": V.conifere, "palmier": V.palmier, "nu": V.arbre_nu,
             "herbes": V.herbes, "buisson": V.buisson, "fleurs": V.fleurs, "plante_desert": V.plante_desert,
             "plante_eau": V.plante_eau, "fougere": V.fougere, "champignons": V.champignons}


def _variante(type_, reg, v):
    """Variantes franchement différentes d'une même espèce : port plus étalé ou plus élancé."""
    r = dict(reg)
    if type_ == "feuillu":
        r["ecart"] = r.get("ecart", 0.75) * (1.0, 0.8, 1.2, 0.9)[v % 4]
        r["hauteur_tronc"] = r.get("hauteur_tronc", 0.38) * (1.0, 1.15, 0.85, 1.25)[v % 4]
        r["rayon"] = r.get("rayon", 15) * (1.0, 0.9, 1.1, 0.95)[v % 4]
        r["ratio"] = r.get("ratio", 0.62) * (1.0, 1.05, 0.92, 1.0)[v % 4]
    elif type_ == "conifere":
        r["etages"] = r.get("etages", 9) + (0, -2, 1, -1)[v % 4]
        r["base_larg"] = r.get("base_larg", 0.48) * (1.0, 0.85, 1.0, 0.9)[v % 4]
        r["retombee"] = (0.35, 0.45, 0.25, 0.4)[v % 4]
    elif type_ == "palmier":
        r["courbure"] = (1.0, 2.0, 0.3)[v % 3]
        r["n_palmes"] = (11, 9, 13)[v % 3]
    elif type_ == "nu":
        r["ecart"] = (0.8, 1.4)[v % 2]
        r["hauteur_tronc"] = (0.45, 0.25)[v % 2]
        r["ratio"] = (0.6, 0.75)[v % 2]
    return r


def _taille(W, H, v):
    return W - 8 * (v % 2), H - 12 * (v == 2) - 4 * (v == 3)


def _arbre_feuille(type_, W, H, graine, reg, recolte=False, fruits=None, n_fruits=0):
    fab = FABRIQUES[type_]

    def dessin(vent, sans_fruits):
        r = dict(reg)
        if fruits:
            r["fruits"] = fruits
            if type_ != "palmier":
                r["n_fruits"] = n_fruits
            r["sans_fruits"] = sans_fruits
        if type_ == "nu":
            return fab(P, W, H, graine, **r)
        return fab(P, W, H, graine, vent=vent, **r)
    return V.feuille_anim(dessin, W, H, recolte)


SEUIL_DOUBLON = 0.15


def _empreinte(img):
    """Silhouette recadrée et réduite à 16 x 16, avec sa taille : de quoi comparer deux éléments."""
    vue = img.crop(img.getbbox())
    petit = vue.resize((16, 16), Image.BILINEAR)
    return (vue.width, vue.height, list(petit.get_flattened_data() if hasattr(petit, "get_flattened_data") else petit.getdata()))


def _distance(a, b):
    """0 = identiques. Forme (couverture) + couleurs là où les deux sont pleins + taille."""
    taille = abs(a[0] - b[0]) / max(a[0], b[0]) + abs(a[1] - b[1]) / max(a[1], b[1])
    d = 0.0
    for pa, pb in zip(a[2], b[2]):
        aa, ab = pa[3] / 255, pb[3] / 255
        d += abs(aa - ab) + min(aa, ab) * sum(abs(p - q) for p, q in zip(pa[:3], pb[:3])) / (3 * 255)
    return d / len(a[2]) + taille * 0.5


# Rochers qu'on ramasse à la main (demande d'Axel : « récupérer de la pierre au sol ») :
# ces espèces passent sur le plan de jeu avec une action de ramassage.
RAMASSABLES = {
    "galets": {
        "plan": "jeu", "action": "ramasser", "libelle_action": "Ramasser des pierres", "duree_usage": 1.0,
        "ressource": {"pierre": 2}, "evenement": "pierre_ramassee", "epuisement": {"apres_usages": 1},
    },
}
# Buissons feuillus où l'on arrache une brassée de feuilles à la main (demande d'Axel, 20/12 :
# « c'est difficile de trouver des feuilles »). Le buisson reste en place, dégarni le temps de repousser.
_BRASSEE = {
    "plan": "jeu", "action": "cueillir", "libelle_action": "Arracher des feuilles", "duree_usage": 1.0,
    "ressource": {"feuilles": 2}, "evenement": "feuilles_ramassees",
    "epuisement": {"apres_usages": 2, "repousse_s": 240},
}
for _esp in ("buisson_vert", "houx", "saule_arctique", "genet"):
    RAMASSABLES[_esp] = _BRASSEE


# Arbres à résine (demande d'Axel, 22/12 : « la résine des pins ») : on entaille le tronc sans abattre
# l'arbre. L'if et le cyprès chauve n'y sont pas, leur bois n'a pas de canaux à résine.
_ENTAILLE = {
    "libelle_action": "Entailler l'écorce", "duree_usage": 2.0, "ressource": {"resine": 2},
    "recharge_s": 300, "evenement": "resine_recoltee",
    "requiert": {"technologie": "emmanchement", "etats": ["eclairee", "en_apprentissage", "maitrisee"]},
}
# Place de la marque sur le dessin de chaque arbre : (x depuis le milieu, bas de la marque au-dessus
# du sol, en unités du monde ; tronc fin). Dessins : outils/assets_resine.py. Le grand pin de
# data/objets/arbres_phares.json porte le même bloc, écrit à la main.
_MARQUES = {
    "pin_1": (1, 12, False), "pin_2": (1.5, 12, False), "pin_3": (0, 12, False),
    "sapin_1": (0, 8, False), "sapin_2": (0, 9, False), "sapin_3": (0.5, 6, False),
    "cedre_1": (0, 11, False), "cedre_2": (-1, 11, False),
    "meleze_1": (-1, 9, True), "meleze_2": (0.5, 11, False),
    "epicea_nain_1": (-6, 8, True), "epicea_nain_2": (-11, 7, True),
    "meleze_dahurie_1": (0.5, 11, True), "meleze_dahurie_2": (1, 11, False),
}


def entaille(id_):
    x, y, fin = _MARQUES[id_]
    e = copy.deepcopy(_ENTAILLE)
    e["marque"] = {
        "feuille": "props/entaille_resine_fine.png" if fin else "props/entaille_resine.png",
        "cadre": [4, 6] if fin else [6, 10], "x": x, "y": y,
        "animations": {"fraiche": {"ligne": 0, "frames": 1, "fps": 1}, "prete": {"ligne": 1, "frames": 1, "fps": 1}},
    }
    return e


# Le principe en images, pour le livre des ressources (« etapes » ; « ressource_etapes » : ce que donne
# ce chemin, en plus du bloc « ressource » de l'arbre abattu).
ETAPES_RESINE = {
    "ressource_etapes": dict(_ENTAILLE["ressource"]),
    "etapes": [
        {"icone": "ui/ressources/biface.png", "texte": "Biface en main, entaille le tronc"},
        {"icone": "ui/ressources/resine.png", "texte": "Prends la résine, l'arbre reste debout"},
        {"icone": "ui/temps.png", "texte": "Attends que la résine perle encore", "attente_s": _ENTAILLE["recharge_s"]},
    ],
}


def _anim(anime, recolte=False):
    a = {"boucle": {"ligne": 0, "frames": 2, "fps": 2}} if anime else {"statique": {"ligne": 0, "frames": 1, "fps": 1}}
    if recolte:
        a["cueilli"] = {"ligne": 1, "frames": 2, "fps": 2}
    return a


def _ecrire(img, cat, id_):
    chemin = "bibliotheque/%s/%s.png" % (cat, id_)
    sauver(img, chemin)
    return chemin


def _du(nom):
    return "de l'" + nom if nom[0] in "aeéèiouh" else "du " + nom


def _graine(esp, v, k):
    return sum(map(ord, esp)) * k + v * 1009


def _pixellab(cat, o):
    """Dessin PixelLab de l'élément (outils/pixellab/biblio_pixellab.py, arbres_pixellab.py), s'il existe :
    il remplace le dessin procédural (image fixe ; une 2e rangée = aspect cueilli). Rend l'image ou None."""
    chemin = "bibliotheque/%s/%s_pl_3q.png" % (cat, o["id"])
    if not os.path.exists(os.path.join(ASSETS, chemin)):
        return None
    ancien = o["sprite"]["feuille"]
    if "_pl_" not in ancien and os.path.exists(os.path.join(ASSETS, ancien)):
        os.remove(os.path.join(ASSETS, ancien))
    img = Image.open(os.path.join(ASSETS, chemin))
    img.info["fine"] = True
    rangs = 2 if "cueilli" in o["sprite"]["animations"] else 1
    anims = {"statique": {"ligne": 0, "frames": 1, "fps": 1}}
    if rangs == 2:
        anims = {"boucle": {"ligne": 0, "frames": 1, "fps": 1}, "cueilli": {"ligne": 1, "frames": 1, "fps": 1}}
    o["sprite"] = {"feuille": chemin, "cadre": [img.width // ECHELLE, img.height // rangs // ECHELLE], "animations": anims}
    return img


def generer():
    sortie = os.path.join(ASSETS, "bibliotheque")
    if os.path.isdir(sortie):
        for racine, _, fichiers in os.walk(sortie):
            for f in fichiers:
                if f.endswith(".png") and "_pl_" not in f:
                    os.remove(os.path.join(racine, f))
    objets, planche = [], []

    empreintes = {}
    ecartes = []

    def ajouter(cat, img, cadre, o):
        pl = _pixellab(cat, o)
        if pl is not None:
            img, cadre = pl, o["sprite"]["cadre"]
        # contrôle anti-doublon : une variante trop proche d'un élément déjà retenu de la même
        # catégorie (même silhouette, mêmes couleurs) n'entre pas dans la bibliothèque
        k = ECHELLE if img.info.get("fine") else 1
        vue = img.crop((0, 0, cadre[0] * k, cadre[1] * k))
        if k == 1:
            vue = vue.resize((vue.width * ECHELLE, vue.height * ECHELLE), Image.NEAREST)
        e = _empreinte(vue)
        for (autre_id, autre) in empreintes.get(cat, []):
            if _distance(e, autre) < SEUIL_DOUBLON and "_pl_" not in o["sprite"]["feuille"]:
                ecartes.append((o["id"], autre_id))
                os.remove(os.path.join(ASSETS, o["sprite"]["feuille"]))
                return
        empreintes.setdefault(cat, []).append((o["id"], e))
        planche.append((cat, vue))
        objets.append(o)

    for (esp, nom, biomes, bois, type_, (W, H), reg, n) in ARBRES:
        for v in range(n):
            ww, hh = _taille(W, H, v)
            id_ = "%s_%d" % (esp, v + 1)
            pl = os.path.join(ASSETS, "bibliotheque", "arbre", id_ + "_pl_3q.png")
            if os.path.exists(pl):
                # dessin PixelLab (outils/pixellab/arbres_pixellab.py) : il remplace le dessin procédural
                img = Image.open(pl)
                img.info["fine"] = True
                ww, hh = img.width // ECHELLE, img.height // ECHELLE
                feuille, anim = "bibliotheque/arbre/%s_pl_3q.png" % id_, _anim(False)
            else:
                img = _arbre_feuille(type_, ww, hh, _graine(esp, v, 31), _variante(type_, reg, v))
                feuille, anim = None, _anim(True)
            ajouter("arbre", img, (ww, hh), {
                "id": id_, "nom": nom, "categorie": "arbre", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": feuille or _ecrire(img, "arbre", id_), "cadre": [ww, hh], "animations": anim},
                "action": "abattre", "libelle_action": "Abattre " + ("l'" + nom if nom[0] in "aeéèiouh" else "le " + nom),
                "duree_usage": round(3.0 + bois * 0.4, 1),
                "requiert": {"debloque": "abattre", "message": "Il faudrait un outil tranchant."},
                "ressource": dict({"bois": bois}, **({"feuilles": 2} if type_ == "feuillu" else {}), **({"ecorce_bouleau": 1} if esp.startswith("bouleau") else {})), "evenement": "arbre_abattu",
                "epuisement": {"apres_usages": 1, "trace": "souche"},
            })
            if id_ in _MARQUES:
                objets[-1]["entaille"] = entaille(id_)
                objets[-1].update(copy.deepcopy(ETAPES_RESINE))

    for (esp, nom, biomes, res, type_, (W, H), reg, fr, n) in FRUITIERS:
        for v in range(n):
            ww, hh = _taille(W, H, v)
            img = _arbre_feuille(type_, ww, hh, _graine(esp, v, 37), _variante(type_, reg, v), True, fr, 14)
            id_ = "%s_%d" % (esp, v + 1)
            res, quoi, saisons = CUEILLETTE[esp]
            ajouter("fruitier", img, (ww, hh), {
                "id": id_, "nom": nom, "categorie": "fruitier", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": _ecrire(img, "fruitier", id_), "cadre": [ww, hh], "animations": _anim(True, True)},
                "action": "cueillir", "libelle_action": "Cueillir %s %s" % (quoi, _du(nom)),
                "duree_usage": 2.0, "ressource": {res: 1}, "evenement": "fruits_cueillis",
                "saisons_recolte": saisons,
                "epuisement": {"apres_usages": 4, "repousse_s": 360, "animation_epuise": "cueilli"},
            })

    for (esp, nom, biomes, (W, H), feuilles, fr, forme, n) in BAIES:
        for v in range(n):
            ww = W - 4 * (v % 2)
            g = _graine(esp, v, 41)
            img = V.feuille_anim(lambda vent, sf: V.buisson(P, ww, H, g, _f5(feuilles), fr, 9, forme, sf, vent), ww, H, True)
            id_ = "%s_%d" % (esp, v + 1)
            res, quoi, saisons = CUEILLETTE[esp]
            ajouter("baies", img, (ww, H), {
                "id": id_, "nom": nom, "categorie": "baies", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": _ecrire(img, "baies", id_), "cadre": [ww, H], "animations": _anim(True, True)},
                "action": "cueillir", "libelle_action": "Cueillir %s %s" % (quoi, _du(nom)),
                "duree_usage": 1.5, "ressource": {res: 1}, "evenement": "baies_cueillies",
                "saisons_recolte": saisons,
                "epuisement": {"apres_usages": 3, "repousse_s": 240, "animation_epuise": "cueilli",
                               # demande d'Axel : le buisson dépouillé donne encore des branches
                               "restes": RESTES_BUISSON},
            })

    for (esp, nom, biomes, chap, forme, n) in CHAMPIGNONS:
        for v in range(n):
            g = _graine(esp, v, 53)
            img = V.feuille_anim(lambda vent, cueilli: V.champignons(P, 16, 12, g, chap, forme=forme, cueillis=cueilli), 16, 12, True)
            id_ = "%s_%d" % (esp, v + 1)
            ajouter("champignon", img, (16, 12), {
                "id": id_, "nom": nom, "categorie": "champignon", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": _ecrire(img, "champignon", id_), "cadre": [16, 12], "animations": _anim(True, True)},
                "action": "cueillir", "libelle_action": "Cueillir les %ss" % nom,
                "duree_usage": 1.0, "ressource": {"champignons": 1}, "evenement": "champignons_cueillis",
                "saisons_recolte": ["printemps", "automne"],
                # demande d'Axel (19/12) : les ressources n'apparaissent qu'à leur saison ; un
                # champignon cueilli disparaît (pas de tas de champignons qu'on ne peut pas prendre)
                "hors_saison": "cache",
                "epuisement": {"apres_usages": 2, "repousse_s": 300},
            })

    for (esp, cat, nom, biomes, (W, H), dessin, res, quoi, saisons, plus) in RECOLTES:
        for v in range(2):
            ww = W - 4 * v
            img = V.feuille_anim(dessin(_graine(esp, v, 59)), ww, H, True)
            id_ = "%s_%d" % (esp, v + 1)
            evt = "legumineuses_cueillies" if res in LEGUMINEUSES else EVENEMENT_RECOLTE[cat]
            ajouter(cat, img, (ww, H), {
                "id": id_, "nom": nom, "categorie": cat, "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": _ecrire(img, cat, id_), "cadre": [ww, H], "animations": _anim(True, True)},
                "action": "cueillir", "libelle_action": "Récolter %s" % quoi,
                "duree_usage": 2.0 if cat == "grain" else 1.5, "ressource": dict({res: 1}, **plus), "evenement": evt,
                "saisons_recolte": saisons,
                # plantes herbacées : hors saison, elles ne sont pas là (demande d'Axel, 19/12)
                "hors_saison": "cache",
                "epuisement": {"apres_usages": 2, "repousse_s": 360, "animation_epuise": "cueilli"},
            })

    for (esp, cols_nom, nom, biomes, cols, forme, mousse, (W, H), n) in [(r[0], None, r[1], r[2], r[3], r[4], r[5], r[6], r[7]) for r in ROCHERS]:
        for v in range(n):
            ww, hh = W - 4 * (v % 2), H - (4 if v == 2 and H > 16 else 0)
            img = rocher(ww, hh, _graine(esp, v, 43), cols, forme, mousse)
            id_ = "%s_%d" % (esp, v + 1)
            ajouter("rocher", img, (ww, hh), {
                "id": id_, "nom": nom, "categorie": "rocher", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "decor", "sprite": {"feuille": _ecrire(img, "rocher", id_), "cadre": [ww, hh], "animations": _anim(False)}})
            if esp in RAMASSABLES:
                objets[-1].update(RAMASSABLES[esp])

    for (esp, cat, nom, biomes, (fab, W0, H0, reg), n) in VEGETAUX:
        for v in range(n):
            g = _graine(esp, v, 47)
            # variantes de tailles différentes : touffe plus étroite, plante plus basse
            W = W0 - 4 * (v % 2)
            H = H0 - 2 * (H0 // 8) * (1 if v == 1 else (2 if v == 2 else 0))
            f = FABRIQUES[fab]
            if fab == "champignons":
                img = V.feuille_anim(lambda vent, _: f(P, W, H, g, **reg), W, H)
            else:
                img = V.feuille_anim(lambda vent, _: f(P, W, H, g, vent=vent, **reg), W, H)
            id_ = "%s_%d" % (esp, v + 1)
            ajouter(cat, img, (W, H), {
                "id": id_, "nom": nom, "categorie": cat, "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "decor", "sprite": {"feuille": _ecrire(img, cat, id_), "cadre": [W, H], "animations": _anim(True)}})

    for (esp, cat, nom, biomes, fab, n) in DECORS:
        for v in range(n):
            img = fab(_graine(esp, v, 47))
            k = ECHELLE if img.info.get("fine") else 1
            W, H = img.width // k, img.height // k
            id_ = "%s_%d" % (esp, v + 1)
            ajouter(cat, img, (W, H), {
                "id": id_, "nom": nom, "categorie": cat, "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "decor", "sprite": {"feuille": _ecrire(img, cat, id_), "cadre": [W, H], "animations": _anim(False)}})

    # variantes PixelLab en plus de celles du dessin procédural (demande d'Axel : jamais deux fois le
    # même élément) : <espece>_<k>_pl_3q.png sans élément de ce nom -> copie de l'espèce, autre dessin
    connus = {o["id"] for o in objets}
    modeles = {}
    for o in objets:
        modeles.setdefault((o["categorie"], o["espece"]), o)
    for (cat, esp), modele in sorted(modeles.items()):
        k = 1
        while True:
            k += 1
            id_ = "%s_%d" % (esp, k)
            if not os.path.exists(os.path.join(ASSETS, "bibliotheque", cat, id_ + "_pl_3q.png")):
                if k > 12:
                    break
                continue
            if id_ in connus:
                continue
            o = copy.deepcopy(modele)
            o["id"] = id_
            img = _pixellab(cat, o)
            planche.append((cat, img.crop((0, 0, img.width, img.height // (2 if "cueilli" in o["sprite"]["animations"] else 1)))))
            objets.append(o)
            connus.add(id_)

    # buissons feuillus : une brassée de feuilles à arracher ; dégarni, le buisson garde son image
    for o in objets:
        if o.get("espece") in RAMASSABLES and o.get("categorie") == "buisson":
            o.update(copy.deepcopy(RAMASSABLES[o["espece"]]))
            o["epuisement"]["animation_epuise"] = next(iter(o["sprite"]["animations"]))

    for (a, b) in ecartes:
        print("  écarté (trop proche de %s) : %s" % (b, a))
    with open(os.path.join(RACINE, "data", "objets", "bibliotheque.json"), "w", encoding="utf-8") as f:
        json.dump({"_doc": "Généré par outils/bibliotheque.py : ne pas éditer à la main.", "objets": objets},
                  f, ensure_ascii=False, indent=1)
        f.write("\n")
    _planche(planche)
    return objets


def _planche(elements):
    """Planche de toutes les variantes, en pixels fins, rangées par catégorie sur un sol."""
    cats = []
    for c, _ in elements:
        if c not in cats:
            cats.append(c)
    largeur = 1800
    lignes = []
    for c in cats:
        items = [im for (cc, im) in elements if cc == c]
        ligne_, x = [], 0
        for im in items:
            if x + im.width + 8 > largeur and ligne_:
                lignes.append(ligne_)
                ligne_, x = [], 0
            ligne_.append(im)
            x += im.width + 8
        lignes.append(ligne_)
    hauteurs = [max(im.height for im in li) + 14 for li in lignes]
    img = Image.new("RGBA", (largeur + 8, sum(hauteurs) + 8), P["ciel_2"])
    y = 4
    for li, hh in zip(lignes, hauteurs):
        sol = y + hh - 4
        for xx in range(largeur + 8):
            img.putpixel((xx, sol), P["vegetation_1"])
        x = 4
        for im in li:
            img.alpha_composite(im, (x, sol - im.height))
            x += im.width + 8
        y += hh
    img.save(os.path.join(RACINE, "outils", "planche_bibliotheque.png"))


if __name__ == "__main__":
    o = generer()
    print("Bibliothèque : %d éléments" % len(o))
