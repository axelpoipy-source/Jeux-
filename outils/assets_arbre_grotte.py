#!/usr/bin/env python3
"""Fond de l'arbre des savoirs à la préhistoire : une paroi de grotte peinte (choix d'Axel, 22/12).

Usage : python3 outils/assets_arbre_grotte.py   (depuis la racine du projet)
Écrit dans assets/ui/arbre_grotte/ :
- paroi.png : la roche, plus grande que tous les écrans courants, coupée au centre par le jeu
  (jamais répétée : aucun motif ne revient) ;
- masque.png et bord.png : le bord déchiqueté de la paroi et l'ombre qui s'y pose, en 9 tranches
  (coins de MARGE pixels fins, bords répétables sans couture) ;
- une image par peinture (bêtes tirées des sprites du jeu, mains soufflées), posées sur la roche
  par data/technologies/branches.json, « arbre_motifs ».
Couleurs : palette de la préhistoire et famille PixelLab (à lister dans prehistoire_pixellab.json).
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SORTIE = os.path.join(RACINE, "assets/ui/arbre_grotte")
L, H = 1440, 640            # paroi, en pixels fins
MARGE = 64                  # coins des 9 tranches du bord
TUILE = 192                 # partie répétée du bord

PAL = {}
for _f in ("prehistoire", "prehistoire_pixellab"):
    PAL.update(json.load(open(os.path.join(RACINE, "data/palettes/%s.json" % _f)))["couleurs"])


def rgb(nom):
    return np.array([int(PAL[nom][i:i + 2], 16) for i in (0, 2, 4)], np.uint8)


def bruit(l, h, sx, sy, graine, octaves=1):
    """Bruit lisse 0..1, taches de sx par sy pixels."""
    total, a, s = np.zeros((h, l), np.float32), 1.0, 0.0
    for k in range(octaves):
        r = np.random.default_rng(graine + k * 97)
        g = r.random((max(2, int(h / max(sy / 2 ** k, 1)) + 3), max(2, int(l / max(sx / 2 ** k, 1)) + 3)))
        total += a * np.asarray(Image.fromarray(g.astype(np.float32)).resize((l, h), Image.BICUBIC))
        s, a = s + a, a * .5
    return total / s


def rampe(v, noms, graine, trame=.35):
    """Valeur 0..1 en tons de la palette ; frontières mêlées par petits amas de 2 pixels."""
    h, l = v.shape
    g = np.kron(np.random.default_rng(graine).random((h // 2 + 1, l // 2 + 1)), np.ones((2, 2)))[:h, :l]
    i = np.clip(np.floor(v * len(noms) + (g - .5) * trame), 0, len(noms) - 1).astype(int)
    return np.stack([rgb(n) for n in noms])[i]


def fissures(l, h, graine, nombre, longueur, pas=5):
    r = np.random.default_rng(graine)
    im = Image.new("L", (l * 2, h * 2), 0)
    d = ImageDraw.Draw(im)
    for _ in range(nombre):
        x, y, a = r.random() * l, r.random() * h, r.random() * 6.28
        for _ in range(int(longueur * (.4 + r.random()))):
            a += (r.random() - .5) * 1.1
            x2, y2 = x + math.cos(a) * pas, y + math.sin(a) * pas
            d.line([2 * x, 2 * y, 2 * x2, 2 * y2], fill=255, width=3)
            x, y = x2, y2
    return np.asarray(im.resize((l, h), Image.BOX)) > 110


def paroi():
    """Roche plissée éclairée d'en haut à gauche ; plus calme au centre, là où se lit l'arbre."""
    y, x = np.mgrid[0:H, 0:L].astype(np.float32)
    calme = np.clip(1.35 - np.abs(x - L / 2) / 250, 0, 1)
    k = 1 - .7 * calme
    a1 = 1 - np.abs(bruit(L, H, 150, 95, 3, 2) - .5) * 2
    a2 = 1 - np.abs(bruit(L, H, 58, 40, 5, 3) - .5) * 2
    relief = -a1 ** 3 * 46 * (1 - .55 * calme) - a2 ** 4 * 20 * k + bruit(L, H, 5, 5, 7, 2) * 2.2 * k
    gy, gx = np.gradient(relief)
    v = .50 + np.clip(-(gx + gy) * .15, -.30, .26) + (bruit(L, H, 240, 160, 11, 2) - .5) * .22 - a1 ** 14 * .16 * k
    f = fissures(L, H, 31, 18, 26)
    f &= calme < .8
    v[np.roll(np.roll(f, 1, 0), 1, 1)] += .12
    v[f] -= .28
    return rampe(v, ["roux_1", "pl_26", "brun_2", "pl_36", "terre_1", "terre_1", "pl_44", "pl_58", "pl_61", "pl_68"], 1)


def onde(n, periode, graine):
    """Bord irrégulier qui se raccorde à lui-même tous les `periode` pixels."""
    r = np.random.default_rng(graine)
    t = np.arange(n) / periode * 2 * math.pi
    return sum(r.uniform(.5, 1) / f ** .6 * np.sin(f * t + r.uniform(0, 6.28)) for f in (2, 3, 5, 8, 13, 21))


def bord():
    """Masque de la paroi (déchiqueté) et ombre qui assombrit la roche vers le bord."""
    n = MARGE * 2 + TUILE
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    cotes = []
    for k, (dist, sens) in enumerate(((x, 0), (n - 1 - x, 0), (y, 1), (n - 1 - y, 1))):
        o = onde(n, TUILE, 40 + k)
        cotes.append(dist - 8 - 3.2 * (o[:, None] if sens == 0 else o[None, :]))
    d = np.minimum.reduce(cotes)
    # coins rognés
    for cx in (0, n - 1):
        for cy in (0, n - 1):
            d = np.minimum(d, (np.abs(x - cx) + np.abs(y - cy) - 30) * .7)
    m = d > 0
    # grain périodique, lui aussi raccordé
    g = np.tile(np.kron(np.random.default_rng(8).random((TUILE // 2, TUILE // 2)), np.ones((2, 2))), (3, 3))[:n, :n]
    # taches lisses au même pas : l'ombre avance par nappes, pas en poussière
    t = np.tile(np.random.default_rng(9).random((TUILE // 12, TUILE // 12)).astype(np.float32), (5, 5))
    t = np.asarray(Image.fromarray(t).resize((TUILE * 5, TUILE * 5), Image.BICUBIC))[TUILE:TUILE + n, TUILE:TUILE + n]
    a = np.zeros((n, n, 4), np.uint8)
    for portee, ton in ((40, "roux_1"), (25, "brun_2"), (10, "brun_1")):
        a[m & (d < portee * (.35 + .8 * t + .22 * g))] = [*rgb(ton), 255]
    a[m & (d < 3)] = [*rgb("brun_1"), 255]
    # épaisseur de la roche : une ombre portée sous le bord, en bas à droite
    ombre = np.zeros_like(m)
    for k in range(1, 6):
        ombre[k:, k:] |= m[:-k, :-k]
    a[ombre & ~m] = [*rgb("brun_1"), 255]
    masque = np.zeros((n, n, 4), np.uint8)
    masque[m] = [*rgb("brun_1"), 255]
    return masque, a


def erode(m, k):
    for _ in range(k):
        m = m & np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1)
    return m


def bete(sprite, cote, hauteur, miroir, tons, graine):
    """Une bête du jeu peinte à l'ocre ou au charbon : aplat usé par la roche, contour charbonneux."""
    im = Image.open(os.path.join(RACINE, "assets/sprites/%s.png" % sprite)).convert("RGBA").crop((0, 0, cote * 2, cote * 2))
    im = im.crop(im.getbbox())
    k = hauteur / im.height
    im = im.resize((round(im.width * k), hauteur), Image.LANCZOS if k < 1 else Image.NEAREST)
    if miroir:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    s = np.asarray(im).astype(np.float32)
    l, h = (s.shape[1] + 7) // 4 * 4, (s.shape[0] + 7) // 4 * 4
    m, clair = np.zeros((h, l), bool), np.zeros((h, l), np.float32)
    m[2:2 + s.shape[0], 2:2 + s.shape[1]] = s[..., 3] > 128
    clair[2:2 + s.shape[0], 2:2 + s.shape[1]] = s[..., :3].mean(-1) / 255
    usure, grain = bruit(l, h, 7, 7, graine, 2), np.random.default_rng(graine + 1).random((h, l))
    t = np.clip(clair * 1.5 + (usure - .5) * .9, 0, .999)
    a = np.zeros((h, l, 4), np.uint8)
    reste = m & (usure + grain * .35 > .42)
    a[reste, :3] = np.stack([rgb(q) for q in tons])[(t * len(tons)).astype(int)][reste]
    a[reste, 3] = 255
    a[m & ~erode(m, 2) & (grain > .12)] = [*rgb("brun_1"), 255]
    return a


def main_soufflee(echelle, sens, ton, ombre, graine):
    """Main négative : le pigment soufflé autour de la main laisse la roche nue."""
    n = int(104 * echelle) // 4 * 4 + 4
    c = n / 2
    im = Image.new("L", (n * 2, n * 2), 0)
    d = ImageDraw.Draw(im)

    def p(x, y):
        return 2 * (c + sens * (x - 48) * echelle), 2 * (c + (y - 55) * echelle)
    (ax, ay), (bx, by) = p(33, 45), p(63, 79)
    d.ellipse([min(ax, bx), ay, max(ax, bx), by], fill=255)
    for (x0, y0, x1, y1) in ((36, 52, 26, 30), (43, 48, 40, 18), (50, 47, 52, 14), (57, 50, 62, 20), (60, 64, 78, 46)):
        d.line([p(x0, y0), p(x1, y1)], fill=255, width=int(15 * echelle))
        (x, y), r = p(x1, y1), 7 * echelle
        d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    d.line([p(48, 74), p(50, 98)], fill=255, width=int(40 * echelle))
    m = np.asarray(im.resize((n, n), Image.BOX)) > 110
    y, x = np.mgrid[0:n, 0:n]
    r = np.hypot(x - c, y - c + 4) / echelle
    souffle = ~m & (np.random.default_rng(graine).random((n, n)) < np.clip(1.25 - r / 42, 0, .88))
    a = np.zeros((n, n, 4), np.uint8)
    a[souffle] = [*rgb(ton), 255]
    a[souffle & (bruit(n, n, 7, 7, graine + 1, 2) < .42)] = [*rgb(ombre), 255]
    return a


ROUGE = ["ocre_rouge_1", "pl_52", "pl_60", "pl_65"]
NOIR = ["brun_1", "gris_1", "pl_25", "pl_31"]
OCRE = ["roux_3", "roux_4", "pl_68", "roux_5"]


def main():
    os.makedirs(SORTIE, exist_ok=True)
    masque, ombre = bord()
    images = {
        "paroi": paroi(), "masque": masque, "bord": ombre,
        "aurochs": bete("aurochs_pl", 66, 104, False, ROUGE, 13),
        "cheval": bete("cheval_pl", 52, 78, False, NOIR, 15),
        "cerf": bete("cerf_pl", 52, 104, True, OCRE, 17),
        "mammouth": bete("mammouth_pl", 84, 96, True, ROUGE, 19),
        "bouquetin": bete("bouquetin_pl", 36, 62, True, NOIR, 21),
        "main_rouge": main_soufflee(1.0, 1, "pl_65", "pl_60", 31),
        "main_ocre": main_soufflee(.86, -1, "roux_4", "roux_3", 33),
        "main_claire": main_soufflee(.74, 1, "pl_77", "pl_73", 35),
    }
    for nom, a in images.items():
        Image.fromarray(a).save(os.path.join(SORTIE, nom + ".png"))


if __name__ == "__main__":
    main()
