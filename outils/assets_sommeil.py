#!/usr/bin/env python3
"""Dormir (demande d'Axel du 23/12 : « refais l'animation dormir dans le lit »).

Le dormeur est vu d'en haut, blotti sur le flanc, genoux ramassés, la tête à gauche sur l'oreiller.
C'est l'image « accroupi de profil » des feuilles PixelLab du personnage, basculée : mêmes traits,
mêmes tenues, cheveux toujours marqués (outils/pixellab/cles_apparence.py). La couverture, taillée
sur sa silhouette, est une image à part : les teintes choisies par le joueur ne la touchent pas.

Sorties, dans assets/sprites/sommeil/ : <personne>.png (une ligne par tenue, IMAGES en colonnes),
couverture_<matiere>_<personne>.png (mêmes lignes, COUVERTURES en colonnes), les lits à taille
d'homme (LITS : le dessin PixelLab tourné, l'oreiller à gauche, et allongé) et z.png. La scène
(durées, ordre des images) est décrite dans data/sommeil.json.
À relancer après toute régénération des feuilles de personnages ou des lits ; les palettes sont
déclarées ici même. Usage : python3 outils/assets_sommeil.py
"""
import json
import os
import random

import numpy as np
from PIL import Image
from scipy import ndimage

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SPRITES = os.path.join(RACINE, "assets", "sprites")
SORTIE = os.path.join(SPRITES, "sommeil")
C = 80                       # côté d'une image, en pixels fins
MILIEU = 58                  # ligne du milieu du lit dans l'image (lit de 40 px posé à la ligne 78)
GENS = ["heros_pl", "tribu_pl_homme", "tribu_pl_femme", "tribu_pl_enfant"]
TENUES = ["", "_cape_fourrure", "_vetement_chaud", "_vetement_leger"]
IMAGES = ["ouvert", "expire", "inspire"]
COUVERTURES = ["moitie", "monte", "expire", "inspire"]
ACCROUPI = (3, 4)            # ligne et image du geste « ramasser », de profil
AUTRE_POSE = {"heros_pl": (7, 4), "heros_pl_cape_fourrure": (7, 4)}   # accroupi, ses cheveux ou sa cape le cachent : à genoux (« boire »)
PAUPIERE = "682a2c"
# lit -> [dessin, tourné d'un quart de tour ?, colonnes ajoutées pour s'y étendre]
LITS = {
    "lit_feuilles_1": ("pl/lit_feuilles_pl_1.png", True, 12),
    "lit_feuilles_2": ("pl/lit_feuilles_pl_2.png", True, 12),
    "couche_feuilles_1": ("couche_feuilles_pl_1.png", True, 8),
    "couche_feuilles_2": ("couche_feuilles_pl_2.png", False, 12),
}
MATIERES = {
    # du plus sombre au plus clair, puis le contour
    "feuilles": (["2f321f", "455323", "47682e", "618038", "819e49"], "13200e"),
    "peaux": (["4c2b27", "633b22", "80542d", "9c6740", "a87656"], "210c10"),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def blotti(nom, clos):
    """Le dormeur, découpé au plus juste."""
    y, x = AUTRE_POSE.get(nom, ACCROUPI)
    img = Image.open(os.path.join(SPRITES, nom + ".png")).convert("RGBA").crop((x * C, y * C, (x + 1) * C, (y + 1) * C))
    if nom in AUTRE_POSE:                  # ni l'eau qu'il buvait
        for y in range(C):
            for x in range(C):
                r, v, b, a = img.getpixel((x, y))
                if a and b > r + 8 and b > 90:
                    img.putpixel((x, y), (0, 0, 0, 0))
    # sans le caillou qu'il ramassait
    bouts, n = ndimage.label(np.array(img)[..., 3] > 0, np.ones((3, 3)))
    corps = 1 + int(np.argmax(ndimage.sum(bouts > 0, bouts, range(1, n + 1))))
    for y, x in zip(*np.nonzero((bouts > 0) & (bouts != corps))):
        img.putpixel((int(x), int(y)), (0, 0, 0, 0))
    if clos:
        # paupière baissée : le blanc de l'œil devient un trait
        haut = img.getbbox()[1]
        for y in range(haut + 4, haut + 20):
            for x in range(44, 62):
                r, v, b, a = img.getpixel((x, y))
                if a and min(r, v, b) > 140 and max(r, v, b) - min(r, v, b) < 90:
                    img.putpixel((x, y), rgb(PAUPIERE))
    img = img.transpose(Image.FLIP_LEFT_RIGHT).transpose(Image.ROTATE_90)
    return img.crop(img.getbbox())


def inspirer(img):
    """Le flanc se soulève : une ligne de plus au milieu, le dos monte d'un pixel."""
    m = img.height * 2 // 5
    g = Image.new("RGBA", (img.width, img.height + 1))
    g.paste(img.crop((0, 0, img.width, m)), (0, 0))
    g.paste(img.crop((0, m - 1, img.width, img.height)), (0, m))
    return g


def poser(img, bas):
    out = Image.new("RGBA", (C, C))
    out.paste(img, (C // 2 - img.width // 2, bas - img.height))
    return out


def images(nom):
    clos = blotti(nom, True)
    bas = MILIEU + (clos.height + 1) // 2
    return [poser(blotti(nom, False), bas), poser(clos, bas), poser(inspirer(clos), bas)]


# ------------------------------------------------------------------ couvertures
FEUILLES = [                              # limbe (o), nervure (n), ombre portée (s)
    ["..oo..", ".onoo.", "oonooo", "ooonoo", ".oonos", "..oos."],
    ["..oo..", ".oono.", "ooonoo", "oonoos", ".onos.", "..os.."],
    [".ooo...", "oonnoo.", "ooonnoo", ".soooos", "..sss.."],
    ["...ooo.", ".oonnoo", "oonnoos", "ooooos.", ".sss..."]]


def grain(matiere, graine):
    """Relief de la matière, pixel par pixel : feuilles jetées en vrac, ou poils couchés."""
    rng = random.Random(graine)
    d = {}
    if matiere == "feuilles":
        for _ in range(600):
            f, ton = rng.choice(FEUILLES), rng.choice([-0.7, 0, 0, 0.5, 0.9])
            x, y = rng.randint(20, 70), rng.randint(30, 80)
            for j, l in enumerate(f):
                for i, c in enumerate(l):
                    if c != ".":
                        d[(x + i, y + j)] = {"o": 0.0, "n": 1.0, "s": -1.5}[c] + ton
    else:
        for _ in range(1100):
            x, y, ton = rng.randint(20, 72), rng.randint(30, 80), rng.choice([-0.7, -0.25, 0, 0.3, 0.6])
            pente = rng.choice([0, 0, 1, -1])
            for k in range(rng.randint(2, 4)):
                d[(x + k, y + (k // 2) * pente)] = ton
    return d


def couverture(matiere, corps, part, relief):
    """Jetée sur les jambes et les hanches ; part : ce qu'elle couvre du corps, depuis les pieds."""
    teintes, contour = MATIERES[matiere]
    plein = ndimage.binary_closing(np.pad(np.array(corps)[..., 3] > 0, 12), np.ones((3, 3)), 6)[12:-12, 12:-12]
    plein = ndimage.binary_dilation(ndimage.binary_opening(plein, np.ones((3, 3)), 2), iterations=3)
    xs = np.nonzero(plein.any(0))[0]
    bord = xs[-1] - (xs[-1] - xs[0]) * part
    for y in range(C):
        vague = [0, 1, 1, 2, 1, 0, -1, -1][(y // 2) % 8] if matiere == "peaux" else [0, 2, 1, -1, 0, 1, -2][y % 7]
        plein[y, :max(0, int(round(bord + vague + abs(y - MILIEU) * 0.12)))] = False
    plein[:MILIEU - 19] = plein[MILIEU + 20:] = False      # pas plus large que le lit : un pied peut dépasser
    plein[[0, -1], :] = plein[:, [0, -1]] = False
    loin = ndimage.distance_transform_edt(np.pad(plein, 1))[1:-1, 1:-1]
    # l'ourlet n'est pas un bord bombé : il repose sur le corps
    im = Image.new("RGBA", (C, C))
    matieres = grain(matiere, 3)
    lignes = np.nonzero(plein.any(1))[0]
    for y, x in zip(*np.nonzero(plein)):
        x, y = int(x), int(y)
        dehors = [not plein[y + j, x + i] for i, j in ((1, 0), (0, 1), (0, -1))]
        ourlet = x - int(np.nonzero(plein[y])[0][0])
        t = (y - lignes[0]) / max(1, lignes[-1] - lignes[0])
        n = 2.6 - 2.2 * t * t + (0.4 if t < 0.35 else 0.0) - (0.6 if loin[y, x] < 3 and t > 0.5 else 0.0) + relief
        n += 0.8 * matieres.get((x, y), 0)
        coul = contour if any(dehors) else teintes[max(0, min(4, int(round(n))))]
        if matiere == "peaux" and ourlet < 4 and not any(dehors):
            coul = ["b59c80", "e2dabf", "d4c19d", "4c2b27"][ourlet]      # la laine de l'envers, au rabat
        im.putpixel((x, y), rgb(coul))
    return im


def personne(nom):
    corps = Image.new("RGBA", (C * len(IMAGES), C * len(TENUES)))
    couv = {m: Image.new("RGBA", (C * len(COUVERTURES), C * len(TENUES))) for m in MATIERES}
    for r, tenue in enumerate(TENUES):
        vues = images(nom + tenue)
        for c, im in enumerate(vues):
            corps.paste(im, (c * C, r * C))
        for m in MATIERES:
            for c, (im, part, relief) in enumerate([(vues[1], 0.2, 0), (vues[1], 0.36, 0), (vues[1], 0.52, 0), (vues[2], 0.52, 0.2)]):
                couv[m].paste(couverture(m, im, part, relief), (c * C, r * C))
    corps.save(os.path.join(SORTIE, nom + ".png"))
    for m in MATIERES:
        couv[m].save(os.path.join(SORTIE, "couverture_%s_%s.png" % (m, nom)))


# ------------------------------------------------------------------ lits, z
def lit(nom, source, tourne, plus):
    img = Image.open(os.path.join(SPRITES, source)).convert("RGBA")
    if tourne:
        img = img.transpose(Image.ROTATE_90)       # l'oreiller passe du haut à la gauche
    b = img.getbbox()
    img = img.crop(b)
    # une bande du milieu, retournée pour ne pas se répéter, allonge le lit
    x = img.width * 3 // 5
    bande = img.crop((x - plus, 0, x, img.height)).transpose(Image.FLIP_TOP_BOTTOM)
    long = Image.new("RGBA", (img.width + plus, img.height))
    long.paste(img.crop((0, 0, x, img.height)), (0, 0))
    long.paste(bande, (x, 0))
    long.paste(img.crop((x, 0, img.width, img.height)), (x + plus, 0))
    out = Image.new("RGBA", (56, 40))
    out.paste(long, (28 - long.width // 2, 40 - min(40, long.height)))
    out.save(os.path.join(SORTIE, nom + ".png"))


def lettre_z():
    """Le petit « z » du sommeil, ombré pour se lire de jour comme de nuit."""
    corps = ["#####", "...#.", "..#..", ".#...", "#####"]
    im = Image.new("RGBA", (8, 8))
    plein = {(x + 1, y + 1) for y, l in enumerate(corps) for x, c in enumerate(l) if c == "#"}
    for x in range(8):
        for y in range(8):
            if (x, y) in plein:
                im.putpixel((x, y), rgb("e2dabf"))
            elif (x - 1, y - 1) in plein or (x, y - 1) in plein:
                im.putpixel((x, y), rgb("31212b"))
    im.save(os.path.join(SORTIE, "z.png"))


def declarer():
    """Les dessins gardent les familles de couleurs de leurs personnages : on les y déclare."""
    for fichier in ("prehistoire_pixellab", "apparence"):
        chemin = os.path.join(RACINE, "data", "palettes", fichier + ".json")
        texte = open(chemin, encoding="utf-8").read()
        d = json.loads(texte)
        noms = ["sprites/sommeil/%s" % f for f in sorted(os.listdir(SORTIE)) if f.endswith(".png")]
        d["assets"] += [n for n in noms if n not in d["assets"]]
        indent = 1 if texte.startswith("{\n \"") else 2
        with open(chemin, "w", encoding="utf-8") as s:
            json.dump(d, s, ensure_ascii=False, indent=indent)
            s.write("\n" if texte.endswith("\n") else "")


if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    for nom in GENS:
        personne(nom)
    for nom, (source, tourne, plus) in LITS.items():
        lit(nom, source, tourne, plus)
    lettre_z()
    declarer()
