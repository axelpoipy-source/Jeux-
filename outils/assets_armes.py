#!/usr/bin/env python3
"""Armes et protections des soldats (Axel, 24/12 : chaque combattant a son équipement, fabriqué pour de bon).

- props/atelier/<id>_0.png et son miroir _1.png : la pièce posée sur la peau, source de ses autres dessins
  (relancer ensuite outils/dessins_objets.py, puis outils/outils_en_main.py pour les armes) ;
- sprites/coiffes/<id>.png : le casque et la cuirasse portés, une case par vue (profil, face, dos), posés sur le
  soldat image par image d'après sa tête (scripts/coiffe.gd) ;
- ui/armee/vide_<place>.png : la silhouette d'une place vide dans la fenêtre de l'armée ;
- ui/armee/armee.png : le signe de cette fenêtre.

Modèles : épées à soie du bronze moyen, lance à douille, casque conique et cuirasse d'homme de l'âge du bronze
(Dendra), casque de fer à couvre-joues. Usage : python3 outils/assets_armes.py [planche]
"""
import json
import os
import sys

import numpy as np
from PIL import Image

from assets_vetements import PRISE, VUES, piece
from assets_voisins import ecu, soldat
from icones_fines import P, PALETTES, RACINE, Icone, fibres, martele, toile

ASSETS = os.path.join(RACINE, "assets")
COTE = 74                    # pixels d'une pièce posée sur la peau
PORTE = (48, 64)             # une case d'équipement porté


def _axe(a, b):
    """Repère le long d'une arme : (distance depuis la pointe b, écart) -> point."""
    (ax, ay), (bx, by) = a, b
    l = np.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / l, (by - ay) / l
    return lambda d, e=0.0: (bx - ux * d - uy * e, by - uy * d + ux * e)


# ------------------------------------------------------------------ armes
def epee_bronze(t):
    c = _axe((4, 44), (45, 3))
    t.poser(t.poly([c(0), c(7, 3.0), c(17, 4.0), c(28, 2.7), c(40, 3.0), c(41, 5), c(43.5, 5.4), c(43.5, -5.4), c(41, -5), c(40, -3.0), c(28, -2.7), c(17, -4.0), c(7, -3.0)]), "bronze", 2.8, 0.05)
    t.aplat(t.tige(c(3), c(39), r=0.42), "bronze_5")
    for e in (-1.5, 1.5):
        t.aplat(t.tige(c(9, e), c(38, e * 0.8), r=0.24), "bronze_2")
    t.poser(t.tige(c(43.5), c(53), r=2.0), "bois", 2, matiere=fibres(45, 1.8))
    for d in (45.5, 49.5):
        t.aplat(t.disque(*c(d), 0.75), "bronze_5")
    t.poser(t.disque(*c(54.6), 2.7), "bronze", 2.4, 0.08)


def epee_fer(t):
    c = _axe((3, 45), (45.5, 2.5))
    t.poser(t.poly([c(0), c(5, 2.7), c(43, 3.1), c(43, -3.1), c(5, -2.7)]), "gris", 2.6, 0.12)
    t.poser(t.tige(c(6), c(42), r=0.95), "gris", 1, -0.16, trait=0)
    t.poser(t.tige(c(43.6, -6), c(43.6, 6), r=1.7), "bronze", 1.7, 0.04)
    t.poser(t.tige(c(45.5), c(54), r=1.9), "nuit", 1.9, 0.2, matiere=fibres(-45, 1.5))
    t.poser(t.tige(c(55.4, -2.2), c(55.4, 2.2), r=2.0), "bronze", 2, 0.06)


def lance_fer(t):
    c = _axe((1.5, 46.5), (46, 2))
    t.poser(t.tige(c(63), c(18), r=1.75), "bois", 1.8, 0.12, matiere=fibres(45, 2.4))
    t.poser(t.poly([c(19, 2.5), c(13, 2.1), c(13, -2.1), c(19, -2.5)]), "gris", 2, 0.02)
    t.poser(t.poly([c(0), c(6, 3.2), c(11, 4.2), c(15, 2.0), c(15, -2.0), c(11, -4.2), c(6, -3.2)]), "gris", 3, 0.14)
    t.aplat(t.tige(c(2), c(14.5), r=0.45), "gris_5")
    t.poser(t.tige(c(20.6, -2.0), c(20.6, 2.0), r=1.0), "garance", 1, trait=0.4)


# ------------------------------------------------------------------ protections
def bouclier(t):
    """Planches et peau tendue, cerclées de cuir cousu, un umbo de bronze au milieu."""
    t.poser(t.disque(24, 24, 21.5), "nuit", 4, 0.3)
    t.poser(t.disque(24, 24, 18.8), "bois_clair", 16, -0.12, matiere=fibres(4, 6.0), relief=0.5, trait=0.6)
    for y in (13, 20.5, 28, 35.5):
        t.aplat(t.rect(5, y, 43, y + 0.5) & t.disque(24, 24, 18.6), "terre_1")
    for i in range(16):
        a = 2 * np.pi * i / 16
        t.aplat(t.tige((24 + np.cos(a) * 18.6, 24 + np.sin(a) * 18.6), (24 + np.cos(a) * 21, 24 + np.sin(a) * 21), r=0.45), "lin_2")
    t.poser(t.disque(24, 24, 6.8), "bronze", 6, 0.04, matiere=martele)
    for i in range(6):
        a = 2 * np.pi * (i + 0.5) / 6
        t.aplat(t.disque(24 + np.cos(a) * 5.6, 24 + np.sin(a) * 5.6, 0.7), "bronze_5")


def casque_bronze(t):
    """Casque conique à bouton, côtes repoussées, bandeau et couvre-joues."""
    t.poser(t.poly([(10, 31), (17, 31), (19, 40), (14.5, 45), (10.5, 40)]), "bronze", 2.6, -0.05, matiere=martele)
    t.poser(t.poly([(38, 31), (31, 31), (29, 40), (33.5, 45), (37.5, 40)]), "bronze", 2.6, -0.12, matiere=martele)
    t.poser(t.poly([(7, 32), (8, 24), (12.5, 14), (20, 7), (24, 5), (28, 7), (35.5, 14), (40, 24), (41, 32), (24, 35)]), "bronze", 13, 0.02, matiere=martele)
    for x, m in ((14, 18.5), (24, 24), (34, 29.5)):
        t.aplat(t.tige((x, 30), ((x + m) / 2, 18), (m, 9.5), r=0.5), "bronze_5")
        t.aplat(t.tige((x + 1.1, 30), ((x + m) / 2 + 1.0, 18), (m + 0.7, 10), r=0.35), "bronze_2")
    t.poser(t.poly([(6, 28.5), (24, 31.5), (42, 28.5), (42, 33), (24, 36.2), (6, 33)]), "bronze", 2.2, 0.1)
    for i in range(7):
        x = 9 + i * 5
        t.aplat(t.disque(x, 32.2 - abs(x - 24) * 0.10 + 1.2, 0.8), "bronze_1")
    t.poser(t.disque(24, 4.6, 2.7), "bronze", 2.6, 0.12)


def casque_fer(t):
    """Calotte de fer, bandeau de bronze, couvre-nuque et couvre-joues."""
    t.poser(t.poly([(33, 30), (45, 34), (44, 38), (33, 35)]), "gris", 2, -0.05)
    t.poser(t.poly([(21, 30), (32, 30), (31, 38), (26, 44.5), (22, 40)]), "gris", 3, -0.02, matiere=martele)
    t.poser(t.poly([(6, 31), (7, 21), (12, 12), (20, 7.4), (28, 7.4), (36, 12), (41, 21), (42, 32), (24, 33)]), "gris", 14, 0.1, matiere=martele)
    t.poser(t.poly([(5, 27), (42.6, 27), (43, 32), (5, 31.6)]), "bronze", 2.2, 0.04)
    for i in range(8):
        t.aplat(t.disque(8.5 + i * 4.6, 29.4, 0.75), "bronze_5")
    t.poser(t.tige((24, 7), (24, 4), r=1.7), "bronze", 1.6, 0.08)
    t.poser(t.poly([(17, 8), (15, 3.4), (22, 1), (31, 1.4), (39, 6), (43, 14), (37, 11.4), (31, 7.4), (24, 5.6)]), "garance", 3, 0.04, matiere=fibres(70))


def _torse():
    return [(10, 11), (15, 5), (19, 4), (21, 9), (24, 10.4), (27, 9), (29, 4), (33, 5), (38, 11), (37, 19), (35.6, 27), (37, 36), (24, 40), (11, 36), (12.4, 27), (11, 19)]


def cuirasse_cuir(t):
    t.poser(t.poly([(12, 33), (36, 33), (38.5, 45), (9.5, 45)]), "nuit", 2.5, 0.22)
    for x in np.arange(12.5, 38, 4.4):          # les lanières de la jupe
        t.aplat(t.tige((x, 37), (24 + (x - 24) * 1.17, 45), r=0.35), "brun_1")
    t.poser(t.poly(_torse()), "bois", 6, 0.08, matiere=toile)
    for y in (18.5, 25.5):
        t.aplat(t.tige((11.6, y - 0.8), (24, y + 1.4), (36.4, y - 0.8), r=0.45), "terre_1")
        for x in np.arange(13.5, 36, 3.6):
            t.aplat(t.disque(x, y + 2.2 - abs(x - 24) * 0.17, 0.5), "lin_2")
    t.poser(t.poly([(11.2, 31), (24, 33.6), (36.8, 31), (37.2, 35), (24, 38), (10.8, 35)]), "nuit", 1.8, 0.3)
    t.poser(t.rect(21.4, 32.4, 26.6, 38), "bronze", 1.4, 0.06)
    for x in (17.2, 30.8):
        t.poser(t.disque(x, 8.6, 1.6), "bronze", 1.4, 0.08)


def cuirasse_bronze(t):
    for i, (y, l) in enumerate(((36, 13.4), (39.6, 14.4), (43.2, 15.4))):
        t.poser(t.poly([(24 - l, y), (24, y + 2.6), (24 + l, y), (24 + l + 0.6, y + 4), (24, y + 6.8), (24 - l - 0.6, y + 4)]), "bronze", 1.7, -0.06)
    t.poser(t.poly(_torse()), "bronze", 9, 0.04, matiere=martele)
    for s in (-1, 1):                          # la poitrine et les côtes au repoussé
        t.poser(t.disque(24 + s * 5.6, 16.6, 6.2, 5.4), "bronze", 5, 0.05, trait=0, relief=0.4)
        t.aplat(t.tige((24 + s * 0.8, 22.2), (24 + s * 7, 22.4), (24 + s * 11.4, 19.0), r=0.45), "bronze_2")
        t.aplat(t.tige((24 + s * 2.6, 26), (24 + s * 8.6, 31), r=0.4), "bronze_2")
    t.aplat(t.tige((24, 14), (24, 34), r=0.4), "bronze_2")
    t.poser(t.tige((19.4, 4.6), (21.4, 9.4), (24, 10.8), (26.6, 9.4), (28.6, 4.6), r=0.95), "bronze", 1, 0.2, trait=0.4)
    for s in (-1, 1):
        t.poser(t.disque(24 + s * 11.6, 10.4, 2.0), "garance", 1.8, 0.04)


PIECES = {f.__name__: f for f in (epee_bronze, epee_fer, lance_fer, bouclier, casque_bronze, casque_fer, cuirasse_cuir, cuirasse_bronze)}


# ------------------------------------------------------------------ porté par le soldat
class Porte(Icone):
    """Une case de 48 x 64 pixels où une unité vaut un pixel."""

    def __init__(self):
        super().__init__(64)
        self.x, self.y = self.x * 64 / 48, self.y * 64 / 48
        self.k = self.n / 64.0

    def fini(self):
        return self.rendre().crop((0, 0) + PORTE)


def _casque(t, vue, rampe, cimier=False):
    x, y = PRISE
    m = x - 0.5 if vue == "" else x
    # au plus juste sur les cheveux : plus large, il ferait une marmite
    large = lambda pts: t.poly([(m + (px - m) * 0.87, py) for px, py in pts])
    if vue == "_dos":
        t.poser(large([(m - 10, y + 6), (m + 10, y + 6), (m + 8.6, y + 14), (m - 8.6, y + 14)]), rampe, 4, -0.08)
    elif vue == "":           # la joue et la nuque, le visage reste libre
        t.poser(large([(m - 10.4, y + 5), (m - 3, y + 5), (m - 3.6, y + 11), (m - 10.8, y + 12.6)]), rampe, 3, -0.08)
        t.poser(large([(m, y + 5), (m + 5, y + 5), (m + 4, y + 13), (m + 1.4, y + 11)]), rampe, 2, 0.0)
    else:
        for s in (-1, 1):
            t.poser(large([(m + s * 11, y + 5), (m + s * 6.6, y + 5), (m + s * 6.4, y + 11), (m + s * 8.6, y + 14.4)]), rampe, 2, 0.0)
    haut = 6 if not cimier else 3.4
    t.poser(large([(m - 11.4, y + 6.6), (m - 10.8, y + 1), (m - 7, y - haut * 0.6), (m, y - haut), (m + 7, y - haut * 0.6), (m + 10.8, y + 1), (m + 11.4, y + 6.6), (m, y + (8 if vue else 7))]), rampe, 9, 0.08)
    t.poser(large([(m - 11.8, y + 3.6), (m, y + 5), (m + 11.8, y + 3.6), (m + 11.8, y + 6.8), (m, y + 8.2), (m - 11.8, y + 6.8)]), "bronze", 1.8, 0.1, trait=0.9)
    if cimier:                # le panache : de profil il court d'avant en arrière
        if vue == "":
            t.poser(large([(m + 7, y - 2.6), (m + 5, y - 7.4), (m - 3, y - 9), (m - 10.6, y - 5.6), (m - 14, y + 2.4), (m - 10.4, y + 0.6), (m - 6, y - 3), (m, y - 4.2)]), "garance", 3, 0.1)
        else:
            t.poser(large([(m - 2.4, y + 1), (m - 2.8, y - 6.6), (m, y - 9), (m + 2.8, y - 6.6), (m + 2.4, y + 1)]), "garance", 2, 0.1)
    else:
        t.poser(t.disque(m, y - haut - 0.6, 2), rampe, 2, 0.14)


def _cuirasse(t, vue, rampe):
    x, y = PRISE
    y += 22                   # du sommet du crâne aux épaules
    l = 6.4 if vue == "" else 8.6
    m = x - 1.5 if vue == "" else x
    t.poser(t.poly([(m - l, y + 2), (m - l * 0.55, y - 0.6), (m + l * 0.55, y - 0.6), (m + l, y + 2), (m + l * 0.92, y + 9), (m + l, y + 15), (m, y + 16.4), (m - l, y + 15), (m - l * 0.92, y + 9)]), rampe, 5, 0.06)
    if vue == "_face":
        t.aplat(t.tige((m, y + 2.5), (m, y + 12), r=0.5), {"bronze": "bronze_2", "bois": "brun_2"}[rampe])
        t.aplat(t.tige((m - 6, y + 7), (m, y + 8), (m + 6, y + 7), r=0.5), {"bronze": "bronze_2", "bois": "brun_2"}[rampe])
    t.poser(t.poly([(m - l, y + 11.6), (m, y + 13), (m + l, y + 11.6), (m + l, y + 14.4), (m, y + 15.8), (m - l, y + 14.4)]), "nuit" if rampe == "bois" else "bronze", 1.2, 0.24, trait=0.5)


PORTES = {"casque_bronze": lambda t, v: _casque(t, v, "bronze"), "casque_fer": lambda t, v: _casque(t, v, "gris", True),
          "cuirasse_cuir": lambda t, v: _cuirasse(t, v, "bois"), "cuirasse_bronze": lambda t, v: _cuirasse(t, v, "bronze")}


def porte(nom):
    o = Image.new("RGBA", (PORTE[0] * 3, PORTE[1]))
    for i, v in enumerate(VUES):
        t = Porte()
        PORTES[nom](t, v)
        o.paste(t.fini(), (i * PORTE[0], 0))
    return o


# ------------------------------------------------------------------ la fenêtre
def vide(dessin):
    """La silhouette pâle de ce qui manque à cette place."""
    t = Icone(36)
    dessin(t)
    a = np.array(t.rendre(None))
    m = a[..., 3] > 0
    clair = a[..., :3].astype(int).sum(-1)
    a[m, :3] = P["terre_3"]
    a[m & (clair < np.percentile(clair[m], 22)), :3] = P["terre_2"]
    return Image.fromarray(a)


VIDES = {"arme": epee_bronze, "bouclier": bouclier, "tete": casque_bronze, "corps": cuirasse_cuir}


def armee(t):
    """Un soldat derrière son bouclier."""
    soldat(t)
    ecu(t, 31, 36, 10.5, "guede")


def images():
    for nom, dessin in PIECES.items():
        t = Icone(COTE)
        dessin(t)
        im = t.rendre()
        im = im.crop(im.getbbox())
        yield "props/atelier/%s_0.png" % nom, piece(im)
        yield "props/atelier/%s_1.png" % nom, piece(im.transpose(Image.FLIP_LEFT_RIGHT))
    for nom in PORTES:
        yield "sprites/coiffes/%s.png" % nom, porte(nom)
    for place, dessin in VIDES.items():
        yield "ui/armee/vide_%s.png" % place, vide(dessin)
    for nom, cote in (("armee", 48), ("armee_petit", 32)):
        t = Icone(cote)
        armee(t)
        yield "ui/armee/%s.png" % nom, t.rendre()


def main():
    faits = []
    for rel, im in images():
        os.makedirs(os.path.dirname(os.path.join(ASSETS, rel)), exist_ok=True)
        im.save(os.path.join(ASSETS, rel))
        faits.append(rel)
    chemin = os.path.join(PALETTES, "antiquite.json")      # déclarées à la palette de l'âge (tests/test_assets.gd)
    with open(chemin, encoding="utf-8") as f:
        d = json.load(f)
    d["assets"] = sorted(set(d["assets"]) | set(faits))
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    chemin = os.path.join(RACINE, "data", "coiffes.json")   # portés comme une coiffe (outils/assets_vetements.py les garde)
    with open(chemin, encoding="utf-8") as f:
        s = f.read()
    avant = json.loads(s)["coiffes"]
    apres = {**avant, **{n: "sprites/coiffes/%s.png" % n for n in PORTES}}
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(s.replace(json.dumps(avant), json.dumps(apres)))
    print(len(faits), "images")


def planche():
    o = Image.new("RGB", (1280, 760), (150, 110, 75))
    x = y = 0
    for rel, im in images():
        if rel.endswith("_1.png"):
            continue
        k = 2 if "atelier" in rel else 4
        im = im.crop(im.getbbox()) if "atelier" in rel else im
        im = im.resize((im.width * k, im.height * k), 0)
        if x + im.width > 1280:
            x, y = 0, y + 200 if y == 0 else y + 260
        o.paste(im, (x, y), im)
        x += im.width + 8
    o.save("/tmp/armes.png")


if __name__ == "__main__":
    planche() if sys.argv[1:] == ["planche"] else main()
