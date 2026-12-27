#!/usr/bin/env python3
"""Dessins des corrections « usage du jeu contre usage réel » (rapport du 27/12) : la forge de la cité, et les
matières laine et charbon de bois. Les bêtes (mouflon, mouton, cheval) sont dans outils/assets_elevage.py.

Même moteur et même palette que outils/assets_moyen_age.py.

Usage : python3 outils/assets_vrais_usages.py [--planche sortie.png] [nom…]
puis assets_chantiers.py et emprises.py pour la forge. Livre, sac et icônes des matières sont tirés de leur
pièce ici même, comme le ferait dessins_objets.py.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import assets_age_bronze as B
import assets_cavalerie as CV
import assets_maisons_medievales as M
import assets_moyen_age as Y
import dessins_objets as DO
from assets_age_bronze import AQ, ASSETS, Iso, _bruit, uni
from assets_maisons_medievales import CHENE, couverture, pierres, poser

DOSSIER = "sprites/antiquite"
BRAISE = (236, 128, 44)


def forge():
    """Le forgeron : un abri de pierre et de poteaux ouvert devant, le foyer et son soufflet, l'enclume sur
    son billot, le bac de trempe, des barres et des outils finis contre le mur."""
    t = Iso(180, 170, 84, 100)
    U, V, H = 62, 46, 34
    bois = B.planches((118, 82, 58), 5, 3)
    fer, fer_clair = (92, 92, 104), (150, 152, 164)
    t.boite(-2, U + 6, -2, V + 14, 0, 2, uni((128, 112, 98)), Y.terre(6, (120, 104, 92)))
    # le mur du fond et celui de droite en moellons, le devant ouvert sous l'auvent
    t.boite(0, U, 0, 5, 2, H, pierres((146, 138, 132), 6), uni((160, 150, 138)))
    t.boite(0, 5, 0, 18, 2, H, pierres((146, 138, 132), 8), uni((160, 150, 138)))
    # foyer maçonné, lit de braises, hotte et cheminée
    t.boite(10, 32, 6, 22, 2, 15, pierres((134, 124, 120), 9), uni((92, 84, 84)))
    t.dessus(13, 29, 9, 20, 15.2, lambda u, v: np.where((_bruit(np.floor(u / 2), np.floor(v / 2), 4) > 0.45)[..., None], np.array(BRAISE, float), np.array((92, 44, 40), float)))
    M.cheminee(t, 14, 6, H + 26, 26, lambda u, v: H - np.abs(v - 6) * 0.4, pierres((140, 130, 124), 4), 11)
    # soufflet de cuir et son bras
    t.boite(36, 50, 9, 18, 8, 12, bois, bois)
    t.boite(37, 49, 10, 17, 12, 17, uni((122, 66, 48)), uni((146, 84, 58)))
    t.boite(36, 51, 9, 18, 17, 19, bois, bois)
    # l'enclume sur son billot
    t.boite(30, 40, 32, 41, 2, 10, B.planches((134, 96, 66), 5, 3), uni((168, 128, 90)))
    t.boite(32, 38, 34, 39, 10, 13, uni(fer), uni(fer))
    t.boite(28, 41, 33, 40, 13, 17, uni(fer), uni(fer_clair))
    # le bac de trempe
    Y.tour(t, 54, 34, 7, 2, 12, B.planches((112, 78, 56), 5, 3))
    Y.dessus_rond(t, 54, 34, 7, 12, uni((140, 104, 74)))
    Y.dessus_rond(t, 54, 34, 5.2, 12, uni((74, 106, 124)))
    # poteaux et toit de tuiles sombres en appentis
    for u in (2, U - 4):
        t.boite(u, u + 3.4, 16, 19.4, 2, H, bois, bois)
    M.pente_v(t, 0, 20, -4, U + 4, H + 12, 10, couverture("tuile", 9), 1.0)
    return t


def _brins(t, m, g, clair, sombre, pas=3.2):
    """Mèches bouclées : de petits arcs clairs et sombres dans la masse."""
    x, y = t.x, t.y
    s = np.sin(x / pas * 2.2 + 2.2 * np.sin(y / pas * 1.3 + g)) + np.cos(y / pas * 2.4 + 1.8 * np.sin(x / pas * 1.1))
    t.c[m & (s > 1.05)] = clair
    t.c[m & (s < -1.05)] = sombre


def laine():
    """Une toison roulée, liée d'un brin, et une pelote filée devant."""
    t = Iso(64, 50, 0, 0)
    m = (np.hypot((t.x - 28) / 25, (t.y - 26) / 17) < 1 + 0.05 * np.sin(np.arctan2(t.y - 26, t.x - 28) * 11))
    B._vol(t, m, (222, 208, 180), 4, 0.7)
    _brins(t, m, 1.3, (242, 232, 208), (188, 170, 142))
    t.c[m] *= (np.interp(t.y - t.x * 0.2, (4, 20, 44), (1.05, 1.0, 0.72)))[m][:, None]
    lien = m & (np.abs(t.x - 27 - 3 * np.sin((t.y - 26) / 9)) < 1.6)
    t.c[lien] = (128, 88, 60)
    p = np.hypot(t.x - 49, t.y - 36) < 11
    B._vol(t, p, (198, 178, 146), 6, 0.7)
    fil = p & ((np.floor((t.x + t.y * 0.6) / 2.2) % 2 == 0) ^ (np.hypot(t.x - 45, t.y - 31) < 6))
    t.c[fil] *= 0.84
    t.c[p] *= (np.interp(np.hypot(t.x - 45, t.y - 31), (0, 6, 16), (1.12, 1.0, 0.70)))[p][:, None]
    return Y._objet(t)


def charbon_bois():
    """Des tronçons de branches carbonisées, noirs et craquelés, le bout clair encore cerné de ses cernes."""
    t = Iso(64, 48, 0, 0)
    for i, (x0, y0, x1, y1, r) in enumerate(((10, 36, 34, 40, 6), (30, 42, 56, 36, 6), (14, 26, 42, 30, 6.4), (36, 28, 56, 26, 5.4), (22, 16, 46, 18, 6.2))):
        d = M._segment(t.x, t.y, (x0, y0, x1, y1))
        m = d < r
        k = ((t.x - x0) * (x1 - x0) + (t.y - y0) * (y1 - y0)) / float((x1 - x0) ** 2 + (y1 - y0) ** 2)
        haut = np.clip((y0 + k * (y1 - y0) - t.y) / r, -1, 1)
        c = np.array((74, 70, 82.)) * (0.72 + 0.42 * haut + 0.22 * _bruit(np.floor(t.x / 2), np.floor(t.y / 2), i + 3))[..., None]
        poser(t, m, np.clip(c, 26, 235))
        fente = m & ((np.floor(t.x + 1.4 * np.sin(t.y + i)) % 7) == 0) & (d < r - 1)
        t.c[fente] = (30, 28, 38)
        reflet = m & (haut > 0.45) & (haut < 0.72) & (_bruit(np.floor(t.x / 3), i, 7) > 0.4)
        t.c[reflet] = (138, 136, 152)
        bout = np.hypot((t.x - x1) / (r * 0.62), (t.y - y1) / r) < 1
        poser(t, bout, np.array((96, 90, 100.)) * np.where(np.floor(np.hypot((t.x - x1) / 0.62, t.y - y1) / 1.8) % 2 == 0, 1.0, 0.66)[..., None])
    return Y._objet(t)


BATIMENTS = {"forge": forge}
def cheval():
    """Un cheval sans harnais : le premier dessin de la bête née à l'enclos (outils/assets_elevage.py)."""
    im = Image.open(os.path.join(ASSETS, "sprites/elevage/cheval_domestique_bai.png")).convert("RGBA")
    c = json.load(open(os.path.join(ASSETS, "../data/objets/elevage.json"), encoding="utf-8"))
    cadre = next(o for o in c["objets"] if o["id"] == "cheval_domestique")["sprite"]["cadre"]
    im = im.crop((0, 0, cadre[0] * 2, cadre[1] * 2))
    return CV.permis(im.crop(im.getbbox()))


OBJETS = {"laine": laine, "charbon_bois": charbon_bois, "cheval": cheval}


def main(noms):
    ecrits = []
    for nom, f in BATIMENTS.items():
        if not noms or nom in noms:
            rel = "%s/%s.png" % (DOSSIER, nom)
            im = image(f)
            im.save(os.path.join(ASSETS, rel))
            ecrits.append(rel)
            print(nom, "cadre", [im.width // 2, im.height // 2])
    for nom, f in OBJETS.items():
        if not noms or nom in noms:
            im = f()
            for i, x in enumerate((im, im.transpose(Image.FLIP_LEFT_RIGHT))):
                rel = "props/atelier/%s_%d.png" % (nom, i)
                B.piece(x).save(os.path.join(ASSETS, rel))
                ecrits.append(rel)
            p = DO.sans_ombre(Image.open(os.path.join(ASSETS, "props/atelier/%s_0.png" % nom)))
            for rel, x in (("ui/objets/%s.png", DO.centrer(p)), ("ui/objets/sac/%s.png", DO.centrer(DO.reduire(p, DO.SAC), DO.SAC)),
                           ("ui/ressources/%s.png", DO.centrer(DO.reduire(p, DO.ICONE), DO.ICONE))):
                x.save(os.path.join(ASSETS, rel % nom))
                ecrits.append(rel % nom)
    palettes = [AQ.PAL_PL, AQ.AB.PAL_ANTIQ]              # déclarées aux palettes de l'âge (tests/test_assets.gd)
    if any("cheval" in x for x in ecrits):
        palettes.append(os.path.join(CV.PALETTES, "prehistoire_pixellab.json"))
    for f in palettes:
        d = json.load(open(f, encoding="utf-8"))
        d["assets"] += [x for x in ecrits if x not in d["assets"]]
        with open(f, "w", encoding="utf-8") as sortie:
            sortie.write(json.dumps(d, ensure_ascii=False, indent=1 if "prehistoire" in f else 2) + "\n")


def image(f):
    Y.DESSINS["_"] = f
    try:
        return Y.dessiner("_")
    finally:
        del Y.DESSINS["_"]


def planche(sortie):
    p = Image.new("RGB", (620, 260), (104, 122, 74))
    x = 8
    heros = Image.open(os.path.join(ASSETS, "sprites/heros_pl.png")).convert("RGBA").crop((0, 0, 80, 80))
    temoin = Image.open(os.path.join(ASSETS, "sprites/medieval/draperie.png")).convert("RGBA")
    for im in [temoin, image(forge), heros] + [f() for f in OBJETS.values()]:
        p.paste(im, (x, 180 - im.height), im)
        x += im.width + 10
    p.resize((1240, 520), Image.NEAREST).save(sortie)


if __name__ == "__main__":
    a = sys.argv[1:]
    planche(a[1]) if a and a[0] == "--planche" else main(a)
