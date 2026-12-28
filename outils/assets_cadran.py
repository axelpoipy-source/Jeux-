#!/usr/bin/env python3
"""Cadran des saisons (demande d'Axel du 22/12 : les saisons « soient une montre avec une aiguille »).

Un disque de 24x24 unités (48x48 pixels fins) coupé en quatre quartiers, un par saison, dans le sens
des aiguilles d'une montre depuis le haut : printemps, été, automne, hiver. Chaque image contient
deux disques côte à côte : à gauche les quartiers éteints, à droite les mêmes éclairés (le jeu
n'éclaire que celui de la saison en cours). Le cercle change de matière à chaque âge : os gravé,
bronze riveté, fer forgé, marbre, chêne ferré. L'aiguille, l'astre du jour et la lune sont tracés par
le jeu (scripts/cadran_saisons.gd) ; aucun orange vif, réservé au feu.

Le cercle est la journée : l'astre en fait le tour, l'aube à gauche, midi en haut. La part de la nuit
(data/ambiance/prehistoire.json, « nuit_a_partir_de » et « nuit_jusqua ») y est peinte en bleu profond,
le jour garde la matière de l'âge (demande d'Axel, 23/12).

Le calendrier (scripts/calendrier.gd, demande d'Axel du 23/12) est une plaque de la même matière, avec
le jour, le mois et l'année, en deux tailles (PC et doigt) lues dans
data/saisons.json. À la préhistoire : une dalle de pierre brute serrée de cuir, des signes peints en brun (Axel, 23/12 :
« plus Cro-Magnon ») ; ensuite les mêmes signes gravés sur la plaque de l'âge.

Usage : python3 outils/assets_cadran.py   (depuis la racine du projet)
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image  # noqa: E402
from generer_assets import ASSETS  # noqa: E402

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAL_ANTIQ = os.path.join(RACINE, "data", "palettes", "antiquite.json")
COULEURS = {}
for _f in ("prehistoire", "antiquite"):
    COULEURS.update(json.load(open(os.path.join(RACINE, "data", "palettes", _f + ".json")))["couleurs"])

N = 48
C = (N - 1) / 2.0
R_BORD, R_CERCLE, R_CREUX, R_FOND = 23.6, 22.6, 17.6, 16.6

AMBIANCE = json.load(open(os.path.join(RACINE, "data", "ambiance", "prehistoire.json")))
NUIT = (AMBIANCE["nuit_a_partir_de"], AMBIANCE["nuit_jusqua"])
CALENDRIER = json.load(open(os.path.join(RACINE, "data", "saisons.json")))["calendrier"]

# saison -> (fond éteint, son ombre, fond éclairé, son ombre)
FONDS = {
    "printemps": ("vegetation_2", "vegetation_1", "vegetation_3", "vegetation_2"),
    "ete": ("sable_1", "terre_2", "sable_2", "sable_1"),
    "automne": ("roux_2", "roux_1", "roux_4", "roux_3"),
    "hiver": ("lointain_1", "ciel_1", "lointain_2", "lointain_1"),
}
QUARTIERS = ["printemps", "ete", "automne", "hiver"]

# petits dessins 9x9 ; chaque lettre : (éteint, éclairé)
ENCRES = {
    "o": ("brun_2", "brun_2"),
    "f": ("ciel_3", "ciel_4"), "c": ("sable_1", "sable_3"), "v": ("vegetation_3", "vegetation_5"),
    "s": ("sable_3", "ciel_4"),
    "r": ("roux_4", "sable_3"), "n": ("roux_3", "sable_1"),
    "b": ("lointain_2", "ciel_4"),
}
DESSINS = {
    "printemps": ["...ff....",
                  "..ffff...",
                  ".ffccff..",
                  ".ffccff..",
                  "..ffff...",
                  "...ffv.vv",
                  "....vvvv.",
                  "....vv...",
                  "...v....."],
    "ete": ["....s....",
            ".s..s..s.",
            "...sss...",
            "..sssss..",
            "sssssssss",
            "..sssss..",
            "...sss...",
            ".s..s..s.",
            "....s...."],
    "automne": [".....rrr.",
                "..rrrrnr.",
                ".rrrrnrr.",
                ".rrrnrr..",
                "rrrnrrrr.",
                "rrnrrrr..",
                ".nrrrr...",
                "n..rr....",
                "........."],
    "hiver": ["....b....",
              ".b.bbb.b.",
              "..b.b.b..",
              ".b.bbb.b.",
              "bbbb.bbbb",
              ".b.bbb.b.",
              "..b.b.b..",
              ".b.bbb.b.",
              "....b...."],
}

# matière du cercle : du plus sombre au plus clair, bord, teinte des crans, attaches aux quatre coins
AGES = {
    "ui/cadran_saisons.png": (["terre_4", "sable_3", "ciel_4"], "brun_2", "roux_3", "ligature"),
    "ui/antiquite/cadran_saisons.png": (["bronze_2", "bronze_3", "bronze_4"], "bronze_1", "bronze_1", "rivet"),
    "ui/fer/cadran_saisons.png": (["gris_2", "gris_3", "gris_4"], "gris_1", "gris_1", "rivet"),
    "ui/classique/cadran_saisons.png": (["lin_2", "lin_3", "lin_4"], "lin_1", "lin_1", "rivet"),
    "ui/medieval/cadran_saisons.png": (["roux_1", "roux_2", "roux_3"], "brun_1", "bronze_4", "rivet"),
    "ui/industriel/cadran_saisons.png": (["gris_1", "gris_2", "gris_3"], "brun_1", "bronze_4", "rivet"),
}
RIVETS = {"ui/antiquite/cadran_saisons.png": ("bronze_5", "bronze_1"), "ui/fer/cadran_saisons.png": ("gris_5", "gris_1"),
          "ui/classique/cadran_saisons.png": ("bronze_4", "bronze_2"), "ui/medieval/cadran_saisons.png": ("bronze_5", "bronze_2"),
          "ui/industriel/cadran_saisons.png": ("bronze_5", "bronze_2")}


def rgba(nom):
    h = COULEURS[nom]
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def usure(dx, dy):
    """L'anneau d'os est taillé à la main : son bord ondule et porte quelques brèches (0 à 2,6 pixels)."""
    a = math.atan2(dy, dx)
    creux = 0.45 + 0.45 * math.sin(a * 5 + 1.1) * math.cos(a * 3 - 0.4)
    for ou, large in ((-0.55, 0.13), (-2.45, 0.1), (0.62, 0.09)):
        creux += 2.0 * max(0.0, 1 - abs(a - ou) / large)
    return creux


def disque(chemin, eclaire):
    matiere, bord, crans, attache = AGES[chemin]
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    k = 2 if eclaire else 0
    for y in range(N):
        for x in range(N):
            dx, dy = x - C, y - C
            r = math.hypot(dx, dy)
            if r > R_BORD:
                continue
            if attache == "ligature" and r > R_BORD - 1.0 - usure(dx, dy):
                if r > R_BORD - usure(dx, dy):
                    continue
                px[x, y] = rgba(bord)
                continue
            if r > R_CERCLE or R_FOND < r <= R_CREUX:
                nom = bord
            elif r > R_CREUX:
                # lumière d'en haut à gauche ; l'arête intérieure du cercle est inversée (bourrelet)
                jour = -(dx + dy) / (r * math.sqrt(2)) * (1 if r > 20.0 else -0.6)
                nom = matiere[2] if jour > 0.35 else (matiere[0] if jour < -0.35 else matiere[1])
            else:
                q = QUARTIERS[(0 if dx > 0 else 3) if dy < 0 else (1 if dx > 0 else 2)]
                # l'ombre du cercle tombe sur le haut et la gauche du creux
                ombre = r > R_FOND - 2.2 and dx + dy < 0
                nom = FONDS[q][k + (1 if ombre else 0)]
                if min(abs(dx), abs(dy)) < 1:
                    nom = bord           # rainure entre deux saisons
            px[x, y] = rgba(nom)
    # trois mois par saison : un cran gravé au bout de chacun
    for m in range(12):
        a = m * math.pi / 6
        if m % 3 == 0:
            continue
        for r in (19.5, 20.5):
            px[round(C + math.sin(a) * r), round(C - math.cos(a) * r)] = rgba(crans)
    # attaches, aux limites des saisons : liens de cuir sur l'os, ou têtes de rivet
    for sx, sy in ((0, -1), (1, 0), (0, 1), (-1, 0)):
        for t in range(-2, 2):
            for p in range(18, 24):
                x = (24 + t) if sx == 0 else (23 + p if sx > 0 else 24 - p)
                y = (24 + t) if sy == 0 else (23 + p if sy > 0 else 24 - p)
                if not (0 <= x < N and 0 <= y < N):
                    continue
                if attache == "ligature":
                    px[x, y] = rgba(("roux_1", "roux_4", "roux_2", "roux_4")[t + 2])
                elif 19 <= p <= 22:
                    clair, sombre = RIVETS[chemin]
                    # tête ronde de 4 pixels, éclairée d'en haut à gauche
                    ex, ey = x - (24 + sx * 21) + 0.5, y - (24 + sy * 21) + 0.5
                    if abs(ex) + abs(ey) < 3:
                        px[x, y] = rgba(clair if ex + ey < 1 else sombre)
    # la nuit, par-dessus crans et attaches : un arc de bleu profond, semé de quelques étoiles
    for y in range(N):
        for x in range(N):
            dx, dy = x - C, y - C
            r = math.hypot(dx, dy)
            h = (math.atan2(dx, -dy) / (2 * math.pi) + 0.25) % 1.0
            if R_CREUX < r <= R_CERCLE and NUIT[0] <= h < NUIT[1]:
                nom = "nuit_bleue_3" if r > 21.6 else ("nuit_bleue_1" if r < 18.8 else "nuit_bleue_2")
                px[x, y] = rgba(nom)
    for part, r in ((0.12, 20.6), (0.34, 19.4), (0.52, 20.8), (0.72, 19.6), (0.9, 20.6)):
        a = (NUIT[0] + part * (NUIT[1] - NUIT[0]) - 0.25) * 2 * math.pi
        px[round(C + math.sin(a) * r), round(C - math.cos(a) * r)] = rgba("ciel_4")
    for i, q in enumerate(QUARTIERS):
        ox = 27 if i in (0, 1) else 12
        oy = 12 if i in (0, 3) else 27
        dessin = DESSINS[q]
        for j, l in enumerate(dessin):
            for h, c in enumerate(l):
                if c == ".":
                    continue
                px[ox + h, oy + j] = rgba(ENCRES[c][1 if eclaire else 0])
    return img


# ------------------------------------------------------------------ calendrier
# Signes du calendrier, tracés à la main (Axel, 23/12 : « faut que ça fasse plus Cro-Magnon ») : des
# traits droits et cassés, comme au doigt trempé dans la terre brune ou au burin. Chaque signe : largeur, puis
# ses traits, points [x, y] sur une hauteur de 6.
SIGNES = {
    "0": (3.6, [[(1.8, 0), (0.1, 2), (0.3, 4.6), (1.9, 6), (3.5, 4), (3.3, 1.4), (1.8, 0)]]),
    "1": (1.8, [[(0, 1.5), (1.5, 0), (1.4, 6)]]),
    "2": (3.4, [[(0, 1.2), (1.6, 0), (3.2, 1.4), (0.1, 6), (3.4, 5.8)]]),
    "3": (3.3, [[(0, 0.2), (3.1, 0.3), (1.4, 2.6), (3.3, 4.2), (1.8, 6), (0, 5.4)]]),
    "4": (3.6, [[(2.2, 0), (0, 4), (3.6, 3.9)], [(2.7, 2.2), (2.6, 6)]]),
    "5": (3.3, [[(3.2, 0.1), (0.3, 0), (0.2, 2.6), (2.6, 2.6), (3.2, 4.4), (1.8, 6), (0, 5.6)]]),
    "6": (3.3, [[(2.6, 0), (0.3, 3), (0.4, 5.4), (2, 6), (3.3, 4.4), (2, 3), (0.4, 3.8)]]),
    "7": (3.3, [[(0, 0.2), (3.3, 0), (1.2, 6)]]),
    "8": (3.4, [[(1.8, 2.8), (0.2, 1.4), (1.7, 0), (3.1, 1.3), (0.1, 4.6), (1.7, 6), (3.4, 4.6), (1.8, 2.8)]]),
    "9": (3.3, [[(3, 2.2), (1.4, 3), (0, 1.6), (1.4, 0), (3, 0.6), (3, 3), (0.9, 6)]]),
    "A": (3.8, [[(0, 6), (1.8, 0), (3.8, 6)], [(0.6, 4.1), (3.2, 3.9)]]),
    "C": (3.0, [[(3, 0.4), (1.4, 0), (0, 3), (1.3, 6), (3, 5.5)]]),
    "D": (3.4, [[(0.2, 0), (0.1, 6), (3.3, 3.6), (2.6, 1.2), (0.2, 0)]]),
    "E": (2.8, [[(2.8, 0), (0.1, 0.1), (0.2, 6), (2.8, 5.9)], [(0.1, 3), (2.2, 2.9)]]),
    "F": (2.8, [[(2.8, 0), (0.1, 0.1), (0.2, 6)], [(0.1, 3), (2.3, 2.9)]]),
    "I": (0.4, [[(0.3, 0), (0.1, 6)]]),
    "J": (2.4, [[(2.3, 0), (2.2, 4.8), (1.1, 6), (0, 5)]]),
    "L": (2.6, [[(0.2, 0), (0.1, 6), (2.6, 5.8)]]),
    "M": (4.6, [[(0, 6), (0.5, 0), (2.3, 3.6), (4.1, 0), (4.6, 6)]]),
    "N": (3.5, [[(0, 6), (0.2, 0), (3.3, 6), (3.5, 0)]]),
    "O": (3.8, [[(2, 0), (0, 2.8), (1.7, 6), (3.8, 3.2), (2, 0)]]),
    "P": (3.0, [[(0.1, 6), (0.2, 0), (3, 1.6), (0.2, 3.5)]]),
    "R": (3.2, [[(0.1, 6), (0.2, 0), (3, 1.5), (0.3, 3.2), (3.2, 6)]]),
    "S": (3.0, [[(3, 0.6), (1.5, 0), (0.1, 1.6), (3, 4.2), (1.6, 6), (0, 5.3)]]),
    "T": (3.4, [[(0, 0.2), (3.4, 0)], [(1.7, 0.1), (1.6, 6)]]),
    "U": (3.3, [[(0, 0), (0.2, 4.6), (1.6, 6), (3.1, 4.6), (3.3, 0)]]),
    "V": (3.6, [[(0, 0), (1.7, 6), (3.6, 0)]]),
    # lettres des autres langues (« FEB », « AUG », « MAY », « OKT », « DEZ »)
    "B": (3.3, [[(0.2, 0), (0.1, 6), (2.5, 5.9), (3.3, 4.4), (2.2, 2.9), (0.2, 3)], [(0.2, 0), (2.3, 0.1), (2.9, 1.5), (2.2, 2.9)]]),
    "G": (3.4, [[(3.2, 0.6), (1.5, 0), (0, 3), (1.4, 6), (3.3, 5.2), (3.4, 3.3), (1.9, 3.4)]]),
    "H": (3.4, [[(0.2, 0), (0, 6)], [(3.3, 0), (3.4, 6)], [(0.1, 3.1), (3.3, 2.9)]]),
    "K": (3.2, [[(0.2, 0), (0, 6)], [(3.1, 0), (0.2, 3.4), (3.2, 6)]]),
    "Y": (3.4, [[(0, 0), (1.7, 2.9), (3.4, 0)], [(1.7, 2.9), (1.6, 6)]]),
    "Z": (3.3, [[(0, 0.2), (3.2, 0), (0, 6), (3.3, 5.8)]]),
}
ACCENTS = {"É": ("E", [[(1.0, -1.4), (2.0, -2.2)]]), "Û": ("U", [[(0.8, -1.3), (1.7, -2.2), (2.6, -1.3)]]),
           "Ä": ("A", [[(0.7, -1.7), (0.8, -1.5)], [(2.9, -1.7), (3.0, -1.5)]])}
# teintes des signes : le trait, ses manques
ENCRE_SIGNES = {
    "ui/cadran_saisons.png": ("roux_2", "roux_3"),
    "ui/antiquite/cadran_saisons.png": ("bronze_1", "bronze_1"),
    "ui/fer/cadran_saisons.png": ("gris_1", "gris_1"),
    "ui/classique/cadran_saisons.png": ("brun_2", "brun_2"),
    "ui/medieval/cadran_saisons.png": ("brun_1", "brun_1"),
    "ui/industriel/cadran_saisons.png": ("brun_1", "brun_1"),
}


def hasard(*cle):
    """Un nombre de 0 à 1, toujours le même pour la même clé."""
    v = 2166136261
    for c in cle:
        v = ((v ^ (int(c) & 0xffff)) * 16777619) & 0xffffffff
        v ^= v >> 13
    return ((v * 2654435761) & 0xffffffff) / 4294967296.0


def signe(c, forme):
    """Les pixels d'un signe, dans sa case : {(x, y): vrai si le pigment y manque un peu}."""
    ech = forme["signes"]["hauteur"] / 6.0
    ep = forme["signes"]["trait"] / 2.0
    haut = forme["signes"]["accent"]
    base, plus = ACCENTS.get(c, (c, []))
    traits = SIGNES[base][1] + plus
    sortie = {}
    for y in range(forme["signes"]["case"][1]):
        for x in range(forme["signes"]["case"][0]):
            for t in traits:
                for (ax, ay), (bx, by) in zip(t, t[1:]):
                    ax_, ay_, bx_, by_ = ax * ech + ep, ay * ech + haut + ep, bx * ech + ep, by * ech + haut + ep
                    vx, vy = bx_ - ax_, by_ - ay_
                    k = max(0, min(1, ((x + 0.5 - ax_) * vx + (y + 0.5 - ay_) * vy) / (vx * vx + vy * vy)))
                    d = math.hypot(x + 0.5 - ax_ - k * vx, y + 0.5 - ay_ - k * vy)
                    if d < ep + 0.12:
                        sortie[(x, y)] = hasard(x, y, ord(c)) < 0.16
    return sortie


def signes(chemin, forme):
    l, h = forme["signes"]["case"]
    alphabet = CALENDRIER["alphabet"]
    img = Image.new("RGBA", (l * len(alphabet), h), (0, 0, 0, 0))
    encre, creux = ENCRE_SIGNES[chemin]
    for i, c in enumerate(alphabet):
        for (x, y), manque in signe(c, forme).items():
            img.putpixel((i * l + x, y), rgba(creux if manque else encre))
    return img


# à droite de l'année : un aurochs peint en brun sur la pierre, puis une rosace sur les plaques taillées
AUROCHS = ["#...#...........",
           ".#.##...........",
           "..###..####.....",
           ".#############..",
           "###############.",
           "##############.#",
           ".#.###########.#",
           "....##########..",
           "....#.#...#.#...",
           "....#.#...#.#...",
           "...#..#..#..#..."]
ROSACE = ["....#....",
          ".#..#..#.",
          "..#.#.#..",
          "....o....",
          "###o#o###",
          "....o....",
          "..#.#.#..",
          ".#..#..#.",
          "....#...."]


def motif(px, forme, dessin, encre, creux):
    """Un petit dessin centré sur le point « motif » de la plaque, au pixel fin."""
    cx, cy = (v * 2 for v in forme["motif"])
    ech = 1
    l, h = int(len(dessin[0]) * ech), int(len(dessin) * ech)
    for y in range(h):
        for x in range(l):
            c = dessin[int(y / ech)][int(x / ech)]
            if c != ".":
                px[int(cx - l / 2) + x, int(cy - h / 2) + y] = rgba(creux if c == "o" or hasard(x, y, 77) < 0.12 else encre)


def plaque_pierre(forme):
    """Préhistoire : une dalle de calcaire brut, taillée à grands éclats, serrée par deux lanières de
    cuir ; les signes sont peints à même la pierre, comme sur la paroi d'une grotte."""
    l, h = (int(v * 2) for v in forme["taille"])
    img = Image.new("RGBA", (l, h), (0, 0, 0, 0))
    px = img.load()
    k = h / 48.0
    # contour à facettes : des coups de percuteur, pas une ligne droite ni un angle droit
    contour = [(0.05, 0.13), (0.13, 0.05), (0.3, 0.07), (0.42, 0.01), (0.63, 0.04), (0.8, 0.0), (0.93, 0.07),
               (0.985, 0.24), (0.96, 0.42), (1.0, 0.6), (0.975, 0.83), (0.89, 0.96), (0.7, 0.93), (0.55, 1.0),
               (0.34, 0.95), (0.18, 0.99), (0.05, 0.9), (0.02, 0.68), (0.045, 0.5), (0.0, 0.33)]
    pts = [(a * (l - 1), b * (h - 1)) for a, b in contour]

    def bord_proche(x, y):
        """Distance signée au contour (positive dedans) et direction du côté le plus proche."""
        mieux, normale, dedans = 1e9, (0, 0), False
        for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
            vx, vy = bx - ax, by - ay
            t = max(0, min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy)))
            d = math.hypot(x - ax - t * vx, y - ay - t * vy)
            if d < mieux:
                n = math.hypot(vx, vy)
                mieux, normale = d, (vy / n, -vx / n)      # vers l'extérieur (contour dans le sens horaire)
            if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
                dedans = not dedans
        return (mieux if dedans else -mieux), normale

    def bruit(x, y, pas, cle):
        x, y = x / pas, y / pas
        i, j = int(x), int(y)
        u, v = x - i, y - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a = hasard(i, j, cle) * (1 - u) + hasard(i + 1, j, cle) * u
        b = hasard(i, j + 1, cle) * (1 - u) + hasard(i + 1, j + 1, cle) * u
        return a * (1 - v) + b * v

    for y in range(h):
        for x in range(l):
            d, (nx, ny) = bord_proche(x, y)
            if d < -0.6:
                continue
            jour = -(nx + ny * 1.3)                        # lumière d'en haut à gauche
            biseau = (3.2 + 2.2 * bruit(x, y, 6 * k, 21)) * k   # éclats plus ou moins profonds
            if d < 0.7:
                nom = "roche_ombre" if jour > 0.4 else "gris_1"
            elif d < biseau:
                nom = "ciel_4" if jour > 0.9 else ("gris_5" if jour > 0.2 else ("pierre_1" if jour > -0.7 else "roche_ombre"))
            elif d < biseau + 1 and jour < 0.2:
                nom = "ciel_4"                             # l'arête accroche la lumière
            else:
                g = bruit(x, y, 9 * k, 4) * 0.7 + bruit(x, y, 3 * k, 8) * 0.3
                nom = "ciel_4" if g > 0.62 else ("pierre_2" if g < 0.27 else "gris_5")
                if hasard(x, y, 11) < 0.012:
                    nom = "pierre_1"
            px[x, y] = rgba(nom)
    # une fente partie du bord, entre le mois et l'année
    fx, fy = l * 0.985, h * 0.45
    for i in range(int(13 * k)):
        if 0 <= int(fx) < l and px[int(fx), int(fy)][3]:
            px[int(fx), int(fy)] = rgba("pierre_1")
        fx -= 1
        fy += (hasard(i, 3) - 0.35) * 0.9
    motif(px, forme, AUROCHS, *ENCRE_SIGNES["ui/cadran_saisons.png"])
    # deux lanières de cuir passées autour de la dalle, nouées devant
    for cx, penche, noeud in ((0.085, 0.05, 0.62), (0.915, -0.06, 0.3)):
        large = int(3 * k)
        for y in range(h):
            x0 = int(round(cx * l + (y - h / 2) * penche - large / 2))
            for t in range(-1, large + 1):
                x = x0 + t
                if not 0 <= x < l or bord_proche(x, y)[0] < -1.6:
                    continue
                if t in (-1, large):
                    nom = "roux_1"
                elif t == 0:
                    nom = "roux_5"
                else:
                    nom = "roux_4" if (y + t) % 4 else "roux_2"      # cuir tressé
                px[x, y] = rgba(nom)
        # le nœud, et ses deux brins
        ny_ = int(noeud * h)
        nx_ = int(round(cx * l + (ny_ - h / 2) * penche))
        r = 3.4 * k
        for y in range(int(-r) - 1, int(r) + 2):
            for x in range(int(-r) - 1, int(r) + 2):
                q = math.hypot(x, y * 1.25)
                if q <= r and 0 <= nx_ + x < l:
                    px[nx_ + x, ny_ + y] = rgba("roux_1" if q > r - 1 else ("roux_5" if x + y < -1 else ("roux_2" if x == y else "roux_4")))
    return img


def calendrier(chemin, forme):
    """La plaque du calendrier, à la matière de l'âge ; les signes y défilent, posés par le jeu."""
    matiere, bord, crans, attache = AGES[chemin]
    if attache == "ligature":
        return plaque_pierre(forme)
    l, h = (int(v * 2) for v in forme["taille"])
    img = Image.new("RGBA", (l, h), (0, 0, 0, 0))
    px = img.load()

    def dedans(x, y, m):
        # rectangle aux coins rabattus, rétréci de m pixels
        x0, y0 = min(x, l - 1 - x) - m, min(y, h - 1 - y) - m
        return x0 >= 0 and y0 >= 0 and x0 + y0 >= 3

    for y in range(h):
        for x in range(l):
            if not dedans(x, y, 0):
                continue
            if not dedans(x, y, 1):
                nom = bord
            elif not dedans(x, y, 2):
                nom = matiere[2] if x + y * l / h < l else matiere[0]
            else:
                nom = matiere[1]
            px[x, y] = rgba(nom)
    for case in ("jour", "mois", "annee"):
        cx, cy, cl, ch = (int(v * 2) for v in forme[case])
        for y in range(cy - 1, cy + ch + 1):
            for x in range(cx - 1, cx + cl + 1):
                if x in (cx - 1, cx + cl) or y in (cy - 1, cy + ch):
                    nom = bord
                else:
                    # un rouleau vu de face : l'arrondi s'assombrit en haut et en bas
                    d = min(y - cy, cy + ch - 1 - y)
                    nom = "terre_4" if d == 0 else ("sable_3" if d == 1 else "ciel_4")
                px[x, y] = rgba(nom)
    motif(px, forme, ROSACE, matiere[2], RIVETS[chemin][0])
    # une tête de rivet à chaque coin
    clair, sombre = RIVETS[chemin]
    for cx in (3, l - 5):
        for cy in (3, h - 5):
            for x, y in ((0, 0), (1, 0), (0, 1), (1, 1)):
                px[cx + x, cy + y] = rgba(clair if x + y < 2 else sombre)
    return img


def faire(chemin):
    """Écrit le cadran d'un âge, ses plaques et ses signes ; rend les images écrites."""
    img = Image.new("RGBA", (N * 2, N), (0, 0, 0, 0))
    img.paste(disque(chemin, False), (0, 0))
    img.paste(disque(chemin, True), (N, 0))
    img.save(os.path.join(ASSETS, chemin))
    ecrits = [chemin]
    for forme in CALENDRIER["formes"].values():
        plaque = os.path.join(os.path.dirname(chemin), os.path.basename(forme["image"]))
        calendrier(chemin, forme).save(os.path.join(ASSETS, plaque))
        jeu = os.path.join(os.path.dirname(chemin), os.path.basename(forme["signes"]["image"]))
        signes(chemin, forme).save(os.path.join(ASSETS, jeu))
        ecrits += [plaque, jeu]
    return ecrits


def main():
    antiq = json.load(open(PAL_ANTIQ))
    for chemin in AGES:
        for e in faire(chemin):
            if e.count("/") > 1 and e not in antiq["assets"]:
                antiq["assets"].append(e)
    antiq["assets"].sort()
    open(PAL_ANTIQ, "w").write(json.dumps(antiq, ensure_ascii=False, indent=2) + "\n")
    print("%d cadrans et leurs calendriers écrits" % len(AGES))


if __name__ == "__main__":
    main()
