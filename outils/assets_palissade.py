#!/usr/bin/env python3
"""La palissade (demande d'Axel du 24/12 : « faut que ça se raccorde, faut qu'on puisse faire le tour,
faut qu'il y ait une porte »). Dessins en pixels fins (2 par unité du monde), palette de la préhistoire :

- sprites/camp/pieux_brins.png : huit pieux, tous liés à la même hauteur. scripts/enceinte.gd les plante
  un à un le long du tracé, dans n'importe quelle direction : c'est ce qui raccorde les sections.
- sprites/camp/porte_pieux_vues.png : la porte de face fermée, de face ouverte, de côté fermée, de côté
  ouverte. Le milieu du seuil est à PIED pixels du bas de la case.
- sprites/camp/pieux.png et porte_pieux.png : une image de chacune, pour les fenêtres et le livre.

Usage : python3 outils/assets_palissade.py   (depuis la racine du projet)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generer_assets import P, sauver  # noqa: E402
from PIL import Image  # noqa: E402

LARGE, HAUT = 14, 104        # case d'un pieu
PIED = 24                    # sous le seuil de la porte, dans sa case
CASE = (100, 200)            # case d'une vue de la porte
VARIANTES = 8


def c(nom):
    v = P[nom]
    return tuple(v[:3]) + (255,) if not isinstance(v, str) else tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def rondin(im, x, bas, haut, large, rng, pointe=11, liens=()):
    """Un tronc debout : lumière à gauche, ombre à droite, écorce, pointe taillée à la hache."""
    tons = ["terre_2", "terre_3", "terre_3", "terre_2", "terre_2", "terre_1", "terre_1"]
    clair = rng.random() < 0.35
    for i in range(large):
        n = tons[min(len(tons) - 1, i * len(tons) // large)]
        for y in range(haut + pointe, bas + 1):
            im.putpixel((x + i, y), c(n))
    if clair:
        for y in range(haut + pointe + 4, bas - 6):
            if rng.random() < 0.7:
                im.putpixel((x + 2, y), c("terre_4"))
    # fil du bois et nœuds
    for _ in range(9):
        i, y0 = rng.randrange(1, large - 1), rng.randrange(haut + pointe + 3, bas - 12)
        for y in range(y0, y0 + rng.randrange(4, 11)):
            im.putpixel((x + i, y), c("terre_1" if i > 2 else "terre_2"))
    y = rng.randrange(haut + pointe + 8, bas - 20)
    for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        im.putpixel((x + large // 2 - 1 + dx, y + dy), c("roux_1"))
    # la pointe : bois clair mis à nu, deux facettes
    axe = x + (large - 1) / 2 + rng.choice([-0.5, 0, 0.5])
    for k in range(pointe):
        demi = 0.6 + (large / 2 - 0.5) * k / (pointe - 1)
        for i in range(large):
            if abs(x + i - axe) <= demi:
                im.putpixel((x + i, haut + k), c("sable_2" if x + i < axe else "sable_1"))
    for i in range(large):
        if rng.random() < 0.6:
            im.putpixel((x + i, haut + pointe), c("sable_1"))
    # pied : l'ombre et la terre tassée
    for i in range(large):
        im.putpixel((x + i, bas), c("roux_1"))
        im.putpixel((x + i, bas - 1), c("terre_1"))
    for y in liens:
        for i in range(-1, large + 1):
            if 0 <= x + i < im.width:
                im.putpixel((x + i, y), c("sable_3" if (i + y) % 3 else "sable_1"))
                im.putpixel((x + i, y + 1), c("sable_1"))
                im.putpixel((x + i, y + 2), c("terre_1"))


def cerner(im):
    """Contour sombre et fin du dessin, jamais noir."""
    res = im.copy()
    for y in range(im.height):
        for x in range(im.width):
            if im.getpixel((x, y))[3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < im.width and 0 <= y + dy < im.height and im.getpixel((x + dx, y + dy))[3]:
                    res.putpixel((x, y), c("roux_1"))
                    break
    return res


def brins():
    res = []
    for v in range(VARIANTES):
        rng = random.Random(410 + v)
        im = Image.new("RGBA", (LARGE, HAUT), (0, 0, 0, 0))
        haut = HAUT - 2 - [86, 90, 84, 92, 87, 82, 89, 85][v]
        rondin(im, 2, HAUT - 2, haut, 10, rng, liens=(HAUT - 62, HAUT - 30))
        res.append(cerner(im))
    return res


def planter(im, liste, x, y, v):
    """Un pieu dont le pied est au centre en (x, y), comme le fait scripts/enceinte.gd."""
    b = liste[v % len(liste)]
    im.alpha_composite(b, (int(x - LARGE / 2), int(y - HAUT + 2)))


def montant(im, x, y, rng, haut=104, large=12):
    p = Image.new("RGBA", im.size, (0, 0, 0, 0))
    rondin(p, int(x - large / 2), int(y), int(y - haut), large, rng, pointe=5, liens=(int(y - 84), int(y - 78)))
    im.alpha_composite(cerner(p))


def vantail(im, x0, x1, bas, haut, rng, fuite=0):
    """Un battant de planches liées par deux traverses. fuite : de combien il recule vers le fond (ouvert)."""
    p = Image.new("RGBA", im.size, (0, 0, 0, 0))
    n = max(1, round((x1 - x0) / 7))
    for k in range(n):
        a = x0 + (x1 - x0) * k // n
        b = x0 + (x1 - x0) * (k + 1) // n - 1
        dy = -fuite * k // max(1, n - 1)
        h = haut + rng.randrange(0, 4)
        ton = rng.choice([("terre_4", "terre_3", "terre_2"), ("terre_3", "terre_3", "terre_1"), ("sable_1", "terre_3", "terre_1")])
        for x in range(a, b + 1):
            t = ton[0] if x == a else ton[2] if x == b else ton[1]
            for y in range(bas - h + dy, bas + dy + 1):
                p.putpixel((x, y), c(t))
        for h2 in (18, 52):
            for x in range(a, b + 1):
                for j in range(5):
                    p.putpixel((x, bas - h2 + dy - j), c(["terre_1", "terre_2", "terre_2", "terre_3", "terre_4"][j]))
            p.putpixel(((a + b) // 2, bas - h2 + dy - 2), c("sable_3"))
    im.alpha_composite(cerner(p))


def linteau(im, x0, x1, y0, y1, ep=7):
    """La poutre qui relie les montants, et une ramure de cerf dessus."""
    p = Image.new("RGBA", im.size, (0, 0, 0, 0))
    for x in range(x0, x1 + 1):
        y = round(y0 + (y1 - y0) * (x - x0) / max(1, x1 - x0))
        for j in range(ep):
            p.putpixel((x, y + j), c(["terre_4", "terre_3", "terre_3", "terre_2", "terre_2", "terre_1", "terre_1"][j]))
    im.alpha_composite(cerner(p))


def ramure(im, cx, y):
    p = Image.new("RGBA", im.size, (0, 0, 0, 0))
    traits = [(0, 0), (1, -1), (3, -2), (5, -4), (7, -7), (8, -10), (8, -13), (4, -6), (4, -9), (10, -11), (11, -13)]
    for s in (-1, 1):
        for dx, dy in traits:
            for e in (0, 1):
                p.putpixel((int(cx + s * dx + (e if s > 0 else -e)), y + dy), c("sable_3" if e == 0 else "sable_2"))
    for dx in range(-2, 3):
        for dy in range(0, 4):
            p.putpixel((int(cx + dx), y + dy), c("ciel_4" if dx < 1 else "sable_2"))
    im.alpha_composite(cerner(p))


def vues():
    """La porte va d'un nœud du tracé au suivant : 40 unités (80 pixels) entre les axes de ses deux montants."""
    w, h = CASE
    seuil = h - PIED
    g, d, m = 10, 90, 50
    res = []
    # de face, fermée puis ouverte
    for ouverte in (False, True):
        rng = random.Random(77)
        im = Image.new("RGBA", CASE, (0, 0, 0, 0))
        if ouverte:       # chaque battant rabattu vers l'intérieur, contre son montant
            vantail(im, g + 4, g + 18, seuil - 1, 72, rng, fuite=8)
            r = Image.new("RGBA", CASE, (0, 0, 0, 0))
            vantail(r, w - d + 4, w - d + 18, seuil - 1, 72, rng, fuite=8)
            im.alpha_composite(r.transpose(Image.FLIP_LEFT_RIGHT))
        else:
            vantail(im, g + 5, m, seuil - 1, 72, rng)
            vantail(im, m + 1, d - 4, seuil - 1, 72, rng)
        montant(im, g, seuil, rng)
        montant(im, d, seuil, rng)
        linteau(im, g - 7, d + 7, seuil - 92, seuil - 92)
        ramure(im, m, seuil - 94)
        res.append(im)
    # de côté : les montants l'un derrière l'autre, à 20 unités de part et d'autre du milieu. Le fond
    # (montant du nord, battants) et le devant (montant du sud, poutre) sont à part : on passe entre eux
    nord, sud = seuil - 40, seuil + 40
    for ouverte in (False, True):
        rng = random.Random(78)
        im = Image.new("RGBA", CASE, (0, 0, 0, 0))
        montant(im, m, nord, rng)
        if ouverte:
            vantail(im, m + 5, m + 36, nord + 4, 72, rng, fuite=-3)
        else:
            p = Image.new("RGBA", CASE, (0, 0, 0, 0))
            bas = h - 1                     # le montant du sud cache la fin
            for y in range(nord - 70, bas + 1):
                for x in range(m - 3, m + 4):
                    dessus = y < bas - 72    # le chant du haut, vu en enfilade
                    ton = ("terre_4", "terre_3", "terre_2") if dessus else ("terre_3", "terre_2", "terre_1")
                    p.putpixel((x, y), c(ton[0 if x < m - 1 else 1 if x < m + 2 else 2]))
            for y in range(nord - 66, bas - 72, 7):
                for x in range(m - 3, m + 4):
                    p.putpixel((x, y), c("terre_1"))
            im.alpha_composite(cerner(p))
        res.append(im)
    rng = random.Random(79)
    im = Image.new("RGBA", CASE, (0, 0, 0, 0))
    p = Image.new("RGBA", CASE, (0, 0, 0, 0))
    for y in range(seuil - 92 - 84, seuil - 88):
        for x in range(m - 4, m + 5):
            p.putpixel((x, y), c("terre_4" if x < m - 1 else "terre_3" if x < m + 3 else "terre_2"))
    im.alpha_composite(cerner(p))
    montant(im, m, seuil, rng)
    res.append(im)
    return res


def enregistrer(im, chemin):
    im.info["fine"] = True
    sauver(im, chemin)


def feuille(images, chemin):
    w, h = images[0].size
    f = Image.new("RGBA", (w * len(images), h), (0, 0, 0, 0))
    for k, im in enumerate(images):
        f.paste(im, (k * w, 0))
    enregistrer(f, chemin)


def section(liste, n):
    """n pieux côte à côte, pour les fenêtres."""
    im = Image.new("RGBA", (8 + n * 10 + 4, HAUT), (0, 0, 0, 0))
    for k in range(n):
        planter(im, liste, 10 + k * 10, HAUT - 2, k * 3 + 1)
    return im


def cadrer(im, w, h):
    f = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    f.alpha_composite(im, ((w - im.width) // 2, h - im.height))
    return f


def icone_tour():
    """Le tour du village : des pieux en rond, une porte ouverte devant."""
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    ronds = sorted(((11.5 + 9.5 * math.cos(a), 14.5 + 6.5 * math.sin(a)) for a in [math.tau * (k + 0.5) / 14 for k in range(14)]), key=lambda q: q[1])
    for x, y in ronds:
        x, y = round(x), round(y)
        if y > 19 and abs(x - 11.5) < 3:
            continue                        # la porte
        for dy in range(6):
            im.putpixel((x, y - dy), c("sable_3" if dy == 5 else "terre_4"))
            if dy < 5:
                im.putpixel((x + 1, y - dy), c("terre_3"))
    return cerner(im)


def icone_reprendre():
    """Une flèche qui revient sur ses pas."""
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    for k in range(120):
        a = math.radians(-165 + k * 2)
        for r in (5.6, 6.6, 7.4):
            im.putpixel((round(12.5 + r * math.cos(a)), round(13 + r * math.sin(a))), c("sable_3" if r < 7 else "sable_2"))
    for k in range(6):                      # la pointe, vers le bas à gauche
        for x in range(k, 11 - k):
            im.putpixel((x + 1, 11 + k), c("sable_3" if x < 6 else "sable_2"))
    return cerner(im)


if __name__ == "__main__":
    os.makedirs(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/ui/clotures"), exist_ok=True)
    enregistrer(icone_tour(), "ui/clotures/tour.png")
    enregistrer(icone_reprendre(), "ui/clotures/reprendre.png")
    b = brins()
    feuille(b, "sprites/camp/pieux_brins.png")
    v = vues()
    feuille(v, "sprites/camp/porte_pieux_vues.png")
    enregistrer(cadrer(section(b, 7), 88, 104), "sprites/camp/pieux.png")
    enregistrer(cadrer(v[0].crop((0, CASE[1] - PIED - 118, CASE[0], CASE[1] - PIED + 2)), 100, 120), "sprites/camp/porte_pieux.png")
