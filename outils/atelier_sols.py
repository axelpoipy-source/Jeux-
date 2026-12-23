#!/usr/bin/env python3
"""Les sols de l'atelier selon le biome où se trouve le personnage (demande d'Axel du 23/12).

Un sol par pays, dans l'esprit du pré (outils/atelier_prairie.py) : vu de dessus, plus grand que l'écran, qui se
répète sans couture, avec les plantes, cailloux et petits détails déjà peints par PixelLab pour ce terrain.
Pour chaque sol, un « bord » de la taille de la peau : son ombre, et ce qui repasse sur elle (herbe, sable, neige).
Quel sol pour quel endroit : data/ambiance/prehistoire.json, « atelier.sols ».

Usage : python3 outils/atelier_sols.py [sol…]   (écrit assets/ui/atelier/sol_*.png et bord_*.png)
"""
import glob
import math
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import atelier_prairie as ap  # noqa: E402
from atelier_prairie import VERTS, bruit  # noqa: E402

H, L = ap.SOL_H, ap.SOL_W
HAUT = -math.pi / 2
SEC = [[(74, 58, 32), (122, 98, 54), (168, 138, 80), (206, 180, 122)], [(66, 56, 34), (108, 92, 56), (150, 130, 82), (190, 170, 116)]]
FROID = [[(58, 56, 40), (92, 90, 62), (128, 122, 86), (166, 158, 118)], [(44, 54, 36), (70, 84, 52), (100, 112, 72), (134, 140, 98)]]
SOMBRE = [[(24, 38, 24), (40, 62, 32), (62, 90, 44), (92, 122, 62)], [(28, 40, 22), (52, 70, 34), (80, 98, 48), (112, 126, 68)]]
JONC = [[(28, 42, 28), (46, 68, 40), (70, 94, 52), (106, 126, 74)], [(44, 44, 26), (74, 76, 40), (108, 108, 58), (146, 142, 84)]]


class Sol:
    """Un sol en cours de peinture : le fond, puis tout ce qui pousse ou traîne, trié du fond vers l'avant."""

    def __init__(self, graine):
        self.rng = np.random.RandomState(graine)
        self.g = graine * 100
        self.px = np.zeros((H, L, 3))
        self.pousses, self.poses = [], []

    def bruit(self, n, pas):
        a = bruit(H, L, self.g + n, pas)
        if pas < 26:
            return a
        # contours organiques : le bruit seul fait des taches carrées, on le lit à travers une déformation
        y, x = np.mgrid[0:H, 0:L]
        dy, dx = (((bruit(H, L, self.g + n + k, max(16, pas // 2)) - .5) * pas * 1.1
                   + (bruit(H, L, self.g + n + k + 1, 14) - .5) * 14) for k in (50, 70))
        return a[(y + dy).astype(int) % H, (x + dx).astype(int) % L]

    def fond(self, *tons, relief=.35, grain=.06):
        """tons : [(couleur, masque 0..1)…] posés l'un sur l'autre, avec un relief de mottes et un grain fin."""
        for c, m in tons:
            m = np.broadcast_to(np.asarray(m, float), (H, L))[..., None]
            self.px = self.px * (1 - m) + np.array(c, float)[None, None] * m
        self.px *= (1 + relief * (self.bruit(90, 9) - .5) + grain * self.rng.uniform(-1, 1, (H, L)))[..., None]

    def eclairer(self, relief, force):
        """Ombres et lumières d'un relief (soleil en haut à gauche), raccord d'un bord à l'autre."""
        gx = (np.roll(relief, -1, 1) - np.roll(relief, 1, 1)) / 2
        gy = (np.roll(relief, -1, 0) - np.roll(relief, 1, 0)) / 2
        self.px *= np.clip(1 + (gx * .75 + gy) * force, .6, 1.3)[..., None]

    def gravier(self, combien, tons, masque=None, taille=3):
        r = self.rng
        for _ in range(combien):
            x, y = r.randint(L), r.randint(H)
            if masque is not None and r.rand() > masque[y, x]:
                continue
            c = np.array(tons[r.randint(len(tons))], float) * r.uniform(.85, 1.12)
            a, b = r.randint(1, taille + 1), r.randint(1, max(2, taille))
            for dy in range(b + 1):
                for dx in range(a + 1):
                    if a > 1 and b > 1 and dx in (0, a) and dy in (0, b):
                        continue
                    self.px[(y + dy) % H, (x + dx) % L] = c * (1.14 if dy == 0 else .84 if dy == b else 1)
            for dx in range(a + 1):
                self.px[(y + b + 1) % H, (x + dx + 1) % L] *= .68

    def herbe(self, combien, rampes, masque, longueur=(6, 11), ecart=.55, eclat=-.05, large=.5):
        r = self.rng
        for _ in range(combien):
            x, y = r.uniform(0, L), r.uniform(0, H)
            if r.rand() < masque[int(y), int(x)]:
                self.pousses.append((y, "brin", x, HAUT + r.normal(0, ecart), r.uniform(*longueur), r.normal(0, .5),
                                     rampes[r.randint(len(rampes))], 1 + (r.rand() < large), r.normal(eclat, .22)))

    def touffes(self, combien, rampes, masque, longueur=(10, 19)):
        r = self.rng
        for _ in range(combien):
            x, y = r.uniform(0, L), r.uniform(0, H)
            if r.rand() > masque[int(y), int(x)]:
                continue
            rampe = rampes[r.randint(len(rampes))]
            for _k in range(r.randint(8, 18)):
                a = r.normal(0, .6)
                self.pousses.append((y + r.uniform(-1, 1), "brin", x + r.normal(0, 2.5), HAUT + a,
                                     r.uniform(*longueur) * (1 - .25 * abs(a)), a * .8, rampe, 1 + (r.rand() < .5), r.normal(.2, .25)))

    def feuilles(self, combien, rampes, masque):
        """Feuilles mortes éparses, à plat : une amande de quelques pixels, sa nervure et son ombre."""
        r = self.rng
        for _ in range(combien):
            x, y = r.uniform(0, L), r.uniform(0, H)
            if r.rand() > masque[int(y), int(x)]:
                continue
            a, lo, la = r.uniform(0, math.pi), r.uniform(3, 5.5), r.uniform(1.4, 2.4)
            c = np.array(rampes[r.randint(len(rampes))], float) * r.uniform(.85, 1.1)
            ca, sa = math.cos(a), math.sin(a)
            for dy in range(-6, 7):
                for dx in range(-6, 7):
                    u, v = (dx * ca + dy * sa) / lo, (-dx * sa + dy * ca) / la
                    if abs(u) < 1 and abs(v) < 1 - u * u:
                        k = .74 if abs(v) < .28 else (1.12 if v < 0 else .92)
                        self.px[int(y + dy) % H, int(x + dx) % L] = c * k
                        if dy > 0:
                            self.px[int(y + dy + 1) % H, int(x + dx + 1) % L] *= .8

    def brindilles(self, combien, tons, masque, longueur=(4, 9)):
        r = self.rng
        for _ in range(combien):
            x, y, a = r.uniform(0, L), r.uniform(0, H), r.uniform(0, math.pi)
            if r.rand() > masque[int(y), int(x)]:
                continue
            c = np.array(tons[r.randint(len(tons))], float) * r.uniform(.8, 1.15)
            for i in range(int(r.uniform(*longueur))):
                ix, iy = int(x + math.cos(a) * i) % L, int(y + math.sin(a) * i) % H
                self.px[iy, ix] = c
                self.px[(iy + 1) % H, ix] *= .82

    def dessins(self, dessins, combien, ecart, masque, brins=None, pied=6):
        """Dessins PixelLab, bien espacés ; brins : rampes de l'herbe qui pousse devant leur pied."""
        r = self.rng
        for _ in range(5000):
            if combien == 0:
                break
            x, y = r.uniform(0, L), r.uniform(0, H)
            if r.rand() > masque[int(y), int(x)] or not all(
                    min(abs(x - a), L - abs(x - a)) ** 2 + min(abs(y - b), H - abs(y - b)) ** 2 > ecart * ecart for a, b in self.poses):
                continue
            self.poses.append((x, y))
            im = dessins[r.randint(len(dessins))]
            if r.rand() < .5:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
            self.pousses.append((y, "dessin", x, im))
            for _k in range(pied if brins else 0):
                self.pousses.append((y + 1 + r.rand(), "brin", x + r.uniform(-.5, .5) * im.width * .7, HAUT + r.normal(0, .5),
                                     r.uniform(4, 8), 0, brins[r.randint(len(brins))], 1, r.normal(0, .2)))
            combien -= 1

    def image(self, ombres=.24):
        for p in sorted(self.pousses, key=lambda p: p[0]):
            if p[1] == "dessin":
                ap.coller(self.px, p[3], p[2], p[0])
            else:
                y, _, x, angle, longueur, courbe, rampe, epais, eclat = p
                ap.brin(self.px, H, L, x, y, angle, longueur, courbe, rampe, epais, eclat)
        self.px *= (1 - ombres * .58 + ombres * self.bruit(91, 170))[..., None]
        im = Image.fromarray(np.clip(self.px, 0, 255).astype(np.uint8)).convert("RGBA")
        return ap.couleurs(im).convert("RGB")


def details(terrain, *rangs):
    pl = Image.open(os.path.join(ap.ASSETS, "tiles/carte/details/pl_%s.png" % terrain)).convert("RGBA")
    cases = [pl.crop((i * 32, 0, i * 32 + 32, 32)) for i in rangs]
    return [c.crop(c.getbbox()) for c in cases]


def biblio(*motifs):
    res = []
    for m in motifs:
        for f in sorted(glob.glob(os.path.join(ap.ASSETS, "bibliotheque", m + "_pl_3q.png"))):
            im = Image.open(f).convert("RGBA")
            res.append(im.crop(im.getbbox()))
    return res


def marche(a, bas, haut):
    """0 sous bas, 1 au-dessus de haut, en pente douce entre les deux."""
    return np.clip((a - bas) / (haut - bas), 0, 1)


def dalles(graine, cote, irregulier=.42):
    """Pavage de pierres naturelles : (numéro de la dalle, distance à sa fissure), raccord dans les deux sens."""
    rng = np.random.RandomState(graine)
    nj, ni = round(H / cote), round(L / cote)
    cy, cx = H / nj, L / ni
    oy, ox = rng.uniform(-irregulier, irregulier, (nj, ni)), rng.uniform(-irregulier, irregulier, (nj, ni))
    y, x = np.mgrid[0:H, 0:L].astype(float)
    x += 9 * (bruit(H, L, graine + 1, 40) - .5) + 4 * (bruit(H, L, graine + 2, 12) - .5)
    y += 9 * (bruit(H, L, graine + 3, 40) - .5) + 4 * (bruit(H, L, graine + 4, 12) - .5)
    j0, i0 = np.floor(y / cy).astype(int), np.floor(x / cx).astype(int)
    d1, d2, n1 = np.full((H, L), 1e9), np.full((H, L), 1e9), np.zeros((H, L), int)
    for dj in (-2, -1, 0, 1, 2):
        for di in (-2, -1, 0, 1, 2):
            j, i = j0 + dj, i0 + di
            jj, ii = j % nj, i % ni
            d = np.hypot(y - (j + .5 + oy[jj, ii]) * cy, x - (i + .5 + ox[jj, ii]) * cx)
            pres = d < d1
            d2 = np.where(pres, d1, np.minimum(d2, d))
            n1 = np.where(pres, jj * ni + ii, n1)
            d1 = np.where(pres, d, d1)
    return n1, d2 - d1


UN = np.ones((H, L))


# ------------------------------------------------------------------ les sols
def foret():
    """Sous-bois : humus sombre, mousse, aiguilles et quelques feuilles mortes, fougères et herbe d'ombre."""
    s = Sol(31)
    mousse, herbe = marche(s.bruit(1, 110), .52, .68), marche(s.bruit(2, 140), .42, .62)
    s.fond(((66, 48, 33), 1), ((84, 62, 40), marche(s.bruit(3, 60), .5, .8)), ((52, 70, 34), mousse * .85), relief=.6, grain=.1)
    s.brindilles(5200, [(92, 66, 42), (120, 88, 54), (46, 34, 26)], 1 - mousse * .8)
    s.feuilles(950, [(122, 74, 44), (150, 106, 62), (98, 62, 40), (110, 96, 52)], (1 - mousse) * (1 - herbe * .6))
    s.herbe(15000, SOMBRE, mousse, (2, 5), .9, -.1, .3)
    s.herbe(15000, SOMBRE + VERTS[2:], herbe, (6, 12))
    s.touffes(330, SOMBRE + VERTS[:1], herbe * .8 + .1)
    s.dessins(biblio("herbe/fougere_*"), 15, 120, UN, SOMBRE, 12)
    s.dessins(details("foret", 2, 3, 3, 5, 8, 10, 10, 12, 15, 16), 90, 52, UN, SOMBRE)
    return s.image(.34)


def marais():
    """Tourbe détrempée : flaques sombres, mousses, joncs et laîches."""
    s = Sol(32)
    n = s.bruit(1, 130) * .8 + s.bruit(2, 34) * .2
    eau, bord = marche(n, .665, .672), marche(n, .56, .66)
    vert = marche(s.bruit(3, 100), .3, .6) * (1 - bord)
    s.fond(((60, 50, 34), 1), ((58, 72, 38), vert), ((40, 34, 26), bord * .8), relief=.5, grain=.08)
    reflet = marche(s.bruit(5, 70), .3, .9)
    y = np.arange(H)[:, None]
    ride = (np.sin(y * 2 * math.pi * 90 / H + 5 * s.bruit(6, 60)) > .93) * (s.bruit(7, 30) > .55)
    fond = np.array([38, 54, 52])[None, None] * (1 + .3 * reflet + .45 * ride)[..., None]
    s.px = s.px * (1 - eau[..., None]) + fond * eau[..., None]
    s.herbe(26000, JONC + SOMBRE, vert * .95 + .1 * (1 - eau), (5, 11))
    s.touffes(620, JONC, (marche(n, .5, .62) * (1 - eau)) * .8 + vert * .25, (11, 21))
    s.dessins(details("marais", 12), 9, 46, eau * marche(n, .69, .7))
    s.dessins(biblio("herbe/joncs_*", "herbe/carex_*", "plante_eau/prele_*"), 34, 62, marche(n, .48, .6) * (1 - eau), JONC)
    s.dessins(details("marais", 1, 3, 4, 5, 6, 10, 11, 16), 74, 48, 1 - eau, JONC)
    return s.image(.3)


def savane():
    """Savane : herbe blonde par plaques sur une terre ocre et craquelée."""
    s = Sol(33)
    c = marche(s.bruit(1, 120) * .75 + s.bruit(2, 34) * .25, .34, .54)
    s.fond(((152, 112, 70), 1), ((172, 132, 86), marche(s.bruit(3, 50), .5, .8)), ((116, 92, 52), c * .85), relief=.4)
    _, f = dalles(3340, 34)
    s.px *= (1 - .3 * (f < 1.6) * (1 - c))[..., None]
    s.gravier(1500, [(128, 104, 78), (150, 128, 100), (112, 84, 58)], 1 - c)
    s.herbe(40000, SEC + SEC + VERTS[1:2], c * .92 + .02, (6, 13), .6)
    s.touffes(700, SEC, c * .8 + .12, (11, 22))
    s.dessins(biblio("herbe/herbe_seche_*"), 22, 84, c * .8 + .1, SEC)
    s.dessins(details("steppe", 0, 1, 3, 5, 5), 58, 54, UN, SEC)
    return s.image()


def _rides(s, vagues, serrage):
    """Rides du vent : crêtes qui ondulent, plus ou moins marquées selon l'endroit."""
    y, x = np.mgrid[0:H, 0:L].astype(float)
    phase = 2 * math.pi * (vagues * y / H + 3 * x / L) + serrage * s.bruit(20, 210) + 2.6 * s.bruit(21, 60)
    return np.sin(phase) * marche(s.bruit(22, 170), .25, .6)


def desert():
    """Désert : sable ridé par le vent, petits cailloux, rares plantes grasses."""
    s = Sol(34)
    s.fond(((190, 146, 92), 1), ((206, 164, 108), marche(s.bruit(1, 120), .4, .8)), ((172, 126, 78), marche(s.bruit(2, 90), .6, .9)),
           relief=.1, grain=.05)
    s.eclairer(_rides(s, 58, 16) * 1.5 + 9 * s.bruit(3, 90), .33)
    s.gravier(1100, [(150, 112, 76), (128, 98, 72), (214, 184, 136)], marche(s.bruit(4, 80), .5, .8))
    s.touffes(46, SEC, UN, (8, 15))
    s.dessins(biblio("plante_desert/aloes_*", "buisson/epineux_sec_*"), 7, 190, UN)
    s.dessins(details("sable", 1, 2, 9, 9, 12, 14), 42, 78, UN)
    return s.image(.2)


def plage():
    """Bord de mer : sable lisse, laisse humide, galets, coquilles et oyats."""
    s = Sol(35)
    mouille = marche(s.bruit(1, 170), .55, .66)
    s.fond(((204, 172, 122), 1), ((216, 188, 140), marche(s.bruit(2, 80), .5, .8)), ((160, 128, 88), mouille * .9), relief=.09, grain=.05)
    s.eclairer(_rides(s, 34, 22) * .8 + 7 * s.bruit(3, 70), .3)
    laisse = marche(.03 - np.abs(s.bruit(1, 170) - .54), 0, .03)
    s.brindilles(2600, [(74, 62, 40), (58, 66, 40), (104, 82, 56)], laisse, (3, 8))
    s.gravier(1500, [(142, 134, 124), (176, 164, 146), (110, 104, 100), (226, 214, 190)], laisse * .9 + .06, 4)
    s.dessins(biblio("herbe/oyat_*"), 15, 110, 1 - mouille, SEC, 10)
    s.dessins(details("sable", 7, 8) + details("rive", 1, 1), 34, 74, UN)
    return s.image(.18)


def toundra():
    """Toundra : terre pierreuse et froide, lichens, mousses et herbe rase."""
    s = Sol(36)
    c, lichen = marche(s.bruit(1, 100) * .7 + s.bruit(2, 30) * .3, .42, .6), marche(s.bruit(3, 44), .62, .8)
    s.fond(((124, 114, 98), 1), ((146, 136, 118), marche(s.bruit(4, 60), .5, .8)), ((92, 92, 62), c * .85),
           ((168, 170, 146), lichen * (1 - c) * .7), relief=.45, grain=.09)
    s.gravier(4200, [(138, 132, 124), (110, 104, 98), (164, 156, 142), (92, 88, 86)], 1 - c * .85, 4)
    s.herbe(25000, FROID, c * .9 + .03, (4, 8))
    s.touffes(300, FROID + SEC[1:], c * .7 + .05, (8, 14))
    s.dessins(biblio("herbe/mousse_toundra_*", "rocher/lichen_rocher_*"), 9, 170, UN, FROID)
    s.dessins(details("toundra", 0, 1, 1, 3, 4, 6, 7, 8, 12), 92, 52, UN, FROID, 4)
    return s.image()


def montagne():
    """Montagne : dalles de pierre fendues, éboulis, herbe et mousse dans les fissures."""
    s = Sol(37)
    n, f = dalles(3700, 74)
    ton = np.random.RandomState(371).uniform(.86, 1.12, n.max() + 1)[n]
    s.fond(((132, 126, 118), 1), ((150, 142, 130), marche(s.bruit(1, 60), .5, .85)), ((112, 110, 108), marche(s.bruit(2, 30), .6, .9)),
           relief=.3, grain=.05)
    s.px *= ton[..., None]
    s.eclairer(np.minimum(f, 7) * 1.0 + 5 * s.bruit(3, 26), .13)
    fente = marche(4.5 - f, 0, 3)
    s.px = s.px * (1 - .62 * fente[..., None]) + np.array([52, 46, 40])[None, None] * .62 * fente[..., None]
    eboulis, vert = marche(s.bruit(4, 90), .62, .74), marche(s.bruit(5, 120), .5, .66)
    s.gravier(6500, [(148, 142, 132), (120, 114, 108), (166, 158, 146), (98, 94, 92)], eboulis * .95 + fente * .3 + .02, 5)
    s.herbe(26000, FROID + SOMBRE, (f < 6) * vert * .95 + (f < 3) * .1, (4, 9))
    s.dessins(details("roche", 0, 1, 2, 3, 4, 5, 8, 11, 17), 74, 58, UN)
    return s.image(.28)


def neige():
    """Neige : manteau bosselé aux ombres bleues, quelques brins secs et pierres qui percent."""
    s = Sol(38)
    s.fond(((228, 238, 249), 1), ((214, 229, 245), marche(s.bruit(1, 110), .45, .85)), relief=.05, grain=.02)
    relief = 16 * s.bruit(2, 120) + 5 * s.bruit(3, 34) + _rides(s, 26, 26) * .7
    gx, gy = np.roll(relief, -1, 1) - np.roll(relief, 1, 1), np.roll(relief, -1, 0) - np.roll(relief, 1, 0)
    k = np.clip(-(gx * .75 + gy) * .55, -.35, 1)[..., None]            # l'ombre de la neige est bleue, pas grise
    s.px = np.where(k > 0, s.px * (1 - k) + np.array([140, 154, 188])[None, None] * k, s.px * (1 - k * .3))
    r = s.rng
    for _ in range(500):                                              # cristaux qui brillent
        s.px[r.randint(H), r.randint(L)] = (253, 255, 254)
    perce = marche(s.bruit(4, 90), .66, .82)
    s.herbe(1500, SEC, perce * .5, (5, 11))
    s.touffes(46, SEC + FROID, perce * .8 + .1, (8, 15))
    s.dessins(details("neige", 1, 2, 5, 5, 7, 10, 11, 16, 17), 60, 74, UN)
    return s.image(.1)


def rive():
    """Berge : terre humide, galets roulés par l'eau, herbe grasse."""
    s = Sol(39)
    c, galets = marche(s.bruit(1, 110) * .75 + s.bruit(2, 30) * .25, .46, .6), marche(s.bruit(3, 90), .56, .7)
    s.fond(((104, 78, 54), 1), ((84, 62, 44), marche(s.bruit(4, 70), .5, .8)), ((52, 70, 36), c * .9), relief=.45, grain=.07)
    s.gravier(6500, [(142, 128, 112), (120, 110, 102), (168, 152, 128), (100, 88, 78)], galets * (1 - c) + .02, 5)
    s.herbe(26000, VERTS + JONC, c * .93 + .02, (6, 12))
    s.touffes(420, VERTS + JONC, c * .7 + .06, (10, 20))
    s.dessins(biblio("herbe/joncs_*", "herbe/carex_*"), 14, 110, c, VERTS)
    s.dessins(details("rive", 0, 1, 1, 5, 8, 9, 10, 13, 14), 84, 52, UN, VERTS, 4)
    return s.image()


def grotte():
    """Grotte : roche humide et sombre, argile, gravats tombés du plafond."""
    s = Sol(40)
    n, f = dalles(4000, 120)
    argile = marche(s.bruit(1, 130), .52, .66)
    s.fond(((88, 82, 78), 1), ((104, 96, 88), marche(s.bruit(2, 60), .5, .85)), ((94, 80, 68), argile * .7), relief=.3, grain=.06)
    s.eclairer((np.minimum(f, 8) * .8) * (1 - argile) + 12 * s.bruit(3, 60) + 4 * s.bruit(4, 20), .12)
    s.px *= (1 - .45 * marche(3 - f, 0, 2.5) * (1 - argile))[..., None]
    s.gravier(3600, [(116, 108, 100), (94, 88, 84), (134, 124, 112), (70, 66, 66)], marche(s.bruit(5, 80), .58, .72) * .9 + .06, 5)
    s.dessins(details("roche", 0, 1, 3, 5, 11), 56, 66, UN)
    return s.image(.5)


# nom : (peintre, teinte de l'ombre, ce qui repasse sur la peau, ses couleurs, abondance)
SOLS = {
    "prairie": (None, (28, 38, 25), "brins", VERTS + ap.SECS[:1], .42),
    "foret": (foret, (27, 23, 14), "brins", SOMBRE, .46),
    "marais": (marais, (27, 26, 20), "brins", JONC + SOMBRE, .42),
    "savane": (savane, (62, 44, 28), "brins", SEC, .42),
    "desert": (desert, (107, 79, 54), "poudre", (198, 154, 98), .5),
    "plage": (plage, (107, 85, 60), "poudre", (208, 178, 128), .56),
    "toundra": (toundra, (52, 48, 42), "brins", FROID, .56),
    "montagne": (montagne, (46, 44, 45), "brins", FROID + SOMBRE, .68),
    "neige": (neige, (109, 122, 156), "poudre", (224, 230, 238), .42),
    "rive": (rive, (38, 30, 22), "brins", VERTS + JONC, .5),
    "grotte": (grotte, (27, 26, 36), None, None, 1),
}


def bord(nom):
    """Ce que le sol fait à la peau : son ombre tramée autour, et l'herbe, le sable ou la neige qui passe dessus."""
    _, ombre_c, sorte, tons, seuil = SOLS[nom]
    peau = np.asarray(Image.open(os.path.join(ap.ASSETS, "ui/atelier_peau_bete.png")).convert("RGBA"))
    plein = peau[..., 3] > 0
    h, l = plein.shape
    rng = np.random.RandomState(8)
    leve, touffu = bruit(h, l, 21, 38), bruit(h, l, 24, 26)
    out = np.zeros((h, l, 4))
    ombre = np.zeros((h, l))
    for dx, dy, f in ((2, 3, 175), (4, 6, 120), (6, 10, 60)):
        dec = np.zeros((h, l), bool)
        dec[dy:, dx:] = plein[:-dy, :-dx]
        ombre = np.maximum(ombre, dec * f * (.75 + .4 * leve))
    for dx, dy in ((-1, 0), (0, -1), (1, 0)):                        # contact : un trait doux tout autour
        ombre = np.maximum(ombre, np.roll(plein, (dy, dx), (0, 1)) * 90)
    # pas de transparence partielle dans le jeu : l'ombre se trame dans le sol
    trame = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16
    trame = np.tile(trame, (h // 4 + 1, l // 4 + 1))[:h, :l]
    out[(ombre / 165 > trame + .06) & ~plein] = ombre_c + (255,)
    if sorte == "brins":
        proche = ~plein & (np.roll(plein, 3, 0) | np.roll(plein, 3, 1) | np.roll(plein, -3, 1))
        by, bx = np.nonzero(proche)
        lot = [i for i in rng.permutation(len(by)) if touffu[by[i], bx[i]] > seuil][:900]
        for i in sorted(lot, key=lambda i: by[i]):
            ap.brin(out, h, l, bx[i] + .5, by[i] + rng.uniform(1, 5), HAUT + rng.normal(0, .5),
                    rng.uniform(6, 10) + 16 * (touffu[by[i], bx[i]] - seuil), rng.normal(0, .5),
                    tons[rng.randint(len(tons))], 1, rng.normal(.1, .25), boucle=False)
    elif sorte == "poudre":
        # une langue de sable ou de neige recouvre le bord par endroits : bombée, son grain s'effiloche sur le poil
        d = ap._distance(plein, 24)
        dehors = ap._distance(np.pad(~plein, 14, constant_values=True), 12)[14:-14, 14:-14]
        monte = np.clip(touffu - seuil, 0, 1) * 25
        grain = rng.uniform(-1.6, 1.6, (h, l))
        couvre = (plein & (d + grain < monte)) | (~plein & (dehors < monte * .5 + grain * .5) & (monte > 1))
        eclat = 1.03 - .1 * marche(d - monte + 3, 0, 3) + rng.uniform(-.04, .04, (h, l))
        out[couvre] = np.concatenate([np.array(tons)[None, None] * eclat[..., None], np.full((h, l, 1), 255.)], -1)[couvre]
        creux = plein & ~couvre & np.roll(couvre, (2, 1), (0, 1)) & (trame < .55)
        out[creux] = (74, 54, 40, 255)
    return ap.couleurs(Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA"))


def faire(nom):
    if SOLS[nom][0]:
        SOLS[nom][0]().save(os.path.join(ap.ASSETS, "ui/atelier/sol_%s.png" % nom))
    bord(nom).save(os.path.join(ap.ASSETS, "ui/atelier/bord_%s.png" % nom))


if __name__ == "__main__":
    with Pool(4) as p:
        p.map(faire, sys.argv[1:] or list(SOLS))
