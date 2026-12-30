"""Le titre du jeu sans pixels, dans les cinq langues : le même dessin que outils/assets_cinematique.py (logo), en
contours francs et ors fondus. -> assets/lisse/cinematique/logo*.lisse

python3 outils/lisse/logo.py polices   (« polices » : dossier des .ttf cinzel_*, sc_*, jp_* ; Cinzel et Noto Serif, licence libre OFL)
"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as flou

S, L, H = 6, 880, 332                 # points par unité de travail, taille du dessin d'origine
OR = ["6b4f36", "8f6e4c", "b89770", "e2c993", "f6ead0"]
TITRES = {"": ("L'AUBE DES ÂGES", "cinzel", 86, 0), "_en": ("THE DAWN OF AGES", "cinzel", 74, 0), "_de": ("MORGENRÖTE DER ZEITALTER", "cinzel", 48, 0),
          "_zh": ("纪元黎明", "sc", 90, 40), "_ja": ("時代の夜明け", "jp", 88, 18)}
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
yy, xx = np.mgrid[0:H * S, 0:L * S].astype(np.float32) / S


def rampe(v, c=OR):
    v = np.clip(v, 0, 1) * (len(c) - 1)
    t = np.array([rgb(x) for x in c])
    return np.stack([np.interp(v, range(len(c)), t[:, k]) for k in range(3)], 2)


class Toile:
    def __init__(self):
        self.c, self.a = np.zeros((H * S, L * S, 3)), np.zeros((H * S, L * S))

    def pose(self, m, coul):
        """m : couverture de 0 à 1 ; coul : une teinte ou une image."""
        m = np.clip(m, 0, 1)
        coul = rgb(coul) if isinstance(coul, str) else coul
        a = m + self.a * (1 - m)
        self.c = (coul * m[..., None] + self.c * (self.a * (1 - m))[..., None]) / np.maximum(a, 1e-6)[..., None]
        self.a = a


def bord(d):
    """Une distance signée (positive dedans), en unités -> un bord fondu sur un point."""
    return np.clip(d * S + .5, 0, 1)


def signee(m):
    return (edt(m) - edt(~m)) / S


def dessin(f):
    im = Image.new("L", (L * S, H * S)); f(ImageDraw.Draw(im)); return np.array(im) > 127


def signe(i, x, y):
    q = lambda *p: [(a * S, b * S) for a, b in p]
    def f(d):
        def rond(cx, cy, rx, ry, v=255): d.ellipse(((cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S), v)
        def trait(a, b, e): d.line(q(a, b), 255, int(e * S)); rond(*a, e / 2, e / 2); rond(*b, e / 2, e / 2)
        if i == 0:
            rond(x, y + 5.5, 6.3, 6.8)
            for a, b in ((-6, -7), (-2, -11), (2.2, -10.5), (6, -7)): trait((x + a * .7, y + 4), (x + a, y + b), 3.1)
            trait((x - 4, y + 7), (x - 10.5, y + .5), 3.1)
        elif i == 1:
            t = np.linspace(0, 1, 40)
            g = lambda *p: [tuple(sum(np.array(p[k]) * [(1 - u) ** 3, 3 * u * (1 - u) ** 2, 3 * u * u * (1 - u), u ** 3][k] for k in range(4))) for u in t]
            d.polygon(q(*[(x + a, y + b) for a, b in g((0, -15), (3, -8), (11, -4), (10, 5)) + g((10, 5), (9, 13), (-9, 13), (-10, 5)) + g((-10, 5), (-11, -1), (-6, -3), (-6, -8)) + g((-6, -8), (-3, -6), (-1, -10), (0, -15))]), 255)
            d.polygon(q(*[(x + a, y + b) for a, b in g((1, -2), (2, 2), (5, 4), (4, 8)) + g((4, 8), (3, 11.5), (-4, 11.5), (-4, 7.5)) + g((-4, 7.5), (-4, 4), (0, 3), (1, -2))]), 0)
        elif i == 2:
            trait((x, y + 14), (x, y - 10), 1.8)
            for k in range(5):
                for s in (-1, 1):
                    c, a = np.array((x + s * 4.4, y - 9 + k * 4.2)), s * .55
                    u = np.linspace(0, 6.283, 40)
                    e = np.stack([np.cos(u) * 2.2 * (1 - .35 * np.maximum(0, -np.sin(u))), np.sin(u) * 4], 1)
                    d.polygon(q(*(c + e @ np.array([[np.cos(a), np.sin(a)], [-np.sin(a), np.cos(a)]]))), 255)
            u = np.linspace(0, 6.283, 40); d.polygon(q(*zip(x + 2 * np.cos(u), y - 12.5 + 3.4 * np.sin(u))), 255)
        elif i == 3:
            d.polygon(q((x - 11, y - 9.5), (x, y - 14.5), (x + 11, y - 9.5)), 255); d.rectangle((*q((x - 10.5, y + 10.5))[0], *q((x + 10.5, y + 13.5))[0]), 255)
            for k in (-6.5, 0, 6.5): d.polygon(q((x + k - 1.5, y - 8), (x + k + 1.5, y - 8), (x + k + 1.9, y + 9), (x + k - 1.9, y + 9)), 255)
        elif i == 4:
            d.polygon(q((x, y - 16), (x + 2.3, y - 12), (x + 2.3, y + 4), (x - 2.3, y + 4), (x - 2.3, y - 12)), 255); trait((x - 7, y + 5), (x + 7, y + 5), 2.4); trait((x, y + 6), (x, y + 12), 2.2); rond(x, y + 13.5, 2.8, 2.8)
        elif i == 5:
            for a in np.arange(8) * np.pi / 4:
                c, s = np.cos(a), np.sin(a)
                d.polygon(q(*[(x + c * r - s * w, y + s * r + c * w) for r, w in ((8, 3.4), (14.5, 2.3), (14.5, -2.3), (8, -3.4))]), 255)
            rond(x, y, 10.3, 10.3); rond(x, y, 4.3, 4.3, 0)
        else:
            u = np.linspace(0, 2 * np.pi, 400, endpoint=False)
            r = 15 / (np.abs(np.cos(u)) ** .55 + np.abs(np.sin(u)) ** .55) ** (1 / .55)
            d.polygon(q(*zip(x + r * np.cos(u), y + r * np.sin(u))), 255)
    return signee(dessin(f))


def lettres(titre, police, corps, ecart, dos):
    fs = [ImageFont.truetype(f, corps * S) for f in sorted(glob.glob(f"{dos}/{police}_*.ttf"))]
    vide = lambda f, c: f.getmask(c).getbbox() is None or bytes(f.getmask(c)) == bytes(f.getmask("\uffff"))
    def f(d):
        if not ecart:
            return d.text((L * S / 2, 190 * S), titre, 255, fs[0], "mm")
        choix = [next(p for p in fs if not vide(p, c)) for c in titre]
        x = L * S / 2 - (sum(p.getlength(c) for p, c in zip(choix, titre)) + ecart * S * (len(titre) - 1)) / 2
        for p, c in zip(choix, titre):
            d.text((x, 190 * S), c, 255, p, "lm"); x += p.getlength(c) + ecart * S
    return dessin(f)


def logo(langue, dos):
    t, cx, cy = Toile(), L / 2, 132.
    r, an = np.hypot(xx - cx, yy - cy), np.arctan2(cy - yy, xx - cx)
    haut = bord(cy - yy)
    k = an / np.pi * 24; n = np.round(k); de = (k - n) * np.pi / 24 * r; ec = np.abs(de)
    long = np.where(n % 2 == 0, 126., 96.)
    large = 5.5 * np.clip(1 - (r - 62) / (long - 62), 0, 1)
    ray = np.minimum(np.minimum(large + .25 - ec, r - 62), long - r)
    cerne = np.minimum(np.minimum(5.5 * np.clip(1 - (r - 62) / (long - 60), 0, 1) + 2.4 - ec, r - 60), long + 3 - r)
    t.pose(bord(cerne) * haut, "1b1a24")
    t.pose(bord(ray) * haut, rampe(.95 - (r - 62) / 95 + .22 * np.tanh(-de * 2.2)))                # chaque rayon a son arête
    t.pose(bord(57 - r) * haut, "1b1a24")
    lum = .98 - r / 80 + .12 * (cy - yy) / 55
    t.pose(bord(54 - r) * haut, rampe(lum))
    for ra, e in ((47, 1.), (36, .7)):
        t.pose(bord(e - np.abs(r - ra)) * haut * .8, OR[0]); t.pose(bord(.5 - np.abs(r - ra - e - .5)) * haut * .5, OR[4])
    m = lettres(*TITRES[langue], dos)
    d = signee(m)
    ombre = np.roll(d, 5 * S, 0)
    t.pose(np.clip((ombre + 7) / 4, 0, 1) * .75, "1b1a24"); t.pose(bord(d + 5), "1b1a24"); t.pose(bord(d + 2.9), OR[0]); t.pose(bord(d + 1.9), "1f1917")
    creux = 5. if not langue == "_de" else 3.4
    relief = flou(np.minimum(np.maximum(d, 0), creux), S * .35)                                     # un biseau taillé, puis un plat
    gy, gx = np.gradient(relief, 1 / S)
    rng = np.random.default_rng(900)
    b = sum(flou(rng.normal(0, 1, (H * S // 4, L * S // 4)), s) * s * w for s, w in ((9, 1.), (3, .5), (1.2, .3)))
    b = np.array(Image.fromarray(b.astype(np.float32)).resize((L * S, H * S), 3))
    lum = .60 - .22 * gx + .34 * gy + .16 * (190 - yy) / 40 + .05 * b
    t.pose(bord(d), rampe(lum))
    t.pose(bord(d) * np.clip((-gy - .55) * 0 + (gy - .75) * 3, 0, 1) * .5, "fff8e6")                # l'éclat des arêtes du haut
    # la frise des âges
    y0 = 276.
    def barre(e): return np.minimum(e - np.abs(yy - y0), (L / 2 - 73) - np.abs(xx - cx))
    t.pose(bord(barre(3.4)), "1b1a24"); t.pose(bord(barre(1.5)), rampe(.62 - (yy - y0) * .28))
    a = np.linspace(0, 4.4 * np.pi, 900); q = 17 - a * 1.1
    vol = {s: dessin(lambda dd: dd.line([((cx + s * (L / 2 - 73 + p * np.sin(w))) * S, (y0 - p * np.cos(w)) * S) for p, w in zip(q, a)], 255, 2, "curve")) for s in (-1, 1)}
    dv = -edt(~(vol[-1] | vol[1])) / S
    t.pose(bord(dv + 2.9), "1b1a24"); t.pose(bord(dv + 1.5), rampe(.55 - np.gradient(dv, 1 / S, axis=0) * .28))
    for i in range(7):
        x = cx + (i - 3) * 92
        r = np.hypot(xx - x, yy - y0); inc = (x - xx + y0 - yy)
        t.pose(bord(27 - r), "1b1a24"); t.pose(bord(24.6 - r), rampe(.58 + inc / 62 - .22 * np.abs(r - 22.6)))
        t.pose(bord(20.6 - r), OR[0]); t.pose(bord(19.6 - r), rampe(.30 + (yy - y0) / 80 + .05 * b, ["1b1a24", "2e2b3a", "362a22"]))
        ds = signe(i, x, y0)
        t.pose(bord(np.roll(ds, (S, S), (0, 1)) + .4) * .8, "1b1a24")
        t.pose(bord(ds), rampe(.86 - (yy - y0 + 12) / 40 + .10 * np.gradient(flou(np.clip(ds, 0, 2), S * .3), 1 / S, axis=0)))
        if i < 6:
            z = np.abs(xx - x - 46) + np.abs(yy - y0)
            t.pose(bord((8.5 - z) * .7), "1b1a24"); t.pose(bord((5.8 - z) * .7), rampe(.62 + (x + 46 - xx + y0 - yy) / 14))
    im = np.dstack([t.c * t.a[..., None], t.a])
    im = np.array([np.array(Image.fromarray(im[..., k].astype(np.float32)).resize((L * 2, H * 2), Image.BOX)) for k in range(4)]).transpose(1, 2, 0)
    al = np.clip(im[..., 3:], 0, 1)
    s = np.dstack([np.clip(im[..., :3] / np.maximum(al, 1e-4), 0, 1), al])
    o = os.path.join(os.path.dirname(__file__), "../../assets/lisse/cinematique/logo%s.lisse" % langue)
    Image.fromarray((s * 255 + .5).astype(np.uint8), "RGBA").save(o, "WEBP", quality=92, method=6)
    print(o, os.path.getsize(o))


if __name__ == "__main__":
    for l in (sys.argv[2:] or TITRES):
        logo(l, sys.argv[1])
