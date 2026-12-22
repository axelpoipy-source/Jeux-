#!/usr/bin/env python3
"""Résine des pins (demande d'Axel, 22/12) : la ressource et la marque laissée sur le tronc.

- ressource : icône (outils/icones_ressources.py « resine ») et dessins sur la peau de l'atelier
  (outils/atelier_art.py « resine »), écrits seuls : relancer ces deux scripts en entier effacerait
  les icônes et les pièces PixelLab ;
- marque : chevrons entaillés dans l'écorce, deux rangées (fraîche : bois clair à vif ; prête : la
  résine a perlé et coule), en grand et en fin pour les troncs maigres.

Pixels fins natifs (2 par unité du monde), palette de l'âge, jamais d'orange feu.
Usage : python3 outils/assets_resine.py   (depuis la racine du projet)
"""
import json
import os

from PIL import Image

import atelier_art
import icones_ressources

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(RACINE, "assets")
PAL = json.load(open(os.path.join(RACINE, "data/palettes/prehistoire.json"), encoding="utf-8"))["couleurs"]

# . vide, n bord sombre de l'entaille, o écorce dans l'ombre, b bois à vif, c bois clair,
# r résine sombre, a résine, l résine claire, e éclat de lumière
TEINTES = {"n": "brun_1", "o": "terre_1", "b": "terre_4", "c": "sable_3", "r": "roux_4", "a": "sable_1", "l": "sable_2", "e": "ciel_4"}

GRANDE = ["""
nn........nn
ccn......ncc
bccn....nccb
obccn..nccbo
.obccnnccbo.
nnobccccbonn
ccnobccboncc
bccnobbonccb
obccn..nccbo
.obccnnccbo.
..obccccbo..
...obccbo...
....obbo....
.....ll.....
.....la.....
.....a......
............
............
............
............""", """
nn........nn
ban......nab
obanr..rnabo
.obanrrnabo.
..obaellbo..
nn.oallao.nn
banralllrnab
obanralaanbo
.obaellarbo.
..oallllao..
...ralelr...
....allla...
....rella...
.....lla....
....ralla...
....aella...
....allla...
.....raar...
......ar....
......a.....""" ]

FINE = ["""
nn....nn
ccn..ncc
bccnnccb
obccccbo
.obccbo.
nnobbonn
ccn..ncc
obccccbo
.obccbo.
...lb...
...l....
........""", """
nn....nn
ban..nab
obarrabo
.oaelao.
nn.lla.n
banllanb
obaellbo
.oallao.
..rella.
...lla..
...ael..
....a...""" ]


def marque(rangees):
    lignes = [r.strip("\n").split("\n") for r in rangees]
    w, h = len(lignes[0][0]), len(lignes[0])
    img = Image.new("RGBA", (w, h * len(lignes)))
    for k, rangee in enumerate(lignes):
        assert len(rangee) == h and all(len(l) == w for l in rangee)
        for y, l in enumerate(rangee):
            for x, c in enumerate(l):
                if c != ".":
                    v = PAL[TEINTES[c]]
                    img.putpixel((x, k * h + y), tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return img


def main():
    marque(GRANDE).save(os.path.join(ASSETS, "props/entaille_resine.png"))
    marque(FINE).save(os.path.join(ASSETS, "props/entaille_resine_fine.png"))
    icones_ressources.sauver(icones_ressources.icone(icones_ressources.resine), "ui/ressources/resine.png")
    dos = os.path.join(ASSETS, "props/atelier")
    for v in range(2):
        atelier_art.K = 4
        atelier_art.resine(v + 1).image().save(os.path.join(dos, "resine_%d.png" % v))
    atelier_art.K = 2
    atelier_art.resine(1).image().save(os.path.join(dos, "petit", "resine.png"))


if __name__ == "__main__":
    main()
