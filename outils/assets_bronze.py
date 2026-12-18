#!/usr/bin/env python3
"""Âge du bronze : tout ce qu'il faut dessiner pour passer de la préhistoire à l'Antiquité.

- la falaise de granite à cassitérite (filon d'étain) : la feuille de la falaise de basalte
  (sprites/roches/flanc_sombre.png) repeinte en granite moucheté, les rognons de silex devenus
  grains noirs de cassitérite ;
- les icônes (20x20 pixels fins) et les dessins sur la peau de l'atelier (160 et 80 pixels) de la
  cassitérite, du bronze et des outils de bronze ;
- l'habillage de l'interface pour l'âge du bronze (fenêtres, sac, atelier, arbre), métal et tissu : laine teinte à la guède,
  lin écru, bronze riveté, spirales de l'âge du bronze (data/technologies/branches.json,
  « ages[].interface »). Mêmes tailles et mêmes marges que les images de cuir et de peau qu'elles
  remplacent, pour que les textures à 9 tranches se posent de la même façon.

Couleurs : palette de la préhistoire et famille propre de l'Antiquité (data/palettes/antiquite.json).
Les images écrites ici sont listées dans « assets » de cette palette (seules autorisées à employer
ses couleurs, voir tests/test_assets.gd). Aucun noir sec : les bords sont en bruns de la palette.

Usage : python3 outils/assets_bronze.py   (depuis la racine du projet)
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import atelier_art as AA  # noqa: E402
from atelier_art import (RACINE, BOIS, CORDE, Toile, coords, decale, ellipse, erosions, finir, hache,  # noqa: E402
                         modele, poly, rgb, trait, galet)
import generer_assets  # noqa: E402
import icones_ressources  # noqa: E402

PAL_ANTIQ = os.path.join(RACINE, "data/palettes/antiquite.json")
_antiq = json.load(open(PAL_ANTIQ))
AA.PAL.update(_antiq["couleurs"])
for _n, _v in _antiq["couleurs"].items():
    generer_assets.P[_n] = tuple(int(_v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

BRONZE = ["bronze_1", "bronze_2", "bronze_3", "bronze_4", "bronze_5"]
CASSITERITE = ["brun_1", "gris_1", "brun_2", "gris_2", "gris_4"]
ECRITS = []          # chemins (sous assets/) des images qui emploient la palette de l'Antiquité


def ecrire(img, rel):
    chemin = os.path.join(RACINE, "assets", rel)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    img.save(chemin)
    if rel not in ECRITS:
        ECRITS.append(rel)


# ------------------------------------------------------------------ falaise de granite
GRANITE = {"nuit_1": "gris_1", "nuit_2": "gris_3", "ciel_1": "gris_4", "ciel_2": "gris_5",
           "pierre_1": "pierre_2", "pierre_2": "gris_5"}
GRAINS = {"pierre_2": "gris_1", "pierre_1": "brun_1", "nuit_1": "brun_1", "nuit_2": "brun_2",
          "ciel_1": "gris_2"}


def flanc_granite():
    """Trois rangées de la falaise de basalte (stérile, silex pauvre, silex riche), repeintes :
    granite clair moucheté de feldspath rosé et de mica noir, grains de cassitérite à la place
    des rognons de silex."""
    src = np.array(Image.open(os.path.join(RACINE, "assets/sprites/roches/flanc_sombre.png")).convert("RGBA"))
    fh = src.shape[0] // 7
    nom_de = {AA.PAL[k].lower(): k for k in AA.PAL}
    lignes = []
    for r in (0, 3, 4):
        bloc = src[r * fh:(r + 1) * fh].copy()
        grains = (bloc != src[0:fh]).any(2) if r else np.zeros(bloc.shape[:2], bool)
        out = bloc.copy()
        h, w = bloc.shape[:2]
        hs = hache(h, w, 77)
        for y in range(h):
            for x in range(w):
                p = bloc[y, x]
                if p[3] == 0:
                    continue
                nom = nom_de.get("%02x%02x%02x" % tuple(p[:3]), None)
                if nom is None:
                    continue
                if grains[y, x]:
                    nouveau = GRAINS.get(nom, nom)
                    if nom == "pierre_2" and hs[y, x] > .8:
                        nouveau = "gris_5"          # éclat gras de la cassitérite
                else:
                    nouveau = GRANITE.get(nom, nom)
                    if nom in ("nuit_2", "ciel_1") and hs[y, x] < .07:
                        nouveau = "peau_5"          # feldspath rosé
                    elif nom in ("nuit_2", "ciel_1", "pierre_1") and hs[y, x] > .95:
                        nouveau = "gris_1"          # mica noir
                out[y, x] = rgb(nouveau)
        lignes.append(out)
    ecrire(Image.fromarray(np.concatenate(lignes, 0), "RGBA"), "sprites/roches/flanc_granite.png")


# ------------------------------------------------------------------ icônes (20x20 pixels fins)
def ic_cassiterite(t):
    t.poly([(3, 13), (6, 6), (10, 4), (15, 6), (17, 12), (12, 17), (6, 16)], "gris_1")
    t.poly([(6, 7), (10, 5), (12, 9), (8, 11)], "gris_2")
    t.poly([(12, 9), (15, 7), (16, 12), (12, 14)], "brun_2")
    t.ligne((7, 7), (10, 6), "gris_5")
    t.px(14, 8, "ciel_4")
    t.px(8, 13, "gris_4")


def ic_bronze(t):
    t.poly([(2, 13), (5, 7), (15, 7), (18, 13)], "bronze_3")
    t.poly([(5, 7), (15, 7), (14, 9), (6, 9)], "bronze_4")
    t.ligne((6, 8), (12, 8), "bronze_5")
    t.rect(2, 13, 18, 15, "bronze_2")
    t.px(15, 12, "patine_2")


def ic_hache_bronze(t):
    t.membre((5, 18), (11, 3), 1.2, 1.2, "terre_3")
    t.poly([(9, 5), (15, 3), (18, 8), (16, 11), (10, 9)], "bronze_3")
    t.ligne((15, 4), (17, 9), "bronze_5")
    t.ligne((10, 8), (15, 10), "bronze_2")


def ic_pic_bronze(t):
    t.membre((6, 18), (11, 5), 1.2, 1.2, "terre_3")
    t.poly([(3, 6), (10, 3), (18, 6), (11, 7)], "bronze_3")
    t.ligne((4, 6), (10, 4), "bronze_5")
    t.ligne((11, 6), (17, 6), "bronze_2")


def ic_faucille_bronze(t):
    t.membre((4, 18), (8, 13), 1.2, 1.2, "terre_3")
    for k in range(9):
        a = math.pi * (1.0 - k * .1)
        x, y = 12 + 7 * math.cos(a), 11 - 7 * math.sin(a) * .9
        t.ellipse(x, y, 1.4, 1.4, "bronze_3")
    for k in range(1, 8):
        a = math.pi * (1.0 - k * .1)
        t.px(12 + 8 * math.cos(a), 11 - 8 * math.sin(a) * .9, "bronze_5")


ICONES = {"cassiterite": ic_cassiterite, "bronze": ic_bronze, "hache_bronze": ic_hache_bronze,
          "pic_bronze": ic_pic_bronze, "faucille_bronze": ic_faucille_bronze}


# ------------------------------------------------------------------ dessins sur la peau de l'atelier
def sol_cassiterite(g):
    t, rng = Toile(), np.random.RandomState(g)
    m = galet(t, rng, 20, 22, rng.uniform(9, 11), rng.uniform(7, 9), .35, 7)
    modele(t, m, CASSITERITE, g, .1)
    for i in range(5):                                   # faces de cristal qui brillent
        cx, cy = rng.uniform(14, 26), rng.uniform(17, 26)
        f = ellipse(t, cx, cy, .9, .6) & m
        t.peindre(f, "gris_4" if i % 2 else "gris_5")
    return finir(t, contour="brun_1")


def sol_bronze(g):
    t, rng = Toile(), np.random.RandomState(g)
    dessus = poly(t, [(7, 19), (11, 12), (31, 12), (35, 19)])
    flanc = poly(t, [(7, 19), (35, 19), (34, 26), (8, 26)])
    modele(t, flanc, BRONZE[:4], g, .06, base=1)
    modele(t, dessus, BRONZE, g, .04, base=3)
    t.peindre(dessus & ~decale(dessus, 0, t.k) & decale(dessus, 0, -t.k) & ~flanc, "bronze_5")
    y, x = coords(t)
    t.peindre((dessus | flanc) & (hache(t.h, t.w, g) < .025), "patine_2")
    return finir(t, contour="bronze_1")


def _lame(t, g, m):
    modele(t, m, BRONZE, g, .03, base=3)
    t.peindre(m & ~decale(m, t.k, t.k) & decale(m, -t.k, 0), "bronze_5")      # fil aiguisé


def sol_hache_bronze(g):
    t = Toile()
    AA._hampe(t, g, (6, 36), (20, 6), 3.4)
    lame = poly(t, [(17, 7), (30, 3), (36, 12), (31, 18), (19, 13)])
    _lame(t, g, lame)
    lig = trait(t, [(16, 6), (21, 12)], 3)
    modele(t, lig, CORDE, g, .05)
    return finir(t)


def sol_pic_bronze(g):
    t = Toile()
    AA._hampe(t, g, (10, 37), (21, 9), 3.2)
    tete = poly(t, [(4, 12), (20, 6), (37, 11), (21, 12)])
    _lame(t, g, tete)
    return finir(t)


def sol_faucille_bronze(g):
    t = Toile()
    AA._hampe(t, g, (4, 36), (13, 24), 3.6)
    pts = [(21 + 15 * math.cos(math.pi * (1.0 - k * .1)), 24 - 16 * math.sin(math.pi * (1.0 - k * .1)) * .85)
           for k in range(10)]
    lame = trait(t, pts, 3.4)
    _lame(t, g, lame)
    return finir(t)


AU_SOL = {"cassiterite": (sol_cassiterite, 3), "bronze": (sol_bronze, 2), "hache_bronze": (sol_hache_bronze, 2),
          "pic_bronze": (sol_pic_bronze, 2), "faucille_bronze": (sol_faucille_bronze, 2)}


def au_sol():
    chemins, petits = {}, {}
    for res, (f, n) in AU_SOL.items():
        chemins[res] = []
        for v in range(n):
            rel = "props/atelier/%s_%d.png" % (res, v)
            ecrire(f(1000 + v * 37 + len(res)).image(), rel)
            chemins[res].append(rel)
        k, AA.K = AA.K, 2
        petits[res] = "props/atelier/petit/%s.png" % res
        ecrire(f(1000 + len(res)).image(), petits[res])
        AA.K = k
    for fic in ("data/ressources/minage.json", "data/ressources/antiquite.json"):
        chemin = os.path.join(RACINE, fic)
        d = json.load(open(chemin))
        for rid, r in d["ressources"].items():
            if rid in chemins:
                r["au_sol"] = chemins[rid]
                r["au_sol_petit"] = petits[rid]
        open(chemin, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")


# ------------------------------------------------------------------ interface : métal et tissu
def _laine(t, m, x, y, graine=0):
    """Sergé de laine teinte à la guède : côtes en diagonale d'un pixel (période 4)."""
    t.peindre(m, "guede_1")
    t.peindre(m & (((x + y) % 4) == 0), "guede_2")
    t.peindre(m & (hache(t.h, t.w, 300 + graine) < .015), "guede_3")


def _lin(t, m, x, y, graine=0, clair=False):
    """Toile de lin écru : armure toile (fils croisés tous les 2 pixels), quelques fils plus clairs."""
    t.peindre(m, "lin_3" if not clair else "lin_4")
    t.peindre(m & ((x % 2) == (y % 2)) & ((x % 4) < 2), "lin_2" if not clair else "lin_3")
    t.peindre(m & (hache(t.h, t.w, 400 + graine) < .01), "lin_4" if not clair else "lin_2")


def _rivet(t, cx, cy, r=2.2):
    t.peindre(ellipse(t, cx + .6, cy + .7, r, r), "bronze_1")
    modele(t, ellipse(t, cx, cy, r, r), ["bronze_2", "bronze_3", "bronze_4", "bronze_5"], int(cx * 7 + cy), 0)


def _coins_arrondis(m, n, r):
    y, x = np.mgrid[0:n, 0:n]
    for (cx, cy) in ((r, r), (n - 1 - r, r), (r, n - 1 - r), (n - 1 - r, n - 1 - r)):
        dans = (np.abs(x - cx) <= r) & (np.abs(y - cy) <= r) & (np.sign(x - cx) == np.sign(n / 2 - cx) * -1) \
            & (np.sign(y - cy) == np.sign(n / 2 - cy) * -1) & (np.hypot(x - cx, y - cy) > r + .3)
        m &= ~dans
    return m


def panneau_laine():
    """Petit panneau (32x32, marges de 8 pixels) : laine sombre bordée d'une bande de bronze,
    rivets aux coins (non utilisé depuis les fenêtres de 96 pixels ; gardé pour un cartouche)."""
    n = 32
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    tout = _coins_arrondis(np.ones((n, n), bool), n, 3)
    d = erosions(tout, 8)
    _laine(t, tout & (d > 3), x, y)
    bande = tout & (d <= 3)
    t.peindre(bande, "bronze_2")
    t.peindre(bande & (d == 2) & ((x < n / 2) & (y < n / 2) | (y < 4) | (x < 4)), "bronze_3")
    t.peindre(bande & (d == 1), "bronze_1")
    t.peindre(tout & (d == 4) & (((x + y) % 2) == 0), "lin_1")        # ourlet cousu au lin
    for (cx, cy) in ((4.5, 4.5), (n - 5.5, 4.5), (4.5, n - 5.5), (n - 5.5, n - 5.5)):
        t.peindre(ellipse(t, cx, cy, 1.4, 1.4), "bronze_4")
        t.peindre(ellipse(t, cx - .4, cy - .4, .6, .6), "bronze_5")
    return t


def bouton_bronze(presse=False):
    """Bouton (32x32, marges de 8) : plaque de bronze bombée, liseré sombre, rivets aux coins.
    Enfoncé, la lumière passe en bas à droite."""
    n = 32
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    tout = _coins_arrondis(np.ones((n, n), bool), n, 3)
    d = erosions(tout, 8)
    t.peindre(tout, "bronze_2" if not presse else "bronze_1")
    haut = (x + y) < n
    clair, sombre = ("bronze_3", "bronze_1") if not presse else ("bronze_1", "bronze_2")
    t.peindre(tout & (d >= 2) & (d <= 3) & haut, clair)
    t.peindre(tout & (d >= 2) & (d <= 3) & ~haut, sombre)
    t.peindre(tout & (d == 1), "bronze_1")
    t.peindre(tout & (d > 3) & (hache(n, n, 5 + presse) < .03), "bronze_3")
    for (cx, cy) in ((5, 5), (n - 6, 5), (5, n - 6), (n - 6, n - 6)):
        t.peindre(ellipse(t, cx, cy, 1.2, 1.2), "bronze_4" if not presse else "bronze_3")
    return t


def laine_fond(n=256):
    """Fond répétable (256x256) de l'atelier et de l'arbre : couverture de laine sombre à
    carreaux, rayures guède et garance (tissus à carreaux de Hallstatt). Périodes diviseurs de 256."""
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    tout = np.ones((n, n), bool)
    _laine(t, tout, x, y)
    for coord in (x, y):
        t.peindre(tout & ((coord % 64) < 8) & (((x + y) % 4) != 0), "guede_2")
        t.peindre(tout & ((coord % 64) == 3), "garance_1")
        t.peindre(tout & ((coord % 128) == 40) & (((x + y) % 2) == 0), "garance_1")
    t.peindre(tout & ((x % 64) < 8) & ((y % 64) < 8) & (((x + y) % 2) == 0), "guede_3")
    return t


def _bande_tissee(t, m, d, x, y, e0, e1, pas):
    """Galon tissé le long du bord, entre les distances e0 et e1 : garance, losanges de lin."""
    b = m & (d >= e0) & (d < e1)
    t.peindre(b, "garance_1")
    mil = (e0 + e1 - 1) / 2
    u = np.where(np.minimum(x, t.w - 1 - x) < np.minimum(y, t.h - 1 - y), y, x)
    losange = (np.abs((u % pas) - pas / 2) + np.abs(d - mil)) <= (e1 - e0) / 2 - 1
    t.peindre(b & losange, "garance_2")
    t.peindre(b & losange & ((np.abs((u % pas) - pas / 2) + np.abs(d - mil)) <= 1), "lin_4")
    t.peindre(m & ((d == e0 - 1) | (d == e1)), "guede_2")


def lin9(n, marge, pas, clair, galon):
    """Toile de lin tendue (9 tranches) : ourlet roulé, galon tissé, et aux coins une agrafe de
    bronze à spirale qui la tient. Centre et bords répétables (périodes diviseurs de n - 2*marge)."""
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    bord0 = 10
    m = (x >= bord0) & (x < n - bord0) & (y >= bord0) & (y < n - bord0)
    t.a[(decale(m, 2, 3) | decale(m, 1, 2)) & ~m] = rgb("guede_1")
    d = erosions(m, 30)
    _lin(t, m, x, y, clair=clair)
    t.peindre(m & (d < 2), "lin_1")
    t.peindre(m & (d >= 2) & (d < 4), "lin_2")
    if galon:
        _bande_tissee(t, m, d, x, y, 7, 14, pas)
    else:
        t.peindre(m & ((d == 7) | (d == 8)), "guede_2")
        t.peindre(m & (d == 10) & ((((x + y) // 2) % 2) == 0), "garance_2")
    for (cx, cy) in ((bord0 + 6, bord0 + 6), (n - bord0 - 7, bord0 + 6), (bord0 + 6, n - bord0 - 7), (n - bord0 - 7, n - bord0 - 7)):
        _agrafe(t, cx, cy)
    return t


def nappe_lin(w=720, h=432, x0=84, y0=56):
    """Atelier de l'âge du bronze : une toile de lin posée à plat (même taille que la peau de bête
    de la préhistoire, data/ambiance « atelier » : la zone où l'on pose reste au même endroit),
    ourlet roulé, galon guède et garance, poids de bronze à spirale aux quatre coins."""
    t = Toile(w, h, 1)
    y, x = np.mgrid[0:h, 0:w]
    m = (x >= x0) & (x < w - x0) & (y >= y0) & (y < h - y0)
    t.a[(decale(m, 4, 5) | decale(m, 2, 3)) & ~m] = rgb("guede_1")
    d = erosions(m, 30)
    _lin(t, m, x, y)
    t.peindre(m & (d < 2), "lin_1")
    t.peindre(m & (d >= 2) & (d < 4), "lin_2")
    _bande_tissee(t, m, d, x, y, 8, 16, 16)
    for (cx, cy) in ((x0 + 6, y0 + 6), (w - x0 - 7, y0 + 6), (x0 + 6, h - y0 - 7), (w - x0 - 7, h - y0 - 7)):
        _agrafe(t, cx, cy, 11)
    return t


def _agrafe(t, cx, cy, r=9):
    t.peindre(ellipse(t, cx + 1, cy + 1.5, r, r), "bronze_1")
    modele(t, ellipse(t, cx, cy, r, r), BRONZE, int(cx + cy), .03)
    for k in range(46):                    # spirale gravée
        a = k * 0.42
        rr = 0.6 + k * 0.15
        px, py = int(round(cx + rr * math.cos(a))), int(round(cy + rr * math.sin(a)))
        if 0 <= px < t.w and 0 <= py < t.h:
            t.a[py, px] = rgb("bronze_1")
    for k in range(6):
        a = k * math.tau / 6
        px, py = int(round(cx + (r - 1.5) * math.cos(a))), int(round(cy + (r - 1.5) * math.sin(a)))
        t.a[py, px] = rgb("bronze_5")


def cadre_bronze():
    """Cadre (72x72, coins et bords de 24 pixels) : quatre barres de bronze fondu, filet de
    patine vert-de-gris, rivets tous les 24 pixels, plaques à spirale aux coins."""
    c = 72
    t = Toile(c, c, 1)
    y, x = np.mgrid[0:c, 0:c]
    lo, hi = 8, 16
    horiz = ((y >= lo) & (y < hi)) | ((y >= c - hi) & (y < c - lo))
    vert = ((x >= lo) & (x < hi)) | ((x >= c - hi) & (x < c - lo))
    for m, axe, prof in ((horiz, x, y), (vert, y, x)):
        dans = np.where(prof >= c - hi, prof - (c - hi), prof - lo)
        ton = np.select([dans < 1, dans < 3, dans < 6, dans < 7], [1, 4, 3, 2], 0)
        for i, nom in enumerate(BRONZE):
            t.peindre(m & (ton == i), nom)
        t.peindre(m & (dans == 5) & ((axe % 6) < 2), "patine_1")
        riv = m & (np.abs((axe % 24) - 12) < 2) & (np.abs(dans - 3.5) < 2)
        t.peindre(riv, "bronze_5")
        t.peindre(riv & decale(riv, -1, -1) & ~decale(riv, 1, 1), "bronze_2")
    for (cx, cy) in ((12, 12), (c - 13, 12), (12, c - 13), (c - 13, c - 13)):
        carre = (np.abs(x - cx) <= 8) & (np.abs(y - cy) <= 8)
        t.peindre(carre, "bronze_2")
        t.peindre(carre & ((np.abs(x - cx) == 8) | (np.abs(y - cy) == 8)), "bronze_1")
        _agrafe(t, cx, cy, 6)
    return t


def medaillon_bronze():
    """Médaillon d'un savoir (48x48) : anneau de bronze coulé, cordon torsadé en relief, quatre
    rivets ; patine aux creux. Le creux central reste transparent (couleur de la branche)."""
    n = 48
    t = Toile(n, n, 1)
    c = n / 2 - .5
    y, x = np.mgrid[0:n, 0:n]
    r = np.hypot(x - c, y - c)
    anneau = (r <= 22.5) & (r > 15.5)
    t.a[(decale(anneau, 1, 2) | decale(anneau, 2, 2)) & ~anneau & (r > 15.5)] = rgb("bronze_1")
    modele(t, anneau, BRONZE, 11, .04)
    t.peindre(anneau & (r > 21.6), "bronze_1")
    t.peindre(anneau & (r <= 16.4), "bronze_2")
    ang = np.arctan2(y - c, x - c)
    torsade = anneau & (np.abs(r - 19) < 1.2) & (((ang * 36 / math.tau) % 1) < .5)
    t.peindre(torsade, "bronze_5")
    t.peindre(anneau & (np.abs(r - 17.3) < .6) & (hache(n, n, 3) < .3), "patine_2")
    for k in range(4):
        a = k * math.tau / 4 - math.pi / 2
        _rivet(t, c + 19 * math.cos(a), c + 19 * math.sin(a), 2.4)
    return t


def motif_spirales():
    """Spirales courantes de l'âge du bronze (rasoirs et ceintures du Nord), tissées en lin plus
    foncé sur la toile : ton très doux, le motif reste derrière l'arbre."""
    n = 96
    t = Toile(n, n, 1)
    for (cx, cy, sens) in ((30, 48, 1), (66, 48, -1)):
        for k in range(130):
            a = k * .2 * sens
            rr = 1 + k * .14
            px, py = cx + rr * math.cos(a), cy + rr * math.sin(a)
            t.peindre(ellipse(t, px, py, 1.3, 1.3), "lin_2")
    t.peindre(trait(t, [(30 + 19, 48 - 4), (66 - 19, 48 + 4)], 2), "lin_2")
    return t


def motif_soleil():
    """Disque solaire et croissant de lune, comme sur les disques de bronze (Nebra), en lin foncé."""
    w, h = 160, 96
    t = Toile(w, h, 1)
    t.peindre(ellipse(t, 52, 48, 20, 20), "lin_2")
    for k in range(16):
        a = k * math.tau / 16
        t.peindre(trait(t, [(52 + 25 * math.cos(a), 48 + 25 * math.sin(a)), (52 + 31 * math.cos(a), 48 + 31 * math.sin(a))], 2), "lin_2")
    lune = ellipse(t, 118, 44, 18, 18) & ~ellipse(t, 126, 38, 16, 16)
    t.peindre(lune, "lin_2")
    for (sx, sy) in ((96, 20), (140, 76), (104, 80), (86, 64), (146, 22)):
        t.peindre(ellipse(t, sx, sy, 1.8, 1.8), "lin_2")
    return t


def fenetre_laine():
    """Fenêtre (96x96, marges de 28 pixels) : même habit que le sac, laine teinte bordée de bronze
    riveté, ourlet de lin et bossettes à spirale aux coins."""
    return sac_laine(96, 6)


def bulle_laine():
    """Infobulle (24x24, marges de 8) : laine sombre sertie d'un fil de bronze."""
    n = 24
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    tout = _coins_arrondis(np.ones((n, n), bool), n, 3)
    d = erosions(tout, 8)
    _laine(t, tout, x, y)
    t.peindre(tout & (d < 2), "bronze_2")
    t.peindre(tout & (d == 0 + 1) & ((x + y) < n), "bronze_4")
    t.peindre(tout & (d == 0), "bronze_1")
    return t


def sac_laine(n=88, r_coin=5):
    """Panneau du sac (88x88, marges de 28 pixels) : laine teinte, bande de bronze rivetée, ourlet
    de lin et quatre bossettes à spirale aux coins."""
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    tout = _coins_arrondis(np.ones((n, n), bool), n, r_coin)
    d = erosions(tout, 30)
    _laine(t, tout, x, y)
    bande = tout & (d >= 2) & (d < 8)
    t.peindre(bande, "bronze_2")
    t.peindre(bande & (d == 3), "bronze_3")
    t.peindre(bande & (d == 7), "bronze_1")
    t.peindre(tout & (d < 2), "bronze_1")
    u = np.where(np.minimum(x, n - 1 - x) < np.minimum(y, n - 1 - y), y, x)
    t.peindre(bande & (d == 5) & ((u % 8) == 4), "bronze_5")                   # rivets
    t.peindre(tout & (d == 11) & (((u // 2) % 2) == 0), "lin_2")               # ourlet cousu
    for (cx, cy) in ((12, 12), (n - 13, 12), (12, n - 13), (n - 13, n - 13)):
        _agrafe(t, cx, cy, 8)
    return t


def case_bronze(choisie=False):
    """Case du sac (24x24, marges de 8) : creux de laine sombre serti d'un fil de bronze ;
    choisie : sertissage doré."""
    n = 24
    t = Toile(n, n, 1)
    y, x = np.mgrid[0:n, 0:n]
    tout = _coins_arrondis(np.ones((n, n), bool), n, 2)
    d = erosions(tout, 8)
    t.peindre(tout, "guede_1")
    t.peindre(tout & (d > 3) & (((x + y) % 4) == 0), "brun_2")
    t.peindre(tout & (d < 3), "bronze_4" if choisie else "bronze_2")
    t.peindre(tout & (d == 0 + 1) & ((x + y) < n), "bronze_5" if choisie else "bronze_3")
    t.peindre(tout & (d == 3), "bronze_1")
    return t


def frise_spirale():
    """Frise (16x12, répétée en ligne) : vague courante de bronze sur un fil."""
    t = Toile(16, 12, 1)
    t.peindre(trait(t, [(0, 6), (16, 6)], 1), "bronze_2")
    pts = [(k / 2, 6 - 3.2 * math.sin(k / 2 * math.tau / 16)) for k in range(33)]
    t.peindre(trait(t, pts, 2), "bronze_4")
    t.peindre(ellipse(t, 4, 3, 1, 1), "bronze_5")
    return t


def cordon_laine():
    """Cordon (8x4, répété) : laine torse, deux brins garance."""
    t = Toile(8, 4, 1)
    y, x = np.mgrid[0:4, 0:8]
    tout = np.ones((4, 8), bool)
    brin = ((x + y) % 4) < 2
    t.peindre(tout & brin, "garance_2")
    t.peindre(tout & ~brin, "garance_1")
    return t


def interface():
    ecrire(fenetre_laine().image(), "ui/antiquite/fenetre_laine.png")
    ecrire(bulle_laine().image(), "ui/antiquite/bulle_laine.png")
    ecrire(bouton_bronze().image(), "ui/antiquite/bouton_bronze.png")
    ecrire(bouton_bronze(True).image(), "ui/antiquite/bouton_bronze_presse.png")
    ecrire(laine_fond().image(), "ui/antiquite/laine.png")
    ecrire(nappe_lin().image(), "ui/antiquite/atelier_lin.png")
    ecrire(lin9(256, 40, 16, True, True).image(), "ui/antiquite/arbre_lin.png")
    ecrire(finir(cadre_bronze(), contour="bronze_1", ombre=False).image(), "ui/antiquite/cadre_bronze.png")
    ecrire(medaillon_bronze().image(), "ui/antiquite/medaillon_bronze.png")
    ecrire(motif_spirales().image(), "ui/antiquite/motif_spirales.png")
    ecrire(motif_soleil().image(), "ui/antiquite/motif_soleil.png")
    ecrire(sac_laine().image(), "ui/antiquite/sac_laine.png")
    ecrire(case_bronze().image(), "ui/antiquite/case_bronze.png")
    ecrire(case_bronze(True).image(), "ui/antiquite/case_bronze_choisie.png")
    ecrire(frise_spirale().image(), "ui/antiquite/frise_spirale.png")
    ecrire(cordon_laine().image(), "ui/antiquite/cordon_laine.png")


def main():
    flanc_granite()
    for nom, dessin in ICONES.items():
        img = icones_ressources.icone(dessin)
        ecrire(img, "ui/ressources/%s.png" % nom)
    au_sol()
    interface()
    # seules ces images peuvent employer les couleurs propres de l'Antiquité
    # (en gardant celles d'autres outils, comme outils/assets_antiquite.py)
    _antiq["assets"] = sorted(set(ECRITS) | set(json.load(open(PAL_ANTIQ)).get("assets", [])))
    open(PAL_ANTIQ, "w").write(json.dumps(_antiq, ensure_ascii=False, indent=2) + "\n")
    print("%d images écrites" % len(ECRITS))


if __name__ == "__main__":
    main()
