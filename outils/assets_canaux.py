#!/usr/bin/env python3
"""Canaux de pierre et fontaine (demande d'Axel du 24/12 : « des canaux en pierre qui amènent l'eau au
champ et au bâtiment qui en demande »).

Un canal est une clôture couchée au sol (data/clotures.json, famille « canal ») : une case fait PAS
unités et se dessine selon ses voisines, tout droit ou en biais. Les 47 raccords possibles sont peints
d'avance, à plat, vus de trois quarts : deux margelles de blocs, l'eau entre elles.

- sprites/antiquite/canaux.png : une colonne par raccord (ordre de `masques()`, le même que dans
  scripts/canaux.gd), rangées : à sec (2 allures), puis plein (2 allures x 3 images) ;
- sprites/antiquite/canal_prise.png : la prise d'eau et sa vanne, une colonne par direction, 3 images ;
- les mêmes, « _terre » : le canal de terre damée ;
- sprites/antiquite/canal.png : un bout de canal pour le livre et les icônes ;
- sprites/antiquite/fontaine.png : la fontaine, 4 images d'eau, puis à sec dessous.

Usage : python3 outils/assets_canaux.py (puis outils/assets_chantiers.py et outils/emprises.py).
"""
import json
import math
import os

import numpy as np
from PIL import Image

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SORTIE = os.path.join(RACINE, "assets", "sprites", "antiquite")
PAS = int(json.load(open(os.path.join(RACINE, "data", "clotures.json"), encoding="utf-8"))["pas_u"]) * 2
CASE = 72                       # une case de la planche, en pixels d'art
PRISE = 112
R, E = 13.0, 7.0                # demi-largeur du canal, de l'eau
HUIT = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]


def c(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


CLAIR, PIERRE, OMBRE, JOINT, NOIR = c("b59c80"), c("8f7a6c"), c("7e6860"), c("6b5453"), c("291c25")
BLANC, SOMBRE, CREUX = c("b9b3a4"), c("56534f"), c("413f40")
EAU, EAU_C, EAU_S, ECUME = c("3e6a78"), c("677280"), c("416660"), c("7fa8ad")
VASE, VASE_C, VASE_S = c("6b4f36"), c("8f6e4c"), c("4a3628")
MOUSSE, MOUSSE_S = c("5c674d"), c("4d5e35")
BOIS, BOIS_C, BOIS_S, BOIS_N = c("6e5636"), c("7c5e46"), c("4c3e2a"), c("3c282f")

TERRE = False                   # creusé dans la terre : une berge irrégulière, sans bloc


def h(*a):
    """Hasard fixe entre 0 et 1, tiré de la place."""
    v = 2166136261
    for x in a:
        v = ((v ^ (int(x) & 0xffff)) * 16777619) & 0xffffffff
        v ^= v >> 13
    return ((v * 2654435761) & 0xffffffff) / 4294967296.0


def masques():
    """Raccords possibles : jamais un biais à côté d'un bras droit (scripts/enceinte.gd « liens »)."""
    res = []
    for m in range(256):
        if all(not (m >> i & 1) or not (m >> ((i + 1) % 8) & 1 or m >> ((i - 1) % 8) & 1) for i in (1, 3, 5, 7)):
            res.append(m)
    return res


def bras(m):
    return [HUIT[i] for i in range(8) if m >> i & 1]


def place(x, y, dirs, debut=0.0, fin=None):
    """(distance à l'axe, abscisse le long du bras, numéro du bras) ; distance infinie hors du canal."""
    mieux = (1e9, 0.0, 0)
    for n, (dx, dy) in enumerate(dirs):
        lg = math.hypot(dx, dy)
        bout = PAS / 2 * lg if fin is None else fin
        t = (x * dx + y * dy) / lg
        if debut <= t <= bout:
            mieux = min(mieux, (abs(x * dy - y * dx) / lg, t, n))
    if debut == 0.0:
        d = math.hypot(x, y)
        a = (math.atan2(y, x) / math.tau) * 7
        if len(dirs) <= 1:
            d -= 4.0              # un canal qui s'arrête finit en petit bassin
        if d < mieux[0]:
            mieux = (d, a * 9 + 90, 9)
    return mieux


def peindre(cote, dirs, allure, image, debut=0.0, fin=None):
    """image : None à sec, sinon le numéro de l'image de l'eau."""
    a = np.zeros((cote, cote, 4), np.uint8)
    o = cote // 2
    dist = np.full((cote, cote), 1e9)
    ou = {}
    for j in range(cote):
        for i in range(cote):
            d = place(i - o + .5, j - o + .5, dirs, debut, fin)
            dist[j, i] = d[0]
            ou[j, i] = d

    def pierre(j, i):
        return 0 <= j < cote and 0 <= i < cote and E <= dist[j, i] < R

    def creux(j, i):
        return 0 <= j < cote and 0 <= i < cote and dist[j, i] < E

    def bloc(j, i):
        d, t, n = ou[j, i]
        x, y = i - o + .5, j - o + .5
        dx, dy = dirs[n] if n < 9 else (0, 0)
        cote_ = 1 if n < 9 and x * dy - y * dx > 0 else 0
        dec = 3 + int(h(n, cote_, allure) * 7)
        return int((t + dec) // 11), cote_, n

    for j in range(cote):
        for i in range(cote):
            if creux(j, i):
                k = next((k for k in range(1, 6) if pierre(j - k, i)), 0)
                if k:             # la paroi du fond, vue de face
                    a[j, i] = SOMBRE if k <= 2 else CREUX
                    if image is not None and k >= 4:
                        a[j, i] = EAU_S
                    continue
                n = ou[j, i][2]
                t = ou[j, i][1]
                if image is None:
                    v = h(i // 2, j // 2, allure, 3)
                    a[j, i] = VASE_C if v > .82 else VASE_S if v < .16 else VASE
                    continue
                # des rides qui courent le long du bras
                vx, vy = dirs[n] if n < 9 else (1, 0)
                lg = math.hypot(vx, vy)
                x, y = i - o + .5, j - o + .5
                long_, large = (x * vx + y * vy) / lg, (x * vy - y * vx) / lg
                v = h(math.floor((long_ + image * 4) / 6) % 5, math.floor(large / 1.5), n)
                a[j, i] = ECUME if v > .955 and large > -3 and int(t) % 6 < 4 else EAU_C if v > .72 else EAU_S if v < .14 else EAU
            elif pierre(j, i):
                b = bloc(j, i)
                joint = any(pierre(j + dj, i + di) and bloc(j + dj, i + di) != b for dj, di in ((0, 1), (1, 0)))
                v = h(i // 4, j // 3, b[2], allure) if TERRE else h(b[0], b[1], b[2], allure)
                base = CLAIR if v > .45 else PIERRE
                if v > .85:
                    base = BLANC
                if joint:
                    base = JOINT
                elif not pierre(j - 1, i):
                    base = BLANC if h(i // 2, j, 8) > .35 else CLAIR
                elif not pierre(j + 1, i):
                    base = OMBRE
                elif h(i, j, allure, 5) > .93:
                    base = OMBRE
                a[j, i] = base
            else:                 # la margelle dépasse un peu du sol : sa face de devant
                k = next((k for k in range(1, 5) if pierre(j - k, i)), 0)
                if k and dist[j, i] < 1e8:
                    a[j, i] = [OMBRE, JOINT, SOMBRE, NOIR][k - 1]
                    if k >= 3 and h(i // 2, allure, 7) > .7:
                        a[j, i] = MOUSSE if k == 3 else MOUSSE_S
                elif dist[j, i] < R + 1 and pierre(j + 1, i):
                    a[j, i] = JOINT
                elif dist[j, i] < R + 1.2 and (pierre(j, i + 1) or pierre(j, i - 1)):
                    a[j, i] = NOIR if h(j // 3, i, 2) > .25 else MOUSSE_S
    return a


def trait(a, x0, y0, x1, y1, tons):
    """Une pièce de bois épaisse de len(tons) pixels, de (x0, y0) à (x1, y1)."""
    n = int(max(abs(x1 - x0), abs(y1 - y0), 1))
    debout = abs(y1 - y0) > abs(x1 - x0)
    for k in range(n + 1):
        x, y = round(x0 + (x1 - x0) * k / n), round(y0 + (y1 - y0) * k / n)
        for q, t in enumerate(tons):
            i, j = (x + q - len(tons) // 2, y) if debout else (x, y + q - len(tons) // 2)
            if 0 <= j < a.shape[0] and 0 <= i < a.shape[1]:
                a[j, i] = t


def prise(d, image):
    """Du bord de la case jusque dans l'eau de la rivière, avec sa vanne de bois levée."""
    lg = math.hypot(*d)
    debut = PAS / 2 * lg
    a = peindre(PRISE, [d], 5, image, debut - .5, debut + 23)
    o = PRISE // 2
    ux, uy = d[0] / lg, d[1] / lg
    t = debut + 5
    pieds = sorted([(o + ux * t + s * uy * 10, o + uy * t - s * ux * 10) for s in (-1, 1)], key=lambda p: p[1])
    tete = 24
    (xa, ya), (xb, yb) = pieds
    # la pelle, relevée au-dessus du courant
    for q in range(8):
        trait(a, xa, ya - 9 - q, xb, yb - 9 - q, [BOIS_S if q in (0, 7) else BOIS_C if q % 4 == 1 else BOIS])
    for x, y in pieds:
        trait(a, x, y - tete, x, y + 1, [BOIS_N, BOIS_C, BOIS, BOIS_S, BOIS_N])
    trait(a, xa, ya - tete, xb, yb - tete, [BOIS_N, BOIS_C, BOIS, BOIS_S])
    return a


def ellipse(x, y, rx, ry):
    return (x / rx) ** 2 + (y / ry) ** 2


def fontaine(image):
    """Bassin rond de pierre de taille, colonne et vasque ; image None : elle attend l'eau."""
    w, ht = 92, 108
    a = np.zeros((ht, w, 4), np.uint8)
    cx, cy = w / 2, ht - 36       # milieu du bassin, au bord haut de la margelle
    RX, RY, MUR = 43, 22, 12

    def mur(x, y, haut):
        ang = math.acos(max(-1, min(1, x / RX)))
        b = int(ang * 6.2 + (0 if y < haut / 2 else .5))
        v = h(b, y >= haut / 2, 31)
        base = CLAIR if v > .5 else PIERRE
        if x > RX * .45:
            base = PIERRE if base == CLAIR else OMBRE
        if x > RX * .8:
            base = OMBRE
        voisin = int(math.acos(max(-1, min(1, (x + 1) / RX))) * 6.2 + (0 if y < haut / 2 else .5))
        return JOINT if voisin != b or y == haut // 2 else base

    for j in range(ht):
        for i in range(w):
            x, y = i - cx + .5, j - cy + .5
            dessus, dedans = ellipse(x, y, RX, RY), ellipse(x, y, RX - 7, RY - 5)
            if dessus <= 1:
                if dedans > 1:
                    b = int((math.atan2(y / RY, x / RX) + 4) * 4.4)
                    b2 = int((math.atan2(y / RY, (x + 1) / RX) + 4) * 4.4)
                    a[j, i] = JOINT if b != b2 else BLANC if h(b, 5) > .55 else CLAIR
                elif ellipse(x, y - 5, RX - 7, RY - 5) > 1 and y < 0:
                    a[j, i] = SOMBRE if ellipse(x, y - 2, RX - 7, RY - 5) > 1 else CREUX
                elif image is None:
                    v = h(i // 3, j // 2, 3)
                    a[j, i] = OMBRE if v > .8 else SOMBRE if v < .2 else JOINT
                else:
                    onde = math.sqrt(ellipse(x, y, RX - 7, RY - 5)) * 4 - image * .25
                    v = h(i // 4, j, image, 6)
                    a[j, i] = EAU_C if onde % 1 < .16 and v > .35 else ECUME if v > .965 else EAU_S if v < .1 else EAU
            else:
                k = j - (cy + RY * math.sqrt(max(0, 1 - (x / RX) ** 2)))
                if abs(x) < RX and 0 < k <= MUR:
                    a[j, i] = mur(x, k, MUR) if k <= MUR - 2 else SOMBRE
    # colonne et vasque
    vy = cy - 40
    for j in range(ht):
        for i in range(w):
            x, y = i - cx + .5, j - vy + .5
            large = 6 if 6 < j - vy < 34 else 9
            if vy + 4 < j <= cy + 3 and abs(x) < large:
                a[j, i] = CLAIR if x < -large * .3 else OMBRE if x > large * .4 else PIERRE
                if (j - int(vy)) % 11 == 0:
                    a[j, i] = JOINT
            e = ellipse(x, y, 21, 7)
            if e <= 1:
                fond = ellipse(x, y, 17, 4.6) <= 1
                a[j, i] = (CREUX if image is None else EAU_C if h(i // 3, j, image) > .6 else EAU) if fond else BLANC if x < 4 else CLAIR
            elif y > 0 and ellipse(x, y, 21, 12) <= 1:
                a[j, i] = CLAIR if x < -8 else OMBRE if x > 7 else PIERRE
    for j in range(int(vy) - 14, int(vy)):      # le bouton d'où jaillit l'eau
        for i in range(w):
            x = i - cx + .5
            if abs(x) < 3.5 - (2 if j < vy - 9 else 0):
                a[j, i] = CLAIR if x < 0 else OMBRE
    if image is not None:
        for s in (-1, 1):
            for k in range(26):      # deux arcs retombent dans la vasque
                x = s * k * .5
                y = vy - 16 - 5 * math.sin(k / 25 * math.pi) + 15 * (k / 25) ** 2
                a[int(y), int(cx + x)] = ECUME if (k + image * 3) % 5 < 3 else EAU_C
            for q, x0 in enumerate((19, 12)):     # la vasque déborde
                for k in range(34 - q * -3):
                    y = int(vy + 3 + q * 3 + k)
                    if y < ht and (k + image * 3 + q) % 7 < 5:
                        a[y, int(cx + s * x0 - (s > 0))] = ECUME if (k + image * 3) % 7 < 3 else EAU_C
                        if k % 2:
                            a[y, int(cx + s * (x0 + 1) - (s > 0))] = EAU
    # contour
    plein = np.pad(a[..., 3] > 0, 1)
    v = plein[:-2, 1:-1] | plein[2:, 1:-1] | plein[1:-1, :-2] | plein[1:-1, 2:]
    a[v & ~plein[1:-1, 1:-1]] = NOIR
    return a


def en_terre():
    """Les mêmes raccords creusés dans la terre et damés d'argile, sans un bloc de pierre."""
    globals().update(CLAIR=c("8f6e4c"), PIERRE=c("7c5e46"), OMBRE=c("6b4f36"), JOINT=c("7c5e46"), BLANC=c("b89770"), SOMBRE=c("4a3628"),
                     CREUX=c("3c282f"), TERRE=True)


def ecrire(suite=""):
    colonnes = []
    for m in masques():
        d = bras(m)
        cases = [peindre(CASE, d, v, None) for v in range(2)]
        cases += [peindre(CASE, d, v, k) for v in range(2) for k in range(3)]
        colonnes.append(np.concatenate(cases, 0))
    Image.fromarray(np.concatenate(colonnes, 1)).save(os.path.join(SORTIE, "canaux%s.png" % suite))
    Image.fromarray(np.concatenate([np.concatenate([prise(d, k) for k in range(3)], 0) for d in HUIT], 1)).save(os.path.join(SORTIE, "canal%s_prise.png" % suite))
    # un tronçon pour le livre : la case du milieu et ses deux voisines
    v = Image.new("RGBA", (112, 64))
    for k in range(3):
        v.alpha_composite(Image.fromarray(peindre(CASE, [(1, 0), (-1, 0)], k % 2, k)).crop((16, 8, 56, 64)), (-4 + k * 40 if k else 0, 6), (4 if k == 0 else 0, 0))
    v.crop((0, 0, 112, 48)).save(os.path.join(SORTIE, "canal%s.png" % suite))
    if suite:
        return
    f = Image.new("RGBA", (92 * 4, 216))
    for k in range(4):
        f.paste(Image.fromarray(fontaine(k)), (92 * k, 0))
    f.paste(Image.fromarray(fontaine(None)), (0, 108))
    f.save(os.path.join(SORTIE, "fontaine.png"))


if __name__ == "__main__":
    ecrire()
    en_terre()
    ecrire("_terre")
    print(len(masques()), "raccords")
