"""Les écorces (Axel, 1er janvier : « il faut faire l'écorce des arbres aussi ») : une planche par sorte d'arbre, peinte par
code, qui se raccorde de tous côtés. Rouge : ce que la planche éclaircit ou assombrit (0,5 : rien) ; vert et bleu : la pente
du relief, en travers et en hauteur ; transparence : où vient la seconde teinte (argile.gdshader « ACCENTS »).
python ecorces_peintes.py ../../assets/shaders/relief/bruits   (écrit ecorces.png : SORTES l'une sous l'autre)"""
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates

N = 512                                    # une planche couvre 1,2 m de tronc en largeur, autant en hauteur
SORTES = ["chene", "hetre", "bouleau", "pin", "sapin", "peuplier", "platane", "palmier", "merisier", "if", "olivier", "baobab", "bois", "calcine"]
CREUX = dict(zip(SORTES, (.026, .006, .006, .018, .009, .012, .007, .018, .005, .018, .014, .016, .012, .022)))      # profondeur (m)
Y, X = np.mgrid[0:N, 0:N] / N


def flou(a, s):
    return gaussian_filter(a, s, mode="wrap")


def nuit(r, sx, sy):
    """Un bruit doux qui se raccorde, étiré à volonté, entre 0 et 1."""
    a = flou(r.normal(0, 1, (N, N)), (sy, sx))
    a = (a - a.mean()) / a.std()
    return .5 + .5 * np.tanh(a * .9)


def tord(a, dx, dy):
    return map_coordinates(a, [(Y * N + dy) % N, (X * N + dx) % N], order=1, mode="wrap")


def cellules(r, nx, ny, jit=.45, e=(1., 1.)):
    """Des cases irrégulières : distance au bord le plus proche, et un numéro au hasard par case."""
    gx, gy = np.meshgrid(np.arange(nx), np.arange(ny))
    px = (gx + .5 + (gy % 2) * .5 + r.uniform(-jit, jit, gx.shape)).ravel() / nx
    py = (gy + .5 + r.uniform(-jit, jit, gx.shape)).ravel() / ny
    v = r.uniform(0, 1, len(px))
    d1, d2, n = np.full((N, N), 9.), np.full((N, N), 9.), np.zeros((N, N))
    for x, y, w in zip(px, py, v):
        dx = np.abs(X - x % 1)
        dy = np.abs(Y - y % 1)
        d = np.hypot(np.minimum(dx, 1 - dx) * nx * e[0], np.minimum(dy, 1 - dy) * ny * e[1])
        plus = d < d1
        d2 = np.where(plus, d1, np.minimum(d2, d))
        n = np.where(plus, w, n)
        d1 = np.where(plus, d, d1)
    return np.clip(d2 - d1, 0, 1), n


def lisse(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def chene(r):
    """Des crêtes profondes qui se rejoignent et se séparent, fendues en travers."""
    b, n = cellules(r, 11, 4, .5, (1, .8))
    w = (nuit(r, 20, 60) - .5) * 46
    b, n = tord(b, w, 0), tord(n, w, 0)
    fib = nuit(r, 1.6, 22)
    trav = lisse(.0, .20, np.abs(tord(nuit(r, 26, 5), w, 0) - .5) * 2)
    h = lisse(.02, .42, b) * (.72 + .28 * n) * (.80 + .20 * trav) * (.84 + .16 * fib)
    return h, h * .9 + .1 * fib, n * (h > .5) * .5


def hetre(r):
    """Lisse et grise, à peine ridée, tachée de lichen, avec ses yeux."""
    h = .78 + .10 * (nuit(r, 50, 6) - .5) + .05 * (nuit(r, 3, 2) - .5)
    for _ in range(9):
        x, y, q = r.uniform(0, 1), r.uniform(0, 1), r.uniform(.02, .045)
        d = np.hypot(np.minimum(abs(X - x), 1 - abs(X - x)) * .8, np.minimum(abs(Y - y), 1 - abs(Y - y)) * 2.2) / q
        h -= .22 * np.exp(-((d - 1) * 3) ** 2)
    return h, h, lisse(.62, .80, nuit(r, 24, 20)) * .8


def bouleau(r):
    """Blanche, barrée de lenticelles sombres, pelée en rubans, fendue de noir par endroits."""
    c, h = np.ones((N, N)) * .98, np.ones((N, N)) * .75
    for _ in range(150):
        x, y, l, e = r.uniform(0, 1), r.uniform(0, 1), r.uniform(.012, .085), r.uniform(.0018, .0052)
        dx, dy = np.abs(X - x), np.abs(Y - y)
        d = (np.minimum(dx, 1 - dx) / l) ** 2 + (np.minimum(dy, 1 - dy) / e) ** 2
        k = np.exp(-d ** 1.6)
        c -= .78 * k * np.clip(c, 0, 1)
        h -= .30 * k
    for _ in range(7):
        x, y, l = r.uniform(0, 1), r.uniform(0, 1), r.uniform(.05, .13)
        dx, dy = np.abs(X - x), np.abs(Y - y)
        d = np.minimum(dx, 1 - dx) / l + np.minimum(dy, 1 - dy) / (l * .55) + .7 * (nuit(r, 7, 7) - .5)
        k = lisse(1.0, .72, d)
        c = c * (1 - k) + .14 * k * (.6 + .8 * nuit(r, 2, 6))
        h = h * (1 - k) + (.25 + .4 * nuit(r, 3, 8)) * k
    pele = lisse(.60, .66, nuit(r, 60, 4))
    return h + .10 * pele, c * (.90 + .10 * nuit(r, 40, 4)), pele * .55


def pin(r):
    """De grandes plaques en écailles, rousses, séparées de fentes noires."""
    b, n = cellules(r, 6, 4, .5, (1, .9))
    w = (nuit(r, 14, 14) - .5) * 30
    b, n = tord(b, w, w * .6), tord(n, w, w * .6)
    et = np.floor((nuit(r, 16, 12) + .25 * n) * 6) / 6
    h = lisse(.03, .20, b) * (.55 + .45 * et)
    return h, h * .85 + .15 * nuit(r, 5, 3), lisse(.35, .75, et) * (h > .3)


def sapin(r):
    """De petites écailles rondes et des bulles de résine."""
    b, n = cellules(r, 15, 13, .5)
    h = lisse(.0, .5, b) * (.6 + .4 * n)
    return h, .25 + .75 * h * (.75 + .25 * nuit(r, 6, 10)), n * .4


def peuplier(r):
    """Lisse et claire, semée de losanges sombres, avec quelques longues fentes."""
    c, h = np.ones((N, N)) * .95, np.ones((N, N)) * .8
    for _ in range(64):
        x, y, q = r.uniform(0, 1), r.uniform(0, 1), r.uniform(.010, .026)
        dx, dy = np.abs(X - x), np.abs(Y - y)
        d = np.minimum(dx, 1 - dx) / q + np.minimum(dy, 1 - dy) / (q * 1.25)
        k = lisse(1.15, .75, d)
        c = np.minimum(c, 1 - .74 * k)
        h = np.minimum(h, .8 - .5 * k + .9 * np.exp(-((d - 1.25) * 5) ** 2) * .22)
    f = lisse(.055, .0, np.abs(tord(nuit(r, 13, 90), (nuit(r, 30, 30) - .5) * 40, 0) - .5))
    return h - .55 * f, c * (1 - .6 * f), nuit(r, 40, 30) * .5


def platane(r):
    """Des plaques tombées laissent des taches claires, crème et olive."""
    a = nuit(r, 26, 34) + .35 * nuit(r, 8, 10)
    e = np.floor(np.clip(a, 0, 1.34) * 4.2)
    h = e / 5.5 + .12
    g = np.hypot(*np.gradient(flou(h, .8)))
    return h, .52 + .11 * ((e * 2) % 5) - 2.2 * np.clip(g, 0, .2), (e % 3) / 2


def palmier(r):
    """Les anneaux des palmes tombées, effilochés en fibres."""
    y = (Y * 9 + .22 * np.sin(X * 4 * np.pi) + .35 * (nuit(r, 18, 9) - .5)) % 1
    fib = nuit(r, 1.3, 16)
    h = (.35 + .65 * y) * (.72 + .28 * fib)
    return h * lisse(0, .12, y), .25 + .75 * h * (.7 + .3 * fib), fib * (y > .7)


def merisier(r):
    """Luisante et cerclée, ses lenticelles en longs traits de liège."""
    b = nuit(r, 90, 2.2)
    h, c = .7 + .12 * b, .78 + .2 * b
    for _ in range(70):
        x, y, l, e = r.uniform(0, 1), r.uniform(0, 1), r.uniform(.03, .14), r.uniform(.003, .007)
        dx, dy = np.abs(X - x), np.abs(Y - y)
        k = np.exp(-((np.minimum(dx, 1 - dx) / l) ** 2 + (np.minimum(dy, 1 - dy) / e) ** 2) ** 1.5)
        h += .25 * k
        c -= .30 * k
    return h, c, lisse(.55, .9, b) * .5


def if_(r):
    """De longues lanières filandreuses."""
    w = (nuit(r, 24, 70) - .5) * 60
    a = tord(nuit(r, 5, 110), w, 0)
    h = .25 + .75 * lisse(.2, .75, a)
    f = tord(nuit(r, 1.2, 40), w, 0)
    return h * (.8 + .2 * f), .2 + .8 * h * (.66 + .34 * f), lisse(.6, .9, a) * .8


def olivier(r):
    """Craquelée en petits pavés, tordue."""
    b, n = cellules(r, 9, 11, .42, (1, .75))
    w = (nuit(r, 40, 40) - .5) * 70
    b, n = tord(b, w, 0), tord(n, w, 0)
    h = lisse(.02, .26, b) * (.65 + .35 * n)
    return h, .12 + .88 * h * (.8 + .2 * nuit(r, 2, 9)), n * .6


def baobab(r):
    """Une peau d'éléphant : de grands plis mous, mille petites rides."""
    w = (nuit(r, 40, 30) - .5) * 60
    p = tord(nuit(r, 60, 12), 0, w)
    h = .45 + .45 * p + .14 * (nuit(r, 3, 2) - .5)
    return h, .55 + .45 * h, nuit(r, 50, 40) * .6


def bois(r):
    """Le bois mort, sans écorce : le fil, ses longues fentes, ses nœuds."""
    w = (nuit(r, 26, 60) - .5) * 44
    f = tord(nuit(r, 1.8, 80), w, 0)
    g = lisse(.10, .0, np.abs(tord(nuit(r, 9, 120), w, 0) - .5) * 1.2)
    h = .62 + .32 * f - .6 * g
    return h, .60 + .40 * f - .62 * g, nuit(r, 20, 60) * .5


def calcine(r):
    """Le bois brûlé : il se fend en carreaux luisants ; la braise couve dans les fentes (seconde teinte)."""
    b, n = cellules(r, 9, 7, .5, (1, .8))
    w = (nuit(r, 10, 26) - .5) * 40
    b, n = tord(b, w, 0), tord(n, w, 0)
    h = lisse(.0, .22, b) * (.78 + .22 * n)
    return h, .10 + .90 * h * (.7 + .3 * nuit(r, 3, 12)), lisse(.16, .02, b) * lisse(.35, .75, nuit(r, 40, 46))


def planche(nom, graine):
    h, c, b = {"if": if_}.get(nom, globals().get(nom))(np.random.default_rng(graine))
    h = flou(h, .7) * CREUX[nom] * N / 1.2
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2
    return np.stack([np.clip(c / c.mean() * .5, 0, 1), np.clip(.5 + gx / 4, 0, 1), np.clip(.5 + gy / 4, 0, 1), np.clip(b, 0, 1)], -1)


if __name__ == "__main__":
    im = np.concatenate([planche(n, 40 + i) for i, n in enumerate(SORTES)])
    Image.fromarray((im * 255).round().astype("u1")).save(sys.argv[1] + "/ecorces.png", optimize=True)
