#!/usr/bin/env python3
"""Fonds clairs des bâtiments et des meubles dans leurs fenêtres (Axel, 24/12 : « un fond clair, façon
parchemin, derrière chaque bâtiment, et un petit signe à la place du dessin pâli »).

Une vignette par habillage (72x46 unités, 144x92 pixels fins, posée telle quelle, jamais répétée) : peau
raclée cousue (préhistoire), lin ourlé de bronze, lin et fer, marbre, parchemin enluminé. Quel âge utilise
laquelle : data/technologies/branches.json, « fenetre_vignette ». Écrit aussi ui/empeche.png, le signe
« pas encore possible ».
Usage : python3 outils/assets_vignettes.py   (depuis la racine du projet)
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from art_fin import Toile  # noqa: E402
import assets_bronze as AB  # noqa: E402

L, H = 144, 92
PAL = dict(P)
PAL.update({k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
            for k, v in json.load(open(AB.PAL_ANTIQ))["couleurs"].items()})


def _bord(x, graine, ampleur):
    """Bord ondulé d'une peau : quelques pixels de creux, sans répétition visible."""
    return ampleur * (0.5 + 0.28 * math.sin(x / 9.0 + graine) + 0.22 * math.sin(x / 4.1 + graine * 2.3))


def vignette(fond, grain, ourlet, bord, point, ampleur=0.0, matiere="peau", graine=1):
    t = Toile(PAL, L, H)
    rng = random.Random(graine)
    dedans = {}
    for y in range(H):
        for x in range(L):
            d = min(x - _bord(y, 1, ampleur), L - 1 - x - _bord(y, 2, ampleur),
                    y - _bord(x, 3, ampleur), H - 1 - y - _bord(x, 4, ampleur))
            cx, cy = min(x, L - 1 - x), min(y, H - 1 - y)
            if cx + cy < 4:                       # coins rabattus
                d = -1
            if d >= 0:
                dedans[x, y] = d
    for (x, y), d in dedans.items():
        t.px(x, y, bord if d < 1.5 else ourlet if d < 4 else fond)
    pose = [p for p, d in dedans.items() if d >= 9]
    if matiere == "peau":                        # grain clairsemé, et le bord un peu plus mat
        for (x, y), d in dedans.items():
            if 4 <= d < 7 and (x * 3 + y * 5) % 4 == 0:
                t.px(x, y, grain)
        for (x, y) in rng.sample(pose, 90):
            t.px(x, y, grain)
            if rng.random() < 0.5:
                t.px(x + 1, y, grain)
    elif matiere == "toile":                      # trame du lin : fils espacés, en pointillé
        for (x, y) in pose:
            if (y % 6 == 0 and (x + y) % 4 == 0) or (x % 6 == 3 and (x + y) % 8 == 0):
                t.px(x, y, grain)
    elif matiere == "marbre":                     # quelques veines
        for k in range(5):
            x, y = rng.randrange(10, L - 40), rng.randrange(8, H - 8)
            for _ in range(rng.randrange(20, 46)):
                if dedans.get((x, y), 0) >= 6:
                    t.px(x, y, grain)
                x += 1
                y += rng.choice((-1, 0, 0, 0, 1))
    if point:                                     # couture ou filet
        for (x, y), d in dedans.items():
            if 5.5 <= d < 6.5 and (x + y) % 6 < 3:
                t.px(x, y, point)
    t.img.info["fine"] = True
    return t.img


VIGNETTES = {
    "ui/vignette_peau.png": dict(fond="ciel_4", grain="sable_3", ourlet="sable_3", bord="terre_3", point="terre_4", ampleur=4.0),
    "ui/antiquite/vignette_lin.png": dict(fond="lin_4", grain="lin_3", ourlet="bronze_4", bord="bronze_2", point="guede_3", matiere="toile"),
    "ui/fer/vignette_fer.png": dict(fond="lin_4", grain="lin_3", ourlet="gris_4", bord="gris_1", point="garance_2", matiere="toile"),
    "ui/classique/vignette_classique.png": dict(fond="ciel_4", grain="gris_5", ourlet="gris_5", bord="gris_2", point="terre_3", matiere="marbre"),
    "ui/medieval/vignette_parchemin.png": dict(fond="lin_4", grain="lin_3", ourlet="lin_3", bord="bronze_1", point="garance_2", ampleur=2.5),
    "ui/industriel/vignette_papier.png": dict(fond="lin_4", grain="lin_3", ourlet="bronze_4", bord="bronze_1", point="guede_3"),
}


def empeche():
    """« Pas encore possible » : un galet d'ocre rouge marqué d'un trait et d'un point d'os."""
    t = Toile(P, 24, 24)
    t.ellipse(11.5, 11.5, 11, 11, "ciel_4")
    t.ellipse(11.5, 11.5, 9.5, 9.5, "ocre_rouge_1")
    t.ellipse(11, 11, 8.5, 8.5, "ocre_rouge_2")
    t.rect(10, 5, 13, 13, "ciel_4")
    t.rect(10, 16, 13, 18, "ciel_4")
    t.img.info["fine"] = True
    return t.img


def main():
    for rel, conf in VIGNETTES.items():
        img = vignette(**conf)
        if rel.count("/") == 1:
            sauver(img, rel)
        else:
            AB.ecrire(img, rel)
    sauver(empeche(), "ui/empeche.png")
    # les couleurs du métal et du lin ne sont permises qu'aux images que la palette de l'Antiquité liste
    pal = json.load(open(AB.PAL_ANTIQ))
    pal["assets"] = sorted(set(pal["assets"]) | {r for r in VIGNETTES if r.count("/") > 1})
    open(AB.PAL_ANTIQ, "w").write(json.dumps(pal, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
