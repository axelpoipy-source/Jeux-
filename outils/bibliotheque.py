#!/usr/bin/env python3
"""Bibliothèque d'éléments où le jeu pioche pour construire ses paysages : arbres, arbres
fruitiers, buissons à baies, rochers, herbes, buissons, fleurs, bois morts.

Chaque élément est dessiné ici (pixel art à la palette de l'âge), rangé dans
assets/bibliotheque/<categorie>/<id>.png et déclaré dans data/objets/bibliotheque.json avec
sa catégorie et ses biomes. Les règles de peuplement (data/peuplement/) demandent une
catégorie (« un rocher ») et le seed tire une variante adaptée au biome.

Règle de cohérence des arbres : le feuillage n'est jamais posé seul. On dessine d'abord le
tronc et les branches, puis chaque masse de feuilles est centrée sur un bout de branche :
pas de feuillage dans le vide.

Ajouter une espèce : une entrée dans ARBRES, FRUITIERS, BAIES, ROCHERS ou DECORS, relancer.
Usage : python3 outils/bibliotheque.py   (depuis la racine du projet)
Sortie annexe : outils/planche_bibliotheque.png, planche de toutes les variantes.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import ASSETS, P, RACINE, contour, nouvelle, px, rect  # noqa: E402

from PIL import Image  # noqa: E402

PLAINE = ["plaine", "transition", "collines", "riviere"]
PRAIRIE = ["plaine", "transition", "riviere"]
FORET = ["foret", "transition"]
DESERT = ["desert", "transition"]
HAUTS = ["collines"]
EAU = ["riviere"]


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


# ------------------------------------------------------------------ arbres
def charpente(rng, W, H, forme, hauteur_tronc, ecart, n_branches, longueur):
    """Tronc et branches ; renvoie les segments à dessiner et les bouts de branches."""
    base_x = W // 2
    haut_tronc = H - 1 - hauteur_tronc
    segments = [(base_x, H - 1, base_x, haut_tronc, 0)]
    bouts = [(base_x, haut_tronc)]
    if forme in ("conique", "colonne", "palmier"):
        return segments, bouts
    for k in range(n_branches):
        t = (k + 0.5) / n_branches
        a = -ecart + 2 * ecart * t + rng.uniform(-0.15, 0.15)  # angle depuis la verticale
        depart_y = haut_tronc + rng.randint(0, max(1, hauteur_tronc // 4))
        lg = longueur * rng.uniform(0.75, 1.1)
        if forme == "parasol":
            lg *= 1.2
        x1 = min(W - 4, max(3, base_x + math.sin(a) * lg))
        y1 = max(4, depart_y - math.cos(a) * lg * (0.55 if forme == "parasol" else 0.8))
        segments.append((base_x, depart_y, x1, y1, 1))
        bouts.append((x1, y1))
        if forme in ("rond", "pleureur", "mort") and lg > 10:
            a2 = a + rng.choice([-0.6, 0.6])
            x2 = min(W - 4, max(3, x1 + math.sin(a2) * lg * 0.45))
            y2 = max(3, y1 - math.cos(a2) * lg * 0.45)
            segments.append((x1, y1, x2, y2, 2))
            bouts.append((x2, y2))
    return segments, bouts


def arbre(W, H, graine, forme, tronc_c=("terre_1", "terre_2"), feuilles=("vegetation_1", "vegetation_2", "vegetation_3"),
          hauteur_tronc=0.45, ecart=0.9, n_branches=4, rayon=8, fruits=None, n_fruits=0, ep_tronc=4, recolte=False):
    """Feuille : 2 colonnes (vent) ; avec recolte, ligne 1 = arbre sans ses fruits."""
    lignes = 2 if recolte else 1
    img = nouvelle(W * 2, H * lignes)
    rng0 = random.Random(graine)
    segs, bouts = charpente(rng0, W, H, forme, int(H * hauteur_tronc), ecart, n_branches, rayon * 1.6)
    grappes = []
    rng = random.Random(graine + 1)
    if forme in ("rond", "pleureur", "parasol"):
        for (bx, by) in bouts:
            r = rayon * rng.uniform(0.8, 1.15)
            r = min(r, bx - 1, W - 2 - bx, by + 2)
            if forme == "parasol":
                grappes.append((bx, by - 1, min(r * 1.3, bx - 1, W - 2 - bx), r * 0.5))
            else:
                grappes.append((bx, by, r, r * 0.85))
                # petites masses secondaires collées à la masse principale
                for _ in range(2):
                    a = rng.uniform(0, math.tau)
                    grappes.append((bx + math.cos(a) * r * 0.55, by + math.sin(a) * r * 0.45, r * 0.6, r * 0.5))
    fruits_pos = []
    for ligne_i in range(lignes):
        for f in range(2):
            sub = nouvelle(W, H)
            for (x0, y0, x1, y1, niv) in segs:
                ep = ep_tronc if niv == 0 else max(1, ep_tronc - 1 - niv)
                ligne(sub, x0, y0, x1, y1, ep, tronc_c[0])
                if niv == 0:
                    ligne(sub, x0 - ep // 2, y0, x1 - ep // 2, y1, 1, tronc_c[1])
            if forme != "mort":
                rect(sub, W // 2 - ep_tronc // 2 - 2, H - 2, W // 2 + ep_tronc // 2 + 1, H - 1, tronc_c[0])
            sombre, moyen, clair = feuilles
            vent = f
            if forme in ("rond", "pleureur", "parasol"):
                def dv(gy):
                    return vent if gy < H * 0.4 else 0
                for (gx, gy, rx, ry) in grappes:
                    disque(sub, gx + dv(gy), gy, rx, ry, sombre)
                for (gx, gy, rx, ry) in grappes:
                    disque(sub, gx + dv(gy) - 1, gy - 1, rx * 0.75, ry * 0.7, moyen)
                for (gx, gy, rx, ry) in grappes:
                    disque(sub, gx + dv(gy) - 2, gy - ry * 0.45, max(1, rx * 0.3), max(1, ry * 0.25), clair)
                if forme == "pleureur":
                    # rameaux retombants, attachés au bas des masses de feuilles
                    for (gx, gy, rx, ry) in grappes[::3]:
                        for k in range(-int(rx) + 1, int(rx), 3):
                            long_ = int(ry * 1.2) + (k * 7) % 6
                            y0 = int(gy + ry * 0.5)
                            for y in range(y0, min(H - 4, y0 + long_)):
                                px(sub, int(gx) + k + (vent if y > gy + ry else 0), y, moyen if k % 2 else sombre)
            elif forme == "conique":
                etages = max(4, (H - 10) // 8)
                for k in range(etages):
                    y = 4 + k * (H - 14) // etages
                    larg = 3 + int((W // 2 - 4) * (k + 1) / etages)
                    d = vent if k < etages // 2 else 0
                    for j in range(7):
                        rect(sub, W // 2 - larg + j + d, y + j, W // 2 + larg - j + d, y + j, sombre if j > 3 else moyen)
                    rect(sub, W // 2 - larg + 2 + d, y + 1, W // 2 - 2 + d, y + 1, clair)
            elif forme == "colonne":
                for k in range(8):
                    y = 6 + k * (H - 18) // 8
                    r = 3 + int((W // 2 - 5) * math.sin(math.pi * (k + 1) / 9))
                    disque(sub, W // 2 + (vent if k < 4 else 0), y + 4, r, 5, sombre)
                for k in range(8):
                    y = 6 + k * (H - 18) // 8
                    r = 3 + int((W // 2 - 5) * math.sin(math.pi * (k + 1) / 9))
                    disque(sub, W // 2 - 1 + (vent if k < 4 else 0), y + 3, r * 0.6, 3, moyen)
                    px(sub, W // 2 - r // 2, y + 2, clair)
            elif forme == "palmier":
                sub = nouvelle(W, H)
                for y in range(14, H):
                    x = W // 2 + int(3 * math.sin((H - y) / 14))
                    rect(sub, x - 1, y, x + 1, y, tronc_c[1] if y % 3 else tronc_c[0])
                cx, cy = W // 2 + int(3 * math.sin((H - 14) / 14)), 14
                for a in (-2.8, -2.3, -1.8, -1.3, -0.8, -0.3, 0.2):
                    for r in range(1, W // 2 - 2):
                        x = cx + int(math.cos(a) * r) + (vent if r > 8 else 0)
                        y = cy + int(math.sin(a) * r * 0.6 + (r * r) / 28)
                        px(sub, x, y, moyen)
                        px(sub, x, y + 1, sombre)
                disque(sub, cx, cy + 1, 2, 2, tronc_c[0])
            # fruits posés sur le feuillage seulement (ligne 0 : récolte disponible)
            if fruits and ligne_i == 0:
                if f == 0:
                    rngf = random.Random(graine + 7)
                    fruits_pos = []
                    essais = 0
                    tronc_rgb = P[tronc_c[0]][:3]
                    while len(fruits_pos) < n_fruits and essais < 800:
                        essais += 1
                        x, y = rngf.randint(2, W - 4), rngf.randint(2, H - 10)
                        if (opaque(sub, x, y) and opaque(sub, x + 1, y + 1) and opaque(sub, x - 1, y)
                                and sub.getpixel((x, y))[:3] != tronc_rgb):
                            fruits_pos.append((x, y))
                for (x, y) in fruits_pos:
                    rect(sub, x, y, x + 1, y + 1, fruits[0])
                    if len(fruits) > 1:
                        px(sub, x, y, fruits[1])
            contour(sub, 0, 0, W, H)
            img.alpha_composite(sub, (f * W, ligne_i * H))
    return img


# ------------------------------------------------------------------ buissons
def buisson(W, H, graine, feuilles=("vegetation_1", "vegetation_2", "vegetation_3"), fruits=None, n_fruits=0,
            forme="rond", recolte=False, contour_on=True):
    """Tiges partant du sol, masses de feuilles au bout des tiges et le long d'elles."""
    lignes = 2 if recolte else 1
    img = nouvelle(W * 2, H * lignes)
    rng = random.Random(graine)
    tiges = []
    n = 4 + rng.randint(0, 3)
    for k in range(n):
        x0 = W // 2 + rng.randint(-W // 6, W // 6)
        a = -0.9 + 1.8 * (k + 0.5) / n
        lg = H * rng.uniform(0.45, 0.7) * (0.8 if forme == "bas" else 1.0)
        x1 = min(W - 4, max(3, x0 + math.sin(a) * lg * 1.2))
        tiges.append((x0, H - 1, x1, max(4, H - 1 - math.cos(a) * lg)))
    sombre, moyen, clair = feuilles
    r = max(3, min(W // 6, H // 3))
    fpos = []
    for li in range(lignes):
        for f in range(2):
            sub = nouvelle(W, H)
            for (x0, y0, x1, y1) in tiges:
                ligne(sub, x0, y0, x1, y1, 1, "terre_1")
            for (x0, y0, x1, y1) in tiges:
                d = f if y1 < H / 2 else 0
                disque(sub, x1 + d, y1 + 1, r, r * 0.8, sombre)
                disque(sub, (x0 + x1) / 2, (y0 + y1) / 2 + 1, r * 0.8, r * 0.7, sombre)
            for (x0, y0, x1, y1) in tiges:
                d = f if y1 < H / 2 else 0
                disque(sub, x1 - 1 + d, y1, r * 0.7, r * 0.55, moyen)
                px(sub, int(x1) - 2 + d, int(y1) - 2, clair)
                px(sub, int(x1) - 1 + d, int(y1) - 2, clair)
            if forme == "epineux":
                rs = random.Random(graine + 5)
                for (x0, y0, x1, y1) in tiges:
                    for k in range(2):
                        x, y = int(x1) + rs.randint(-3, 3), int(y1) + rs.randint(-3, 2)
                        if opaque(sub, x, y):
                            px(sub, x, y, "terre_3")
            if fruits and li == 0:
                if f == 0:
                    rf = random.Random(graine + 3)
                    fpos = []
                    essais = 0
                    while len(fpos) < n_fruits and essais < 400:
                        essais += 1
                        x, y = rf.randint(1, W - 3), rf.randint(1, H - 3)
                        if opaque(sub, x, y) and opaque(sub, x + 1, y) and opaque(sub, x, y + 1):
                            fpos.append((x, y))
                for (x, y) in fpos:
                    px(sub, x, y, fruits[0])
                    px(sub, x + 1, y, fruits[0])
                    if len(fruits) > 1:
                        px(sub, x, y, fruits[1])
            if contour_on:
                contour(sub, 0, 0, W, H)
            img.alpha_composite(sub, (f * W, li * H))
    return img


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


# ------------------------------------------------------------------ herbes, fleurs, bois mort
def touffe(W, H, graine, couleurs, n, hmin, hmax, raide=False, epi=None):
    img = nouvelle(W * 2, H)
    rng = random.Random(graine)
    brins = [(rng.randint(1, W - 2), rng.randint(hmin, hmax), rng.choice(couleurs)) for _ in range(n)]
    for f in range(2):
        for (x, h, c) in brins:
            for y in range(H - h, H):
                pench = 0 if raide else ((H - y) // 5) * f
                px(img, x + pench, y, c, f * W)
            if epi:
                pench = 0 if raide else (h // 5) * f
                rect(img, x + pench, H - h, x + pench, H - h + 2, epi, f * W)
    return img


def fleurs(W, H, graine, couleurs, n=7):
    img = nouvelle(W * 2, H)
    rng = random.Random(graine)
    tiges = [(rng.randint(1, W - 3), rng.randint(3, H - 3), rng.choice(couleurs)) for _ in range(n)]
    for f in range(2):
        for (x, h, c) in tiges:
            rect(img, x, H - h, x, H - 1, "vegetation_2", f * W)
            d = f if h > 4 else 0
            px(img, x + d, H - h - 1, c, f * W)
            px(img, x + 1 + d, H - h - 1, c, f * W)
            px(img, x + d, H - h - 2, c, f * W)
    return img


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


# ------------------------------------------------------------------ catalogue
# Arbres à abattre : id, nom, biomes, bois, forme, taille, réglages, nombre de variantes
ARBRES = [
    ("chene", "chêne", PLAINE + FORET, 5, "rond", (64, 72), dict(rayon=10, n_branches=4, ecart=1.0), 4),
    ("hetre", "hêtre", FORET, 5, "rond", (60, 76), dict(rayon=9, n_branches=5, ecart=0.8, tronc_c=("pierre_1", "pierre_2")), 3),
    ("frene", "frêne", PRAIRIE + FORET, 4, "rond", (52, 72), dict(rayon=7, n_branches=5, ecart=0.7, feuilles=("vegetation_2", "vegetation_3", "vegetation_4")), 3),
    ("erable", "érable", PLAINE + FORET, 4, "rond", (56, 64), dict(rayon=9, n_branches=3, ecart=0.9), 3),
    ("tilleul", "tilleul", PRAIRIE, 4, "rond", (56, 68), dict(rayon=9, n_branches=4, ecart=0.6, feuilles=("vegetation_2", "vegetation_3", "vegetation_4")), 2),
    ("bouleau", "bouleau", PLAINE + HAUTS, 3, "rond", (40, 64), dict(rayon=6, n_branches=4, ecart=0.6, ep_tronc=3, tronc_c=("ciel_4", "pierre_2"), feuilles=("vegetation_2", "vegetation_3", "vegetation_4")), 3),
    ("saule", "saule", EAU + PRAIRIE, 3, "pleureur", (56, 60), dict(rayon=9, n_branches=4, ecart=1.0), 3),
    ("peuplier", "peuplier", EAU + PRAIRIE, 3, "colonne", (28, 76), dict(ep_tronc=3, hauteur_tronc=0.9), 3),
    ("pin", "pin sylvestre", HAUTS + FORET, 4, "parasol", (52, 76), dict(rayon=8, n_branches=3, ecart=0.7, hauteur_tronc=0.6, ep_tronc=3, tronc_c=("terre_2", "terre_3"), feuilles=("vegetation_0", "vegetation_1", "vegetation_2")), 3),
    ("sapin", "sapin", HAUTS + FORET, 4, "conique", (44, 76), dict(hauteur_tronc=0.95, ep_tronc=3, feuilles=("vegetation_0", "vegetation_1", "vegetation_2")), 3),
    ("epicea", "épicéa", HAUTS, 4, "conique", (36, 80), dict(hauteur_tronc=0.95, ep_tronc=3, feuilles=("nuit_2", "vegetation_0", "vegetation_1")), 3),
    ("cypres", "cyprès", DESERT + PRAIRIE, 3, "colonne", (24, 64), dict(ep_tronc=2, hauteur_tronc=0.9, feuilles=("vegetation_0", "vegetation_1", "vegetation_2")), 2),
    ("acacia", "acacia parasol", DESERT, 3, "parasol", (64, 52), dict(rayon=9, n_branches=4, ecart=1.0, hauteur_tronc=0.55, ep_tronc=3), 3),
    ("palmier", "palmier", DESERT, 2, "palmier", (48, 64), dict(), 3),
    ("arbre_mort", "arbre mort", DESERT + HAUTS + FORET, 2, "mort", (40, 56), dict(n_branches=4, ecart=0.9, ep_tronc=3, tronc_c=("pierre_1", "pierre_2")), 2),
]

# Fruitiers à cueillir : id, nom, biomes, ressource, forme, taille, réglages, fruits, variantes
FRUITIERS = [
    ("pommier", "pommier sauvage", PRAIRIE, "fruits", "rond", (52, 56), dict(rayon=8, n_branches=4, ecart=1.0), ("fruit_1", "fruit_2"), 2),
    ("poirier", "poirier sauvage", PRAIRIE + HAUTS, "fruits", "rond", (44, 60), dict(rayon=7, n_branches=4, ecart=0.6), ("sable_3", "vegetation_4"), 2),
    ("merisier", "merisier", PLAINE + FORET, "fruits", "rond", (52, 64), dict(rayon=8, n_branches=4, ecart=0.8, tronc_c=("nuit_2", "terre_2")), ("fruit_1",), 2),
    ("prunier", "prunier sauvage", PRAIRIE, "fruits", "rond", (44, 48), dict(rayon=7, n_branches=3, ecart=1.0), ("nuit_2", "ciel_2"), 2),
    ("noyer", "noyer", PRAIRIE, "noix", "rond", (64, 68), dict(rayon=10, n_branches=4, ecart=1.1, tronc_c=("pierre_1", "pierre_2")), ("vegetation_4",), 2),
    ("chataignier", "châtaignier", FORET + HAUTS, "noix", "rond", (60, 68), dict(rayon=10, n_branches=4, ecart=1.0), ("sable_2", "sable_3"), 2),
    ("noisetier", "noisetier", FORET + PRAIRIE, "noix", "rond", (40, 40), dict(rayon=7, n_branches=5, ecart=1.2, hauteur_tronc=0.25, ep_tronc=2), ("terre_3", "terre_4"), 2),
    ("figuier", "figuier", DESERT + PRAIRIE, "fruits", "rond", (52, 48), dict(rayon=9, n_branches=4, ecart=1.2, hauteur_tronc=0.35, tronc_c=("pierre_1", "pierre_2")), ("nuit_2", "fruit_2"), 2),
    ("olivier", "olivier", DESERT, "fruits", "rond", (52, 48), dict(rayon=7, n_branches=4, ecart=1.1, hauteur_tronc=0.4, tronc_c=("pierre_1", "terre_3"), feuilles=("vegetation_1", "vegetation_2", "pierre_2")), ("nuit_1",), 2),
    ("dattier", "palmier dattier", DESERT, "fruits", "palmier", (48, 68), dict(), ("terre_3", "sable_2"), 2),
]

# Buissons à baies : id, nom, biomes, taille, feuilles, fruits, forme, variantes
BAIES = [
    ("ronce", "ronce à mûres", PRAIRIE + FORET, (32, 20), ("vegetation_1", "vegetation_2", "vegetation_3"), ("nuit_2", "nuit_1"), "epineux", 2),
    ("framboisier", "framboisier", FORET + HAUTS, (28, 24), ("vegetation_2", "vegetation_3", "vegetation_4"), ("fruit_2", "fruit_1"), "rond", 2),
    ("myrtillier", "myrtillier", HAUTS + FORET, (28, 16), ("vegetation_1", "vegetation_2", "vegetation_3"), ("ciel_1", "ciel_2"), "bas", 2),
    ("sureau", "sureau", PRAIRIE + FORET, (32, 28), ("vegetation_1", "vegetation_2", "vegetation_3"), ("nuit_1", "nuit_2"), "rond", 2),
    ("groseillier", "groseillier", PRAIRIE + FORET, (28, 20), ("vegetation_2", "vegetation_3", "vegetation_4"), ("fruit_1", "fruit_2"), "rond", 2),
    ("eglantier", "églantier", PRAIRIE + HAUTS, (32, 24), ("vegetation_1", "vegetation_2", "vegetation_3"), ("fruit_1",), "epineux", 2),
    ("genevrier", "genévrier", HAUTS + DESERT, (28, 24), ("vegetation_0", "vegetation_1", "vegetation_2"), ("ciel_2", "ciel_1"), "epineux", 2),
    ("arbousier", "arbousier", DESERT + FORET, (32, 28), ("vegetation_1", "vegetation_2", "vegetation_3"), ("fruit_1", "sable_3"), "rond", 2),
    ("cassissier", "cassissier", PRAIRIE, (28, 20), ("vegetation_2", "vegetation_3", "vegetation_4"), ("nuit_1", "nuit_2"), "rond", 2),
    ("argousier", "argousier", DESERT + HAUTS, (32, 24), ("pierre_1", "vegetation_2", "pierre_2"), ("sable_3", "sable_2"), "epineux", 2),
]

# Rochers (décor) : id, nom, biomes, couleurs, forme, mousse, taille, variantes
ROCHERS = [
    ("granit", "rocher de granit", PLAINE + HAUTS, ("pierre_1", "pierre_2", "nuit_2"), "bloc", False, (32, 20), 4),
    ("calcaire", "rocher calcaire", PLAINE + HAUTS, ("pierre_2", "ciel_4", "pierre_1"), "bloc", False, (28, 20), 3),
    ("rocher_moussu", "rocher moussu", FORET + EAU, ("pierre_1", "pierre_2", "nuit_2"), "bloc", True, (36, 24), 4),
    ("roche_plate", "roche plate", PLAINE + HAUTS + EAU, ("pierre_1", "pierre_2", "nuit_2"), "plat", False, (40, 12), 3),
    ("gres", "bloc de grès", DESERT, ("sable_1", "sable_2", "terre_2"), "bloc", False, (32, 24), 4),
    ("basalte", "basalte", HAUTS, ("nuit_2", "pierre_1", "nuit_1"), "bloc", False, (28, 24), 2),
    ("aiguille", "aiguille rocheuse", HAUTS + DESERT, ("pierre_1", "pierre_2", "nuit_2"), "aiguille", False, (20, 36), 2),
    ("galets", "galets", EAU + HAUTS, ("pierre_1", "pierre_2", "nuit_2"), "galets", False, (32, 12), 3),
]

# Décors simples : id, catégorie, nom, biomes, fabrique(graine) -> image, animé, variantes
DECORS = [
    ("graminees", "herbe", "graminées", PRAIRIE, lambda g: touffe(24, 12, g, ["vegetation_2", "vegetation_3"], 12, 4, 10), True, 3),
    ("herbe_haute", "herbe", "herbes hautes", PRAIRIE + EAU, lambda g: touffe(24, 20, g, ["vegetation_2", "vegetation_3", "vegetation_4"], 14, 8, 18), True, 3),
    ("ble_sauvage", "herbe", "céréales sauvages", PRAIRIE, lambda g: touffe(24, 20, g, ["vegetation_3", "vegetation_4"], 10, 10, 18, epi="sable_3"), True, 2),
    ("herbe_seche", "herbe", "herbe sèche", DESERT + HAUTS, lambda g: touffe(24, 12, g, ["sable_1", "sable_2", "terre_3"], 10, 3, 10), True, 3),
    ("fougere", "herbe", "fougère", FORET, lambda g: touffe(28, 20, g, ["vegetation_1", "vegetation_2"], 16, 6, 18), True, 3),
    ("joncs", "herbe", "joncs et massettes", EAU, lambda g: touffe(24, 24, g, ["vegetation_2", "vegetation_3"], 12, 8, 22, raide=True, epi="terre_2"), True, 2),
    ("herbe_alpine", "herbe", "herbe rase d'altitude", HAUTS, lambda g: touffe(20, 8, g, ["vegetation_2", "vegetation_3", "pierre_2"], 12, 2, 6), True, 2),
    ("buisson_vert", "buisson", "buisson", PLAINE + FORET, lambda g: buisson(32, 20, g, contour_on=False), True, 3),
    ("genet", "buisson", "genêt", PLAINE + HAUTS, lambda g: buisson(28, 20, g, ("vegetation_2", "vegetation_3", "sable_3"), contour_on=False), True, 2),
    ("bruyere", "buisson", "bruyère", HAUTS, lambda g: buisson(24, 12, g, ("vegetation_1", "vegetation_2", "fruit_2"), forme="bas", contour_on=False), True, 2),
    ("epineux_sec", "buisson", "buisson épineux", DESERT, lambda g: buisson(28, 16, g, ("terre_2", "sable_1", "sable_2"), forme="epineux", contour_on=False), True, 2),
    ("fleurs_blanches", "fleur", "fleurs blanches", PLAINE + HAUTS, lambda g: fleurs(16, 8, g, ["ciel_4"]), True, 1),
    ("fleurs_roses", "fleur", "fleurs roses", PRAIRIE, lambda g: fleurs(16, 8, g, ["ciel_3", "fruit_2"]), True, 1),
    ("fleurs_jaunes", "fleur", "fleurs jaunes", PRAIRIE + DESERT, lambda g: fleurs(16, 8, g, ["sable_3"]), True, 1),
    ("fleurs_bleues", "fleur", "fleurs bleues", HAUTS + PRAIRIE, lambda g: fleurs(16, 8, g, ["ciel_2"]), True, 1),
    ("fleurs_mauves", "fleur", "fleurs mauves", PRAIRIE + FORET, lambda g: fleurs(16, 8, g, ["ciel_3", "ciel_2"]), True, 1),
    ("fleurs_melees", "fleur", "prairie fleurie", PRAIRIE, lambda g: fleurs(24, 8, g, ["ciel_4", "sable_3", "fruit_2", "ciel_2"], 11), True, 1),
    ("tronc_couche", "bois_mort", "tronc couché", FORET + PLAINE, lambda g: bois_mort(40, 12, g, "tronc"), False, 2),
    ("souche", "bois_mort", "souche moussue", FORET, lambda g: bois_mort(24, 12, g, "souche"), False, 1),
    ("branches_tombees", "bois_mort", "branches tombées", FORET + PLAINE + DESERT, lambda g: bois_mort(24, 8, g, "branches"), False, 1),
]


def _anim(anime, recolte=False):
    a = {"boucle": {"ligne": 0, "frames": 2, "fps": 2}} if anime else {"statique": {"ligne": 0, "frames": 1, "fps": 1}}
    if recolte:
        a["cueilli"] = {"ligne": 1, "frames": 2, "fps": 2}
    return a


def _ecrire(img, cat, id_):
    chemin = "bibliotheque/%s/%s.png" % (cat, id_)
    os.makedirs(os.path.join(ASSETS, os.path.dirname(chemin)), exist_ok=True)
    img.save(os.path.join(ASSETS, chemin))
    return chemin


def _du(nom):
    return "de l'" + nom if nom[0] in "aeéèiouh" else "du " + nom


def _graine(esp, v, k):
    return sum(map(ord, esp)) * k + v * 1009


def generer():
    sortie = os.path.join(ASSETS, "bibliotheque")
    if os.path.isdir(sortie):
        for racine, _, fichiers in os.walk(sortie):
            for f in fichiers:
                if f.endswith(".png") or f.endswith(".import"):
                    os.remove(os.path.join(racine, f))
    objets, planche = [], []

    def ajouter(cat, img, cadre, o):
        planche.append((cat, img.crop((0, 0, cadre[0], cadre[1]))))
        objets.append(o)

    for (esp, nom, biomes, bois, forme, (W, H), reg, n) in ARBRES:
        for v in range(n):
            ww, hh = W - 4 * (v % 2), H - 8 * (v == 2)
            r = dict(reg)
            if "rayon" in r:
                r["rayon"] -= v % 2
            img = arbre(ww, hh, _graine(esp, v, 31), forme, **r)
            id_ = "%s_%d" % (esp, v + 1)
            ajouter("arbre", img, (ww, hh), {
                "id": id_, "nom": nom, "categorie": "arbre", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": _ecrire(img, "arbre", id_), "cadre": [ww, hh], "animations": _anim(True)},
                "action": "abattre", "libelle_action": "Abattre " + ("l'" + nom if nom[0] in "aeéèiouh" else "le " + nom),
                "duree_usage": round(3.0 + bois * 0.4, 1),
                "requiert": {"debloque": "abattre", "message": "Il faudrait un outil tranchant."},
                "ressource": {"bois": bois}, "evenement": "arbre_abattu",
                "epuisement": {"apres_usages": 1, "trace": "souche"},
            })

    for (esp, nom, biomes, res, forme, (W, H), reg, fr, n) in FRUITIERS:
        for v in range(n):
            ww = W - 4 * (v % 2)
            img = arbre(ww, H, _graine(esp, v, 37), forme, fruits=fr, n_fruits=8 if forme == "palmier" else 14, recolte=True, **reg)
            id_ = "%s_%d" % (esp, v + 1)
            quoi = "les noix" if res == "noix" else "les fruits"
            ajouter("fruitier", img, (ww, H), {
                "id": id_, "nom": nom, "categorie": "fruitier", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": _ecrire(img, "fruitier", id_), "cadre": [ww, H], "animations": _anim(True, True)},
                "action": "cueillir", "libelle_action": "Cueillir %s %s" % (quoi, _du(nom)),
                "duree_usage": 2.0, "ressource": {res: 1}, "evenement": "fruits_cueillis",
                "epuisement": {"apres_usages": 4, "repousse_s": 360, "animation_epuise": "cueilli"},
            })

    for (esp, nom, biomes, (W, H), feuilles, fr, forme, n) in BAIES:
        for v in range(n):
            ww = W - 4 * (v % 2)
            img = buisson(ww, H, _graine(esp, v, 41), feuilles, fr, 9, forme, recolte=True)
            id_ = "%s_%d" % (esp, v + 1)
            ajouter("baies", img, (ww, H), {
                "id": id_, "nom": nom, "categorie": "baies", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": _ecrire(img, "baies", id_), "cadre": [ww, H], "animations": _anim(True, True)},
                "action": "cueillir", "libelle_action": "Cueillir les baies %s" % _du(nom),
                "duree_usage": 1.5, "ressource": {"baies": 1}, "evenement": "baies_cueillies",
                "epuisement": {"apres_usages": 3, "repousse_s": 240, "animation_epuise": "cueilli"},
            })

    for (esp, nom, biomes, cols, forme, mousse, (W, H), n) in ROCHERS:
        for v in range(n):
            ww, hh = W - 4 * (v % 2), H - (4 if v == 2 and H > 16 else 0)
            img = rocher(ww, hh, _graine(esp, v, 43), cols, forme, mousse)
            id_ = "%s_%d" % (esp, v + 1)
            ajouter("rocher", img, (ww, hh), {
                "id": id_, "nom": nom, "categorie": "rocher", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "decor", "sprite": {"feuille": _ecrire(img, "rocher", id_), "cadre": [ww, hh], "animations": _anim(False)}})

    for (esp, cat, nom, biomes, fab, anime, n) in DECORS:
        for v in range(n):
            img = fab(_graine(esp, v, 47))
            W = img.width // (2 if anime else 1)
            id_ = "%s_%d" % (esp, v + 1)
            ajouter(cat, img, (W, img.height), {
                "id": id_, "nom": nom, "categorie": cat, "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "decor", "sprite": {"feuille": _ecrire(img, cat, id_), "cadre": [W, img.height], "animations": _anim(anime)}})

    with open(os.path.join(RACINE, "data", "objets", "bibliotheque.json"), "w", encoding="utf-8") as f:
        json.dump({"_doc": "Généré par outils/bibliotheque.py : ne pas éditer à la main.", "objets": objets},
                  f, ensure_ascii=False, indent=1)
        f.write("\n")
    _planche(planche)
    return objets


def _planche(elements):
    cats = []
    for c, _ in elements:
        if c not in cats:
            cats.append(c)
    larg, haut, n_col = 72, 88, 12
    lignes = []
    for c in cats:
        items = [im for (cc, im) in elements if cc == c]
        for k in range(0, len(items), n_col):
            lignes.append(items[k:k + n_col])
    img = Image.new("RGBA", (n_col * larg + 8, len(lignes) * haut + 8), P["ciel_2"])
    for li, items in enumerate(lignes):
        sol = 4 + li * haut + haut - 6
        for xx in range(4, n_col * larg + 4):
            img.putpixel((xx, sol), P["vegetation_1"])
        for k, im in enumerate(items):
            img.alpha_composite(im, (4 + k * larg + (larg - im.width) // 2, sol - im.height))
    img = img.resize((img.width * 2, img.height * 2), Image.NEAREST)
    img.save(os.path.join(RACINE, "outils", "planche_bibliotheque.png"))


if __name__ == "__main__":
    o = generer()
    print("Bibliothèque : %d éléments" % len(o))
