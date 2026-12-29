"""Les feuilles, peintes au trait net : un rameau par famille d'arbres, et des feuilles seules pour les petites plantes.
-> assets/modeles/feuilles.png (2048 x 2048, 4 x 4 cases ; les deux dernières cases portent chacune 4 feuilles seules).
Canaux : R la clarté (0,5 = la couleur du modèle), G le tirage de chaque feuille, B le bois, A la découpe.

    python feuilles_peintes.py            refait la planche
"""
import os
import numpy as np
from scipy import ndimage

CASE, S = 512, 2                                    # peint deux fois plus grand, puis réduit
RAMEAUX = ["ovale", "chene", "penne", "bouleau", "saule", "acacia", "palme", "sapin", "pin", "meleze", "houx", "petites", "trois", "chataignier"]
SEULES = ["f_ovale", "f_chene", "f_saule", "f_ronde", "f_dentee", "f_palme", "f_lierre", "f_lame"]


def case(nom):
    """(u0, v0, u1, v1) de la case, un rien rentrée pour que les voisines ne bavent pas."""
    if nom in RAMEAUX:
        i = RAMEAUX.index(nom)
        x, y, c = i % 4, i // 4, 1.0
    else:
        i = SEULES.index(nom)
        x, y, c = 2 + (i // 4) + (i % 4 % 2) * .5, 3 + (i % 4 // 2) * .5, .5
    b = .004
    return (x / 4 + b, y / 4 + b, (x + c) / 4 - b, (y + c) / 4 - b)


class Toile:
    def __init__(self, cote, zoom=1.):
        self.zoom = zoom                                        # tout se resserre vers le pied de la tige
        self.n = cote * S
        self.p = np.zeros((self.n, self.n, 4), np.float32)       # clarté, tirage, bois, découpe
        self.p[..., 0] = .5

    def _zone(self, x0, y0, x1, y1):
        a = np.clip(np.floor(np.array([x0, y0]) * self.n).astype(int), 0, self.n)
        b = np.clip(np.ceil(np.array([x1, y1]) * self.n).astype(int), 0, self.n)
        gx, gy = np.meshgrid((np.arange(a[0], b[0]) + .5) / self.n, (np.arange(a[1], b[1]) + .5) / self.n)
        return (slice(a[1], b[1]), slice(a[0], b[0])), gx, gy

    def pose(self, z, masque, clair, tirage, bois=0.):
        """L'ombre de la feuille sur celles du dessous, puis la feuille, au bord fin."""
        q = self.p[z]
        m = masque[..., None]
        flou = ndimage.gaussian_filter(np.clip(masque, 0, 1), self.n * .007)
        flou = np.roll(flou, int(self.n * .006), 0)
        q[..., 0] *= 1 - .42 * flou * q[..., 3]
        neuf = np.stack([clair, np.full_like(clair, tirage), np.full_like(clair, bois), np.ones_like(clair)], -1)
        a = np.maximum(q[..., 3:], m)
        self.p[z] = q * (1 - m) + neuf * m
        self.p[z][..., 3:] = a

    def tige(self, pts, w0, w1, clair=.5):
        pts = (np.asarray(pts, float) - (.5, .98)) * self.zoom + (.5, .98)
        w0, w1 = w0 * self.zoom, w1 * self.zoom
        k = int(np.abs(np.diff(pts, axis=0)).sum() * 420) + 4
        u = np.linspace(0, len(pts) - 1, k)
        i = np.minimum(u.astype(int), len(pts) - 2)
        c = pts[i] + (pts[i + 1] - pts[i]) * (u - i)[:, None]
        r = np.linspace(w0, w1, k)
        z, gx, gy = self._zone(*(c.min(0) - w0 * 2), *(c.max(0) + w0 * 2))
        d = np.full(gx.shape, 9.)
        for (x, y), e in zip(c, r):
            d = np.minimum(d, np.hypot(gx - x, gy - y) - e)
        self.pose(z, np.clip(.5 - d * self.n, 0, 1), clair + .22 * np.clip(-d / w0, 0, 1), .5, 1.)

    def feuille(self, base, cap, l, sorte, tirage, clair=1., vrille=0.):
        """cap : radians, 0 vers le haut de l'image. sorte : la forme."""
        base, l = (np.asarray(base, float) - (.5, .98)) * self.zoom + (.5, .98), l * self.zoom
        d = np.array([np.sin(cap), -np.cos(cap)])
        t = np.array([d[1], -d[0]]) * -1
        f = FORMES[sorte]
        z, gx, gy = self._zone(base[0] - l * 1.1, base[1] - l * 1.1, base[0] + l * 1.1, base[1] + l * 1.1)
        if 0 in gx.shape:
            return
        X, Y = gx - base[0], gy - base[1]
        u = (X * d[0] + Y * d[1]) / l
        v = (X * t[0] + Y * t[1]) / l
        v = v - vrille * u * u * .35                  # la feuille se courbe
        m, k = f(u, v)
        px = 1.0 / (l * self.n)
        masque = np.clip(.5 + m / px, 0, 1)
        self.pose(z, masque, np.clip(.5 * k * clair, 0, 1), tirage)


def _limbe(u, v, w, nerf=9, angle=.75, dents=0., nd=16, larg=.011, pli=.13):
    """Un limbe de demi-largeur w(u) : nervure centrale, nervures de côté, un pli de lumière, un bord clair."""
    uu = np.clip(u, 0, 1)
    b = w(uu)
    a = np.abs(v)
    if dents:
        s = (u * nd + a * nd * .35) % 1.0
        b = b * (1 - dents * (1 - s))
    m = np.where((u > 0) & (u < 1), b - a, -np.maximum(np.maximum(-u, u - 1), 0) - .002)
    m = np.minimum(m, np.minimum(u, 1 - u) * 1.2 + .004)
    q = np.clip(a / np.maximum(b, 1e-3), 0, 1)
    k = 1.0 + pli * np.sign(v) * np.clip(a / .02, 0, 1)                     # une moitié au soleil, l'autre moins
    s = ((u - a * angle) * nerf) % 1.0                                    # les nervures de côté
    e = np.minimum(s, 1 - s) / nerf
    k = k + .17 * np.sin(np.pi * s) - .08                                  # le limbe bombe entre deux nervures
    k = k + .34 * np.clip(1 - e / (larg * .75), 0, 1) * (1 - q ** 3) * np.clip(1.2 - u, 0, 1)
    k = k + .55 * np.clip(1 - a / (larg * 1.5 * (1.25 - u)), 0, 1)
    k = k + .16 * np.clip((q - .84) / .16, 0, 1) - .26 * np.clip(.16 - u, 0, 1) / .16 + .10 * u
    tige = np.where((u > -.16) & (u <= .05), .010 - a, -1)                 # le pétiole
    return np.maximum(m, tige), np.where(tige > m, 1.15, k)


def _polaire(u, v, lobes, creux, dents, nd, c=.36):
    """Une feuille en étoile de lobes (érable, vigne, figuier, lierre) : lobes = [(angle, longueur, largeur)]."""
    x, y = v, u - .10
    th, r = np.arctan2(x, y), np.hypot(x, y)
    R = np.full(u.shape, creux)
    k = np.ones(u.shape)
    nerv = np.full(u.shape, 9.)
    for a, l, w in lobes:
        e = np.abs((th - a + np.pi) % (2 * np.pi) - np.pi)
        R = np.maximum(R, l * np.clip(1 - (e / w) ** 1.6, 0, 1))
        cote = np.abs(r * np.sin(th - a))
        ici = (e < 1.2) & (r < l * .93)
        nerv = np.where(ici, np.minimum(nerv, cote / np.clip(1.25 - r / l, .1, 2)), nerv)
        s = ((r * np.cos(th - a) - cote * .8) * 11) % 1.0
        k = k + np.where(e < w * .55, .16 * np.clip(1 - np.minimum(s, 1 - s) / .10, 0, 1), 0)
    if dents:
        s = (th * nd / 3.1416) % 1.0
        R = R * (1 - dents * np.abs(s - .5) * 2)
    k = k + .5 * np.clip(1 - nerv / .015, 0, 1) + .13 * np.sign(x) * np.clip(np.abs(x) / .02, 0, 1)
    k = k + .18 * np.clip(r / np.maximum(R, .01) - .82, 0, 1) / .18 - .2 * np.clip(1 - r / .15, 0, 1)
    m = (R - r) * .7
    tige = np.where((u > -.2) & (u < .11), .011 - np.abs(v), -1)
    return np.maximum(m, tige), np.where(tige > m, 1.15, k)


sin, clip, pi = np.sin, np.clip, np.pi
oeuf = lambda w, p=.42: (lambda u: w * sin(pi * clip(u, 0, 1) ** (np.log(.5) / np.log(p))) ** .72)
FORMES = {
    "ovale": lambda u, v: _limbe(u, v, oeuf(.29, .42), 8, .7, .07, 22),
    "chene": lambda u, v: _limbe(u, v, lambda t: oeuf(.29, .60)(t) * (.70 + .30 * np.abs(sin(t * 4.5 * pi)) ** .75), 4.5, .55, larg=.013),
    "lance": lambda u, v: _limbe(u, v, oeuf(.095, .42), 13, 1.6, .05, 26, .007),
    "foliole": lambda u, v: _limbe(u, v, oeuf(.21, .45), 8, .8, .09, 18),
    "ronde": lambda u, v: _limbe(u, v, oeuf(.31, .52), 6, .7, larg=.014),
    "bouleau": lambda u, v: _limbe(u, v, oeuf(.37, .30), 8, .55, .17, 15),
    "chataignier": lambda u, v: _limbe(u, v, oeuf(.17, .50), 14, .8, .20, 14, .008),
    "houx": lambda u, v: _limbe(u, v, lambda t: oeuf(.25, .48)(t) * (.62 + .38 * (1 - np.abs(((t * 4.2) % 1) * 2 - 1) ** .7)), 5, .5, larg=.012, pli=.24),
    "folliolule": lambda u, v: _limbe(u, v, oeuf(.20, .5), 1, .5, larg=.03),
    "aiguille": lambda u, v: _limbe(u, v, lambda t: .046 * clip(t * 9, 0, 1) * clip((1 - t) * 5, 0, 1) ** .6, 1, 0, larg=.014, pli=.2),
    "lame": lambda u, v: _limbe(u, v, oeuf(.13, .38), 1, 0, larg=.010, pli=.18),
    "palme": lambda u, v: _polaire(u, v, [(0, .86, .52), (.92, .66, .50), (-.92, .66, .50), (1.95, .44, .55), (-1.95, .44, .55)], .27, .10, 15),
    "lierre": lambda u, v: _polaire(u, v, [(0, .84, .70), (1.12, .58, .62), (-1.12, .58, .62), (2.1, .36, .6), (-2.1, .36, .6)], .30, 0, 1),
}


def rameau(nom, r):
    """Un rameau : la tige part du bas de la case, la pointe est en haut."""
    T = Toile(CASE, {"ovale": .86, "chene": .84, "bouleau": .88, "saule": .90, "houx": .88, "petites": .92, "penne": .80, "acacia": .84, "pin": .93, "sapin": .96, "chataignier": .84}.get(nom, 1.))
    q = lambda a, b: r.uniform(a, b)
    def allonge(forme, paires, l0, l1, ouvre, bout=True, haut=.93, tige=.008, alterne=True, bas=.16):
        cou = q(-.05, .05)
        axe = lambda t: np.array([.5 + cou * np.sin(t * 3), 1 - .02 - t * (haut - l1 * .75)])
        T.tige([axe(t) for t in np.linspace(0, 1, 8)], tige, tige * .4)
        L = []
        for i in range(paires):
            t = bas + (1 - bas) * (i + .5) / paires
            for c in (-1, 1):
                tt = min(1, t + (.45 / paires if alterne and c > 0 else 0))
                L.append((axe(tt), c * (ouvre * (1.12 - .5 * tt)) + q(-.16, .16), (l0 + (l1 - l0) * tt) * q(.86, 1.08), q(-.8, .8)))
        r.shuffle(L[: len(L) // 2])
        for p, a, l, v in L:
            T.feuille(p, a, l, forme, q(.05, .95), q(.80, 1.08), v)
        if bout:
            T.feuille(axe(1), q(-.12, .12), l1 * 1.1, forme, q(.3, .95), 1.12, q(-.3, .3))
    if nom == "ovale":
        allonge("ovale", 5, .42, .33, 1.32)
    elif nom == "chene":
        allonge("chene", 4, .50, .42, 1.25)
    elif nom == "bouleau":
        allonge("bouleau", 5, .36, .28, 1.35, tige=.006)
    elif nom == "saule":
        allonge("lance", 9, .50, .34, .95, tige=.006)
    elif nom == "chataignier":
        allonge("chataignier", 5, .46, .38, 1.1)
    elif nom == "houx":
        allonge("houx", 5, .40, .32, 1.3, tige=.010)
    elif nom == "petites":
        for c, d in ((-.21, -.55), (.21, .55), (0, 0)):
            p = lambda t: np.array([.5 + c * 1.5 * t ** .8, .98 - t * (.84 if c == 0 else .66)])
            T.tige([p(t) for t in np.linspace(0, 1, 6)], .006, .003)
            for i in range(9):
                t = .16 + .84 * i / 8
                for s in (-1, 1):
                    T.feuille(p(t), d + s * q(.7, 1.15), q(.125, .165), "ronde", q(.05, .95), q(.8, 1.1), q(-.4, .4))
            T.feuille(p(1), d, .15, "ronde", .8, 1.12)
    elif nom == "penne":                                  # des feuilles composées : frêne, noyer, sorbier, sureau
        for c, cap, l in ((-.02, -.85, .60), (.02, .85, .60), (0, -.42, .74), (0, .42, .74), (0, 0, .86)):
            o = np.array([.5 + c, .97])
            d = np.array([np.sin(cap), -np.cos(cap)])
            n = np.array([-d[1], d[0]])
            p = lambda t: o + d * l * t + n * np.sin(t * 2) * .03 * np.sign(cap)
            T.tige([p(t) for t in np.linspace(0, 1, 6)], .006, .003, .6)
            tir = q(.1, .9)
            for i in range(5):
                t = .30 + .62 * i / 4
                for s in (-1, 1):
                    T.feuille(p(t), cap + s * q(.85, 1.05), l * q(.24, .29), "foliole", np.clip(tir + q(-.12, .12), 0, 1), q(.86, 1.08), -s * .4)
            T.feuille(p(1) - d * .02, cap, l * .28, "foliole", tir, 1.1)
    elif nom == "acacia":                                 # deux fois composées, très fines
        for cap, l in ((-1.05, .55), (1.05, .55), (-.55, .72), (.55, .72), (0, .84)):
            o = np.array([.5, .97])
            d = np.array([np.sin(cap), -np.cos(cap)])
            T.tige([o, o + d * l], .005, .002, .6)
            tir = q(.1, .9)
            for i in range(17):
                t = .16 + .84 * i / 16
                for s in (-1, 1):
                    T.feuille(o + d * l * t, cap + s * q(1.0, 1.25), .105 * (1.15 - .5 * t) * q(.9, 1.1), "folliolule", np.clip(tir + q(-.1, .1), 0, 1), q(.85, 1.1))
    elif nom == "palme":
        for p, a, l in (((.5, .60), -1.25, .44), ((.5, .62), 1.25, .44), ((.5, .52), -.62, .47), ((.5, .50), .66, .47), ((.5, .47), 0, .50)):
            T.tige([(.5, .98), p], .008, .006)
            T.feuille(p, a + q(-.1, .1), l, "palme", q(.1, .9), q(.85, 1.08), q(-.3, .3))
    elif nom == "trois":
        for p, cap, l in (((.42, .80), -1.0, .30), ((.58, .78), 1.0, .30), ((.38, .55), -.55, .29), ((.62, .53), .55, .29), ((.5, .38), 0, .33)):
            T.tige([(.5, .98), ((p[0] + .5) / 2, (p[1] + .98) / 2), p], .007, .004)
            tir = q(.1, .9)
            for s in (-1.15, 1.15, 0):
                T.feuille(p, cap + s, l * (1 if s == 0 else .88), "ovale", np.clip(tir + q(-.1, .1), 0, 1), q(.85, 1.1), q(-.3, .3))
    elif nom == "sapin":                                  # le rameau plat d'un sapin et ses petits côtés
        brins = [((.5, .98), 0, .88)] + [((.5, .98 - .88 * t), s * (.98 - .12 * t), .50 * (1.08 - t) + .06) for t in (.12, .32, .52, .72) for s in (-1, 1)]
        for o, cap, l in brins[1:] + brins[:1]:
            o, d = np.array(o), np.array([np.sin(cap), -np.cos(cap)])
            T.tige([o, o + d * l], .0065, .003, .42)
            l *= q(.8, 1.06)
            m = int(l * 46)
            tir = q(.1, .8)
            for i in range(m):
                t = (i + .5) / m
                for s in (-1, 1):
                    T.feuille(o + d * l * t, cap + s * q(.66, .98), .115 * (1 - .35 * t) * q(.9, 1.1), "aiguille", np.clip(tir + .25 * t, 0, 1), (.82 + .32 * t) * q(.9, 1.1))
            T.feuille(o + d * l, cap, .07, "aiguille", 1, 1.25)
    elif nom == "pin":                                    # des bouquets de longues aiguilles
        for c, haut, cap in ((-.17, .50, -.45), (.17, .52, .45), (0, .36, 0)):
            T.tige([(.5, .98), (.5 + c, haut + .1)], .012, .008, .42)
            for i in range(86):
                a = cap + (i / 85 - .5) * 4.0 + q(-.06, .06)
                T.feuille((.5 + c + q(-.015, .015), haut + .1 + q(-.05, .05)), a, q(.26, .37) * (1 - .10 * abs(a - cap)), "aiguille", q(.05, .95), q(.72, 1.15), q(-.4, .4))
    elif nom == "meleze":                                 # des rosettes le long du rameau
        for o, cap, l in (((.5, .75), -.85, .45), ((.5, .70), .85, .45), ((.5, .98), 0, .84)):
            o, d = np.array(o), np.array([np.sin(cap), -np.cos(cap)])
            T.tige([o, o + d * l], .008, .004, .42)
            for i in range(int(l * 13)):
                p = o + d * l * (i + .8) / int(l * 13)
                tir = q(.1, .9)
                for j in range(20):
                    T.feuille(p, j * .314 + q(-.1, .1), q(.075, .105), "aiguille", tir, q(.78, 1.15))
    return T.p


def seule(nom):
    T = Toile(CASE // 2)
    forme = {"f_ovale": "ovale", "f_chene": "chene", "f_saule": "lance", "f_ronde": "ronde", "f_dentee": "bouleau", "f_palme": "palme", "f_lierre": "lierre", "f_lame": "lame"}[nom]
    T.feuille((.5, .84), 0, .80, forme, .5)
    return T.p


def planche():
    P = np.zeros((2048, 2048, 4), np.float32)
    for nom in RAMEAUX + SEULES:
        p = rameau(nom, np.random.default_rng(len(nom) * 31 + 5)) if nom in RAMEAUX else seule(nom)
        n = p.shape[0] // S
        a = p[..., 3:]
        q = np.concatenate([p[..., :3] * a, a], -1).reshape(n, S, n, S, 4).mean((1, 3))
        couleur = q[..., :3] / np.maximum(q[..., 3:], 1e-4)
        vide = q[..., 3] < .02                              # la couleur déborde sous le vide : aucun liseré au loin
        i = ndimage.distance_transform_edt(vide, return_distances=False, return_indices=True)
        q[..., :3] = couleur[i[0], i[1]]
        q[:4, :, 3] = q[-4:, :, 3] = 0
        q[:, :4, 3] = q[:, -4:, 3] = 0
        b = .004
        u0, v0, _, _ = case(nom)
        x, y = int(round((u0 - b) * 2048)), int(round((v0 - b) * 2048))
        P[y:y + n, x:x + n] = q
        print(nom, "plein à %.0f %%" % (q[..., 3].mean() * 100), flush=True)
    return P


if __name__ == "__main__":
    from PIL import Image
    ici = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/modeles/feuilles.png")
    Image.fromarray((planche() * 255 + .5).clip(0, 255).astype("u1"), "RGBA").save(ici, optimize=True)
