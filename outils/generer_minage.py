#!/usr/bin/env python3
"""Dessine les assets du minage : gros blocs de pierre, bloc de craie à silex, flanc rocheux,
bois de cerf tombé, argile, tessons, éboulis, front de taille et pictogramme de la branche « Mines ».

Chaque roche existe en plusieurs veines (stérile, minerai pauvre, minerai riche) et en plusieurs
étapes d'épuisement : une ligne de la feuille par veine, une colonne par étape. Les noms des
lignes sont ceux des animations déclarées dans data/objets/minage.json.

Réutilise les outils de dessin de outils/generer_assets.py (palette de l'âge, nouvelle(),
sauver(), contour()) : quand ce script passe en haute définition, ces assets suivent.
Déterministe (graines fixes).

Usage : python3 outils/generer_minage.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, VIDE, nouvelle, px, rect, contour, sauver  # noqa: E402


# ---------------------------------------------------------------- outils de forme
def bruit_1d(rng, n=4):
    """Somme de sinus aux phases tirées : relief irrégulier mais doux, reproductible."""
    ondes = [(rng.uniform(0.6, 1.0) / (k + 1), rng.uniform(1.0, 2.2) * (k + 1), rng.uniform(0, 6.28)) for k in range(n)]
    return lambda t: sum(a * math.sin(f * t * 6.28 + p) for a, f, p in ondes)


def silhouette_bloc(W, H, rng, aplati=0.0):
    """Haut de chaque colonne d'un bloc arrondi et irrégulier, posé sur le sol (bas = H-1)."""
    br = bruit_1d(rng)
    cx = (W - 1) / 2 + rng.uniform(-2, 2)
    rx = W / 2 - 1
    hauts = []
    for x in range(W):
        u = (x - cx) / rx
        if abs(u) >= 1:
            hauts.append(H)
            continue
        dome = math.sqrt(1 - u * u) ** (0.7 + aplati)
        h = (H - 2) * dome * (0.86 + 0.1 * br(x / W))
        hauts.append(int(round(H - 1 - h)))
    return hauts


def ecorner(hauts, etape, etapes, W, H, rng):
    """Retire de la matière à chaque étape d'épuisement : le sommet s'abaisse et une entaille
    se creuse du côté où l'on frappe (à droite). Renvoie les nouveaux hauts et les colonnes
    fraîchement taillées (surface claire)."""
    if etape == 0:
        return list(hauts), set()
    f = etape / etapes
    neufs = list(hauts)
    frais = set()
    # entaille en gradins : plus profonde à droite, elle mord vers la gauche avec l'étape
    debut = int(W * (0.75 - 0.45 * f))
    for x in range(W):
        if hauts[x] >= H:
            continue
        haut_reste = H - 1 - hauts[x]
        coupe = haut_reste * (0.18 * f)
        if x >= debut:
            gradin = (x - debut) // max(2, W // 8)
            coupe += haut_reste * (0.25 + 0.1 * gradin) * f
        n = int(round(hauts[x] + coupe))
        if n != hauts[x]:
            frais.add(x)
        neufs[x] = min(H - 2, n)
    return neufs, frais


def colorier_roche(img, hauts, frais, W, H, ox, oy, tons, strates=None, rng=None):
    """Ombrage d'un volume éclairé d'en haut à gauche : la lumière décroît vers la droite et vers
    le pied, et les tons se fondent par une trame ordonnée 2x2 (pas d'aplats durs).
    tons : [lumière, clair, moyen, sombre, ombre_sol]."""
    lum, clair, moyen, sombre, sol = tons
    xs = [x for x in range(W) if hauts[x] < H]
    x0, x1 = xs[0], xs[-1]
    cx = (x0 + x1) / 2
    trame = ((0.0, 0.5), (0.75, 0.25))
    br = bruit_1d(rng or random.Random(0), 3)
    for x in xs:
        for y in range(hauts[x], H):
            d = y - hauts[x]
            u = (x - cx) / max(1, (x1 - x0) / 2)      # -1 à gauche, +1 à droite
            v = d / max(1, H - 1 - hauts[x])            # 0 en haut, 1 au pied
            pente = hauts[min(x + 1, x1)] - hauts[max(x - 1, x0)]
            l = 0.62 - 0.42 * u - 0.35 * v + (0.22 if d < 3 else 0.0) + 0.08 * br(y / H + x / W)
            if pente < 0 and d < 2:
                l -= 0.25                                # versant tourné vers la droite
            l += (trame[y % 2][x % 2] - 0.375) * 0.22
            c = lum if l > 0.95 else clair if l > 0.62 else moyen if l > 0.3 else sombre
            if d == 0:
                c = clair if pente >= 0 else moyen
            if x in frais and d < 2:
                c = lum if d == 0 else clair
            if strates and d > 1 and c in (clair, moyen):
                # strates : traits interrompus qui suivent le pendage de la roche
                k = y + int(x * strates[0]) + int(1.5 * br(x / W))
                if k % strates[1] == 0 and (x // 3 + y) % 4 != 0:
                    c = sombre if c == moyen else moyen
            if y == H - 1:
                c = sol
            px(img, x, y, c, ox, oy)
    # fissures : quelques traits obliques sombres partant du haut
    if rng:
        for _ in range(2):
            x = rng.randint(x0 + 3, x1 - 3)
            y = hauts[x] + 1
            for _ in range(rng.randint(3, 6)):
                if 0 <= x < W and hauts[x] < y < H - 1:
                    px(img, x, y, "nuit_2", ox, oy)
                x += rng.choice((-1, 0, 1))
                y += 1


def masque(img, hauts, W, H, ox, oy, dessin):
    """Applique dessin(x, y) seulement à l'intérieur du volume restant (hors arête)."""
    for x in range(W):
        for y in range(hauts[x] + 1, H - 1):
            c = dessin(x, y)
            if c:
                px(img, x, y, c, ox, oy)


def veines_ocre(rng, W, H, riche):
    """Veines d'oxyde de fer, discrètes : un mince filet rouille interrompu qui suit le pendage
    (riche), ou quelques taches éparses (pauvre). Renvoie {(x, y): couleur}, identique pour
    toutes les étapes."""
    pts = {}
    if riche:
        for k in range(2):
            y = rng.uniform(H * 0.4, H * 0.85)
            br = bruit_1d(rng, 3)
            pente = 0.12 * (1 if k % 2 else -1)
            for x in range(W):
                if rng.random() < 0.35:         # filet interrompu
                    continue
                yy = int(round(y + 1.8 * br(x / W) + (x - W / 2) * pente))
                pts[(x, yy)] = "fruit_1" if rng.random() < 0.55 else "terre_2"
            # quelques épaississements
            for _ in range(2):
                xb = rng.randint(3, W - 4)
                yb = int(round(y + 1.8 * br(xb / W) + (xb - W / 2) * pente))
                pts[(xb, yb + 1)] = "fruit_1"
    else:
        for _ in range(rng.randint(4, 6)):
            x, y = rng.randint(2, W - 3), rng.randint(int(H * 0.35), H - 3)
            pts[(x, y)] = "terre_2" if rng.random() < 0.5 else "fruit_1"
    return pts


def nodules_silex(rng, W, H, riche, cortex="sable_2"):
    """Rognons de silex dans la craie, alignés en lits horizontaux comme dans la nature."""
    pts = {}
    lits = [rng.uniform(H * 0.4, H * 0.55), rng.uniform(H * 0.68, H * 0.82)] if riche else [rng.uniform(H * 0.5, H * 0.75)]
    for y in lits:
        n = rng.randint(2, 3) if riche else 1
        for i in range(n):
            x = int((i + 0.5) * W / n + rng.uniform(-2, 2))
            l, h = (rng.randint(2, 4), 1) if riche else (2, 1)
            yy = int(y + rng.uniform(-1.5, 1.5))
            for dx in range(-1, l + 1):
                for dy in range(-1, h + 1):
                    coin = dx in (-1, l) and dy in (-1, h)
                    if coin:
                        continue
                    bord = dx in (-1, l) or dy in (-1, h)
                    pts[(x + dx, yy + dy)] = cortex if bord else "nuit_2"
            pts[(x, yy)] = "ciel_1"      # reflet de cassure
    return pts


def veines_malachite(rng, W, H, riche):
    """Malachite, discrète : petites taches vert-bleu en grappe le long d'une fissure (riche),
    ou quelques points isolés (pauvre)."""
    pts = {}
    if riche:
        x, y = rng.randint(6, int(W * 0.4)), rng.randint(int(H * 0.4), int(H * 0.6))
        for _ in range(9):
            pts[(x, y)] = "eau_1" if rng.random() < 0.5 else "vegetation_3"
            if rng.random() < 0.4:
                pts[(x, y - 1)] = "vegetation_3"
            x += rng.randint(1, 3)
            y += rng.choice((0, 1, 1, 2))
    else:
        for _ in range(rng.randint(3, 5)):
            x, y = rng.randint(2, int(W * 0.6)), rng.randint(int(H * 0.35), H - 3)
            pts[(x, y)] = "eau_1" if rng.random() < 0.5 else "vegetation_3"
    return pts


# ---------------------------------------------------------------- blocs
def feuille_bloc(fichier, W, H, lignes, etapes, tons, graine, strates=None, mousse=True, aplati=0.0):
    """lignes : liste de (nom, fonction_veines(rng) ou None). Une ligne par veine."""
    img = nouvelle(W * etapes, H * len(lignes))
    for li, (nom, veines) in enumerate(lignes):
        rng = random.Random(graine + 31 * li)
        base = silhouette_bloc(W, H, rng, aplati)
        pts = veines(rng) if veines else {}
        mousse_pts = []
        if mousse:
            xs = [x for x in range(W) if base[x] < H]
            for _ in range(rng.randint(3, 5)):
                x = rng.randint(xs[0] + 1, xs[0] + len(xs) // 2)
                mousse_pts.append(x)
        for e in range(etapes):
            ox, oy = e * W, li * H
            r2 = random.Random(graine + 7 * e + 31 * li)
            hauts, frais = ecorner(base, e, etapes, W, H, r2)
            colorier_roche(img, hauts, frais, W, H, ox, oy, tons, strates, random.Random(graine + li))
            masque(img, hauts, W, H, ox, oy, lambda x, y: pts.get((x, y)))
            # veine mise à nu sur la taille fraîche : on voit le minerai affleurer
            for x in frais:
                c = pts.get((x, hauts[x] + 1)) or pts.get((x, hauts[x] + 2))
                if c:
                    px(img, x, hauts[x], c, ox, oy)
            # mousse et lichens sur le sommet ombragé, arrachés là où l'on a taillé
            for x in mousse_pts:
                if x not in frais:
                    px(img, x, hauts[x], "vegetation_2", ox, oy)
                    px(img, x + 1, hauts[x + 1], "vegetation_3", ox, oy)
            # éclats tombés au pied, de plus en plus nombreux
            for k in range(e * 2):
                x = W - 3 - r2.randint(0, W // 3)
                px(img, x, H - 1, tons[1], ox, oy)
            contour(img, ox, oy, W, H)
    sauver(img, fichier)


def blocs():
    pierre = ["ciel_4", "pierre_2", "pierre_1", "terre_1", "nuit_2"]
    lignes = [
        ("sterile", None),
        ("ocre_pauvre", lambda r: veines_ocre(r, 32, 24, False)),
        ("ocre_riche", lambda r: veines_ocre(r, 32, 24, True)),
    ]
    feuille_bloc("sprites/bloc_rocher.png", 32, 24, lignes, 3, pierre, 5100, strates=(0.25, 6))
    craie = ["ciel_4", "ciel_4", "sable_3", "terre_4", "sable_1"]
    lignes = [
        ("sterile", None),
        ("silex_pauvre", lambda r: nodules_silex(r, 32, 20, False)),
        ("silex_riche", lambda r: nodules_silex(r, 32, 20, True)),
    ]
    feuille_bloc("sprites/bloc_craie.png", 32, 20, lignes, 3, craie, 5200, mousse=True, aplati=-0.35)


# ---------------------------------------------------------------- flanc de montagne
def profil_flanc(W, H, rng):
    """Éperon rocheux qui sort de la pente : haut à gauche, il descend par ressauts vers la droite."""
    br = bruit_1d(rng, 5)
    hauts = []
    for x in range(W):
        t = x / (W - 1)
        if t < 0.08:
            h = (H - 2) * (t / 0.08) * 0.75
        else:
            h = (H - 2) * (0.95 - 0.55 * t ** 1.4)
        h *= 0.9 + 0.08 * br(t)
        # ressauts : petits replats où pousse l'herbe
        h = h - (h % 4) * 0.6
        hauts.append(int(round(H - 1 - max(1, h))))
    return hauts


def feuille_flanc():
    W, H, etapes = 64, 48, 4
    lignes = [
        ("sterile", None),
        ("ocre_pauvre", lambda r: veines_ocre(r, W, H, False)),
        ("ocre_riche", lambda r: veines_ocre(r, W, H, True)),
        ("silex_pauvre", lambda r: nodules_silex(r, W, H, False, "pierre_2")),
        ("silex_riche", lambda r: nodules_silex(r, W, H, True, "pierre_2")),
        ("malachite_pauvre", lambda r: veines_malachite(r, W, H, False)),
        ("malachite_riche", lambda r: veines_malachite(r, W, H, True)),
    ]
    tons = ["ciel_4", "pierre_2", "pierre_1", "terre_1", "nuit_2"]
    img = nouvelle(W * etapes, H * len(lignes))
    for li, (nom, veines) in enumerate(lignes):
        rng = random.Random(6100 + 17 * li)
        base = profil_flanc(W, H, rng)
        pts = veines(rng) if veines else {}
        # pour les veines riches du flanc, on double la densité vers le bas (le filon s'enfonce)
        touffes = [rng.randint(4, W - 6) for _ in range(5)]
        for e in range(etapes):
            ox, oy = e * W, li * H
            hauts, frais = ecorner(base, e, etapes, W, H, random.Random(e))
            colorier_roche(img, hauts, frais, W, H, ox, oy, tons, strates=(0.5, 7), rng=random.Random(6100 + li))
            masque(img, hauts, W, H, ox, oy, lambda x, y: pts.get((x, y)))
            for x in frais:
                c = pts.get((x, hauts[x] + 1)) or pts.get((x, hauts[x] + 2))
                if c:
                    px(img, x, hauts[x], c, ox, oy)
            # herbe et petits buissons accrochés aux replats
            for x in touffes:
                if x in frais:
                    continue
                y = hauts[x]
                px(img, x, y - 1, "vegetation_2", ox, oy)
                px(img, x + 1, y - 1, "vegetation_3", ox, oy)
                px(img, x + 1, y - 2, "vegetation_3", ox, oy)
                px(img, x - 1, y, "vegetation_1", ox, oy)
            # éboulis au pied, qui grossissent avec l'exploitation
            r2 = random.Random(6200 + e)
            for k in range(e * 4):
                x = W - 4 - r2.randint(0, W // 2)
                y = H - 1 - (1 if r2.random() < 0.3 else 0)
                px(img, x, y, "pierre_2" if k % 3 else "pierre_1", ox, oy)
            contour(img, ox, oy, W, H)
    sauver(img, "sprites/flanc_rocheux.png")

    # front de taille : ce qui reste quand le flanc est épuisé (trace permanente)
    rng = random.Random(6300)
    img = nouvelle(W, H)
    base = profil_flanc(W, H, rng)
    hauts = []
    for x in range(W):
        h = base[x]
        if x > 14:
            # parois taillées en gradins droits, typiques d'une carrière
            gradin = (x - 14) // 12
            h = max(h, H - 1 - max(2, int((H - 2) * (0.62 - 0.14 * gradin))))
        hauts.append(h)
    frais = set(range(15, W))
    colorier_roche(img, hauts, frais, W, H, 0, 0, tons, strates=(0.0, 5))
    for x in range(15, W):
        if (x - 14) % 12 == 0:
            for y in range(hauts[x], H - 1):
                px(img, x, y, "terre_1")
    for k in range(18):
        x = 16 + rng.randint(0, W - 18)
        px(img, x, H - 1, "pierre_2" if k % 2 else "pierre_1")
        if k % 3 == 0:
            px(img, x, H - 2, "pierre_1")
    contour(img, 0, 0, W, H)
    sauver(img, "props/front_taille.png")


# ---------------------------------------------------------------- petits éléments
def petits():
    # bois de cerf tombé (les cerfs perdent leurs bois chaque hiver)
    img = nouvelle(16, 8)
    merrain = [(2, 6), (3, 6), (4, 5), (5, 5), (6, 5), (7, 4), (8, 4), (9, 4), (10, 3), (11, 3), (12, 2), (13, 1)]
    for (x, y) in merrain:
        px(img, x, y, "sable_3")
        px(img, x, y + 1, "terre_4")
    for (x, y) in ((5, 4), (5, 3), (6, 2), (9, 3), (9, 2), (10, 1), (12, 1), (13, 0)):
        px(img, x, y, "sable_3")
    rect(img, 1, 5, 2, 7, "terre_3")          # meule (base du bois)
    contour(img, 0, 0, 16, 8)
    sauver(img, "sprites/andouiller_sol.png")

    # éboulis laissés par un bloc épuisé
    rng = random.Random(6400)
    img = nouvelle(32, 8)
    for k in range(14):
        x = rng.randint(3, 27)
        l = rng.randint(2, 4)
        h = rng.randint(1, 3)
        rect(img, x, 7 - h, x + l - 1, 7, "pierre_1")
        rect(img, x, 7 - h, x + l - 2, 7 - h, "pierre_2")
    contour(img, 0, 0, 32, 8)
    sauver(img, "props/eboulis.png")

    # argile des berges : mottes lisses et humides
    img = nouvelle(16, 8)
    for (x0, x1, y0, c) in ((1, 6, 4, "terre_3"), (5, 11, 3, "terre_4"), (10, 14, 5, "terre_3")):
        rect(img, x0, y0, x1, 7, c)
        rect(img, x0, 7, x1, 7, "terre_2")
    for (x, y) in ((3, 4), (7, 3), (8, 3), (12, 5)):
        px(img, x, y, "eau_2")                 # reflets mouillés
    px(img, 9, 5, "terre_2"); px(img, 4, 6, "terre_2")
    contour(img, 0, 0, 16, 8)
    sauver(img, "sprites/argile_berge.png")

    # tessons de poterie (trace de la maîtrise) et un pot cuit au sol
    img = nouvelle(16, 8)
    for (pts, c) in ((((1, 6), (2, 6), (3, 6), (2, 5)), "terre_3"), (((6, 7), (7, 7), (7, 6), (8, 6), (9, 7)), "terre_2"),
                     (((11, 6), (12, 6), (12, 5), (13, 5), (13, 6), (14, 6)), "terre_3")):
        for (x, y) in pts:
            px(img, x, y, c)
    px(img, 2, 5, "terre_4"); px(img, 12, 5, "terre_4")
    rect(img, 4, 2, 6, 5, "terre_2"); px(img, 4, 1, "terre_3"); px(img, 6, 1, "terre_3"); px(img, 5, 3, "terre_4")
    contour(img, 0, 0, 16, 8)
    sauver(img, "props/tessons.png")

    # pictogramme de la branche « Mines » : un pic
    img = nouvelle(12, 12)
    for k in range(8):
        px(img, 2 + k, 10 - k, "ciel_4")      # manche
    for (x, y) in ((3, 2), (4, 2), (5, 2), (6, 3), (7, 4), (8, 4), (9, 5), (9, 6), (2, 1), (10, 7)):
        px(img, x, y, "ciel_4")               # fer du pic, courbe
    sauver(img, "ui/branche_mines.png")


if __name__ == "__main__":
    blocs()
    feuille_flanc()
    petits()
    print("Assets du minage générés.")
