#!/usr/bin/env python3
"""Suite de l'âge du bronze et âge du fer : tout ce qu'il faut dessiner (docs/antiquite.md).

- Dessins PixelLab (outils/pixellab/antiquite_pl.py, bruts dans outils/pixellab/bruts/antiquite/) :
  caravanes de marchands d'étain (3 variantes), comptoir, charrettes (vide et chargée), canal
  d'irrigation, bas fourneau, four de fondeur redessiné, scories du fondeur (trace du passage
  d'âge, 2 variantes) et les objets posés sur la peau de l'atelier (roue, tablette d'argile,
  hématite, fer, hache et pic de fer, lingots de bronze), deux variantes chacun.
- Famille de couleurs PixelLab de l'Antiquité (data/palettes/antiquite_pixellab.json) : les teintes
  les plus fréquentes des bruts (k-moyennes en Lab), jamais proches de l'orange du feu. Seuls les
  assets listés dans « assets » peuvent l'employer (tests/test_assets.gd). Chaque dessin est ramené
  aux couleurs permises : préhistoire (hors feu) + Antiquité + cette famille.
- Dessinés ici, en pixels : la falaise d'hématite (filon de fer, d'après la falaise de basalte) et
  les icônes 20x20 des nouvelles ressources.

Tailles : un brut PixelLab est déjà à la résolution d'art (2 pixels par unité du monde) ; les grands
bâtiments trop hauts pour un humain sont réduits (facteur dans OBJETS) puis requantifiés.
Usage : python3 outils/assets_antiquite.py   (depuis la racine du projet)
"""
import colorsys
import math
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
import assets_bronze as AB  # noqa: E402
import atelier_art as AA  # noqa: E402
from atelier_art import RACINE, hache, rgb  # noqa: E402
import icones_ressources  # noqa: E402

BRUTS = os.path.join(ICI, "pixellab", "bruts", "antiquite")
PAL_PL = os.path.join(RACINE, "data", "palettes", "antiquite_pixellab.json")
NB = 64

# id -> (brut, réduction, chemin sous assets/)
OBJETS = {
    "caravane_marchande_1": ("caravane_0", 1.0, "sprites/antiquite/caravane_marchande_1.png"),
    "caravane_marchande_2": ("caravane_1", 1.0, "sprites/antiquite/caravane_marchande_2.png"),
    "caravane_marchande_3": ("caravane_2", 1.0, "sprites/antiquite/caravane_marchande_3.png"),
    "comptoir": ("caravane_3", 0.8, "sprites/antiquite/comptoir.png"),
    "charrette": ("batiments_0", 0.8, "sprites/antiquite/charrette.png"),
    "charrette_bois": ("batiments_1", 0.8, "sprites/antiquite/charrette_bois.png"),
    "canal": ("batiments_2", 0.9, "sprites/antiquite/canal.png"),
    "bas_fourneau": ("batiments_3", 0.7, "sprites/antiquite/bas_fourneau.png"),
    "four_fondeur": ("petits_14", 1.0, "sprites/camp/four_fondeur.png"),
    "scories_1": ("petits_12", 0.7, "sprites/antiquite/scories_fondeur_1.png"),
    "scories_2": ("petits_13", 0.7, "sprites/antiquite/scories_fondeur_2.png"),
}
# ressource -> bruts (80 px) posés sur la peau de l'atelier
AU_SOL = {"roue": ["petits_0", "petits_1"], "tablette_argile": ["petits_2", "petits_3"],
          "hematite": ["petits_4", "petits_5"], "fer": ["petits_6", "petits_7"],
          "hache_fer": ["petits_8", "petits_9"], "pic_fer": ["petits_10", "petits_11"]}
ECRITS_PL = []


# ------------------------------------------------------------------ couleurs
def lab(a):
    c = np.asarray(a, dtype=np.float64) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def _hex(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


PREHISTO = json.load(open(os.path.join(RACINE, "data/palettes/prehistoire.json")))
FEU = [_hex(PREHISTO["couleurs"][n]) for n in PREHISTO["reservees_feu"]]


def est_feu(p):
    h, s, v = colorsys.rgb_to_hsv(*[x / 255 for x in p])
    if 0.0 <= h <= 0.13 and s > 0.55 and v > 0.55:
        return True
    return float(np.min(np.linalg.norm(lab(np.array(FEU)) - lab(np.array(p)), axis=1))) < 14


def brut(nom):
    return Image.open(os.path.join(BRUTS, nom + ".png")).convert("RGBA")


def famille():
    """Les NB teintes les plus représentatives des bruts, hors feu (k-moyennes en Lab)."""
    px = []
    for f in sorted(os.listdir(BRUTS)):
        a = np.asarray(Image.open(os.path.join(BRUTS, f)).convert("RGBA")).reshape(-1, 4)
        px.append(a[a[:, 3] > 128, :3])
    px = np.concatenate(px)
    uniq, nb = np.unique(px, axis=0, return_counts=True)
    garde = np.array([not est_feu(tuple(p)) for p in uniq])
    uniq, nb = uniq[garde], nb[garde]
    L = lab(uniq)
    rng = np.random.default_rng(7)
    c = L[rng.choice(len(L), NB, replace=False, p=nb / nb.sum())]
    for _ in range(25):
        d = ((L[:, None, :] - c[None]) ** 2).sum(-1)
        k = d.argmin(1)
        for j in range(NB):
            m = k == j
            if m.any():
                c[j] = (L[m] * nb[m, None]).sum(0) / nb[m].sum()
    # chaque centre devient la vraie couleur la plus proche (pas de teinte inventée)
    d = ((L[:, None, :] - c[None]) ** 2).sum(-1)
    choisis = sorted({tuple(int(v) for v in uniq[d[:, j].argmin()]) for j in range(NB)})
    return ["%02x%02x%02x" % p for p in choisis if not est_feu(p)]


def permises(fam):
    cs = [v for n, v in PREHISTO["couleurs"].items() if n not in PREHISTO["reservees_feu"]]
    cs += list(json.load(open(AB.PAL_ANTIQ))["couleurs"].values())
    cs += fam
    rgbs = np.array([_hex(c) for c in cs])
    return rgbs, lab(rgbs)


def quantifier(img, pal):
    rgbs, L = pal
    a = np.asarray(img.convert("RGBA")).copy()
    m = a[..., 3] > 128
    px = a[m][:, :3]
    uniq, inv = np.unique(px, axis=0, return_inverse=True)
    idx = ((lab(uniq)[:, None, :] - L[None]) ** 2).sum(-1).argmin(1)
    a[m, :3] = rgbs[idx][inv.reshape(-1)]
    a[m, 3] = 255
    a[~m] = 0
    return Image.fromarray(a, "RGBA")


def recadrer(img, mult=4, base=True):
    """Coupe au contenu ; largeur et hauteur multiples de 4 ; le pied reste en bas au centre."""
    bb = img.getbbox()
    img = img.crop(bb)
    w = (img.width + mult - 1) // mult * mult
    h = (img.height + mult - 1) // mult * mult
    out = Image.new("RGBA", (w, h))
    out.paste(img, ((w - img.width) // 2, h - img.height if base else (h - img.height) // 2))
    return out


def reduire(img, f):
    if f >= 1.0:
        return img
    a = np.asarray(img).astype(np.float64)
    # prémultiplié pour que les bords transparents ne déteignent pas
    a[..., :3] *= a[..., 3:] / 255.0
    pm = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")
    w, h = round(img.width * f), round(img.height * f)
    r = np.asarray(pm.resize((w, h), Image.BOX)).astype(np.float64)
    al = r[..., 3:]
    r[..., :3] = np.where(al > 0, r[..., :3] * 255.0 / np.maximum(al, 1), 0)
    return Image.fromarray(r.clip(0, 255).astype(np.uint8), "RGBA")


def ecrire_pl(img, rel):
    chemin = os.path.join(RACINE, "assets", rel)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    img.save(chemin)
    if rel not in ECRITS_PL:
        ECRITS_PL.append(rel)


# ------------------------------------------------------------------ falaise d'hématite
HEMATITE_ROCHE = {"nuit_1": "roux_1", "nuit_2": "roux_2", "ciel_1": "roux_3", "ciel_2": "peau_4",
                  "pierre_1": "roux_3", "pierre_2": "roux_4", "roche_ombre": "roux_2", "gris_3": "roux_3",
                  "gris_2": "roux_2", "gris_4": "peau_4", "gris_5": "roux_5"}
HEMATITE_GRAINS = {"pierre_2": "gris_2", "pierre_1": "gris_1", "nuit_1": "brun_1", "nuit_2": "gris_1",
                   "ciel_1": "gris_2", "ciel_2": "gris_2", "roche_ombre": "gris_1", "gris_5": "gris_2", "gris_4": "gris_2"}


def flanc_hematite():
    """Falaise de basalte repeinte en grès ferrugineux rouge sombre, rognons d'hématite gris acier
    aux reflets métalliques à la place des rognons de silex (stérile, pauvre, riche)."""
    src = np.array(Image.open(os.path.join(RACINE, "assets/sprites/roches/flanc_sombre.png")).convert("RGBA"))
    fh = src.shape[0] // 7
    nom_de = {v.lower(): k for k, v in PREHISTO["couleurs"].items()}
    lignes = []
    for r in (0, 3, 4):
        bloc = src[r * fh:(r + 1) * fh].copy()
        grains = (bloc != src[0:fh]).any(2) if r else np.zeros(bloc.shape[:2], bool)
        out = bloc.copy()
        h, w = bloc.shape[:2]
        hs = hache(h, w, 91)
        for y in range(h):
            for x in range(w):
                p = bloc[y, x]
                if p[3] == 0:
                    continue
                nom = nom_de.get("%02x%02x%02x" % tuple(p[:3]))
                if nom is None:
                    continue
                if grains[y, x]:
                    nouveau = HEMATITE_GRAINS.get(nom, nom)
                    if hs[y, x] > .92:
                        nouveau = "gris_4"          # éclat métallique de l'hématite
                else:
                    nouveau = HEMATITE_ROCHE.get(nom, nom)
                    if hs[y, x] < .05:
                        nouveau = "terre_3"         # veine d'ocre jaune
                    elif hs[y, x] > .96:
                        nouveau = "gris_2"          # petit rognon dans la roche
                out[y, x] = rgb(nouveau)
        lignes.append(out)
    AB.ecrire(Image.fromarray(np.concatenate(lignes, 0), "RGBA"), "sprites/roches/flanc_hematite.png")


# ------------------------------------------------------------------ icônes 20x20
def ic_roue(t):
    t.ellipse(10, 10, 8, 8, "terre_1")
    t.ellipse(10, 10, 7, 7, "terre_3")
    t.rect(3, 7, 17, 7, "terre_2")
    t.rect(3, 13, 17, 13, "terre_2")
    t.ligne((5, 5), (8, 4), "terre_4")
    t.ellipse(10, 10, 2, 2, "terre_1")
    t.px(10, 10, "brun_1")


def ic_tablette(t):
    t.poly([(4, 3), (16, 3), (17, 17), (3, 17)], "sable_1")
    t.poly([(5, 4), (15, 4), (16, 16), (4, 16)], "sable_2")
    for y in (6, 9, 12, 15):
        for x in range(6, 15, 3):
            t.px(x, y, "terre_2")
            t.px(x + 1, y, "sable_1")
    t.ligne((5, 4), (14, 4), "sable_3")


def ic_hematite(t):
    t.poly([(3, 13), (5, 7), (10, 4), (16, 6), (17, 13), (11, 17), (5, 16)], "roux_2")
    t.poly([(5, 8), (10, 5), (12, 9), (7, 11)], "gris_3")
    t.poly([(12, 9), (16, 7), (16, 12), (12, 14)], "roux_3")
    t.ligne((7, 7), (10, 6), "gris_5")
    t.px(14, 8, "gris_5")
    t.px(8, 14, "fruit_1")


def ic_fer(t):
    t.ellipse(10, 11, 8, 6, "gris_1")
    t.ellipse(10, 10, 7, 5, "gris_2")
    for (x, y) in ((6, 9), (9, 8), (13, 10), (11, 12), (7, 12), (14, 8)):
        t.px(x, y, "gris_1")
    t.ligne((6, 7), (11, 6), "gris_4")
    t.px(12, 6, "gris_5")


def ic_hache_fer(t):
    t.membre((5, 18), (11, 3), 1.2, 1.2, "terre_3")
    t.poly([(9, 5), (15, 3), (18, 8), (16, 11), (10, 9)], "gris_2")
    t.ligne((15, 4), (17, 9), "gris_5")
    t.ligne((10, 8), (15, 10), "gris_1")


def ic_pic_fer(t):
    t.membre((6, 18), (11, 5), 1.2, 1.2, "terre_3")
    t.poly([(3, 6), (10, 3), (18, 6), (11, 7)], "gris_2")
    t.ligne((4, 6), (10, 4), "gris_4")
    t.ligne((11, 6), (17, 6), "gris_1")


ICONES = {"roue": ic_roue, "tablette_argile": ic_tablette, "hematite": ic_hematite, "fer": ic_fer,
          "hache_fer": ic_hache_fer, "pic_fer": ic_pic_fer}


# ------------------------------------------------------------------ habillage de l'âge du fer
# L'âge du fer (Hallstatt, La Tène) : fer forgé gris sombre au lieu du bronze doré, laine teinte à la
# garance (rouge brun) au lieu de la guède, rouille au lieu de la patine, triskèle celte. Chaque image
# de l'habillage du bronze est repeinte couleur par couleur (mêmes tailles, mêmes marges).
FER = {"bronze_1": "gris_1", "bronze_2": "gris_2", "bronze_3": "gris_3", "bronze_4": "gris_4", "bronze_5": "gris_5",
       "patine_1": "roux_2", "patine_2": "roux_4", "guede_1": "peau_1", "guede_2": "garance_1",
       "guede_3": "garance_2", "garance_1": "guede_2", "garance_2": "guede_3"}
HABILLAGE_FER = {"fenetre_laine": "fenetre_fer", "bulle_laine": "bulle_fer", "bouton_bronze": "bouton_fer",
                 "bouton_bronze_presse": "bouton_fer_presse", "laine": "laine_garance", "atelier_lin": "atelier_lin_fer",
                 "arbre_lin": "arbre_lin_fer", "cadre_bronze": "cadre_fer", "medaillon_bronze": "medaillon_fer",
                 "motif_soleil": "motif_soleil", "sac_laine": "sac_fer", "case_bronze": "case_fer",
                 "case_bronze_choisie": "case_fer_choisie", "frise_spirale": "frise_fer", "cordon_laine": "cordon_fer"}


def repeindre(img, table):
    pal = dict(PREHISTO["couleurs"])
    pal.update(json.load(open(AB.PAL_ANTIQ))["couleurs"])
    a = np.asarray(img.convert("RGBA")).copy()
    sortie = a.copy()
    for src, dst in table.items():
        r = np.array(_hex(pal[src]))
        m = (a[..., :3] == r).all(-1) & (a[..., 3] > 0)
        sortie[m, :3] = _hex(pal[dst])
    return Image.fromarray(sortie, "RGBA")


def motif_triskele():
    """Triskèle de La Tène (trois spirales tournant autour d'un centre), tissé en lin plus foncé."""
    n = 96
    t = AA.Toile(n, n, 1)
    import math
    for b in range(3):
        a0 = b * math.tau / 3
        cx, cy = 48 + 17 * math.cos(a0), 48 + 17 * math.sin(a0)
        for k in range(90):
            a = a0 + math.pi + k * .16
            rr = 1 + k * .14
            t.peindre(AA.ellipse(t, cx + rr * math.cos(a), cy + rr * math.sin(a), 1.3, 1.3), "lin_2")
    t.peindre(AA.ellipse(t, 48, 48, 3, 3), "lin_2")
    return t


def habillage_fer():
    for src, dst in HABILLAGE_FER.items():
        img = Image.open(os.path.join(RACINE, "assets/ui/antiquite/%s.png" % src))
        AB.ecrire(repeindre(img, FER), "ui/fer/%s.png" % dst)
    AB.ecrire(motif_triskele().image(), "ui/fer/motif_triskele.png")


# Antiquité classique (étape « alphabet ») : cadre de marbre, laine devenue terre cuite, motifs de
# vase à figures noires, méandre grec
CLASSIQUE = {"bronze_1": "gris_2", "bronze_2": "gris_3", "bronze_3": "gris_4", "bronze_4": "gris_5", "bronze_5": "ciel_4",
             "patine_1": "terre_1", "patine_2": "terre_2", "guede_1": "terre_1", "guede_2": "terre_2",
             "guede_3": "terre_3", "garance_1": "nuit_1", "garance_2": "nuit_2"}
HABILLAGE_CLASSIQUE = {k: v.replace("_fer", "_classique").replace("laine_garance", "terre_cuite")
                       for k, v in HABILLAGE_FER.items()}


def motif_meandre():
    """Méandre grec (la « grecque ») en carré, tracé à l'encre de vase sur le lin."""
    n = 96
    t = AA.Toile(n, n, 1)
    def seg(a, b):
        t.peindre(AA.trait(t, [a, b], 3), "terre_1")
    # deux tours de spirale carrée imbriqués, comme sur une frise de vase
    pts = [(14, 82), (14, 14), (82, 14), (82, 70), (30, 70), (30, 30), (66, 30), (66, 54), (46, 54), (46, 44)]
    for a, b in zip(pts, pts[1:]):
        seg(a, b)
    t.peindre(AA.trait(t, [(8, 90), (90, 90)], 2), "terre_2")
    t.peindre(AA.trait(t, [(8, 6), (90, 6)], 2), "terre_2")
    return t


def habillage_classique():
    for src, dst in HABILLAGE_CLASSIQUE.items():
        img = Image.open(os.path.join(RACINE, "assets/ui/antiquite/%s.png" % src))
        AB.ecrire(repeindre(img, CLASSIQUE), "ui/classique/%s.png" % dst)
    AB.ecrire(motif_meandre().image(), "ui/classique/motif_meandre.png")


# ------------------------------------------------------------------ voile, verre, or, monnaie (en pixels)
OR = ["bronze_2", "bronze_3", "bronze_4", "bronze_5", "sable_3"]
VERRE = [("guede_2", "guede_3"), ("patine_1", "patine_2"), ("eau_1", "eau_2"), ("garance_1", "garance_2")]


def ic_voile(t):
    t.ligne((10, 2), (10, 18), "terre_2")
    t.poly([(11, 3), (17, 5), (16, 14), (11, 15)], "lin_3")
    t.poly([(11, 3), (17, 5), (16, 8), (11, 7)], "lin_4")
    t.ligne((11, 11), (16, 11), "garance_2")
    t.ligne((4, 17), (16, 17), "terre_3")


def ic_perles(t):
    for i, (x, y) in enumerate(((5, 12), (9, 14), (13, 12), (11, 8), (7, 8))):
        a, b = VERRE[i % 4]
        t.ellipse(x, y, 2.4, 2.4, a)
        t.px(x - 1, y - 1, b)
        t.px(x - 1, y - 2, "ciel_4")


def ic_pepite(t):
    t.poly([(4, 12), (7, 7), (12, 6), (16, 9), (15, 14), (9, 16)], "bronze_3")
    t.poly([(7, 8), (12, 7), (13, 10), (8, 11)], "bronze_4")
    t.ligne((8, 8), (11, 7), "bronze_5")
    t.px(14, 11, "sable_3")


def ic_bijou(t):
    t.ellipse(10, 9, 7, 6, "bronze_3")
    t.ellipse(10, 9, 5, 4, "nuit_2")
    t.ellipse(10, 15, 2.5, 2.5, "bronze_4")
    t.px(9, 14, "bronze_5")
    t.ligne((5, 6), (8, 4), "bronze_5")


def ic_pieces(t):
    for (x, y) in ((7, 13), (13, 12), (10, 8)):
        t.ellipse(x, y, 4, 3, "bronze_2")
        t.ellipse(x, y - 1, 4, 3, "bronze_4")
        t.px(x - 1, y - 2, "bronze_5")
        t.px(x + 1, y - 1, "bronze_3")


ICONES_SUITE = {"voile": ic_voile, "perles_verre": ic_perles, "pepite_or": ic_pepite, "bijou_or": ic_bijou,
                "pieces": ic_pieces}


def sol_voile(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    toile = AA.poly(t, [(6, 10), (32, 6), (35, 30), (9, 33)])
    AA.modele(t, toile, ["lin_1", "lin_2", "lin_3", "lin_4"], g, .05)
    y, x = AA.coords(t)
    t.peindre(toile & ((y // t.k) % 6 == 0), "lin_2")                        # coutures des lés
    t.peindre(toile & (np.abs(y / t.k - (18 + rng.uniform(-2, 2))) < 1.2), "garance_2")
    vergue = AA.trait(t, [(4, 8), (36, 5)], 2.2)
    AA.modele(t, vergue, AA.BOIS, g, .05)
    return AA.finir(t, contour="terre_1")


def sol_perles(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    fil = AA.trait(t, [(6, 26), (14, 30), (24, 30), (34, 25)], 1)
    t.peindre(fil, "terre_2")
    for i in range(7):
        u = i / 6
        cx, cy = 7 + 27 * u, 27 + 4 * math.sin(u * math.pi)
        a, b = VERRE[(i + g) % 4]
        m = AA.ellipse(t, cx, cy, 2.6, 2.6)
        AA.modele(t, m, [a, a, b, b], g + i, .02)
        t.peindre(AA.ellipse(t, cx - .8, cy - .9, .6, .6), "ciel_4")
    for i in range(3):
        cx, cy = rng.uniform(10, 30), rng.uniform(10, 18)
        a, b = VERRE[(i + 1) % 4]
        AA.modele(t, AA.ellipse(t, cx, cy, 2.4, 2.4), [a, a, b, b], g, .02)
        t.peindre(AA.ellipse(t, cx - .8, cy - .9, .6, .6), "ciel_4")
    return AA.finir(t, contour="brun_1")


def sol_pepite(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    m = AA.galet(t, rng, 20, 22, rng.uniform(7, 9), rng.uniform(5, 7), .35, 9)
    AA.modele(t, m, OR, g, .08)
    for _ in range(3):
        m2 = AA.galet(t, rng, rng.uniform(8, 32), rng.uniform(26, 32), 2.2, 1.8, .3, 7)
        AA.modele(t, m2, OR, g + 1, .05)
    return AA.finir(t, contour="bronze_1")


def sol_bijou(g):
    t = AA.Toile()
    y, x = AA.coords(t)
    r = np.hypot(x / t.k - 20, (y / t.k - 18) * 1.15)
    torque = (r < 13) & (r > 9.5) & ~((y / t.k > 24) & (np.abs(x / t.k - 20) < 5))
    AA.modele(t, torque, OR, g, .03)
    t.peindre(torque & (((x + y) // t.k) % 3 == 0), "bronze_2")             # torsade
    for cx in (14.5, 25.5):
        AA.modele(t, AA.ellipse(t, cx, 29, 2.6, 2.6), OR, g, .02)
    return AA.finir(t, contour="bronze_1")


def sol_pieces(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    for i in range(5):
        cx, cy = 12 + 16 * rng.uniform(), 14 + 14 * rng.uniform()
        tranche = AA.ellipse(t, cx, cy + 1.2, 5, 3.6)
        t.peindre(tranche, "bronze_2")
        face = AA.ellipse(t, cx, cy, 5, 3.6)
        AA.modele(t, face, OR, g + i, .03)
        t.peindre(AA.ellipse(t, cx + .5, cy, 2.2, 1.4) & ~AA.ellipse(t, cx + .9, cy - .3, 1.4, .9), "bronze_2")   # tête de lion
    return AA.finir(t, contour="bronze_1")


AU_SOL_SUITE = {"voile": sol_voile, "perles_verre": sol_perles, "pepite_or": sol_pepite, "bijou_or": sol_bijou,
                "pieces": sol_pieces}
QUARTZ_ROCHE = {"nuit_1": "gris_2", "nuit_2": "gris_4", "ciel_1": "pierre_2", "ciel_2": "gris_5", "pierre_1": "gris_5",
                "pierre_2": "ciel_4", "roche_ombre": "gris_3", "gris_3": "gris_4", "gris_2": "gris_3"}
QUARTZ_GRAINS = {"pierre_2": "bronze_5", "pierre_1": "bronze_4", "nuit_1": "bronze_2", "nuit_2": "bronze_3",
                 "ciel_1": "bronze_4", "ciel_2": "bronze_4", "roche_ombre": "bronze_2", "gris_5": "bronze_5", "gris_4": "bronze_4"}


def boucher_trous(m):
    """Remplit les creux fermés d'un masque (ce que le dehors n'atteint pas)."""
    dehors = np.zeros_like(m)
    dehors[0, :] = ~m[0, :]; dehors[-1, :] = ~m[-1, :]; dehors[:, 0] = ~m[:, 0]; dehors[:, -1] = ~m[:, -1]
    while True:
        n = dehors.copy()
        n[1:] |= dehors[:-1]; n[:-1] |= dehors[1:]; n[:, 1:] |= dehors[:, :-1]; n[:, :-1] |= dehors[:, 1:]
        n &= ~m
        if (n == dehors).all():
            return m | ~dehors
        dehors = n


def flanc_repeint(roche, grains_map, oxyde, nom_fichier, graine):
    """Falaise tirée de la feuille de basalte : roche repeinte, rognons devenus le minerai (paillettes pleines)."""
    src = np.array(Image.open(os.path.join(RACINE, "assets/sprites/roches/flanc_sombre.png")).convert("RGBA"))
    fh = src.shape[0] // 7
    nom_de = {v.lower(): k for k, v in PREHISTO["couleurs"].items()}
    lignes = []
    for r in (0, 3, 4):
        bloc = src[r * fh:(r + 1) * fh].copy()
        grains = (bloc != src[0:fh]).any(2) if r else np.zeros(bloc.shape[:2], bool)
        grains = boucher_trous(grains) & (bloc[..., 3] > 0)   # paillettes pleines, pas des anneaux
        out = bloc.copy()
        hs = hache(bloc.shape[0], bloc.shape[1], graine)
        for y, x in zip(*np.nonzero(bloc[..., 3])):
            nom = nom_de.get("%02x%02x%02x" % tuple(bloc[y, x, :3]))
            if nom is None:
                continue
            if grains[y, x]:
                nouveau = grains_map.get(nom, nom)
            else:
                nouveau = roche.get(nom, nom)
                if hs[y, x] < .04:
                    nouveau = oxyde
            out[y, x] = rgb(nouveau)
        lignes.append(out)
    AB.ecrire(Image.fromarray(np.concatenate(lignes, 0), "RGBA"), "sprites/roches/%s.png" % nom_fichier)


def flanc_or():
    """Falaise de quartz blanc veinée d'or."""
    flanc_repeint(QUARTZ_ROCHE, QUARTZ_GRAINS, "roux_4", "flanc_or", 57)


# calcaire crème à cubes de galène gris acier, reflets de miroir
CALCAIRE_ROCHE = {"nuit_1": "terre_1", "nuit_2": "sable_1", "ciel_1": "sable_2", "ciel_2": "sable_3", "pierre_1": "sable_3",
                  "pierre_2": "lin_4", "roche_ombre": "sable_1", "gris_3": "sable_2", "gris_2": "sable_1",
                  "gris_4": "sable_3", "gris_5": "lin_4", "gris_1": "terre_2"}
GALENE_GRAINS = {"pierre_2": "ciel_4", "pierre_1": "gris_4", "nuit_1": "nuit_1", "nuit_2": "gris_1",
                 "ciel_1": "gris_3", "ciel_2": "gris_4", "roche_ombre": "gris_2", "gris_5": "ciel_4", "gris_4": "gris_3",
                 "gris_3": "gris_2", "gris_2": "gris_1"}


def flanc_argent():
    flanc_repeint(CALCAIRE_ROCHE, GALENE_GRAINS, "brun_2", "flanc_argent", 91)


ARGENT = ["gris_2", "gris_3", "gris_4", "gris_5", "ciel_4"]


def ic_galene(t):
    for (x, y, c) in ((5, 10, 5), (11, 8, 6), (9, 14, 4)):
        t.poly([(x, y), (x + c, y - 2), (x + c + 2, y + c - 2), (x + 2, y + c)], "gris_2")
        t.poly([(x, y), (x + c, y - 2), (x + c - 1, y + 1), (x + 1, y + 2)], "gris_4")
        t.px(x + 1, y, "ciel_4")


def ic_argent(t):
    t.ellipse(10, 12, 7, 4, "gris_3")
    t.ellipse(10, 11, 6, 3.4, "gris_5")
    t.ellipse(8, 10, 2.5, 1.2, "ciel_4")
    t.px(13, 12, "gris_4")


def sol_galene(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    for i in range(4):
        cx, cy, c = rng.uniform(10, 28), rng.uniform(12, 28), rng.uniform(5, 8)
        cube = AA.poly(t, [(cx, cy), (cx + c, cy - 2), (cx + c + 2, cy + c - 2), (cx + 2, cy + c)])
        AA.modele(t, cube, ["gris_1", "gris_2", "gris_3", "gris_4"], g + i, .04)
        dessus = AA.poly(t, [(cx, cy), (cx + c, cy - 2), (cx + c - 1.5, cy + .8), (cx + .8, cy + 2)])
        t.peindre(dessus, "gris_5")
        t.peindre(AA.ellipse(t, cx + 1.5, cy, .7, .5), "ciel_4")
    return AA.finir(t, contour="nuit_1")


def sol_argent(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    for i in range(2 + g % 2):
        cx, cy = 14 + 12 * i + rng.uniform(-2, 2), 22 + rng.uniform(-5, 5)
        t.peindre(AA.ellipse(t, cx, cy + 1.5, 7, 4), "gris_2")
        AA.modele(t, AA.ellipse(t, cx, cy, 7, 4), ARGENT, g + i, .03)
        t.peindre(AA.ellipse(t, cx - 2, cy - 1.2, 2.4, 1), "ciel_4")
    return AA.finir(t, contour="nuit_1")


ICONES_SUITE.update({"galene": ic_galene, "argent": ic_argent})
AU_SOL_SUITE.update({"galene": sol_galene, "argent": sol_argent})



# ------------------------------------------------------------------ convoi de marchands (ânes bâtés)
def _lum(px):
    return 0.3 * px[..., 0] + 0.59 * px[..., 1] + 0.11 * px[..., 2]


ECHELLE_BATE = 0.62


def cheval_bate():
    """Cheval de bât du convoi de marchands : le cheval PixelLab (marche, repos, fuite) repeint en gris d'âne,
    ventre et museau clairs, avec un bât (couverture de laine teinte, deux paniers d'osier, ballot de lin
    ficelé) qui suit le dos à chaque image."""
    f = 148                       # le bât est dessiné pour des cases de cette taille
    feuille_src = Image.open(os.path.join(RACINE, "assets/sprites/cheval_pl.png")).convert("RGBA")
    objets = json.load(open(os.path.join(RACINE, "data/objets/prehistoire.json")))["objets"]
    case = next(o["sprite"]["cadre"][0] for o in objets if o["sprite"].get("feuille") == "sprites/cheval_pl.png") * 2
    feuille_src = feuille_src.resize((feuille_src.width // case * f, feuille_src.height // case * f), Image.NEAREST)
    src = np.array(feuille_src)
    # le cheval seul : un grain perdu devant le museau faussait la place du bât, ou en posait un dans le vide
    for y0 in range(0, src.shape[0], f):
        for x0 in range(0, src.shape[1], f):
            cadre = src[y0:y0 + f, x0:x0 + f]
            morceaux, nb = ndimage.label(cadre[..., 3] > 0, np.ones((3, 3)))
            if nb:
                corps = 1 + int(np.argmax(np.bincount(morceaux.ravel())[1:]))
                cadre[morceaux != corps] = 0
    out = src.copy()
    a = src[..., 3] > 0
    L = _lum(src.astype(float))
    gris = ["nuit_1", "gris_1", "gris_2", "gris_3", "gris_4", "gris_5"]
    seuils = [40, 70, 105, 140, 175]
    idx = np.digitize(L, seuils)
    for k, nom in enumerate(gris):
        out[a & (idx == k)] = rgb(nom)
    rangs, cols = src.shape[0] // f, src.shape[1] // f
    for r in range(rangs):
        for c in range(cols):
            y0, x0 = r * f, c * f
            m = a[y0:y0 + f, x0:x0 + f]
            if not m.any():
                continue
            ys, xs = np.nonzero(m)
            gx, dx = xs.min(), xs.max()
            cx = int(gx + (dx - gx) * 0.40)
            col = np.nonzero(m[:, cx])[0]
            if col.size == 0:
                continue
            haut = int(col.min())
            bas = int(np.nonzero(m[:, cx])[0].max())
            img = Image.fromarray(out[y0:y0 + f, x0:x0 + f])
            t = ImageDraw.Draw(img)
            # couverture de laine bleue bordée de garance
            t.rectangle([cx - 20, haut + 1, cx + 20, haut + 14], fill=rgb_t("guede_2"))
            t.rectangle([cx - 20, haut + 12, cx + 20, haut + 14], fill=rgb_t("garance_2"))
            t.line([cx - 20, haut + 1, cx + 20, haut + 1], fill=rgb_t("guede_3"))
            # paniers d'osier pendus au flanc
            for px0 in (cx - 18, cx + 2):
                t.rounded_rectangle([px0, haut + 8, px0 + 16, haut + 28], radius=4, fill=rgb_t("terre_3"), outline=rgb_t("terre_1"))
                for yy in range(haut + 11, haut + 27, 3):
                    t.line([px0 + 2, yy, px0 + 14, yy], fill=rgb_t("sable_2"))
                for xx in range(px0 + 3, px0 + 15, 4):
                    t.line([xx, haut + 10, xx, haut + 27], fill=rgb_t("terre_2"))
                t.ellipse([px0 + 3, haut + 6, px0 + 13, haut + 11], fill=rgb_t("gris_2"))       # minerai d'étain
            # ballot de lin ficelé sur le dos
            t.rounded_rectangle([cx - 13, haut - 9, cx + 13, haut + 4], radius=5, fill=rgb_t("lin_3"), outline=rgb_t("terre_1"))
            t.line([cx - 11, haut - 6, cx + 11, haut - 6], fill=rgb_t("lin_4"))
            for xx in (cx - 5, cx + 6):
                t.line([xx, haut - 9, xx, haut + 4], fill=rgb_t("terre_2"))
            # sangle sous le ventre
            t.line([cx, haut + 14, cx, min(bas - 2, haut + 38)], fill=rgb_t("terre_1"), width=2)     # pas le long de la jambe
            out[y0:y0 + f, x0:x0 + f] = np.array(img)
    # un cheval de bât est petit (poney de l'âge du bronze, ~1,3 m au garrot) : la feuille est réduite
    # puis ramenée aux teintes déjà employées
    ech = ECHELLE_BATE
    n = int(round(f * ech))
    feuille = Image.new("RGBA", (cols * n, rangs * n))
    teintes = np.unique(out[out[..., 3] > 0][:, :3], axis=0).astype(int)
    for r in range(rangs):
        for c in range(cols):
            im = Image.fromarray(out[r * f:(r + 1) * f, c * f:(c + 1) * f]).resize((n, n), Image.LANCZOS)
            a2 = np.array(im).astype(int)
            m = a2[..., 3] > 110
            q = np.zeros_like(a2)
            px = a2[m][:, :3]
            d = ((px[:, None, :] - teintes[None, :, :]) ** 2).sum(2)
            q[m, :3] = teintes[d.argmin(1)]
            q[m, 3] = 255
            feuille.paste(Image.fromarray(q.astype(np.uint8), "RGBA"), (c * n, r * n))
    AB.ecrire(feuille, "sprites/antiquite/cheval_bate.png")


def rgb_t(nom):
    return tuple(int(v) for v in rgb(nom)[:3]) + (255,)


# ------------------------------------------------------------------ Antiquité classique (Grèce, Rome), en pixels
CALCAIRE = ["gris_3", "pierre_1", "gris_4", "pierre_2", "gris_5", "ciel_4"]
TERRE_CUITE = ["terre_1", "terre_2", "terre_3", "terre_4"]


def ic_ostracon(t):
    t.poly([(3, 8), (9, 4), (16, 6), (17, 13), (11, 17), (4, 14)], "terre_3")
    t.poly([(3, 8), (9, 4), (16, 6), (10, 8)], "terre_4")
    for (a, b) in (((6, 10), (8, 10)), ((10, 10), (13, 9)), ((6, 13), (10, 13)), ((12, 12), (14, 12))):
        t.ligne(a, b, "nuit_2")


def ic_plan(t):
    t.poly([(3, 4), (17, 4), (17, 16), (3, 16)], "terre_3")
    t.poly([(4, 5), (16, 5), (16, 15), (4, 15)], "terre_4")
    t.ligne((6, 13), (14, 13), "nuit_2")
    t.ligne((6, 13), (6, 7), "nuit_2")
    t.ligne((6, 7), (14, 13), "garance_2")
    t.ligne((9, 6), (15, 8), "terre_1")


def ic_chaux(t):
    t.ellipse(10, 13, 7, 4.5, "gris_4")
    t.ellipse(10, 11, 5.5, 3.5, "gris_5")
    t.ellipse(8, 10, 2.5, 1.5, "ciel_4")
    t.px(14, 13, "gris_3")


def ic_mortier(t):
    t.poly([(3, 12), (17, 12), (15, 17), (5, 17)], "terre_2")
    t.ellipse(10, 12, 7, 2.5, "gris_4")
    t.ellipse(9, 11, 4, 1.5, "gris_5")
    t.ligne((13, 3), (11, 11), "terre_3")
    t.poly([(10, 10), (14, 9), (13, 12)], "gris_2")


def sol_ostracon(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    for i in range(3):
        cx, cy = 10 + 10 * i + rng.uniform(-2, 2), 16 + rng.uniform(-4, 8)
        m = AA.galet(t, rng, cx, cy, rng.uniform(6, 8), rng.uniform(4.5, 6), .35, 7, rng.uniform(0, 3))
        AA.modele(t, m, TERRE_CUITE, g + i, .05)
        y, x = AA.coords(t)
        for j in range(2):
            ly = cy - 1.5 + j * 2.5
            lettres = m & (np.abs(y - ly) < .35) & (np.abs(x - cx) < 4) & ((np.floor(x * 1.3 + i) % 3) != 0)
            t.peindre(lettres, "nuit_2")
    return AA.finir(t, contour="terre_1")


def sol_plan(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    tab = AA.poly(t, [(6, 8), (34, 6), (35, 32), (7, 34)])
    AA.modele(t, tab, TERRE_CUITE, g, .04)
    y, x = AA.coords(t)
    traits = (np.abs(y - 28) < .4) & (x > 11) & (x < 30) | (np.abs(x - 11) < .4) & (y > 12) & (y < 28)
    diag = np.abs((y - 28) + (x - 11) * 16 / 19) < .45
    t.peindre(tab & traits, "nuit_2")
    t.peindre(tab & diag & (x > 11) & (x < 30) & (y > 12), "garance_2")
    corde = AA.trait(t, [(30, 10), (24, 14), (31, 18)], 1)
    t.peindre(corde, "sable_2")
    for k in range(4):
        t.peindre(AA.ellipse(t, 30 - k * 2, 10 + k * 1.2, .7, .7) & corde.any(), "terre_1")
    return AA.finir(t, contour="terre_1")


def sol_chaux(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    tas = AA.galet(t, rng, 20, 24, 12, 8, .15, 13)
    AA.modele(t, tas, CALCAIRE, g, .1)
    for _ in range(4):
        m = AA.galet(t, rng, rng.uniform(10, 30), rng.uniform(18, 30), rng.uniform(2, 3.5), rng.uniform(1.5, 2.5), .3, 7)
        AA.modele(t, m, CALCAIRE[1:], g + 3, .05)
    return AA.finir(t, contour="gris_2")


def sol_mortier(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    auge = AA.poly(t, [(5, 16), (35, 16), (32, 32), (8, 32)])
    AA.modele(t, auge, AA.BOIS, g, .05)
    pate = AA.ellipse(t, 20, 17, 14, 4)
    AA.modele(t, pate, ["gris_3", "gris_4", "gris_5", "pierre_2"], g, .12)
    truelle = AA.poly(t, [(24, 13), (32, 11), (30, 16)])
    t.peindre(truelle, "gris_2")
    t.peindre(AA.trait(t, [(31, 12), (36, 6)], 1.2), "terre_3")
    return AA.finir(t, contour="terre_1")


ICONES_SUITE.update({"ostracon": ic_ostracon, "plan_geometre": ic_plan, "chaux": ic_chaux, "mortier": ic_mortier})
AU_SOL_SUITE.update({"ostracon": sol_ostracon, "plan_geometre": sol_plan, "chaux": sol_chaux, "mortier": sol_mortier})


def cadran_solaire():
    """Cadran solaire grec : colonne de calcaire, demi-coupe creusée (hémicycle) aux lignes d'heures
    gravées, gnomon de bronze ; vu en 3/4."""
    t = AA.Toile(44, 52, 1)      # un pixel par unité de dessin : la feuille fait 44 x 52 px fins
    base = AA.poly(t, [(5, 44), (17, 44), (17, 48), (5, 48)]) | AA.ellipse(t, 11, 48, 7, 2)
    AA.modele(t, base, CALCAIRE, 4, .08)
    fut = AA.poly(t, [(7, 22), (15, 22), (15, 45), (7, 45)])
    AA.modele(t, fut, CALCAIRE, 5, .06)
    y, x = AA.coords(t)
    t.peindre(fut & (np.floor(x) % 3 == 0) & (x > 7.5) & (x < 14.5), "gris_3")          # cannelures
    chap = AA.poly(t, [(4, 18), (18, 18), (18, 23), (4, 23)])
    AA.modele(t, chap, CALCAIRE, 6, .05)
    coupe = AA.ellipse(t, 11, 15, 9, 5) & (y > 12)
    AA.modele(t, coupe | AA.poly(t, [(2, 12), (20, 12), (20, 15), (2, 15)]), CALCAIRE, 7, .05)
    creux = AA.ellipse(t, 11, 13, 7.5, 3.2)
    t.peindre(creux, "gris_3")
    t.peindre(creux & (y < 12.5), "roche_ombre")
    for a in np.linspace(.25, 2.9, 7):
        l = AA.trait(t, [(11, 14.5), (11 + 7 * math.cos(a), 14.5 - 3 * math.sin(a))], 1)
        t.peindre(l & creux, "pierre_1")
    t.peindre(AA.trait(t, [(11, 13.5), (17, 7)], 1), "bronze_3")
    t.peindre(AA.trait(t, [(12, 13.5), (17.5, 8)], 1) & ~AA.trait(t, [(11, 13.5), (17, 7)], 1), "bronze_5")
    ombre = AA.trait(t, [(11, 14.5), (6, 15.5)], 1)
    t.peindre(ombre & creux, "nuit_2")
    AA.finir(t, contour="nuit_1", ombre=False)
    t.a = np.roll(t.a, 11, axis=1)          # dessiné à gauche de la feuille : on le recentre
    AB.ecrire(t.image(), "sprites/antiquite/cadran_solaire.png")


def aqueduc():
    """Tronçon d'aqueduc romain qui finit dans un bassin au camp : trois arches de calcaire appareillé,
    canal (specus) couvert de dalles où l'eau brille aux regards, bassin de déversoir."""
    W, H = 96, 52
    t = AA.Toile(W * 2, H * 2, 2)
    y, x = AA.coords(t)
    # dessus du canal (vu de haut) et face
    dessus = AA.poly(t, [(2, 6), (74, 6), (76, 12), (4, 12)])
    face = AA.poly(t, [(4, 12), (76, 12), (76, 48), (4, 48)])
    arches = vide = np.zeros_like(face)
    for i in range(3):
        cx = 15 + i * 24
        arche = AA.ellipse(t, cx, 27, 8.5, 9) | AA.poly(t, [(cx - 8.5, 27), (cx + 8.5, 27), (cx + 8.5, 49), (cx - 8.5, 49)])
        arches = arches | arche
    murs = face & ~arches
    AA.modele(t, murs, CALCAIRE, 11, .08, relief=.6)
    # appareil de pierres : assises et joints décalés
    assise = (np.floor(y / 3.2).astype(int))
    joint_h = (np.abs(y - assise * 3.2) < .35)
    joint_v = (np.abs(((x + (assise % 2) * 3) % 6)) < .45)
    t.peindre(murs & (joint_h | joint_v), "gris_3")
    # claveaux autour des arches
    for i in range(3):
        cx = 15 + i * 24
        r = np.hypot((x - cx) / 10.5, (y - 27) / 11)
        anneau = (r < 1) & ~AA.ellipse(t, cx, 27, 8.5, 9) & (y < 27.5)
        t.peindre(anneau, "pierre_2")
        ray = anneau & (np.abs(np.sin(np.arctan2(y - 27, x - cx) * 9)) < .25)
        t.peindre(ray, "gris_3")
    # intérieur des arches : ombre et sol vu à travers
    # sous les arches : on voit le pré de l'autre côté, assombri sous la voûte
    hs = hache(t.h, t.w, 23)
    voute = arches & face
    t.peindre(voute, "roche_ombre")
    t.peindre(voute & (y > 30), "vegetation_1")
    t.peindre(voute & (y > 30) & (hs < .35), "vegetation_2")
    t.peindre(voute & (y > 38) & (hs > .7), "vegetation_3")
    t.peindre(voute & (y > 29) & (y < 31.5) & (hs < .5), "roche_ombre")
    # pieds des piles : touffes d'herbe qui mangent la base
    base = face & (y > 46.5) & ~arches
    t.peindre(base & (hs < .55), "vegetation_2")
    t.peindre(base & (hs < .2), "vegetation_3")
    # corniche et dessus du canal
    corn = AA.poly(t, [(3, 11), (77, 11), (77, 14), (3, 14)])
    AA.modele(t, corn, CALCAIRE, 12, .04)
    AA.modele(t, dessus, CALCAIRE, 13, .06)
    for k in range(10):
        dal = (np.abs(x - (6 + k * 7.2)) < .4) & dessus
        t.peindre(dal, "gris_3")
    regard = AA.poly(t, [(36, 7.5), (44, 7.5), (44.6, 10.5), (36.6, 10.5)])
    t.peindre(regard, "eau_1")
    t.peindre(regard & (y < 8.6), "eau_2")
    # bassin de déversoir au bout, l'eau coule dedans
    bas_b = AA.poly(t, [(74, 34), (94, 34), (94, 48), (74, 48)])
    AA.modele(t, bas_b, CALCAIRE, 14, .05)
    t.peindre(bas_b & (np.abs(x - 84) < 9) & (y > 34) & (y < 36.2), "gris_3")
    eau = AA.ellipse(t, 84, 35, 9, 2.6)
    t.peindre(eau, "eau_1")
    t.peindre(eau & (np.hypot(x - 81, (y - 34.5) * 2) < 2), "ciel_4")
    chute = AA.poly(t, [(76, 13), (79, 13), (80, 35), (77, 35)])
    t.peindre(chute, "eau_2")
    t.peindre(chute & (np.floor(y * 1.5) % 3 == 0), "ciel_4")
    t.peindre(AA.poly(t, [(75, 12), (80, 12), (80, 14), (75, 14)]), "gris_4")
    AA.finir(t, contour="nuit_1", ombre=False)
    AB.ecrire(t.image(), "sprites/antiquite/aqueduc.png")


CHAUX = {"terre_1": "gris_2", "terre_2": "gris_3", "terre_3": "gris_4", "terre_4": "gris_5", "sable_2": "ciel_4"}


def four_a_chaux():
    """Four à chaux : le four de potier repeint en pierre calcaire blanchie par la chaux."""
    img = Image.open(os.path.join(RACINE, "assets/sprites/camp/four_potier.png"))
    AB.ecrire(repeindre(img, CHAUX), "sprites/antiquite/four_a_chaux.png")


# ------------------------------------------------------------------ philosophie, médecine, voies, thermes (en pixels)
TUILES = ["terre_1", "terre_2", "terre_3", "terre_4"]


def ic_tisane(t):
    t.poly([(5, 8), (15, 8), (14, 17), (6, 17)], "terre_3")
    t.poly([(5, 8), (15, 8), (15, 10), (5, 10)], "terre_4")
    t.ellipse(10, 8.5, 4.5, 1.2, "vegetation_2")
    t.px(9, 8, "vegetation_4")
    t.ligne((8, 6), (7, 3), "ciel_4")
    t.ligne((12, 6), (13, 3), "ciel_4")
    t.ligne((15, 11), (17, 13), "terre_2")


def sol_tisane(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    bol = AA.ellipse(t, 20, 24, 12, 8) & (AA.coords(t)[0] > 20)
    bol |= AA.ellipse(t, 20, 20, 12, 3.5)
    AA.modele(t, bol, TERRE_CUITE, g, .04)
    t.peindre(AA.ellipse(t, 20, 20, 10.5, 2.6), "eau_1")
    t.peindre(AA.ellipse(t, 20, 20, 10.5, 2.6) & (hache(t.h, t.w, g) < .3), "vegetation_2")
    for _ in range(4):
        cx, cy = rng.uniform(13, 27), rng.uniform(18.5, 21.5)
        t.peindre(AA.ellipse(t, cx, cy, 1.6, .8), "vegetation_3")
    AA.finir(t, contour="terre_1")
    for k in range(3):          # vapeur légère, posée après le contour : quelques pixels clairs
        f = AA.trait(t, [(14 + k * 6, 15), (13 + k * 6, 10), (15 + k * 6, 6)], 1)
        m = f & (hache(t.h, t.w, g + k) < .45) & ~t.plein
        t.a[m] = rgb("ciel_4")
    return t


ICONES_SUITE.update({"tisane": ic_tisane})
AU_SOL_SUITE.update({"tisane": sol_tisane})


def _colonne(t, x, y0, y1, r=2.0):
    fut = AA.poly(t, [(x - r, y0), (x + r, y0), (x + r, y1), (x - r, y1)])
    AA.modele(t, fut, CALCAIRE, int(x * 7), .05, relief=.7)
    y, xx = AA.coords(t)
    t.peindre(fut & (np.abs(xx - x) < .45), "gris_3")
    for yy, rr in ((y0, r + 1.2), (y1 - 1.2, r + 1.2)):
        AA.modele(t, AA.poly(t, [(x - rr, yy - .4), (x + rr, yy - .4), (x + rr, yy + 1.2), (x - rr, yy + 1.2)]), CALCAIRE, 3, .03)


def agora():
    """Portique (stoa) au bord de l'agora : toit de tuiles, fronton, colonnes doriques, bancs, dallage."""
    W, H = 72, 44
    t = AA.Toile(W * 2, H * 2, 2)
    y, x = AA.coords(t)
    sol = AA.poly(t, [(2, 36), (70, 36), (68, 43), (4, 43)])
    AA.modele(t, sol, CALCAIRE, 21, .1, relief=.4)
    t.peindre(sol & ((np.floor(x / 4) + np.floor(y / 2.2)) % 2 == 0), "gris_4")
    fond = AA.poly(t, [(6, 14), (66, 14), (66, 36), (6, 36)])
    t.peindre(fond, "roche_ombre")
    t.peindre(fond & (y > 27), "gris_2")
    # porte au fond, ombre du portique
    t.peindre(AA.poly(t, [(32, 22), (40, 22), (40, 36), (32, 36)]), "nuit_2")
    for k in range(7):
        _colonne(t, 9 + k * 9, 15, 37)
    toit = AA.poly(t, [(3, 9), (69, 9), (67, 15), (5, 15)])
    AA.modele(t, toit, TERRE_CUITE, 22, .06, relief=.6)
    t.peindre(toit & ((np.floor(x * 1.2) % 3) == 0), "terre_1")
    archi = AA.poly(t, [(4, 13), (68, 13), (68, 16), (4, 16)])
    AA.modele(t, archi, CALCAIRE, 23, .03)
    t.peindre(archi & (np.abs(y - 14.5) < .5) & (np.floor(x) % 4 < 2), "terre_2")    # frise peinte
    for bx in (12, 50):
        banc = AA.poly(t, [(bx, 38), (bx + 10, 38), (bx + 10, 40.5), (bx, 40.5)])
        AA.modele(t, banc, CALCAIRE, bx, .03)
    AA.finir(t, contour="nuit_1", ombre=False)
    AB.ecrire(t.image(), "sprites/antiquite/agora.png")


def voie_pavee():
    """Voie romaine vue de dessus : dalles de basalte polygonales jointes, bordures, borne milliaire."""
    W, H = 80, 30
    t = AA.Toile(W * 2, H * 2, 2)
    y, x = AA.coords(t)
    rng = np.random.RandomState(31)
    voie = AA.poly(t, [(2, 9), (78, 5), (78, 25), (2, 29)])
    # dalles : cellules de Voronoï sur des germes tirés
    germes = np.array([(rng.uniform(0, 80), rng.uniform(4, 30)) for _ in range(70)])
    d = (x[..., None] - germes[:, 0]) ** 2 + ((y[..., None] - germes[:, 1]) * 1.3) ** 2
    i1 = d.argmin(-1)
    ds = np.sort(d, -1)
    joint = (np.sqrt(ds[..., 1]) - np.sqrt(ds[..., 0])) < .55
    teinte = np.array(["gris_1", "gris_2", "gris_2", "roche_ombre", "gris_3"])[i1 % 5]
    for nom in set(teinte[voie]):
        t.peindre(voie & (teinte == nom), nom)
    t.peindre(voie & ~joint & (hache(t.h, t.w, 7) < .08), "gris_4")
    t.peindre(voie & joint, "nuit_1")
    for (a, b) in (((2, 9), (78, 5)), ((2, 29), (78, 25))):
        t.peindre(AA.trait(t, [a, b], 1.4), "pierre_1")
    borne = AA.poly(t, [(66, 2.5), (72, 2.5), (72, 10), (66, 10)]) | AA.ellipse(t, 69, 2.5, 3, 1.4)
    AA.modele(t, borne, CALCAIRE, 32, .04)
    t.peindre(AA.trait(t, [(67.5, 5), (70.5, 5)], 1) & borne, "gris_2")
    t.peindre(AA.trait(t, [(67.5, 7), (70, 7)], 1) & borne, "gris_2")
    AA.finir(t, contour="nuit_1", ombre=False)
    AB.ecrire(t.image(), "sprites/antiquite/voie_pavee.png")


def thermes():
    """Thermes romains : murs enduits, toit de tuiles, abside à fenêtre, bassin fumant devant,
    gueule de l'hypocauste où rougeoie le foyer."""
    W, H = 80, 56
    t = AA.Toile(W * 2, H * 2, 2)
    y, x = AA.coords(t)
    murs = AA.poly(t, [(6, 18), (62, 18), (62, 44), (6, 44)])
    AA.modele(t, murs, ["sable_1", "sable_2", "sable_3", "lin_4"], 41, .08, relief=.5)
    abside = AA.ellipse(t, 68, 32, 11, 13) & (x > 60) & (y > 20) & (y < 44)
    AA.modele(t, abside | AA.poly(t, [(60, 20), (66, 20), (66, 44), (60, 44)]), ["sable_1", "sable_2", "sable_3"], 42, .06)
    toit = AA.poly(t, [(3, 18), (34, 4), (65, 18)])
    AA.modele(t, toit, TERRE_CUITE, 43, .05, relief=.6)
    t.peindre(toit & ((np.floor(x * 1.3) % 3) == 0) & (y > 6), "terre_1")
    coupole = AA.ellipse(t, 68, 21, 10, 5) & (y < 21)
    AA.modele(t, coupole, TERRE_CUITE, 44, .04)
    for fx in (16, 30, 44):
        f = AA.ellipse(t, fx, 26, 3, 3) | AA.poly(t, [(fx - 3, 26), (fx + 3, 26), (fx + 3, 31), (fx - 3, 31)])
        t.peindre(f, "nuit_2")
        t.peindre(f & (y < 25), "eau_2")
    t.peindre(AA.ellipse(t, 68, 30, 2.5, 3.5), "nuit_2")
    # porte et gueule du foyer
    t.peindre(AA.poly(t, [(52, 33), (57, 33), (57, 44), (52, 44)]), "nuit_1")
    gueule = AA.ellipse(t, 10, 42, 3, 2.4) & (y < 44)
    t.peindre(gueule, "nuit_1")
    t.peindre(AA.ellipse(t, 10, 43, 1.6, 1) & gueule, "feu_1")
    # bassin devant, eau chaude et fumerolles
    bord = AA.poly(t, [(14, 46), (50, 46), (52, 55), (12, 55)])
    AA.modele(t, bord, CALCAIRE, 45, .04)
    eau = AA.poly(t, [(16, 47.5), (48, 47.5), (49.5, 53.5), (14.5, 53.5)])
    t.peindre(eau, "eau_1")
    t.peindre(eau & (hache(t.h, t.w, 46) < .025), "ciel_4")
    t.peindre(eau & (np.abs(y - 48.5) < .5), "eau_2")
    AA.finir(t, contour="nuit_1", ombre=False)
    for k in range(3):          # vapeur du bain chaud, par-dessus le mur
        v = AA.trait(t, [(22 + k * 9, 48), (21 + k * 9, 43), (23 + k * 9, 38)], 1)
        m = v & (hache(t.h, t.w, 47 + k) < .4)
        t.a[m] = rgb("ciel_4")
    AB.ecrire(t.image(), "sprites/antiquite/thermes.png")


# ------------------------------------------------------------------ Moyen Âge (en pixels)
def ic_soc(t):
    t.poly([(4, 14), (13, 10), (16, 13), (8, 17)], "gris_3")
    t.poly([(4, 14), (13, 10), (13, 12), (6, 15)], "gris_5")
    t.ligne((12, 3), (12, 11), "gris_2")
    t.ligne((13, 3), (13, 10), "gris_4")
    t.ligne((15, 13), (18, 8), "terre_2")


def ic_collier(t):
    t.ellipse(10, 10, 7, 8, "terre_2")
    t.ellipse(10, 10, 5, 6, "terre_3")
    t.ellipse(10, 11, 3.3, 4.5, "nuit_2")
    t.px(6, 6, "terre_4")
    t.ligne((4, 4), (6, 2), "gris_3")
    t.ligne((16, 4), (14, 2), "gris_3")


def sol_soc(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    soc = AA.poly(t, [(6, 28), (26, 20), (33, 26), (14, 33)])
    AA.modele(t, soc, ["gris_1", "gris_2", "gris_3", "gris_4", "gris_5"], g, .05)
    coutre = AA.poly(t, [(23, 4), (27, 4), (26, 22), (23, 22)])
    AA.modele(t, coutre, ["gris_1", "gris_2", "gris_3", "gris_4"], g + 1, .04)
    t.peindre(AA.trait(t, [(8, 28), (26, 21)], 1), "gris_5")
    return AA.finir(t, contour="nuit_1")


def sol_collier(g):
    t = AA.Toile()
    y, x = AA.coords(t)
    r = np.hypot((x - 20) / 13, (y - 20) / 15)
    bois = (r < 1) & (r > .72)
    AA.modele(t, bois, AA.BOIS, g, .05)
    cuir = (r < .8) & (r > .62)
    AA.modele(t, cuir, ["brun_1", "brun_2", "terre_2", "terre_3"], g + 1, .04)
    t.peindre(cuir & (np.abs(np.sin(np.arctan2(y - 20, x - 20) * 10)) < .2), "brun_1")     # piqûres
    for cx in (9, 31):
        t.peindre(AA.ellipse(t, cx, 12, 1.6, 1.6), "gris_4")
    return AA.finir(t, contour="nuit_1")


ICONES_SUITE.update({"soc": ic_soc, "collier_epaule": ic_collier})
AU_SOL_SUITE.update({"soc": sol_soc, "collier_epaule": sol_collier})


def _roue_aubes(t, cx, cy, r, angle):
    y, x = AA.coords(t)
    d = np.hypot(x - cx, y - cy)
    jante = (d < r) & (d > r - 1.6)
    t.peindre(jante, "terre_1")
    t.peindre(jante & (d > r - .8), "terre_3")
    for k in range(8):
        a = angle + k * math.pi / 4
        p1 = (cx + math.cos(a) * 1.5, cy + math.sin(a) * 1.5)
        p2 = (cx + math.cos(a) * (r - 1), cy + math.sin(a) * (r - 1))
        t.peindre(AA.trait(t, [p1, p2], 1), "terre_2")
        pa = (cx + math.cos(a) * (r + 2), cy + math.sin(a) * (r + 2))
        t.peindre(AA.trait(t, [(cx + math.cos(a) * (r - 1.5), cy + math.sin(a) * (r - 1.5)), pa], 1.6), "terre_3")
    t.peindre(AA.ellipse(t, cx, cy, 2, 2), "terre_1")


def moulin_eau():
    """Moulin à eau : maison de pierre au toit de tuiles, roue à aubes en bois sur le bief (4 images,
    la roue tourne), l'eau tombe de la goulotte en écume."""
    W, H = 56, 48
    images = []
    for f in range(4):
        t = AA.Toile(W * 2, H * 2, 2)
        y, x = AA.coords(t)
        murs = AA.poly(t, [(4, 18), (36, 18), (36, 44), (4, 44)])
        AA.modele(t, murs, CALCAIRE, 51, .1, relief=.5)
        assise = np.floor(y / 3.0).astype(int)
        t.peindre(murs & ((np.abs(y - assise * 3.0) < .35) | (np.abs((x + (assise % 2) * 2.5) % 5) < .4)), "gris_3")
        toit = AA.poly(t, [(1, 19), (20, 6), (39, 19)])
        AA.modele(t, toit, TERRE_CUITE, 52, .05, relief=.6)
        t.peindre(toit & ((np.floor(x * 1.3) % 3) == 0) & (y > 8), "terre_1")
        t.peindre(AA.poly(t, [(9, 32), (16, 32), (16, 44), (9, 44)]), "nuit_1")
        t.peindre(AA.poly(t, [(10, 33), (15, 33), (15, 44), (10, 44)]), "terre_2")
        t.peindre(AA.poly(t, [(23, 25), (29, 25), (29, 31), (23, 31)]), "nuit_2")
        # bief et goulotte
        bief = AA.poly(t, [(34, 40), (56, 40), (56, 48), (34, 48)])
        t.peindre(bief, "eau_1")
        t.peindre(bief & (hache(t.h, t.w, 53 + f) < .08), "ciel_4")
        t.peindre(AA.poly(t, [(36, 12), (56, 12), (56, 15), (36, 15)]), "terre_2")
        chute = AA.poly(t, [(36, 15), (39, 15), (39, 40), (36, 40)])
        t.peindre(chute, "eau_2")
        t.peindre(chute & ((np.floor(y * 1.4) + f) % 3 == 0), "ciel_4")
        _roue_aubes(t, 46, 30, 11, f * math.pi / 16)
        ecume = AA.ellipse(t, 44, 41, 8, 1.6)
        t.peindre(ecume & (hache(t.h, t.w, 60 + f) < .5), "ciel_4")
        AA.finir(t, contour="nuit_1", ombre=False)
        images.append(t.image())
    feuille = Image.new("RGBA", (W * 2 * 4, H * 2))
    for i, im in enumerate(images):
        feuille.paste(im, (i * W * 2, 0))
    AB.ecrire(feuille, "sprites/antiquite/moulin_eau.png")


def moulin_vent():
    """Moulin à vent sur pivot (XIIe siècle) : cage de planches au toit pentu, poteau et tréteau,
    quatre ailes à claire-voie tendues de toile (4 images, les ailes tournent)."""
    W, H = 56, 64
    images = []
    for f in range(4):
        t = AA.Toile(W * 2, H * 2, 2)
        y, x = AA.coords(t)
        for (a, b) in (((16, 62), (28, 46)), ((40, 62), (28, 46)), ((28, 62), (28, 44))):
            AA.modele(t, AA.trait(t, [a, b], 1.6), AA.BOIS, 54, .04)
        cage = AA.poly(t, [(18, 24), (38, 24), (38, 46), (18, 46)])
        AA.modele(t, cage, AA.BOIS, 55, .06, relief=.5)
        t.peindre(cage & (np.floor(x) % 3 == 0), "terre_1")                    # planches
        toit = AA.poly(t, [(16, 25), (28, 14), (40, 25)])
        AA.modele(t, toit, ["brun_1", "terre_1", "terre_2"], 56, .05)
        t.peindre(AA.poly(t, [(25, 36), (31, 36), (31, 46), (25, 46)]), "nuit_1")
        t.peindre(AA.trait(t, [(28, 46), (34, 56)], 1), "terre_3")            # échelle / queue
        cx, cy = 28, 26
        ang = f * math.pi / 8
        for k in range(4):
            a = ang + k * math.pi / 2
            ux, uy = math.cos(a), math.sin(a)
            vx, vy = -uy, ux
            bout = (cx + ux * 25, cy + uy * 25)
            t.peindre(AA.trait(t, [(cx, cy), bout], 1.2), "terre_1")
            toile = AA.poly(t, [(cx + ux * 6, cy + uy * 6), (cx + ux * 24, cy + uy * 24),
                                (cx + ux * 24 + vx * 6, cy + uy * 24 + vy * 6), (cx + ux * 6 + vx * 6, cy + uy * 6 + vy * 6)])
            t.peindre(toile, "lin_3")
            t.peindre(toile & (hache(t.h, t.w, 57 + k) < .2), "lin_2")
            for j in range(1, 5):
                q = 6 + j * 3.6
                t.peindre(AA.trait(t, [(cx + ux * q, cy + uy * q), (cx + ux * q + vx * 6, cy + uy * q + vy * 6)], 1), "terre_2")
        t.peindre(AA.ellipse(t, cx, cy, 1.8, 1.8), "gris_2")
        AA.finir(t, contour="nuit_1", ombre=False)
        images.append(t.image())
    feuille = Image.new("RGBA", (W * 2 * 4, H * 2))
    for i, im in enumerate(images):
        feuille.paste(im, (i * W * 2, 0))
    AB.ecrire(feuille, "sprites/antiquite/moulin_vent.png")


# Âges intermédiaires (imprimerie) : chêne sombre, ferrures de fer, parchemin, enluminures
MEDIEVAL = {"guede_1": "brun_1", "guede_2": "terre_1", "guede_3": "terre_2",
            "bronze_1": "gris_1", "bronze_2": "gris_2", "bronze_3": "gris_3", "bronze_4": "gris_4", "bronze_5": "gris_5",
            "patine_1": "garance_1", "patine_2": "garance_2"}
ENLUMINURE = {"guede_1": "brun_1", "guede_2": "garance_1", "guede_3": "garance_2", "patine_1": "guede_2", "patine_2": "guede_3"}
HABILLAGE_MEDIEVAL = {"fenetre_laine": "fenetre_chene", "bulle_laine": "bulle_chene", "bouton_bronze": "bouton_ferrure",
                      "bouton_bronze_presse": "bouton_ferrure_presse", "laine": "chene", "atelier_lin": "atelier_parchemin",
                      "arbre_lin": "arbre_parchemin", "cadre_bronze": "cadre_ferrure", "medaillon_bronze": "medaillon_enlumine",
                      "motif_soleil": "motif_soleil", "sac_laine": "sac_chene", "case_bronze": "case_ferrure",
                      "case_bronze_choisie": "case_ferrure_choisie", "frise_spirale": "frise_medieval", "cordon_laine": "cordon_chene"}


def motif_rosace():
    """Rosace de cathédrale : cercles de pierre, huit pétales de vitrail (azur, vermillon, or)."""
    n = 96
    t = AA.Toile(n, n, 1)
    y, x = AA.coords(t)
    r = np.hypot(x - 48, y - 48)
    a = np.arctan2(y - 48, x - 48)
    t.peindre((r < 44) & (r > 40), "terre_1")
    petales = (r < 38) & (r > 12) & (np.cos(a * 8) > -.2)
    t.peindre(petales & (np.cos(a * 4) > 0), "guede_2")
    t.peindre(petales & (np.cos(a * 4) <= 0), "garance_2")
    t.peindre((r < 38) & (r > 12) & (np.abs(np.cos(a * 8) + .2) < .12), "terre_1")
    t.peindre((r < 11) & (r > 8), "terre_1")
    t.peindre(r < 8, "bronze_4")
    return t


def habillage_medieval():
    for src, dst in HABILLAGE_MEDIEVAL.items():
        img = Image.open(os.path.join(RACINE, "assets/ui/antiquite/%s.png" % src))
        table = ENLUMINURE if src == "medaillon_bronze" else MEDIEVAL
        AB.ecrire(repeindre(img, table), "ui/medieval/%s.png" % dst)
    AB.ecrire(motif_rosace().image(), "ui/medieval/motif_rosace.png")


def ic_papier(t):
    t.poly([(4, 4), (14, 3), (16, 16), (6, 17)], "lin_4")
    t.poly([(6, 6), (16, 5), (17, 17), (7, 18)], "lin_3")
    for yy in (8, 10, 12, 14):
        t.ligne((9, yy), (15, yy - .3), "lin_2")


def ic_aiguille(t):
    t.ellipse(10, 10, 8, 8, "terre_2")
    t.ellipse(10, 10, 6.5, 6.5, "lin_4")
    t.ligne((10, 4), (10, 10), "garance_2")
    t.ligne((10, 10), (10, 16), "gris_2")
    t.px(10, 10, "bronze_3")


def ic_lunettes(t):
    for cx in (6, 14):
        t.ellipse(cx, 11, 4, 4, "terre_1")
        t.ellipse(cx, 11, 3, 3, "eau_2")
        t.px(cx - 1, 10, "ciel_4")
    t.ligne((9, 9), (11, 9), "terre_1")


def ic_livre(t):
    t.poly([(4, 5), (16, 5), (16, 17), (4, 17)], "brun_2")
    t.poly([(5, 6), (15, 6), (15, 16), (5, 16)], "terre_1")
    t.ligne((5, 16), (15, 16), "lin_3")
    t.ellipse(10, 10.5, 2.5, 2.5, "bronze_4")
    for (x0, y0) in ((5, 6), (14, 6), (5, 15), (14, 15)):
        t.px(x0, y0, "bronze_5")


def sol_papier(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    for k in range(3):
        dx, dy = rng.uniform(-3, 3), k * 2.5
        f = AA.poly(t, [(8 + dx, 8 + dy), (30 + dx, 6 + dy), (32 + dx, 30 + dy), (10 + dx, 32 + dy)])
        AA.modele(t, f, ["lin_2", "lin_3", "lin_4"], g + k, .04, relief=.4)
    y, x = AA.coords(t)
    for yy in range(16, 34, 3):
        t.peindre(t.plein & (np.abs(y - yy + x * .07) < .3) & (x > 14) & (x < 30) & (hache(t.h, t.w, g) < .7), "brun_1")
    return AA.finir(t, contour="terre_1")


def sol_aiguille(g):
    t = AA.Toile()
    boite = AA.ellipse(t, 20, 21, 13, 11)
    AA.modele(t, boite, AA.BOIS, g, .05)
    fond = AA.ellipse(t, 20, 20, 10, 8.5)
    t.peindre(fond, "lin_4")
    y, x = AA.coords(t)
    for k in range(8):
        a = k * math.pi / 4
        t.peindre(AA.trait(t, [(20 + math.cos(a) * 7, 20 + math.sin(a) * 6), (20 + math.cos(a) * 9, 20 + math.sin(a) * 7.6)], 1) & fond, "terre_2")
    t.peindre(AA.trait(t, [(20, 20), (23, 13)], 1.3), "garance_2")
    t.peindre(AA.trait(t, [(20, 20), (17, 27)], 1.3), "gris_2")
    t.peindre(AA.ellipse(t, 20, 20, 1.2, 1.2), "bronze_4")
    return AA.finir(t, contour="nuit_1")


def sol_lunettes(g):
    t = AA.Toile()
    for cx in (12, 28):
        cercle = AA.ellipse(t, cx, 22, 8, 7) & ~AA.ellipse(t, cx, 22, 6.2, 5.3)
        AA.modele(t, cercle, AA.BOIS, g, .03)
        verre = AA.ellipse(t, cx, 22, 6.2, 5.3)
        t.peindre(verre, "eau_2")
        t.peindre(AA.ellipse(t, cx - 2, 20, 1.6, 1.2), "ciel_4")
    t.peindre(AA.trait(t, [(19, 19), (21, 19)], 1.4), "terre_2")
    return AA.finir(t, contour="nuit_1")


def sol_livre(g):
    t, rng = AA.Toile(), np.random.RandomState(g)
    tranche = AA.poly(t, [(8, 24), (32, 20), (33, 26), (9, 30)])
    AA.modele(t, tranche, ["lin_2", "lin_3", "lin_4"], g, .03)
    y, x = AA.coords(t)
    t.peindre(tranche & (np.floor(y * 2) % 2 == 0), "lin_2")
    plat = AA.poly(t, [(7, 14), (31, 10), (33, 21), (9, 25)])
    AA.modele(t, plat, ["brun_1", "brun_2", "terre_1", "terre_2"], g + 1, .06)
    t.peindre(AA.ellipse(t, 20, 17.5, 3.4, 2.6), "bronze_3")
    t.peindre(AA.ellipse(t, 20, 17.5, 2, 1.4), "bronze_5")
    for (cx, cy) in ((9.5, 15), (30, 11.5), (31.5, 20), (11, 23.5)):
        t.peindre(AA.ellipse(t, cx, cy, 1.3, 1.3), "bronze_4")
    return AA.finir(t, contour="nuit_1")


ICONES_SUITE.update({"papier": ic_papier, "aiguille_aimantee": ic_aiguille, "lunettes": ic_lunettes, "livre": ic_livre})
AU_SOL_SUITE.update({"papier": sol_papier, "aiguille_aimantee": sol_aiguille, "lunettes": sol_lunettes, "livre": sol_livre})


def horloge():
    """Tour d'horloge (beffroi) : pierre appareillée, cadran à une aiguille sous un auvent, cloche dans
    la chambre ajourée, toit pointu d'ardoise."""
    W, H = 32, 72
    t = AA.Toile(W * 2, H * 2, 2)
    y, x = AA.coords(t)
    tour = AA.poly(t, [(6, 22), (26, 22), (27, 70), (5, 70)])
    AA.modele(t, tour, CALCAIRE, 61, .1, relief=.5)
    assise = np.floor(y / 3.0).astype(int)
    t.peindre(tour & ((np.abs(y - assise * 3.0) < .35) | (np.abs((x + (assise % 2) * 2.5) % 5) < .4)), "gris_3")
    chambre = AA.poly(t, [(9, 12), (23, 12), (23, 22), (9, 22)])
    t.peindre(chambre, "nuit_1")
    cloche = AA.poly(t, [(14, 14), (18, 14), (20, 20), (12, 20)])
    AA.modele(t, cloche, ["bronze_2", "bronze_3", "bronze_4"], 62, .03)
    for cx in (8, 24):
        _colonne(t, cx, 12, 22, 1.2)
    toit = AA.poly(t, [(4, 13), (16, 0), (28, 13)])
    AA.modele(t, toit, ["nuit_2", "gris_1", "gris_2"], 63, .05)
    t.peindre(toit & (np.floor(y * 1.5) % 3 == 0), "nuit_1")
    cadran = AA.ellipse(t, 16, 33, 7, 7)
    t.peindre(cadran, "bronze_3")
    t.peindre(AA.ellipse(t, 16, 33, 6, 6), "lin_4")
    for k in range(12):
        a = k * math.pi / 6
        t.peindre(AA.ellipse(t, 16 + math.cos(a) * 4.8, 33 + math.sin(a) * 4.8, .5, .5), "nuit_2")
    t.peindre(AA.trait(t, [(16, 33), (19.5, 30)], 1), "nuit_1")
    t.peindre(AA.poly(t, [(12, 60), (20, 60), (20, 70), (12, 70)]), "brun_1")
    t.peindre(AA.ellipse(t, 16, 60, 4, 3) & (y < 60), "brun_1")
    AA.finir(t, contour="nuit_1", ombre=False)
    AB.ecrire(t.image(), "sprites/antiquite/horloge.png")


def haut_fourneau():
    """Haut fourneau : tour de pierre tronconique, gueulard fumant, roue hydraulique qui mène les
    soufflets, coulée de fonte rougeoyante dans la rigole de sable."""
    W, H = 48, 60
    t = AA.Toile(W * 2, H * 2, 2)
    y, x = AA.coords(t)
    corps = AA.poly(t, [(10, 14), (30, 14), (36, 54), (4, 54)])
    AA.modele(t, corps, CALCAIRE, 71, .1, relief=.6)
    assise = np.floor(y / 3.0).astype(int)
    t.peindre(corps & ((np.abs(y - assise * 3.0) < .35) | (np.abs((x + (assise % 2) * 2.5) % 5) < .4)), "gris_3")
    t.peindre(corps & (y < 20), "roche_ombre")
    t.peindre(AA.ellipse(t, 20, 14, 10, 2.5), "nuit_1")
    t.peindre(AA.ellipse(t, 20, 14, 7, 1.6), "feu_1")
    for k in range(3):
        fum = AA.trait(t, [(18 + k * 3, 12), (16 + k * 4, 6), (19 + k * 4, 1)], 1.4)
        t.peindre(fum & (hache(t.h, t.w, 72 + k) < .5), "gris_4")
    gueule = AA.ellipse(t, 20, 49, 4.5, 4) & (y < 54)
    t.peindre(gueule, "nuit_1")
    t.peindre(AA.ellipse(t, 20, 51, 3, 2.5) & gueule, "feu_2")
    rigole = AA.poly(t, [(19, 54), (22, 54), (24, 60), (17, 60)])
    t.peindre(rigole, "sable_1")
    t.peindre(AA.trait(t, [(20.5, 54), (20.5, 59)], 1), "feu_1")
    _roue_aubes(t, 40, 40, 8, .3)
    t.peindre(AA.poly(t, [(30, 37), (36, 36), (36, 42), (30, 43)]), "brun_2")          # soufflet
    AA.finir(t, contour="nuit_1", ombre=False)
    AB.ecrire(t.image(), "sprites/antiquite/haut_fourneau.png")


def moyen_age():
    habillage_medieval()
    horloge()
    haut_fourneau()
    moulin_eau()
    moulin_vent()


def classique():
    agora()
    voie_pavee()
    thermes()
    cadran_solaire()
    aqueduc()
    four_a_chaux()


def suite():
    moyen_age()
    classique()
    cheval_bate()
    flanc_or()
    flanc_argent()
    for nom, dessin in ICONES_SUITE.items():
        AB.ecrire(icones_ressources.icone(dessin), "ui/ressources/%s.png" % nom)
    chemin = os.path.join(RACINE, "data/ressources/antiquite.json")
    d = json.load(open(chemin))
    for res, f in AU_SOL_SUITE.items():
        rels = []
        for v in range(2):
            rel = "props/atelier/%s_%d.png" % (res, v)
            AB.ecrire(f(2000 + v * 37 + len(res)).image(), rel)
            rels.append(rel)
        if res in d["ressources"]:
            d["ressources"][res]["au_sol"] = rels
    open(chemin, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")


def maj_cadres(ids_chemins):
    """Recopie la taille de chaque dessin dans le « cadre » de sa déclaration (unités du monde)."""
    for fic in ("data/objets/antiquite.json", "data/objets/camp.json"):
        chemin = os.path.join(RACINE, fic)
        if not os.path.exists(chemin):
            continue
        d = json.load(open(chemin))
        for o in d["objets"]:
            sp = o.get("sprite", {})
            if sp.get("feuille") in ids_chemins:
                w, h = ids_chemins[sp["feuille"]]
                sp["cadre"] = [w // 2, h // 2]
        open(chemin, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")


def main():
    fam = famille()
    pal = permises(fam)
    tailles = {}
    for oid, (nom, f, rel) in OBJETS.items():
        img = recadrer(quantifier(reduire(brut(nom), f), pal))
        ecrire_pl(img, rel)
        tailles[rel] = img.size
    # variantes d'une même déclaration (tas de scories, charrettes) : un seul cadre, pied en bas au centre
    for groupe in (("scories_1", "scories_2"), ("charrette", "charrette_bois")):
        w = max(tailles[OBJETS[k][2]][0] for k in groupe)
        h = max(tailles[OBJETS[k][2]][1] for k in groupe)
        for k in groupe:
            rel = OBJETS[k][2]
            img = Image.open(os.path.join(RACINE, "assets", rel))
            out = Image.new("RGBA", (w, h))
            out.paste(img, ((w - img.width) // 2, h - img.height))
            ecrire_pl(out, rel)
            tailles[rel] = (w, h)
    maj_cadres(tailles)
    # objets sur la peau de l'atelier : 80 px doublés (160)
    chemins = {}
    for res, noms in AU_SOL.items():
        for i, nom in enumerate(noms):
            # ramené à la taille des autres objets de la peau (environ 120 px sur 160)
            img = quantifier(reduire(brut(nom), 0.78), pal)
            img = img.crop(img.getbbox())
            grand = Image.new("RGBA", (160, 160))
            g2 = img.resize((img.width * 2, img.height * 2), Image.NEAREST)
            grand.paste(g2, ((160 - g2.width) // 2, (160 - g2.height) // 2))
            rel = "props/atelier/%s_%d.png" % (res, i)
            ecrire_pl(grand, rel)
            chemins.setdefault(res, []).append(rel)
    chemin = os.path.join(RACINE, "data/ressources/antiquite.json")
    d = json.load(open(chemin))
    for rid, r in d["ressources"].items():
        if rid in AU_SOL:
            r["au_sol"] = chemins[rid]
    open(chemin, "w").write(json.dumps(d, ensure_ascii=False, indent=2) + "\n")
    # dessins en pixels : falaise d'hématite, icônes (palette de l'Antiquité)
    flanc_hematite()
    habillage_fer()
    habillage_classique()
    suite()
    for nom, dessin in ICONES.items():
        AB.ecrire(icones_ressources.icone(dessin), "ui/ressources/%s.png" % nom)
    pa = json.load(open(AB.PAL_ANTIQ))
    pa["assets"] = sorted(set(pa["assets"]) | set(AB.ECRITS) | set(ECRITS_PL))
    open(AB.PAL_ANTIQ, "w").write(json.dumps(pa, ensure_ascii=False, indent=2) + "\n")
    json.dump({"age": "antiquite", "herite": "antiquite",
               "note": "Famille PixelLab de l'Antiquité (outils/assets_antiquite.py) : teintes tirées des dessins "
                       "PixelLab de l'âge du bronze et du fer, aucune proche de l'orange du feu. Seuls les assets "
                       "listés dans « assets » peuvent l'employer (tests/test_assets.gd).",
               "couleurs": {"pl_ant_%02d" % i: c for i, c in enumerate(fam)},
               "assets": sorted(ECRITS_PL)}, open(PAL_PL, "w"), ensure_ascii=False, indent=2)
    print("%d dessins PixelLab, %d dessins en pixels, %d teintes" % (len(ECRITS_PL), len(AB.ECRITS), len(fam)))


if __name__ == "__main__":
    main()
