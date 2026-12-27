#!/usr/bin/env python3
"""Ce qui distingue les anciens (Axel, 26/12) : les rangs que les soldats gagnent au feu (data/armee.json « rangs »).

- sprites/coiffes/panache_<n>.png : ce que porte un ancien par-dessus son casque ou dans ses cheveux, une case par vue
  (profil, face, dos), posé image par image d'après sa tête (scripts/coiffe.gd) : une plume, un cimier de crin, un grand
  panache ;
- ui/armee/rang_<n>.png et _petit : la phalère de bronze du même rang, à un, deux ou trois chevrons.

Le blanc du crin : le garance est déjà la couleur du casque de fer et de nos soldats. Usage : python3 outils/assets_veterans.py
"""
import json
import os

from PIL import Image

from assets_armes import PORTE, Porte
from assets_vetements import PRISE, VUES
from icones_fines import PALETTES, RACINE, Icone, fibres, martele

ASSETS = os.path.join(RACINE, "assets")


def plume(t, vue):
    x, y = PRISE
    m = x - 5 if vue == "" else x + (6 if vue == "_face" else -6)
    s = -1 if vue in ("", "_dos") else 1
    t.poser(t.poly([(m, y + 3), (m + s * 1.2, y - 6), (m + s * 4.4, y - 12.4), (m + s * 5.6, y - 7), (m + s * 3, y + 1)]), "neige", 2, 0.06, trait=.9)
    t.aplat(t.tige((m + s * 0.6, y + 2), (m + s * 3.8, y - 10), r=0.45), "gris_3")


def cimier(t, vue):
    x, y = PRISE
    if vue == "":
        m = x - 0.5
        t.poser(t.poly([(m + 8, y - 2.6), (m + 7, y - 9), (m - 2, y - 11.6), (m - 11, y - 7.6), (m - 15.6, y + 3), (m - 14, y + 9), (m - 10.4, y + 1), (m - 5.6, y - 3.4), (m, y - 4.6)]), "neige", 3.4, 0.06, matiere=fibres(70, 1.6))
        t.poser(t.tige((m + 7, y - 2.6), (m, y - 4.4), (m - 6, y - 3), (m - 10.6, y + 1), r=1.0), "bronze", 1, 0.1, trait=0.5)
    else:
        t.poser(t.poly([(x - 3, y + 1), (x - 3.8, y - 7), (x, y - 11.6), (x + 3.8, y - 7), (x + 3, y + 1)]), "neige", 3, 0.06, matiere=fibres(90, 1.6))
        t.poser(t.rect(x - 3.2, y - 1.4, x + 3.2, y + 1), "bronze", 1, 0.1, trait=0.5)


def panache(t, vue):
    """Un large éventail doré à pointes blanches : on le voit de l'autre bout du champ."""
    x, y = PRISE
    if vue == "":
        m = x - 0.5
        t.poser(t.poly([(m + 10, y - 3), (m + 10.6, y - 10), (m, y - 14), (m - 12, y - 10.4), (m - 18.6, y + 1), (m - 18, y + 12), (m - 12, y + 3), (m - 6, y - 3), (m + 1, y - 4.6)]), "neige", 3.6, 0.05, matiere=fibres(70, 1.6))
        t.poser(t.poly([(m + 8.6, y - 2.8), (m + 8, y - 7), (m, y - 9.4), (m - 9.4, y - 6.6), (m - 13.6, y + 2), (m - 10.6, y + 1.4), (m - 6, y - 3), (m, y - 4.4)]), "bronze", 2.4, 0.06, trait=0.6)
    else:
        t.poser(t.poly([(x - 5, y + 1), (x - 13.4, y - 6), (x - 9.6, y - 11.4), (x, y - 14), (x + 9.6, y - 11.4), (x + 13.4, y - 6), (x + 5, y + 1)]), "neige", 3.6, 0.05, matiere=fibres(90, 1.6))
        t.poser(t.poly([(x - 4, y + 1.4), (x - 9, y - 4.6), (x - 5.6, y - 8), (x, y - 9.4), (x + 5.6, y - 8), (x + 9, y - 4.6), (x + 4, y + 1.4)]), "bronze", 2.4, 0.06, trait=0.6)


PANACHES = [plume, cimier, panache]


def porte(dessin):
    o = Image.new("RGBA", (PORTE[0] * 3, PORTE[1]))
    for i, v in enumerate(VUES):
        t = Porte()
        dessin(t, v)
        o.paste(t.fini(), (i * PORTE[0], 0))
    return o


def phalere(t, n):
    t.poser(t.disque(24, 24, 21), "bronze", 6, 0.02, matiere=martele)
    t.poser(t.disque(24, 24, 16), "garance", 3, -0.1, creux=True, trait=0.8)
    for i in range(n):
        y = 24 + (i - (n - 1) / 2.0) * 8.6
        t.poser(t.poly([(13, y - 3.4), (24, y + 3.6), (35, y - 3.4), (35, y + 1), (24, y + 8), (13, y + 1)]), "neige" if n < 3 else "grain", 1.8, 0.14, trait=0.7)


def images():
    for i, dessin in enumerate(PANACHES):
        yield "sprites/coiffes/panache_%d.png" % (i + 1), porte(dessin)
        for nom, cote in (("", 48), ("_petit", 32)):
            t = Icone(cote)
            phalere(t, i + 1)
            yield "ui/armee/rang_%d%s.png" % (i + 1, nom), t.rendre()


def main():
    faits = []
    for rel, im in images():
        im.save(os.path.join(ASSETS, rel))
        faits.append(rel)
    chemin = os.path.join(PALETTES, "antiquite.json")
    with open(chemin, encoding="utf-8") as f:
        d = json.load(f)
    d["assets"] = sorted(set(d["assets"]) | set(faits))
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    chemin = os.path.join(RACINE, "data", "coiffes.json")
    with open(chemin, encoding="utf-8") as f:
        texte = f.read()
    for i in range(len(PANACHES)):
        if '"panache_%d"' % (i + 1) not in texte:
            texte = texte.replace('"casque_fer":', '"panache_%d": "sprites/coiffes/panache_%d.png", "casque_fer":' % (i + 1, i + 1), 1)
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(texte)
    print(len(faits), "images")


if __name__ == "__main__":
    main()
