#!/usr/bin/env python3
"""Icône de l'application (lanceur Android, fenêtre PC) : le feu de la tribu sous un ciel de
crépuscule, collines au loin. Palette de la préhistoire ; l'orange vif n'est que dans le feu,
repris tel quel du sprite du jeu (assets/sprites/feu_tribu.png, deuxième image).

Android découpe l'icône « adaptative » en rond, carré ou goutte selon le téléphone : on dessine
donc un fond (ciel, collines, sol) et un premier plan (le feu) séparés, sur une grille de 144 px
agrandie x3 (432 px, taille demandée par Godot) ; le feu tient dans la zone sûre centrale (96 px).
L'icône classique (192 px) est cette zone centrale agrandie x2.

Sorties : assets/ui/icone_app.png (192), assets/ui/icone_app_fond.png et
assets/ui/icone_app_avant.png (432), utilisées par project.godot et export_presets.cfg.

Usage : python3 outils/assets_icone.py   (depuis la racine du projet)
"""
import json
import os
import random

from PIL import Image, ImageDraw

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_pal = json.load(open(os.path.join(RACINE, "data/palettes/prehistoire.json")))["couleurs"]
P = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in _pal.items()}
G = 144          # grille logique de l'icône adaptative
SURE = 96        # zone sûre centrale (2/3), seule partie toujours visible


def fond():
    img = Image.new("RGBA", (G, G), P["nuit_1"])
    d = ImageDraw.Draw(img)
    # ciel du crépuscule en bandes franches (pas de trame), du plus sombre au plus clair
    bandes = [("nuit_1", 0), ("nuit_2", 30), ("ciel_1", 58), ("lointain_1", 78), ("ciel_2", 88)]
    for i, (nom, y) in enumerate(bandes):
        y1 = bandes[i + 1][1] if i + 1 < len(bandes) else G
        d.rectangle([0, y, G, y1], fill=P[nom])
    rng = random.Random(1144)   # graine fixe : l'icône est toujours la même
    for _ in range(26):
        x, y = rng.randrange(4, G - 4), rng.randrange(4, 54)
        d.point((x, y), fill=P["ciel_4"] if rng.random() < 0.4 else P["neige_ombre"])
    # lune en croissant, en haut à droite (hors du feu)
    d.ellipse([100, 16, 116, 32], fill=P["ciel_4"])
    d.ellipse([104, 13, 120, 29], fill=P["nuit_1"])
    # collines lointaines puis proches
    for couleur, base, amp, pas, dec in (("lointain_3", 92, 10, 37, 0), ("aiguille_1", 102, 8, 23, 11)):
        pts = [(0, G)]
        for x in range(0, G + 1, 2):
            h = amp * (0.55 + 0.45 * ((x * 7 + dec * 13) % pas) / pas)
            bosse = amp * 0.6 * abs(((x + dec) % (pas * 2)) - pas) / pas
            pts.append((x, base - h + bosse))
        pts.append((G, G))
        d.polygon(pts, fill=P[couleur])
    # sol de terre battue, éclairé autour du foyer
    d.rectangle([0, 112, G, G], fill=P["terre_1"])
    d.ellipse([20, 106, 124, 136], fill=P["terre_2"])
    d.ellipse([40, 112, 104, 130], fill=P["terre_3"])
    return img


def avant():
    feu = Image.open(os.path.join(RACINE, "assets/sprites/feu_tribu.png")).convert("RGBA")
    feu = feu.crop((96, 0, 192, 64))
    img = Image.new("RGBA", (G, G), (0, 0, 0, 0))
    img.alpha_composite(feu, ((G - 96) // 2, 122 - 64))
    return img


def main():
    f, a = fond(), avant()
    ui = os.path.join(RACINE, "assets/ui")
    f.resize((G * 3, G * 3), Image.NEAREST).save(os.path.join(ui, "icone_app_fond.png"))
    a.resize((G * 3, G * 3), Image.NEAREST).save(os.path.join(ui, "icone_app_avant.png"))
    tout = f.copy()
    tout.alpha_composite(a)
    m = (G - SURE) // 2
    tout.crop((m, 36, m + SURE, 36 + SURE)).resize((192, 192), Image.NEAREST) \
        .save(os.path.join(ui, "icone_app.png"))
    print("icônes écrites dans assets/ui/")


if __name__ == "__main__":
    main()
