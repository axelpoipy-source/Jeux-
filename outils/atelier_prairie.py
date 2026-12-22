#!/usr/bin/env python3
"""Le sol et la peau de l'atelier de la préhistoire (demande d'Axel du 22/12 : un vrai sol d'herbe, et une
peau réaliste simplement déroulée par terre).

- prairie() : un pré vu de dessus, brin par brin (touffes, herbe rase, herbe sèche, terre qui affleure),
  avec les petites plantes, fleurs et cailloux déjà peints par PixelLab. Le motif se répète sans couture et
  dépasse la taille d'un écran : on ne voit jamais deux fois le même coin.
- peau() : une peau d'aurochs côté poil, peinte poil par poil dans le sens du pelage (raie du dos sombre,
  flancs clairs, pattes foncées), qui épouse le sol ; des brins d'herbe repassent par-dessus son bord.

Couleurs : palette de l'âge et famille PixelLab (outils/pixellab/palette_pl.py). Tirages fixés par une graine.
Dessin provisoire : les demandes PixelLab sont prêtes (outils/pixellab/commandes/lot16_atelier.py).

Usage : python3 outils/atelier_prairie.py   (écrit assets/ui/atelier_prairie.png et atelier_peau_bete.png)
"""
import glob
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ICI, "pixellab"))
import palette_pl as pp  # noqa: E402

RACINE = os.path.normpath(os.path.join(ICI, ".."))
ASSETS = os.path.join(RACINE, "assets")
SOL_W, SOL_H = 1280, 720          # pixels fins : plus grand que l'écran (960 x 540)
PEAU_W, PEAU_H = 720, 432         # pixels fins : la place libre de l'atelier en 960 x 540
ZONE = (120, 84, 480, 264)        # le dos de la peau, où l'on pose les pièces (x, y, largeur, hauteur)


def bruit(h, l, graine, pas):
    """Bruit doux 0..1, répétable dans les deux sens (somme de deux octaves)."""
    rng = np.random.RandomState(graine)
    total = np.zeros((h, l))
    for p, poids in ((pas, .7), (max(2, pas // 2), .3)):
        nh, nl = max(2, round(h / p)), max(2, round(l / p))
        g = rng.uniform(0, 1, (nh, nl))
        y, x = np.arange(h) * nh / h, np.arange(l) * nl / l
        y0, x0 = y.astype(int), x.astype(int)
        fy, fx = y - y0, x - x0
        fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None]
        y1, x1 = (y0 + 1) % nh, (x0 + 1) % nl
        total += poids * ((g[y0][:, x0] * (1 - fx) + g[y0][:, x1] * fx) * (1 - fy)
                          + (g[y1][:, x0] * (1 - fx) + g[y1][:, x1] * fx) * fy)
    return (total - total.min()) / (total.max() - total.min())


def flou(a, r):
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(float) / 255


def couleurs(im):
    """Couleurs permises (pp.quantifier) moins les roses et saumons, qui faisaient des paillettes dans l'herbe et le poil."""
    if "lab" not in pp._TABLE:
        roses = {(222, 148, 103), (234, 169, 119), (201, 169, 166), (226, 118, 106), (184, 85, 106), (147, 72, 60), (133, 63, 57)}
        p = np.array([c for c in pp.couleurs_permises() if c not in roses])
        pp._TABLE["rgb"], pp._TABLE["lab"] = p, pp.lab(p)
    return pp.quantifier(im)


def melange(a, b, k):
    return tuple(a[i] + (b[i] - a[i]) * k for i in range(3))


# ------------------------------------------------------------------ herbe
# du pied (à l'ombre) à la pointe (au soleil)
VERTS = [
    [(36, 54, 26), (62, 90, 38), (88, 122, 52), (122, 152, 70)],     # herbe grasse
    [(42, 56, 26), (76, 100, 42), (108, 134, 58), (146, 164, 84)],   # herbe de plein soleil
    [(32, 54, 32), (54, 84, 44), (78, 112, 58), (108, 140, 78)],     # herbe fraîche
]
SECS = [[(52, 44, 26), (98, 84, 48), (146, 126, 76), (188, 166, 108)]]


def brin(px, h, l, x, y, angle, longueur, courbe, rampe, epais, eclat, boucle=True):
    """Un brin d'herbe : du pied sombre à la pointe claire, courbé, de plus en plus fin."""
    n = int(longueur)
    for i in range(n + 1):
        u = i / max(1, n)
        a = angle + courbe * u * u
        bx, by = x + math.cos(a) * i, y + math.sin(a) * i
        k = min(2.999, u * 3 + eclat)
        k = max(0.0, k)
        c = melange(rampe[int(k)], rampe[min(3, int(k) + 1)], k - int(k))
        for e in range(epais if u < .6 else 1):
            ix, iy = int(bx) + e, int(by)
            if boucle:
                ix, iy = ix % l, iy % h
            elif not (0 <= ix < l and 0 <= iy < h):
                continue
            px[iy, ix, :3] = melange(c, rampe[1], .45) if e else c
            if px.shape[2] == 4:
                px[iy, ix, 3] = 255


def coller(px, im, x, y):
    """Pose un dessin (pied au point x, y) avec son ombre, en repassant de l'autre côté du motif."""
    h, l = px.shape[:2]
    a = np.asarray(im.convert("RGBA")).astype(float)
    yy, xx = np.nonzero(a[..., 3] > 128)
    ox, oy = int(x - im.width / 2), int(y - im.height)
    sy, sx = (yy + oy + 2) % h, (xx + ox + 2) % l
    ombre = np.zeros((h, l), bool)
    ombre[sy, sx] = True
    px[ombre] *= .62
    px[(yy + oy) % h, (xx + ox) % l] = a[yy, xx, :3]


ECARTES = (9, 12, 13, 15, 16)     # taupinières, escargot, éclat blanc, baies : on croirait pouvoir les ramasser


def _details():
    """Petites plantes, fleurs et cailloux de PixelLab déjà dans le jeu (rien qui ressemble à une ressource)."""
    pl = Image.open(os.path.join(ASSETS, "tiles/carte/details/pl_herbe.png")).convert("RGBA")
    cases = [pl.crop((i, 0, i + 32, 32)) for i in range(0, pl.width, 32)]
    cases = [c.crop(c.getbbox()) for i, c in enumerate(cases) if c.getbbox() and i not in ECARTES]
    touffes = []
    for nom in ("graminees", "carex_1", "joncs_3"):
        for f in sorted(glob.glob(os.path.join(ASSETS, "bibliotheque/herbe/%s*_pl_3q.png" % nom))):
            im = Image.open(f).convert("RGBA")
            touffes.append(im.crop(im.getbbox()))
    return cases, touffes


def prairie():
    h, l = SOL_H, SOL_W
    rng = np.random.RandomState(22)
    nu = bruit(h, l, 1, 150) * .75 + bruit(h, l, 2, 40) * .25       # où la terre affleure
    sec = bruit(h, l, 3, 190)                                       # où l'herbe a jauni
    dru = bruit(h, l, 4, 60)                                        # touffes hautes, creux ras
    grain = rng.uniform(-1, 1, (h, l))
    motte = bruit(h, l, 5, 9)
    px = np.empty((h, l, 3))
    # terre brune, grumeleuse, plus sombre sous l'herbe
    terre = .72 + .42 * (motte - .5) + .07 * grain
    px[:] = np.array([96, 74, 50])[None, None] * terre[..., None]
    couvert = np.clip((.80 - nu) / .12, 0, 1)                       # 1 : gazon plein, 0 : terre nue
    vert = np.array([50, 72, 34])[None, None] * (.8 + .35 * (motte - .5) + .06 * grain)[..., None]
    px[:] = px * (1 - couvert[..., None]) + vert * couvert[..., None]
    # gravillons dans la terre
    for _ in range(900):
        x, y = rng.randint(l), rng.randint(h)
        if couvert[y, x] < .5:
            c = np.array([[122, 118, 112], [143, 122, 108], [107, 104, 102]][rng.randint(3)]) * rng.uniform(.8, 1.1)
            r = rng.randint(1, 3)
            for dx in range(r + 1):
                for dy in range(r):
                    px[(y + dy) % h, (x + dx) % l] = c * (1.1 if dy == 0 else .8)
                px[(y + r) % h, (x + dx) % l] *= .6
    # tout ce qui pousse est trié du fond vers l'avant : ce qui est plus bas passe devant
    pousses = []
    for _ in range(46000):                                          # herbe rase, partout où il y a du gazon
        x, y = rng.uniform(0, l), rng.uniform(0, h)
        c = couvert[int(y), int(x)]
        if rng.rand() < c * .95 + .03:
            d = dru[int(y), int(x)]
            pousses.append((y, "brin", x, -math.pi / 2 + rng.normal(0, .55), rng.uniform(6, 10) + 7 * d * rng.rand(),
                            rng.normal(0, .5), 1 + (rng.rand() < .55), rng.normal(-.1, .2) + (d - .5) * .9))
    for _ in range(900):                                            # touffes : un éventail de longs brins
        x, y = rng.uniform(0, l), rng.uniform(0, h)
        if rng.rand() > couvert[int(y), int(x)] * dru[int(y), int(x)] * 1.4 + .04:
            continue
        for k in range(rng.randint(8, 18)):
            a = rng.normal(0, .6)
            pousses.append((y + rng.uniform(-1, 1), "brin", x + rng.normal(0, 2.5), -math.pi / 2 + a,
                            rng.uniform(10, 19) * (1 - .25 * abs(a)), a * .8, 1 + (rng.rand() < .7), rng.normal(.2, .25)))
    cases, touffes = _details()
    poses = []

    def loin(x, y, d):
        return all(min(abs(x - a), l - abs(x - a)) ** 2 + min(abs(y - b), h - abs(y - b)) ** 2 > d * d for a, b in poses)
    for sorte, dessins, combien, ecart in (("touffe", touffes, 46, 60), ("detail", cases, 110, 48)):
        for _ in range(4000):
            if combien == 0:
                break
            x, y = rng.uniform(0, l), rng.uniform(0, h)
            if couvert[int(y), int(x)] < .3 or not loin(x, y, ecart):
                continue
            poses.append((x, y))
            im = dessins[rng.randint(len(dessins))]
            if rng.rand() < .5:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
            pousses.append((y, sorte, x, im))
            for _k in range(7):                                     # quelques brins devant le pied : planté, pas posé
                pousses.append((y + 1 + rng.rand(), "brin", x + rng.uniform(-.5, .5) * im.width * .7, -math.pi / 2 + rng.normal(0, .5),
                                rng.uniform(4, 8), 0, 1, rng.normal(0, .2)))
            combien -= 1
    pousses.sort(key=lambda p: p[0])
    for p in pousses:
        y, x = p[0], p[2]
        if p[1] != "brin":
            coller(px, p[3], x, y)
            continue
        s = sec[int(y) % h, int(x) % l]
        rampe = SECS[0] if rng.rand() < np.clip((s - .5) * .7, .02, .35) else VERTS[rng.randint(3)]
        brin(px, h, l, x, y, p[3], p[4], p[5], rampe, p[6], p[7])
    # grandes ombres douces de nuages d'herbe : le pré n'est pas une moquette unie
    px *= (.86 + .24 * bruit(h, l, 6, 170))[..., None]
    return couleurs(Image.fromarray(np.clip(px, 0, 255).astype(np.uint8)).convert("RGBA")).convert("RGB")


# ------------------------------------------------------------------ peau
# contour (pixels fins, depuis le centre) : cou à gauche, queue à droite ; le haut, puis le bas, un peu différents
HAUT = [(-338, -8), (-340, -34), (-326, -58), (-296, -66), (-262, -76), (-246, -104), (-262, -138), (-290, -166),
        (-300, -190), (-280, -205), (-250, -198), (-222, -172), (-186, -154), (-120, -156), (-40, -163), (50, -160),
        (128, -157), (190, -160), (232, -178), (266, -203), (300, -208), (316, -190), (302, -160), (276, -128),
        (264, -86), (268, -44), (278, -18), (306, -12), (336, -14), (350, -4)]
BAS = [(344, 6), (314, 6), (282, 14), (270, 46), (262, 90), (280, 132), (312, 158), (326, 184), (308, 203), (276, 200),
       (238, 178), (190, 162), (120, 160), (40, 166), (-50, 163), (-128, 158), (-190, 158), (-228, 178), (-262, 201),
       (-292, 204), (-306, 184), (-288, 156), (-258, 130), (-246, 98), (-264, 70), (-300, 58), (-330, 40)]


def _contour():
    pts = [(x + PEAU_W / 2, y + PEAU_H / 2) for x, y in HAUT + BAS]
    n, out = len(pts), []
    for i in range(n):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        for k in range(12):
            u = k / 12
            out.append(tuple(.5 * (2 * p1[j] + (p2[j] - p0[j]) * u + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * u * u
                                   + (3 * p1[j] - p0[j] - 3 * p2[j] + p3[j]) * u ** 3) for j in range(2)))
    return out


def _distance(m, maxi=60):
    """Distance au bord, en pixels (par érosions en croix et en carré alternées)."""
    d = np.zeros(m.shape)
    e = m.copy()
    for k in range(maxi):
        d += e
        f = e.copy()
        f[1:] &= e[:-1]; f[:-1] &= e[1:]; f[:, 1:] &= e[:, :-1]; f[:, :-1] &= e[:, 1:]
        if k % 2:
            f[1:, 1:] &= e[:-1, :-1]; f[:-1, :-1] &= e[1:, 1:]; f[1:, :-1] &= e[:-1, 1:]; f[:-1, 1:] &= e[1:, :-1]
        f[0] = f[-1] = False
        f[:, 0] = f[:, -1] = False
        e = f
    return d


def peau():
    h, l = PEAU_H, PEAU_W
    rng = np.random.RandomState(7)
    im = Image.new("L", (l * 2, h * 2), 0)
    ImageDraw.Draw(im).polygon([(x * 2, y * 2) for x, y in _contour()], fill=255)
    m0 = np.asarray(im.resize((l, h), Image.BOX)).astype(float) / 255
    # bord irrégulier : la découpe au silex n'est jamais droite
    m = flou(m0, 3) + (bruit(h, l, 12, 22) - .5) * .34 + (bruit(h, l, 13, 7) - .5) * .16 > .5
    m[:6] = m[-6:] = False
    m[:, :6] = m[:, -6:] = False
    d = _distance(m)
    y, x = np.mgrid[0:h, 0:l].astype(float)
    X, Y = x - l / 2, y - h / 2
    # relief : la peau épouse le sol (bosses larges), gondole près du bord et vers les pattes
    bord = np.exp(-d / 16)
    relief = 7 * bruit(h, l, 14, 120) + 3.2 * bruit(h, l, 15, 46) * (.35 + bord) + 3.5 * (1 - np.exp(-d / 7))
    for (x0, y0, x1, y1, prof) in [(-250, -150, -120, -60, 2.2), (250, -160, 130, -70, 2.2), (-255, 150, -130, 70, 2.0),
                                   (262, 150, 140, 66, 2.2), (-290, -6, -190, 4, 1.5), (-40, 160, -10, 96, 1.5), (70, -158, 52, -100, 1.4)]:
        ux, uy = x1 - x0, y1 - y0                                    # un pli : creux étroit qui s'efface vers le dos
        L = math.hypot(ux, uy)
        u = ((X - x0) * ux + (Y - y0) * uy) / L / L
        v = (-(X - x0) * uy + (Y - y0) * ux) / L + 5 * np.sin(u * 3)
        relief -= prof * np.exp(-(v / 6) ** 2) * np.clip(1 - np.abs(u - .4) / .7, 0, 1)
    relief = flou(relief / 20, 2.2) * 20
    gy, gx = np.gradient(relief)
    lumiere = np.clip(1 + (gx * .75 + gy) * 1.15, .55, 1.4)          # soleil en haut à gauche
    # robe : dos sombre, flancs fauves, ventre et bords crème, pattes et cou foncés
    taches = bruit(h, l, 16, 70) - .5
    fin = bruit(h, l, 17, 14) - .5
    cote = np.abs(Y + 6 * np.sin(X / 70)) / 165 + taches * .22 + fin * .07
    robe = np.empty((h, l, 3))
    arrets = [(0, (70, 47, 31)), (.05, (84, 57, 37)), (.16, (122, 86, 56)), (.42, (146, 108, 72)), (.72, (163, 126, 87)), (.95, (196, 166, 124)), (1.3, (206, 180, 140))]
    for c in range(3):
        robe[..., c] = np.interp(cote, [a for a, _ in arrets], [b[c] for _, b in arrets])
    patte = np.clip((np.abs(Y) - 150) / 42, 0, 1) * np.clip((np.abs(X) - 170) / 50, 0, 1)
    cou = np.clip((-X - 255) / 70, 0, 1)
    queue = np.clip((X - 285) / 45, 0, 1)
    for k, c in ((patte * .8, (92, 64, 43)), (cou * .65, (96, 66, 44)), (queue * .9, (58, 40, 29))):
        robe = robe * (1 - k[..., None]) + np.array(c)[None, None] * k[..., None]
    # sens du poil : du cou vers la queue, du dos vers le ventre, puis le long des pattes
    vx, vy = np.ones((h, l)) * .9, np.sign(Y) * np.clip(np.abs(Y) / 90, 0, 1.3)
    vx = vx * (1 - patte) + np.sign(X) * .9 * patte
    vy = vy * (1 - queue) * (1 - cou * .6)
    epi = (bruit(h, l, 18, 34) - .5) * 1.5 + (bruit(h, l, 19, 11) - .5) * .8
    sens = np.arctan2(vy, vx) + epi
    px = np.zeros((h, l, 4))
    px[..., :3] = robe * .62 * lumiere[..., None]
    px[..., 3] = m * 255
    # poils : ceux d'aval d'abord, ceux d'amont recouvrent leur racine comme des tuiles
    yy, xx = np.nonzero(m)
    choix = rng.choice(len(yy), 34000)
    aval = xx[choix] * .9 + np.abs(yy[choix] - h / 2) * 1.0
    meche = bruit(h, l, 20, 5) - .5
    for i in choix[np.argsort(-aval)]:
        x0, y0 = float(xx[i]), float(yy[i])
        iy, ix = int(y0), int(x0)
        a = sens[iy, ix] + rng.normal(0, .16)
        n = rng.randint(6, 12) - (3 if patte[iy, ix] > .5 else 0)
        if d[iy, ix] < 4:
            n = min(n, 6)                                            # au bord : une frange courte
        base = robe[iy, ix] * lumiere[iy, ix] * (1 + meche[iy, ix] * .34 + rng.normal(0, .075))
        ca, sa = math.cos(a), math.sin(a)
        for k in range(n):
            u = k / (n - 1)
            jx, jy = int(x0 + ca * k), int(y0 + sa * k + .8 * u * u)
            if 0 <= jx < l and 0 <= jy < h:
                px[jy, jx, :3] = base * (.74 + .42 * u)
                px[jy, jx, 3] = 255
    corps = px[..., 3] > 0
    # tranche de cuir pâle, là où le bord se soulève et se retourne un peu
    leve = bruit(h, l, 21, 38)
    dessous = np.zeros((h, l), bool)
    for k, seuil in ((1, .36), (2, .5), (3, .62)):
        dec = np.zeros((h, l), bool)
        dec[k:] = corps[:-k]
        dessous |= dec & ~corps & (leve > seuil)
    ton = .82 + .3 * bruit(h, l, 23, 6)
    px[dessous, :3] = (np.array([196, 160, 124])[None, None] * ton[..., None])[dessous]
    px[dessous, 3] = 255
    return poser_dans_l_herbe(Image.fromarray(np.clip(px, 0, 255).astype(np.uint8), "RGBA"))


def poser_dans_l_herbe(im):
    """Une peau détourée -> la même posée dans le pré : couleurs permises, ombre, brins qui passent devant le bord."""
    l, h = im.size
    rng = np.random.RandomState(8)
    leve = bruit(h, l, 21, 38)
    out = np.asarray(couleurs(im)).copy()
    plein = out[..., 3] > 0
    # ombre portée : pas de transparence partielle dans le jeu, elle se tramera dans l'herbe (vert presque noir)
    ombre = np.zeros((h, l))
    for dx, dy, f in ((2, 3, 175), (4, 6, 120), (6, 10, 60)):
        dec = np.zeros((h, l), bool)
        dec[dy:, dx:] = plein[:-dy, :-dx]
        ombre = np.maximum(ombre, dec * f * (.75 + .4 * leve))
    for dx, dy in ((-1, 0), (0, -1), (1, 0)):                        # contact : un trait doux tout autour
        ombre = np.maximum(ombre, np.roll(plein, (dy, dx), (0, 1)) * 90)
    libre = ~plein
    trame = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16
    trame = np.tile(trame, (h // 4 + 1, l // 4 + 1))[:h, :l]
    out[libre, :3] = (28, 38, 25)
    out[libre, 3] = np.where(ombre / 165 > trame + .06, 255, 0)[libre]
    # herbe qui repasse par-dessus le bord : la peau est dans le pré, pas collée dessus
    herbe = np.zeros((h, l, 4))
    bas = ~plein & np.roll(plein, 3, 0)
    cotes = ~plein & (np.roll(plein, 3, 1) | np.roll(plein, -3, 1))
    by, bx = np.nonzero(bas | cotes)
    touffu = bruit(h, l, 24, 26)
    lot = [i for i in rng.permutation(len(by)) if touffu[by[i], bx[i]] > .42][:900]
    for i in sorted(lot, key=lambda i: by[i]):
        gros = touffu[by[i], bx[i]] - .42
        rampe = SECS[0] if rng.rand() < .12 else VERTS[rng.randint(3)]
        brin(herbe, h, l, bx[i] + .5, by[i] + rng.uniform(1, 5), -math.pi / 2 + rng.normal(0, .5), rng.uniform(6, 10) + 16 * gros,
             rng.normal(0, .5), rampe, 1, rng.normal(.1, .25), boucle=False)
    herbe = np.asarray(couleurs(Image.fromarray(np.clip(herbe, 0, 255).astype(np.uint8), "RGBA")))
    dessus = herbe[..., 3] > 0
    out[dessus] = herbe[dessus]
    return Image.fromarray(out, "RGBA")


def main():
    prairie().save(os.path.join(ASSETS, "ui/atelier_prairie.png"))
    peau().save(os.path.join(ASSETS, "ui/atelier_peau_bete.png"))
    print("sol d'herbe et peau de l'atelier écrits")


if __name__ == "__main__":
    main()
