#!/usr/bin/env python3
"""Cadran des saisons (demande d'Axel du 22/12 : les saisons « soient une montre avec une aiguille »).

Un disque de 24x24 unités (48x48 pixels fins) coupé en quatre quartiers, un par saison, dans le sens
des aiguilles d'une montre depuis le haut : printemps, été, automne, hiver. Chaque image contient
deux disques côte à côte : à gauche les quartiers éteints, à droite les mêmes éclairés (le jeu
n'éclaire que celui de la saison en cours). Le cercle change de matière à chaque âge : os gravé,
bronze riveté, fer forgé, marbre, chêne ferré. L'aiguille, l'astre du jour et la lune sont tracés par
le jeu (scripts/cadran_saisons.gd) ; aucun orange vif, réservé au feu.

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
    "o": ("brun_2", "brun_1"),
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
}
RIVETS = {"ui/antiquite/cadran_saisons.png": ("bronze_5", "bronze_1"), "ui/fer/cadran_saisons.png": ("gris_5", "gris_1"),
          "ui/classique/cadran_saisons.png": ("bronze_4", "bronze_2"), "ui/medieval/cadran_saisons.png": ("bronze_5", "bronze_2")}


def rgba(nom):
    h = COULEURS[nom]
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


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


def main():
    antiq = json.load(open(PAL_ANTIQ))
    for chemin in AGES:
        img = Image.new("RGBA", (N * 2, N), (0, 0, 0, 0))
        img.paste(disque(chemin, False), (0, 0))
        img.paste(disque(chemin, True), (N, 0))
        img.save(os.path.join(ASSETS, chemin))
        if chemin.count("/") > 1 and chemin not in antiq["assets"]:
            antiq["assets"].append(chemin)
    antiq["assets"].sort()
    open(PAL_ANTIQ, "w").write(json.dumps(antiq, ensure_ascii=False, indent=2) + "\n")
    print("%d cadrans écrits" % len(AGES))


if __name__ == "__main__":
    main()
