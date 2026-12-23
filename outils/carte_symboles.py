#!/usr/bin/env python3
"""Petits dessins semés sur la carte du monde (demande d'Axel du 23/12 : « il faut que la carte soit
bien plus détaillée ») : arbres, cactus et rochers sont les dessins du jeu réduits, monts,
herbes, roseaux, dunes et vagues sont tracés ici. Chaque symbole existe en trois tailles, une par niveau de zoom (2, 4 et
8 pixels fins par case) : plus on s'approche, plus il est détaillé. Palette de la préhistoire seulement.

Écrit assets/ui/carte/symboles.png et data/carte/symboles.json (où chacun se trouve sur la planche).
Ce qui pousse où, et combien : data/carte/atlas.json « semis ».

Usage : python3 outils/carte_symboles.py   (depuis la racine du projet)
"""
import glob
import json
import math
import os
import sys

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RACINE, "outils"))
from art_fin import Toile  # noqa: E402

PALETTE = json.load(open(os.path.join(RACINE, "data/palettes/prehistoire.json")))
HEX = {k: v for k, v in PALETTE["couleurs"].items() if k not in PALETTE["reservees_feu"]}
P = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in HEX.items()}
NIVEAUX = (2, 4, 8)          # pixels fins par case de la carte
ENCRE = "brun_2"

# Réduits des dessins du jeu : symbole -> (hauteur en pixels fins au niveau 8, objets)
REDUITS = {
    "feuillu": (25, ["chene_pl_adulte", "chene_1", "hetre_1", "frene_1", "chene_3", "bouleau_1"]),
    "conifere": (28, ["sapin_1", "sapin_2", "pin_1", "epicea_nain_1", "meleze_1"]),
    "acacia": (22, ["acacia_1", "acacia_2", "acacia_epineux_1", "baobab_1"]),
    "palmier": (26, ["palmier_1", "palmier_2", "palmier_3"]),
    "saule": (24, ["saule_1", "saule_2", "aulne_glutineux_1"]),
    "arbre_mort": (20, ["arbre_mort_1", "arbre_mort_2"]),
    "buisson": (13, ["buisson_vert_1", "buisson_vert_3", "genet_1", "myrtillier_1"]),
    "epineux": (12, ["epineux_sec_1", "epineux_savane_1", "epineux_savane_3"]),
    "cactus": (18, ["cactus_colonne_1", "cactus_colonne_3", "euphorbe_1", "agave_1"]),
    "fleurs": (10, ["coquelicots_1", "fleurs_melees_1", "fleurs_bleues_1", "fleurs_blanches_1"]),
    "mousse": (9, ["mousse_toundra_1", "linaigrette_1", "saule_arctique_1"]),
    "rocher": (13, ["granit_1", "gres_1", "calcaire_1", "bloc_erratique_1"]),
    "stalagmite": (18, ["stalagmite_grande", "colonne_calcite"]),
}


# ------------------------------------------------------------------ réduire un dessin du jeu
def _lab(rgb):
    c = np.asarray(rgb, dtype=float) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


TEINTES = np.array([c[:3] for c in P.values()])
TEINTES_LAB = _lab(TEINTES)


def objets():
    res = {}
    for f in glob.glob(os.path.join(RACINE, "data", "objets", "*.json")):
        for o in json.load(open(f)).get("objets", []):
            res[o["id"]] = o
    return res


def dessin(o):
    sp = o["sprite"]
    im = Image.open(os.path.join(RACINE, "assets", sp["feuille"])).convert("RGBA")
    if "cadre" in sp:
        im = im.crop((0, 0, sp["cadre"][0] * 2, sp["cadre"][1] * 2))
    return im.crop(im.getchannel("A").getbbox())


def reduire(im, hauteur, clair=1.0):
    """Moyenne par aire, plus de contraste, couleurs de la palette, bord franc."""
    k = hauteur / im.height
    w, h = max(3, round(im.width * k)), max(3, round(hauteur))
    a = np.asarray(im, dtype=np.float32) / 255.0
    pre = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    petit = np.dstack([np.asarray(Image.fromarray(pre[..., i]).resize((w, h), Image.BOX)) for i in range(4)])
    alpha = petit[..., 3]
    rgb = petit[..., :3] / np.maximum(alpha, 1e-4)[..., None]
    plein = alpha > 0.42
    if plein.any():
        moy = rgb[plein].mean(0)
        rgb = np.clip((moy + (rgb - moy) * 1.45) * clair, 0, 1)
    d = ((_lab(rgb * 255)[:, :, None, :] - TEINTES_LAB) ** 2).sum(-1)
    res = np.zeros((h, w, 4), np.uint8)
    res[..., :3] = TEINTES[d.argmin(-1)]
    res[..., 3] = np.where(plein, 255, 0)
    return Image.fromarray(res)


def cerner(im, nom=ENCRE):
    t = Toile(P, im.width + 2, im.height + 2)
    t.img.paste(im, (1, 1), im)
    t.contour(nom)
    return t.img


# ------------------------------------------------------------------ tracés
def _alea(*v):
    x = 2166136261
    for k in v:
        x = ((x ^ (int(k) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
        x ^= x >> 13
    return (x % 10007) / 10007.0


def mont(e, v, neige):
    """Un massif de un à trois sommets, éclairé de la gauche, ravines, neige et éboulis au pied."""
    larg, haut = (4.8 + 0.9 * (v % 3)) * e, (3.1 + 0.4 * (v % 4)) * e
    w, h = int(larg) + 3, int(haut) + 3
    t = Toile(P, w, h)
    pics = [(0.5 + (0.05 if v % 2 else -0.05), 1.0, 0.36 if v % 3 else 0.45)]
    if v % 3 >= 1:
        pics.insert(0, (0.24, 0.62, 0.26))
    if v % 3 == 2:
        pics.insert(0, (0.78, 0.72, 0.25))
    for (n, (cx, ph, demi)) in enumerate(pics):
        x0, top = cx * larg + 1, h - 2 - ph * haut
        pied = h - 2
        limite = {0: 0.0, 1: 0.32, 2: 0.62}[neige]
        for y in range(int(top), pied + 1):
            f = max(0.0, (y - top) / max(1.0, pied - top))
            g = x0 - demi * larg * f ** 0.92 - (_alea(v, n, y, 1) - 0.5) * 0.35 * e * min(1, f * 3)
            d = x0 + demi * larg * f ** 0.92 + (_alea(v, n, y, 2) - 0.5) * 0.35 * e * min(1, f * 3)
            # l'arête descend en zigzag
            z = (f * 3.4 + 0.3 * v + 0.2 * n) % 1.0
            arete = x0 + (abs(z - 0.5) * 2 - 0.35) * 0.75 * e * min(1.0, f * 2.5)
            for x in range(int(round(g)), int(round(d)) + 1):
                ombre = x > arete
                # la neige descend en langues
                langue = limite + 0.13 * math.sin(x * 3.1 / e + v * 2) + 0.06 * math.sin(x * 7.3 / e)
                u = (x - x0) / max(1.0, demi * larg * max(f, 0.12))
                # pans de roche : des bandes qui suivent la pente
                r = _alea(v, n, int((u + 1.2) * 4.5), int(y / e + u * 1.5 + 40))
                if neige and f < langue:
                    c = "neige_ombre" if ombre else "ciel_4"
                    if ombre and r > 0.8:
                        c = "lointain_2"
                elif ombre:
                    c = "roche_ombre" if r < 0.72 else ("gris_2" if r < 0.9 else "pierre_1")
                else:
                    c = "pierre_2" if r < 0.6 else ("gris_5" if r < 0.85 else "pierre_1")
                if e >= 4 and f > 0.35:
                    # ravines : des traits qui suivent la pente
                    if abs((u * 2.6 + v * 0.37) % 1.0 - 0.5) < 0.35 / max(1.0, e * 0.5 * f) and _alea(v, n, y // 3, x // 4) > 0.3:
                        c = "gris_2" if ombre else "pierre_1"
                t.px(x, y, c)
    t.contour(ENCRE)
    # pas de trait sous le pied : le mont sort du sol
    for x in range(w):
        for y in range(h - 1, h):
            t.img.putpixel((x, y), (0, 0, 0, 0))
    return t.img


def dune(e, v):
    larg, haut = int((3.2 + 0.7 * (v % 3)) * e), max(2, int((0.9 + 0.2 * (v % 2)) * e))
    t = Toile(P, larg + 2, haut + 3)
    crete = 0.4 + 0.12 * (v % 3)
    for x in range(larg + 1):
        u = x / larg
        f = math.sin(math.pi / 2 * u / crete) if u < crete else max(0.0, math.cos(math.pi / 2 * (u - crete) / (1 - crete))) ** 1.4
        y = haut + 1 - f * haut
        for yy in range(int(round(y)) + 1, haut + 2):
            prof = (yy - y) / max(1, haut)
            if u > crete and prof < 0.55 * (1 - (u - crete) / (1 - crete)) + 0.15:
                t.px(x, yy, "sable_2")
        t.px(x, y, "sable_1")
        if e == 8 and x % 3 and u < crete and y + 3 < haut:
            t.px(x, y + 3, "sable_2")
    return t.img


def vague(e, v, large):
    larg = int((2.4 if large else 1.7) * e) + v % 2 * e // 2
    t = Toile(P, larg + 1, max(2, e // 2) + 2)
    trait, reflet = ("ciel_1", "eau_2") if large else ("eau_1", "ciel_4")
    amp = max(1, e // 4)
    for rang in range(2 if large and e > 2 else 1):
        for x in range(rang * e // 2, larg - rang * e // 3):
            y = 1 + amp * (0.5 + 0.5 * math.cos(x * 2 * math.pi / (1.2 * e) + v)) + rang * max(2, e // 3)
            t.px(x, y, trait)
            if e >= 4 and int(x * 10 / (1.2 * e)) % 10 < 3:
                t.px(x, y - 1, reflet)
    return t.img


def touffe(e, v, teintes):
    """Une touffe d'herbe : quelques brins en éventail."""
    haut = (1.0 + 0.2 * (v % 3)) * e
    t = Toile(P, int(1.7 * e) + 2, int(haut) + 2)
    cx, bas = t.img.width / 2, t.img.height - 1
    brins = {2: 3, 4: 4, 8: 7}[e]
    for k in range(brins):
        u = (k / (brins - 1) - 0.5) * 2
        h = haut * (1 - 0.35 * abs(u)) * (0.8 + 0.3 * _alea(v, k, 5))
        for y in range(int(h) + 1):
            f = y / max(1.0, h)
            x = cx + u * (0.18 + 0.55 * f ** 1.6) * e
            t.px(x, bas - y, teintes[0] if y == 0 or (k % 2 and f < 0.6) else teintes[2] if f > 0.7 else teintes[1])
    return t.img


def roseau(e, v):
    """Des massettes : tiges droites, épis bruns, au pied dans l'eau."""
    t = Toile(P, int(1.6 * e) + 2, int(2.0 * e) + 2)
    bas = t.img.height - 1
    tiges = {2: 2, 4: 3, 8: 5}[e]
    for k in range(tiges):
        h = (1.25 + 0.6 * _alea(v, k, 3)) * e
        x0 = 1 + (k + 0.5) / tiges * 1.5 * e
        pli = (_alea(v, k, 4) - 0.5) * 0.5 * e
        for y in range(int(h) + 1):
            x = x0 + pli * (y / h) ** 2
            epi = y > h * 0.66 and k % 2 == v % 2
            t.px(x, bas - y, "terre_1" if epi else ("vegetation_1" if y < h * 0.4 else "vegetation_2"))
            if epi and e == 8:
                t.px(x + 1, bas - y, "terre_2")
    return t.img


def galets(e, v):
    t = Toile(P, int(1.8 * e) + 2, e + 2)
    for k in range(2 + v % 2):
        x, y, r = (0.4 + 0.55 * k) * e + 1, (0.75 - 0.35 * (k % 2)) * e + 1, max(0.6, (0.28 - 0.06 * k) * e)
        t.ellipse(x, y, r, r * 0.7, "gris_3")
        t.ellipse(x - 0.3, y - 0.5, max(0.5, r - 1), max(0.4, r * 0.7 - 1), "gris_5")
    return t.img


def poisson(e, v):
    t = Toile(P, int(1.6 * e) + 2, max(3, e // 2) + 3)
    n = max(3, int(1.1 * e))
    for x in range(n):
        r = math.sin(math.pi * (x + 0.5) / n) * e * 0.2
        for y in range(int(-r), int(r) + 1):
            t.px(1 + x, 1 + e // 4 + y, "ciel_1")
    for k in range(max(1, e // 4)):
        t.px(1 + n + k, 1 + e // 4 - k, "ciel_1")
        t.px(1 + n + k, 1 + e // 4 + k, "ciel_1")
    return t.img if v % 2 else t.img.transpose(Image.FLIP_LEFT_RIGHT)


def main():
    obj = objets()
    symboles = {}         # nom -> {niveau: [images]}
    for nom, (haut, ids) in REDUITS.items():
        for e in NIVEAUX:
            l = []
            for i in ids:
                im = dessin(obj[i])
                h = haut * e / 8.0
                if im.width > im.height * 1.35:       # un dessin large ne doit pas déborder
                    h *= 1.35 * im.height / im.width
                r = reduire(im, h, 1.12)
                l.append(cerner(r) if e > 2 or haut > 16 else r)
            symboles.setdefault(nom, {})[e] = l
    for e in NIVEAUX:
        symboles.setdefault("mont", {})[e] = [mont(e, v, 0) for v in range(6)]
        symboles.setdefault("mont_blanc", {})[e] = [mont(e, v, 1) for v in range(6)]
        symboles.setdefault("mont_neige", {})[e] = [mont(e, v, 2) for v in range(6)]
        symboles.setdefault("dune", {})[e] = [dune(e, v) for v in range(4)]
        symboles.setdefault("vague", {})[e] = [vague(e, v, False) for v in range(3)]
        symboles.setdefault("houle", {})[e] = [vague(e, v, True) for v in range(3)]
        symboles.setdefault("herbe", {})[e] = [touffe(e, v, ("vegetation_1", "vegetation_2", "vegetation_3")) for v in range(4)]
        symboles.setdefault("herbe_seche", {})[e] = [touffe(e, v, ("terre_2", "sable_1", "terre_4")) for v in range(4)]
        symboles.setdefault("roseau", {})[e] = [roseau(e, v) for v in range(4)]
        symboles.setdefault("galets", {})[e] = [galets(e, v) for v in range(2)]
        symboles.setdefault("poisson", {})[e] = [poisson(e, v) for v in range(2)]
    # rangement sur la planche, du plus haut au plus bas
    tout = [(im, nom, e, k) for nom, d in symboles.items() for e, l in d.items() for k, im in enumerate(l)]
    tout.sort(key=lambda q: (-q[0].height, -q[0].width))
    larg, x, y, rang = 512, 0, 0, 0
    place = {}
    for im, nom, e, k in tout:
        if x + im.width > larg:
            x, y, rang = 0, y + rang + 1, 0
        place[(nom, e, k)] = (x, y)
        rang = max(rang, im.height)
        x += im.width + 1
    planche = Image.new("RGBA", (larg, (y + rang + 3) // 4 * 4), (0, 0, 0, 0))
    res = {}
    for im, nom, e, k in tout:
        planche.paste(im, place[(nom, e, k)])
    for nom, d in symboles.items():
        res[nom] = {str(e): [[*place[(nom, e, k)], im.width, im.height] for k, im in enumerate(l)] for e, l in d.items()}
    os.makedirs(os.path.join(RACINE, "assets/ui/carte"), exist_ok=True)
    planche.save(os.path.join(RACINE, "assets/ui/carte/symboles.png"))
    with open(os.path.join(RACINE, "data/carte/symboles.json"), "w") as f:
        f.write('{\n  "note": "Généré par outils/carte_symboles.py : place de chaque symbole sur la planche [x, y, largeur, hauteur], par niveau de détail (pixels fins par case de la carte).",\n  "feuille": "ui/carte/symboles.png",\n  "symboles": {\n')
        f.write(",\n".join('    "%s": %s' % (k, json.dumps(v)) for k, v in res.items()))
        f.write("\n  }\n}\n")
    print(planche.size, len(tout), "dessins")


if __name__ == "__main__":
    main()
