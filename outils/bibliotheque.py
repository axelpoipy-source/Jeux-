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



# ------------------------------------------------------------------ plantes du désert
def cactus(W, H, graine, forme):
    img = nouvelle(W * 2, H)
    rng = random.Random(graine)
    for f in range(2):
        sub = nouvelle(W, H)
        if forme == "colonne":
            cx = W // 2
            rect(sub, cx - 2, 4, cx + 2, H - 1, "vegetation_2")
            disque(sub, cx, 4, 2, 2, "vegetation_2")
            for side, hy in ((-1, H // 2), (1, H // 3)):
                y0 = hy + rng.randint(-3, 3)
                x0 = cx + side * 3
                rect(sub, min(x0, x0 + side * 4), y0, max(x0, x0 + side * 4), y0 + 2, "vegetation_2")
                xa = x0 + side * 4
                rect(sub, xa - 1, y0 - 8, xa + 1, y0 + 2, "vegetation_2")
                disque(sub, xa, y0 - 8, 1, 1, "vegetation_2")
            for y in range(5, H - 1, 2):
                px(sub, cx - 1, y, "vegetation_3")
                px(sub, cx + 1, y, "vegetation_1")
            px(sub, cx, 2, "fruit_2")
        elif forme == "raquette":
            pads = [(W // 2, H - 7, 5, 6)]
            for k in range(4):
                bx, by, rx, ry = pads[rng.randint(0, len(pads) - 1)]
                nx = bx + rng.choice([-1, 1]) * rx
                ny = by - ry
                if 4 < nx < W - 4 and ny > 5:
                    pads.append((nx, ny, 4, 5))
            for (x, y, rx, ry) in pads:
                disque(sub, x, y, rx, ry, "vegetation_2")
                disque(sub, x - 1, y - 1, rx * 0.5, ry * 0.5, "vegetation_3")
                px(sub, int(x), int(y - ry), "fruit_1")
        elif forme in ("aloes", "agave", "palmier_nain"):
            n = 9 if forme != "palmier_nain" else 11
            for k in range(n):
                a = math.pi * (0.08 + 0.84 * k / (n - 1))
                lg = H - 3 if forme != "agave" else H - 5 - abs(k - n // 2)
                for r in range(lg):
                    x = W // 2 + int(math.cos(a) * r * (0.9 if forme == "aloes" else 1.2)) + (f if r > lg // 2 else 0)
                    y = H - 1 - int(math.sin(a) * r)
                    c = "vegetation_2" if forme == "aloes" else ("pierre_1" if forme == "agave" else "vegetation_1")
                    px(sub, x, y, c)
                    if r < lg // 2:
                        px(sub, x + 1, y, c)
                    if forme == "palmier_nain" and r > lg // 2:
                        px(sub, x, y - 1, "vegetation_2")
            if forme == "aloes":
                rect(sub, W // 2, 2, W // 2, H // 2, "terre_2")
                for y in range(2, 8, 2):
                    px(sub, W // 2 + 1, y, "fruit_2")
        elif forme == "euphorbe":
            for k, (dx, h) in enumerate([(0, H - 3), (-5, H - 10), (5, H - 8), (-9, H - 16), (9, H - 14)]):
                x = W // 2 + dx
                rect(sub, x - 1, H - h, x + 1, H - 1, "vegetation_2")
                px(sub, x - 1, H - h, "vegetation_3")
                if dx:
                    rect(sub, min(x, W // 2), H - 6 - k, max(x, W // 2), H - 5 - k, "vegetation_2")
        contour(sub, 0, 0, W, H)
        img.alpha_composite(sub, (f * W, 0))
    return img


# ------------------------------------------------------------------ champignons
def champignon(W, H, graine, chapeau, pied="ciel_4", forme="rond", points=None, recolte=False):
    lignes = 2 if recolte else 1
    img = nouvelle(W * 2, H * lignes)
    rng = random.Random(graine)
    pieds = [(rng.randint(4, W - 5), rng.randint(H // 2, H - 3)) for _ in range(rng.randint(2, 3))]
    for li in range(lignes):
        for f in range(2):
            sub = nouvelle(W, H)
            for (x, h) in pieds:
                if li == 1:
                    rect(sub, x, H - 2, x + 1, H - 1, pied)
                    continue
                rect(sub, x, H - h + 2, x + 1, H - 1, pied)
                if forme == "rond":
                    disque(sub, x + 0.5, H - h + 2, 3, 2, chapeau)
                    px(sub, x - 1, H - h + 1, "ciel_4" if chapeau != "ciel_4" else "pierre_2")
                elif forme == "plat":
                    rect(sub, x - 3, H - h + 1, x + 4, H - h + 2, chapeau)
                    rect(sub, x - 2, H - h, x + 3, H - h, chapeau)
                else:  # entonnoir (girolle)
                    rect(sub, x - 2, H - h + 1, x + 3, H - h + 1, chapeau)
                    rect(sub, x - 1, H - h + 2, x + 2, H - h + 3, chapeau)
                if points:
                    px(sub, x - 1, H - h + 2, points)
                    px(sub, x + 2, H - h + 1, points)
            contour(sub, 0, 0, W, H)
            img.alpha_composite(sub, (f * W, li * H))
    return img


# ------------------------------------------------------------------ plantes d'eau, termitières
def plante_eau(W, H, graine, forme):
    img = nouvelle(W * 2, H)
    rng = random.Random(graine)
    tiges = [(rng.randint(2, W - 3), rng.randint(H // 2, H - 2)) for _ in range(7)]
    for f in range(2):
        for (x, h) in tiges:
            d = f if h > H * 0.6 else 0
            if forme == "papyrus":
                rect(img, x, H - h + 2, x, H - 1, "vegetation_2", f * W)
                for k in range(-3, 4):
                    px(img, x + k + d, H - h + abs(k) // 2, "vegetation_3", f * W)
            elif forme == "iris":
                for y in range(H - h, H):
                    px(img, x + ((H - y) // 6) * (1 if x % 2 else -1), y, "vegetation_2", f * W)
                rect(img, x + d, H - h - 2, x + 1 + d, H - h - 1, "sable_3", f * W)
            elif forme == "prele":
                for y in range(H - h, H):
                    px(img, x, y, "vegetation_3" if (y % 4) else "vegetation_1", f * W)
                    if y % 4 == 0 and y < H - 3:
                        px(img, x - 1, y + 1, "vegetation_2", f * W)
                        px(img, x + 1, y + 1, "vegetation_2", f * W)
                rect(img, x, H - h - 2, x, H - h - 1, "terre_2", f * W)
            else:  # roseaux à plumet
                for y in range(H - h, H):
                    px(img, x + (d if y < H - h + 4 else 0), y, "sable_2" if y < H - h + 3 else "vegetation_2", f * W)
                rect(img, x + d - 1, H - h - 2, x + d, H - h, "ciel_3", f * W)
    return img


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


# ------------------------------------------------------------------ catalogue
# Arbres à abattre : id, nom, biomes, bois, forme, taille, réglages, nombre de variantes
ARBRES = [
    ("chene", "chêne", PLAINE + FORET, 5, "rond", (64, 72), dict(rayon=10, n_branches=4, ecart=1.0), 4),
    ("hetre", "hêtre", FORET, 5, "rond", (60, 76), dict(rayon=9, n_branches=5, ecart=0.8, tronc_c=("pierre_1", "pierre_2")), 3),
    ("frene", "frêne", PRAIRIE + FORET, 4, "rond", (52, 72), dict(rayon=7, n_branches=5, ecart=0.7, feuilles=("vegetation_2", "vegetation_3", "vegetation_4")), 3),
    ("bouleau", "bouleau", PLAINE + HAUTS, 3, "rond", (40, 64), dict(rayon=6, n_branches=4, ecart=0.6, ep_tronc=3, tronc_c=("ciel_4", "pierre_2"), feuilles=("vegetation_2", "vegetation_3", "vegetation_4")), 3),
    ("saule", "saule", EAU + PRAIRIE, 3, "pleureur", (56, 60), dict(rayon=9, n_branches=4, ecart=1.0), 3),
    ("peuplier", "peuplier", EAU + PRAIRIE, 3, "colonne", (28, 76), dict(ep_tronc=3, hauteur_tronc=0.9), 3),
    ("pin", "pin sylvestre", HAUTS + FORET, 4, "parasol", (52, 76), dict(rayon=8, n_branches=3, ecart=0.7, hauteur_tronc=0.6, ep_tronc=3, tronc_c=("terre_2", "terre_3"), feuilles=("vegetation_0", "vegetation_1", "vegetation_2")), 3),
    ("sapin", "sapin", HAUTS + FORET, 4, "conique", (44, 76), dict(hauteur_tronc=0.95, ep_tronc=3, feuilles=("vegetation_0", "vegetation_1", "vegetation_2")), 3),
    ("acacia", "acacia parasol", DESERT + SAVANE, 3, "parasol", (64, 52), dict(rayon=9, n_branches=4, ecart=1.0, hauteur_tronc=0.55, ep_tronc=3), 3),
    ("palmier", "palmier", DESERT, 2, "palmier", (48, 64), dict(), 3),
    ("arbre_mort", "arbre mort", DESERT + HAUTS + FORET + MARAIS, 2, "mort", (40, 56), dict(n_branches=4, ecart=0.9, ep_tronc=3, tronc_c=("pierre_1", "pierre_2")), 2),
    ("baobab", "baobab", SAVANE, 6, "parasol", (60, 60), dict(rayon=7, n_branches=5, ecart=0.9, hauteur_tronc=0.65, ep_tronc=10, tronc_c=("pierre_1", "pierre_2")), 2),
    ("dragonnier", "dragonnier", DESERT, 3, "parasol", (52, 52), dict(rayon=6, n_branches=6, ecart=0.8, hauteur_tronc=0.5, ep_tronc=4, tronc_c=("pierre_1", "pierre_2"), feuilles=("vegetation_1", "vegetation_2", "vegetation_3")), 2),
    ("cedre", "cèdre", HAUTS, 5, "parasol", (60, 72), dict(rayon=9, n_branches=5, ecart=1.1, hauteur_tronc=0.45, ep_tronc=4, feuilles=("vegetation_0", "vegetation_1", "ciel_2")), 2),
    ("meleze", "mélèze", HAUTS, 4, "conique", (36, 72), dict(hauteur_tronc=0.95, ep_tronc=2, feuilles=("vegetation_2", "vegetation_3", "vegetation_4")), 2),
    ("if", "if", FORET + HAUTS, 3, "rond", (44, 48), dict(rayon=8, n_branches=4, ecart=1.0, hauteur_tronc=0.3, tronc_c=("terre_2", "terre_3"), feuilles=("vegetation_0", "vegetation_1", "vegetation_2")), 2),
    ("acacia_epineux", "acacia épineux", SAVANE, 3, "parasol", (48, 44), dict(rayon=6, n_branches=5, ecart=1.3, hauteur_tronc=0.5, ep_tronc=2, feuilles=("vegetation_1", "vegetation_2", "sable_3")), 2),
    ("kigelia", "kigelia", SAVANE, 4, "rond", (56, 52), dict(rayon=9, n_branches=4, ecart=1.2, hauteur_tronc=0.4, ep_tronc=4, tronc_c=("pierre_1", "pierre_2"), feuilles=("vegetation_0", "vegetation_1", "vegetation_2")), 2),
    ("saule_tetard", "saule têtard", MARAIS + EAU, 3, "rond", (40, 44), dict(rayon=8, n_branches=6, ecart=1.4, hauteur_tronc=0.3, ep_tronc=6, feuilles=("vegetation_2", "vegetation_3", "pierre_2")), 2),
    ("cypres_chauve", "cyprès chauve", MARAIS, 5, "conique", (40, 76), dict(hauteur_tronc=0.95, ep_tronc=5, tronc_c=("terre_2", "terre_3"), feuilles=("terre_3", "vegetation_1", "vegetation_2")), 2),
    ("aulne_glutineux", "aulne glutineux", MARAIS, 3, "rond", (44, 64), dict(rayon=6, n_branches=5, ecart=0.5, hauteur_tronc=0.6, ep_tronc=2, tronc_c=("nuit_2", "pierre_1"), feuilles=("vegetation_0", "vegetation_1", "vegetation_2")), 2),
    ("epicea_nain", "épicéa rabougri", TOUNDRA, 2, "conique", (24, 40), dict(hauteur_tronc=0.95, ep_tronc=2, feuilles=("vegetation_0", "vegetation_0", "vegetation_1")), 2),
    ("meleze_dahurie", "mélèze de Dahurie", TOUNDRA, 3, "conique", (28, 56), dict(hauteur_tronc=0.95, ep_tronc=2, feuilles=("terre_3", "sable_1", "vegetation_2")), 2),
    ("bouleau_nain", "bouleau nain", HAUTS + TOUNDRA, 1, "rond", (28, 28), dict(rayon=5, n_branches=4, ecart=1.2, hauteur_tronc=0.25, ep_tronc=2, tronc_c=("ciel_4", "pierre_2"), feuilles=("vegetation_2", "vegetation_3", "vegetation_4")), 2),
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
    ("figuier", "figuier", PRAIRIE, "fruits", "rond", (52, 48), dict(rayon=9, n_branches=4, ecart=1.2, hauteur_tronc=0.35, tronc_c=("pierre_1", "pierre_2")), ("nuit_2", "fruit_2"), 2),
    ("olivier", "olivier", HAUTS, "fruits", "rond", (52, 48), dict(rayon=7, n_branches=4, ecart=1.1, hauteur_tronc=0.4, tronc_c=("pierre_1", "terre_3"), feuilles=("vegetation_1", "vegetation_2", "pierre_2")), ("nuit_1",), 2),
    ("marula", "marula", SAVANE, "fruits", "parasol", (56, 48), dict(rayon=8, n_branches=4, ecart=1.0, hauteur_tronc=0.5, tronc_c=("pierre_1", "pierre_2")), ("sable_3", "vegetation_4"), 2),
    ("jujubier", "jujubier", SAVANE + DESERT, "fruits", "rond", (40, 40), dict(rayon=7, n_branches=5, ecart=1.3, hauteur_tronc=0.3, ep_tronc=2, feuilles=("vegetation_1", "vegetation_2", "sable_2")), ("fruit_1", "terre_3"), 2),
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
    ("arbousier", "arbousier", FORET, (32, 28), ("vegetation_1", "vegetation_2", "vegetation_3"), ("fruit_1", "sable_3"), "rond", 2),
    ("cassissier", "cassissier", PRAIRIE, (28, 20), ("vegetation_2", "vegetation_3", "vegetation_4"), ("nuit_1", "nuit_2"), "rond", 2),
    ("airelle", "airelle rouge", TOUNDRA + HAUTS, (24, 12), ("vegetation_0", "vegetation_1", "vegetation_2"), ("fruit_1", "fruit_2"), "bas", 2),
    ("camarine", "camarine noire", TOUNDRA, (28, 12), ("vegetation_1", "vegetation_2", "terre_3"), ("nuit_1", "nuit_2"), "bas", 2),
    ("canneberge", "canneberge", MARAIS, (28, 10), ("vegetation_1", "vegetation_2", "terre_3"), ("fruit_1",), "bas", 2),
    ("plaquebiere", "plaquebière", TOUNDRA + MARAIS, (20, 12), ("vegetation_2", "vegetation_3", "vegetation_4"), ("sable_3", "sable_2"), "bas", 2),
    ("argousier", "argousier", HAUTS, (32, 24), ("pierre_1", "vegetation_2", "pierre_2"), ("sable_3", "sable_2"), "epineux", 2),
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
    ("bloc_erratique", "bloc erratique", TOUNDRA, ("pierre_1", "pierre_2", "nuit_2"), "bloc", False, (40, 28), 3),
    ("dalle_givree", "dalle givrée", TOUNDRA + HAUTS, ("pierre_2", "ciel_4", "pierre_1"), "plat", False, (36, 12), 2),
    ("kopje", "kopje de granit", SAVANE, ("terre_3", "sable_2", "terre_1"), "bloc", False, (44, 28), 2),
    ("galets", "galets", EAU + HAUTS + MARAIS, ("pierre_1", "pierre_2", "nuit_2"), "galets", False, (32, 12), 3),
]

# Décors simples : id, catégorie, nom, biomes, fabrique(graine) -> image, animé, variantes
DECORS = [
    ("graminees", "herbe", "graminées", PRAIRIE, lambda g: touffe(24, 12, g, ["vegetation_2", "vegetation_3"], 12, 4, 10), True, 3),
    ("herbe_haute", "herbe", "herbes hautes", PRAIRIE + EAU, lambda g: touffe(24, 20, g, ["vegetation_2", "vegetation_3", "vegetation_4"], 14, 8, 18), True, 3),
    ("ble_sauvage", "herbe", "céréales sauvages", PRAIRIE, lambda g: touffe(24, 20, g, ["vegetation_3", "vegetation_4"], 10, 10, 18, epi="sable_3"), True, 2),
    ("herbe_seche", "herbe", "herbe sèche", DESERT + HAUTS, lambda g: touffe(24, 12, g, ["sable_1", "sable_2", "terre_3"], 10, 3, 10), True, 3),
    ("fougere", "herbe", "fougère", FORET, lambda g: touffe(28, 20, g, ["vegetation_1", "vegetation_2"], 16, 6, 18), True, 3),
    ("joncs", "herbe", "joncs et massettes", EAU + MARAIS, lambda g: touffe(24, 24, g, ["vegetation_2", "vegetation_3"], 12, 8, 22, raide=True, epi="terre_2"), True, 2),
    ("herbe_alpine", "herbe", "herbe rase d'altitude", HAUTS, lambda g: touffe(20, 8, g, ["vegetation_2", "vegetation_3", "pierre_2"], 12, 2, 6), True, 2),
    ("buisson_vert", "buisson", "buisson", PLAINE + FORET, lambda g: buisson(32, 20, g, contour_on=False), True, 3),
    ("genet", "buisson", "genêt", PLAINE + HAUTS, lambda g: buisson(28, 20, g, ("vegetation_2", "vegetation_3", "sable_3"), contour_on=False), True, 2),
    ("bruyere", "buisson", "bruyère", HAUTS, lambda g: buisson(24, 12, g, ("vegetation_1", "vegetation_2", "fruit_2"), forme="bas", contour_on=False), True, 2),
    ("epineux_sec", "buisson", "buisson épineux", DESERT, lambda g: buisson(28, 16, g, ("terre_2", "sable_1", "sable_2"), forme="epineux", contour_on=False), True, 2),
    ("fleurs_blanches", "fleur", "fleurs blanches", PLAINE + HAUTS, lambda g: fleurs(16, 8, g, ["ciel_4"]), True, 1),
    ("fleurs_roses", "fleur", "fleurs roses", PRAIRIE, lambda g: fleurs(16, 8, g, ["ciel_3", "fruit_2"]), True, 1),
    ("fleurs_bleues", "fleur", "fleurs bleues", HAUTS + PRAIRIE, lambda g: fleurs(16, 8, g, ["ciel_2"]), True, 1),
    ("fleurs_melees", "fleur", "prairie fleurie", PRAIRIE, lambda g: fleurs(24, 8, g, ["ciel_4", "sable_3", "fruit_2", "ciel_2"], 11), True, 1),
    ("cactus_colonne", "plante_desert", "cactus cierge", DESERT, lambda g: cactus(20, 36, g, "colonne"), True, 3),
    ("figuier_barbarie", "plante_desert", "cactus raquette", DESERT, lambda g: cactus(28, 28, g, "raquette"), True, 3),
    ("aloes", "plante_desert", "aloès", DESERT, lambda g: cactus(20, 20, g, "aloes"), True, 2),
    ("agave", "plante_desert", "agave", DESERT, lambda g: cactus(24, 16, g, "agave"), True, 2),
    ("euphorbe", "plante_desert", "euphorbe candélabre", DESERT, lambda g: cactus(28, 32, g, "euphorbe"), True, 2),
    ("palmier_nain", "plante_desert", "palmier nain", DESERT + PRAIRIE, lambda g: cactus(24, 16, g, "palmier_nain"), True, 2),
    ("amanite", "champignon", "amanite (toxique)", FORET, lambda g: champignon(16, 12, g, "fruit_1", points="ciel_4"), True, 2),
    ("vesse_loup", "champignon", "vesse-de-loup", PRAIRIE + FORET, lambda g: champignon(16, 8, g, "ciel_4", "ciel_4"), True, 1),
    ("iris", "plante_eau", "iris des marais", EAU + MARAIS, lambda g: plante_eau(24, 24, g, "iris"), True, 2),
    ("papyrus", "plante_eau", "papyrus", EAU + DESERT, lambda g: plante_eau(24, 28, g, "papyrus"), True, 2),
    ("prele", "plante_eau", "prêle", EAU + FORET + MARAIS, lambda g: plante_eau(20, 20, g, "prele"), True, 2),
    ("roseau_plumet", "plante_eau", "roseaux à plumet", EAU + MARAIS, lambda g: plante_eau(24, 32, g, "roseau"), True, 2),
    ("herbe_savane", "herbe", "herbes dorées de savane", SAVANE, lambda g: touffe(28, 24, g, ["sable_2", "sable_3", "terre_3"], 16, 10, 22), True, 3),
    ("herbe_elephant", "herbe", "herbe à éléphant", SAVANE + MARAIS, lambda g: touffe(28, 32, g, ["vegetation_2", "sable_3"], 12, 18, 30, raide=True), True, 2),
    ("carex", "herbe", "laîches", MARAIS, lambda g: touffe(24, 16, g, ["vegetation_1", "vegetation_2", "sable_1"], 14, 6, 14), True, 2),
    ("linaigrette", "fleur", "linaigrette", TOUNDRA + MARAIS, lambda g: touffe(20, 16, g, ["vegetation_3", "pierre_2"], 8, 6, 14, raide=True, epi="ciel_4"), True, 2),
    ("mousse_toundra", "herbe", "mousses et lichens", TOUNDRA, lambda g: touffe(24, 8, g, ["vegetation_3", "vegetation_4", "sable_3"], 18, 1, 5), True, 2),
    ("saule_arctique", "buisson", "saule arctique rampant", TOUNDRA, lambda g: buisson(28, 12, g, ("vegetation_2", "vegetation_3", "pierre_2"), forme="bas", contour_on=False), True, 2),
    ("pavot_arctique", "fleur", "pavot arctique", TOUNDRA, lambda g: fleurs(12, 8, g, ["sable_3"], 5), True, 1),
    ("saxifrage", "fleur", "saxifrage", TOUNDRA + HAUTS, lambda g: fleurs(12, 8, g, ["ciel_3", "fruit_2"], 6), True, 1),
    ("epineux_savane", "buisson", "buisson d'épineux de savane", SAVANE, lambda g: buisson(32, 20, g, ("vegetation_1", "vegetation_2", "sable_2"), forme="epineux", contour_on=False), True, 2),
    ("oyat", "herbe", "oyat des dunes", COTE, lambda g: touffe(24, 20, g, ["vegetation_3", "sable_3"], 14, 8, 18, raide=True), True, 2),
    ("panicaut", "fleur", "panicaut maritime", COTE, lambda g: fleurs(16, 12, g, ["ciel_2", "pierre_2"], 5), True, 1),
    ("bois_flotte", "bois_mort", "bois flotté", COTE, lambda g: bois_mort(32, 8, g, "branches"), False, 2),
    ("coquillages", "coquillage", "coquillages", COTE, lambda g: coquilles(16, 8, g), False, 3),
    ("etoile_de_mer", "coquillage", "étoile de mer échouée", COTE, lambda g: etoile_mer(12, 8, g), False, 1),
    ("algues", "coquillage", "laisse de mer", COTE, lambda g: touffe(28, 4, g, ["vegetation_1", "terre_2"], 16, 1, 3), False, 2),
    ("termitiere", "termitiere", "termitière", DESERT + SAVANE, lambda g: termitiere(24, 32, g, "termitiere"), False, 2),
    ("fourmiliere", "termitiere", "fourmilière", FORET + HAUTS, lambda g: termitiere(24, 12, g, "fourmiliere"), False, 1),
    ("coquelicots", "fleur", "coquelicots", PRAIRIE, lambda g: fleurs(16, 12, g, ["fruit_1"]), True, 1),
    ("pissenlits", "fleur", "pissenlits", PRAIRIE + HAUTS, lambda g: fleurs(16, 8, g, ["sable_3", "ciel_4"]), True, 1),
    ("edelweiss", "fleur", "edelweiss", HAUTS, lambda g: fleurs(12, 8, g, ["ciel_4", "pierre_2"], 5), True, 1),
    ("lavande", "fleur", "lavande", DESERT + HAUTS, lambda g: touffe(20, 12, g, ["vegetation_3", "pierre_2"], 10, 5, 10, epi="ciel_2"), True, 2),
    ("orchidee", "fleur", "orchidée sauvage", FORET, lambda g: fleurs(12, 12, g, ["ciel_3", "fruit_2"], 4), True, 1),
    ("houx", "buisson", "houx", FORET, lambda g: buisson(28, 24, g, ("vegetation_0", "vegetation_1", "vegetation_2"), ("fruit_1",), 7, "epineux"), True, 2),
    ("lierre_rocher", "rocher", "rocher couvert de lierre", FORET, lambda g: _lierre(rocher(32, 24, g)), False, 2),
    ("lichen_rocher", "rocher", "rocher à lichens", HAUTS + TOUNDRA, lambda g: _lichen(rocher(28, 20, g)), False, 2),
    ("tronc_couche", "bois_mort", "tronc couché", FORET + PLAINE + MARAIS, lambda g: bois_mort(40, 12, g, "tronc"), False, 2),
    ("souche", "bois_mort", "souche moussue", FORET, lambda g: bois_mort(24, 12, g, "souche"), False, 1),
    ("branches_tombees", "bois_mort", "branches tombées", FORET + PLAINE + DESERT + SAVANE + TOUNDRA, lambda g: bois_mort(24, 8, g, "branches"), False, 1),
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
CHAMPIGNONS = [
    ("cepe", "cèpe", FORET, "terre_2", "rond", 2),
    ("girolle", "girolle", FORET + HAUTS, "sable_3", "entonnoir", 2),
    ("coulemelle", "coulemelle", PRAIRIE + FORET, "terre_4", "plat", 2),
    ("pleurote", "pleurote", FORET + EAU, "pierre_2", "plat", 1),
    ("morille", "morille", FORET + PRAIRIE, "terre_1", "rond", 1),
]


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
                if f.endswith(".png"):
                    os.remove(os.path.join(racine, f))
    objets, planche = [], []

    empreintes = {}
    ecartes = []

    def ajouter(cat, img, cadre, o):
        # contrôle anti-doublon : une variante trop proche d'un élément déjà retenu de la même
        # catégorie (même silhouette, mêmes couleurs) n'entre pas dans la bibliothèque
        vue = img.crop((0, 0, cadre[0], cadre[1]))
        e = _empreinte(vue)
        for (autre_id, autre) in empreintes.get(cat, []):
            if _distance(e, autre) < SEUIL_DOUBLON:
                ecartes.append((o["id"], autre_id))
                os.remove(os.path.join(ASSETS, o["sprite"]["feuille"]))
                return
        empreintes.setdefault(cat, []).append((o["id"], e))
        planche.append((cat, vue))
        objets.append(o)

    for (esp, nom, biomes, bois, forme, (W, H), reg, n) in ARBRES:
        for v in range(n):
            ww, hh = W - 4 * (v % 2), H - 8 * (v == 2)
            r = dict(reg)
            if "rayon" in r:
                r["rayon"] -= v % 2
            if forme in ("rond", "parasol", "pleureur", "mort"):
                # variantes franchement différentes : port plus étalé ou plus élancé
                r["n_branches"] = r.get("n_branches", 4) + (v % 3) - 1
                r["ecart"] = r.get("ecart", 0.9) * (0.75, 1.0, 1.3, 1.15)[v % 4]
                r["hauteur_tronc"] = r.get("hauteur_tronc", 0.45) * (1.0, 0.85, 1.2, 0.95)[v % 4]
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
                "saisons_recolte": ["automne"] if res == "noix" else ["ete", "automne"],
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
                "saisons_recolte": ["ete", "automne"],
                "epuisement": {"apres_usages": 3, "repousse_s": 240, "animation_epuise": "cueilli"},
            })

    for (esp, nom, biomes, chap, forme, n) in CHAMPIGNONS:
        for v in range(n):
            img = champignon(16, 12, _graine(esp, v, 53), chap, forme=forme, recolte=True)
            id_ = "%s_%d" % (esp, v + 1)
            ajouter("champignon", img, (16, 12), {
                "id": id_, "nom": nom, "categorie": "champignon", "espece": esp, "biomes": sorted(set(biomes)),
                "plan": "jeu", "sprite": {"feuille": _ecrire(img, "champignon", id_), "cadre": [16, 12], "animations": _anim(True, True)},
                "action": "cueillir", "libelle_action": "Cueillir les %ss" % nom if not nom.endswith("e") else "Cueillir les %ss" % nom,
                "duree_usage": 1.0, "ressource": {"champignons": 1}, "evenement": "champignons_cueillis",
                "saisons_recolte": ["printemps", "automne"],
                "epuisement": {"apres_usages": 2, "repousse_s": 300, "animation_epuise": "cueilli"},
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

    for (a, b) in ecartes:
        print("  écarté (trop proche de %s) : %s" % (b, a))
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
