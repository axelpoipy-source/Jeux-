"""Les choses de la préhistoire en 3D : ce qui se ramasse par terre, le camp, ses abris et ses ateliers.
python prehistoire.py dossier [noms] : trois finesses par chose (nom, nom_moyen, nom_loin)."""
import os
import sys
from bati import *
from argile import _v
from nature import _u, _teinte, _sol, _mousse
import camp
import flore

V = dict
SOMBRE = ("33241a", "6d4f37")


def _r(g):
    return np.random.default_rng(g)


# ------------------------------------------------------------------ par terre
def eclats(L, graine, n, R, t, teintes, lustre=.6, y=.0):
    r = _r(graine)
    o = []
    for i in range(max(1, int(n * [1, .7, .4][L]))):
        a, q = i * 2.4 + graine, R * np.sqrt(i / n)
        s = t * r.uniform(.55, 1.1)
        m = pierre((np.cos(a) * q, y + s * .4, np.sin(a) * q), (s, s * r.uniform(.45, .75), s * r.uniform(.6, .95)), L, graine * 13 + i, teintes)
        m["g"][:] = lustre
        o.append(m)
    return o


def silex(L, graine=1):
    """Un rognon de silex cassé : des pans noirs et luisants aux arêtes coupantes, un reste de croûte de craie, ses éclats."""
    from cassure import casse
    r = _r(graine)
    o = []
    for i, (p, t) in enumerate((((0, .085, 0), (.15, .11, .12)), ((.19, .05, .07), (.085, .06, .07)), ((-.15, .04, .10), (.07, .045, .06)))[:3 if L < 2 else 2]):
        m = casse(t, graine * 10 + i, ("1f1d1e", "57504a"), L, coupes=9, eclats=5, use=.014, creux=.07, lustre=.85, fraiche=.35, pas=None if L else .09)
        m.pop("_p")
        a = r.uniform(0, 6.28)
        d = _u(A(np.cos(a), .35, np.sin(a)))
        k = np.clip((m["v"] / A(*t) @ d - .50 + .22 * nuage(m["v"], 9, graine)) * 7, 0, 1) * (i < 2)
        m["c"] = m["c"] * (1 - k)[:, None] + rgb("ddd3bf") * (.82 + .2 * nuage(m["v"], 22, graine))[:, None] * k[:, None]
        m["g"] = m["g"] * (1 - .8 * k)
        m["v"] = m["v"] + A(*p)
        o.append(m)
    return tout(*o, *eclats(L, graine, 5, .30, .035, ("2a2726", "6d665f"), .85))


def pyrite(L, graine=1):
    r = _r(graine)
    o = eclats(L, graine, 4, .16, .11, ("4a4438", "7b7260"), .3)
    for i in range([16, 9, 4][L]):
        a, q, s = r.uniform(0, 6.28), r.uniform(0, .17), r.uniform(.025, .06)
        o.append(pave((np.cos(a) * q, .06 + .10 * (1 - q / .2) + r.uniform(-.02, .03), np.sin(a) * q), (s, s * r.uniform(.8, 1.2), s), r.uniform(0, 90, 3), L, i, ("9a7a30", "e8cc74"), .004, .95))
    return tout(*o)


def tas_de_feuilles(L, teintes, graine=1, forme=.55, branche_=False, sorte="f_ovale"):
    r = _r(graine)
    f = Forme().ajoute(oeuf((0, -.02, 0), (.42, .17, .38)), "4a2f1a", 0).maille([.05, .09, .15][L], None, lambda p: .04 * nuage(p, 5, graine))
    _teinte(f, "2e1c10", "5a3a20", 8, graine)
    n = [520, 170, 50][L]
    a, q = r.uniform(0, 6.283, n), np.sqrt(r.uniform(0, 1, n)) * 1.12
    p = np.stack([np.cos(a) * q * .46, .17 * np.sqrt(np.clip(1 - q ** 2 * .8, 0, 1)) + r.uniform(-.01, .05, n), np.sin(a) * q * .42], 1)
    nor = np.stack([np.cos(a) * q, np.full(n, .75), np.sin(a) * q], 1)
    b = r.uniform(0, 6.283, n)
    c = melange(teintes, np.clip(r.uniform(0, 1, n) + .3 * nuage(p, 6, graine), 0, 1)) * (.62 + .38 * np.clip(p[:, 1] / .17, 0, 1))[:, None]
    fe = feuilles(p, np.stack([np.cos(b), r.normal(.1, .4, n), np.sin(b)], 1), nor + r.normal(0, .4, (n, 3)), [.13, .21, .36][L] * r.uniform(.7, 1.25, n) * 1.15, c, .9, 0, r, .7, forme * 1.2, sorte=sorte)
    fe["g"][:] = .3
    o = [f, fe]
    if L < 2:
        for i in range(3):
            a = r.uniform(0, 6.28)
            o.append(rondin((np.cos(a) * .5, .03, np.sin(a) * .45), (np.cos(a + 2.6) * .3, .19, np.sin(a + 2.6) * .3), .012, .006, 1, i, SOMBRE, .05))
    return tout(*o)


def branches(L, graine=1):
    """Du bois mort tombé : deux ou trois vraies branches fourchues."""
    r = _r(graine)
    o = []
    for i, (l, e, a) in enumerate(((1.05, .030, .3), (.85, .024, 1.5), (.6, .018, 2.6))):
        d = A(np.cos(a + graine), 0, np.sin(a + graine))
        s = np.cross(UP, d)
        p = -d * l * .5 + s * (i - 1) * .09 + UP * (.03 + i * .028)
        q = p + d * l + UP * r.uniform(0, .06)
        o.append(rondin(p, q, e, e * .45, L, graine * 7 + i, BOIS, .06))
        for k in range([4, 2, 1][L]):
            t = .28 + k * .19
            b = p + (q - p) * t
            c = b + (d + s * (1 if k % 2 else -1) * r.uniform(.6, 1.1) + UP * r.uniform(.05, .45)) * l * r.uniform(.16, .30)
            o.append(rondin(b, c, e * .62, e * .25, min(2, L + (k > 1)), i * 9 + k, BOIS, .06, coupe=False))
    return tout(*o)


def galette(L, teintes, graine=1, R=.40, h=.12, mottes=8, lustre=.15):
    """Un affleurement de terre utile (argile, ocre, sable), avec ses mottes."""
    r = _r(graine)
    m = terre(R, R * .8, L, graine, h, teintes)
    m["g"][:] = lustre
    o = [m]
    for i in range(int(mottes * [1, .6, .3][L])):
        a, q, s = i * 2.4, R * .85 * np.sqrt(i / mottes), r.uniform(.045, .10)
        k = pierre((np.cos(a) * q, h * (1 - (q / R) ** 2) + s * .2, np.sin(a) * q * .8), (s, s * .7, s), L, graine + i, teintes)
        k["g"][:] = lustre
        o.append(k)
    return tout(*o)


def os_epars(L, graine=1):
    r = _r(graine)
    o = [crane((.14, 0, .05), .62, (0, 50 + 60 * graine, 6), L, None, graine)]
    for i in range(4):
        a = i * 1.7 + graine
        p = A(np.cos(a) * .24 - .06, .025, np.sin(a) * .22)
        b = a + 1 + r.uniform(-.5, .5)
        o.append(os_(p, p + A(np.cos(b), .05, np.sin(b)) * r.uniform(.16, .28), .018, L, i))
    return tout(*o)


def carcasse(L, l=1.7, h=.55, cornes=None, graine=1, tete=1., viande=.0):
    """Un squelette couché sur le flanc, à demi pris dans l'herbe : échine, côtes, pattes repliées, crâne."""
    r = _r(graine)
    b = OS[1]
    o = []
    n = 11
    ech = [A(-.42 * l + i / (n - 1) * .72 * l, h * (.30 + .10 * np.sin(np.pi * i / (n - 1))), -.10 * l + .03 * l * np.sin(i * .5)) for i in range(n)]
    f = Forme()
    f.ajoute(meche(ech, .030 * l, .022 * l), b, .01, lustre=.35)
    if L < 2:
        for p in ech:
            f.ajoute(bloc(p + A(0, .03, -.02) * l, (.012 * l, .045 * l, .016 * l), .004, (35, 0, 0)), b, .015, lustre=.35)
    m = f.maille(.014 * l * [1, 1.8, 3][L], [1500, 420, 110][L])
    o.append(_teinte(m, *OS, 5, graine, .6))
    for i in range([8, 6, 4][L]):
        p = ech[min(3 + i * 8 // [8, 6, 4][L], n - 1)]
        t = np.linspace(0, 1, [7, 5, 3][L])[:, None]
        casse = r.uniform(.6, 1.) if i % 3 == 1 else 1.
        for s, y in ((1, 1.), (-1, .25)):
            a = t * np.pi * .80 * casse
            c = p + np.hstack([0 * t + .02 * np.sin(a * 2), np.cos(a) * h * .02 + np.sin(a) * h * (.52 if s > 0 else -.0) - (1 - np.cos(a)) * h * .10, (1 - np.cos(a)) * .15 * l])
            if s < 0:
                if L:
                    continue
                c[:, 1] = p[1] * (1 - t[:, 0] * .95)
            o.append(tige(c, .015 * l, .008 * l, b, [5, 4, 3][L], None, .35))
    for x, d in ((-.36, -.12), (-.30, .10), (.24, -.06), (.30, .16)):                       # les pattes
        a = A(x * l, h * .22, .02 * l)
        g = a + A(d * l, -.10 * h, .26 * l)
        o += [os_(a, g, .026 * l, L, 3), os_(g, g + A(-d * 1.1 * l, -.05 * h, .22 * l), .020 * l, L, 4)]
    o.append(crane((.47 * l, 0.02, .02 * l), tete, (0, 62, 14), L, cornes, graine))
    if viande:
        m = Forme()
        m.ajoute(oeuf((-.05 * l, h * .16, .02 * l), (.40 * l, h * .24, .20 * l)), "5a2a20", .05)
        m = m.maille(.04 * l * [1, 1.6, 2.6][L], None, lambda p: .03 * nuage(p, 6, 2))
        o.append(_teinte(m, "3d2418", "7a4a30", 5, 2, .5))
    o.append(terre(.62 * l, .34 * l, L, graine, .02, ("3a2b1c", "6a5236")))
    return tout(*o)


def moules(L, graine=1):
    r = _r(graine)
    o = [pierre((0, .08, 0), (.30, .16, .24), L, graine, ("3c3a38", "6e6a62"))]
    f = Forme().ajoute(oeuf((0, .035, 0), (.030, .055, .018)), "1f2738", 0, lustre=.8).ajoute(oeuf((0, .004, 0), (.014, .02, .012)), "3a3f52", .02, lustre=.8)
    c = f.maille([.007, .012, .02][L], [120, 44, 16][L])
    c["c"] = melange(["161a26", "2c3750", "6d7690"], np.clip(.5 + .5 * np.sin(c["v"][:, 1] * 190), 0, 1))
    for i in range([26, 14, 7][L]):
        a, q = i * 2.4, .26 * np.sqrt((i + .5) / 26)
        o.append(poser(c, (np.cos(a) * q, .19 * np.sqrt(max(0, 1 - (q / .32) ** 2)), np.sin(a) * q * .8), (r.uniform(-45, 45), r.uniform(0, 360), r.uniform(-45, 45)), r.uniform(.9, 1.5)))
    return tout(*o)


def souche_amadou(L, graine=1):
    s = flore.souche(L, graine)["argile"]
    o = [s]
    for i, (a, y) in enumerate(((.4, .30), (1.7, .20), (2.9, .33), (4.6, .24))):
        f = Forme().ajoute(oeuf((0, 0, .06), (.12, .035, .09)), "8d8377", 0, lustre=.2).ajoute(oeuf((0, -.02, .05), (.10, .03, .07)), "e2d2ae", .02)
        m = f.maille([.012, .02, .035][L], [260, 90, 30][L])
        k = np.clip(.5 + .5 * np.sin(np.linalg.norm(m["v"] - A(0, 0, -.02), axis=1) * 170), 0, 1)
        m["c"] *= (.75 + .4 * k)[:, None]
        o.append(poser(m, (np.sin(a) * .25, y, np.cos(a) * .25), (0, np.degrees(a), 0), 1.05 - .1 * i))
    return tout(*o)


def ballot(L):
    f = Forme().ajoute(bloc((0, .20, 0), (.27, .19, .21), .10), "6b4a31", 0)
    m = f.maille([.03, .05, .09][L], [900, 300, 80][L], lambda p: .025 * nuage(p, 6, 3) - .03 * np.exp(-(p[:, 0] / .025) ** 2) - .03 * np.exp(-(p[:, 2] / .025) ** 2))
    m["c"] = pelage(4)(m["v"], 0, 0) * m["ao"][:, None]
    o = [m]
    if L < 2:
        for ax in (0, 2):
            t = np.linspace(0, 2 * np.pi, 22)
            c = lambda s: np.sign(s) * np.abs(s) ** .55
            q = np.zeros((22, 3))
            q[:, 2 - ax], q[:, 1] = c(np.cos(t)) * (.215 if ax == 0 else .275) , .20 + c(np.sin(t)) * .195
            o.append(corde(q, .014, L))
        o.append(pierre((0, .40, 0), (.035, .025, .035), L, 2, ("a98a58", "d2b47c")))
    return tout(*o)


def plume(L):
    p = np.array([(-.14, .012, 0), (-.05, .035, .01), (.05, .038, .01), (.15, .016, -.01)])
    o = [tige(p, .004, .002, "e8dcc4", 4)]
    t = np.linspace(0, 1, 7)
    q = np.stack([np.interp(t, np.linspace(0, 1, 4), p[:, i]) for i in range(3)], 1)
    w = np.array([0, .018, .030, .034, .030, .020, .002])
    for s in (-1, 1):
        a = q + UP * .002
        b = q + A(-.02, .006, 0) + A(0, 0, 1) * (w * s)[:, None]
        v = np.r_[a, b]
        f = np.array([[i, i + 1, i + 7] for i in range(6)] + [[i + 1, i + 8, i + 7] for i in range(6)])
        for g in (f, f[:, ::-1]):
            o.append(nu(v, np.tile(UP, (14, 1)), g, melange(["4a3a30", "8a7460", "d8ccb8"], np.r_[t, t] * .6 + .2), .4))
    return tout(*o)


def fleche(L):
    a, b = A(-.30, .02, 0), A(.30, .055, .03)
    d = _u(b - a)
    o = [tige([a, b], .008, .007, "a67c4e", 5), pierre(b + d * .035, (.045, .008, .020), L, 2, ("3a3634", "7a736b"), (0, 0, 4)), ligature(b - d * .01, d, .009, L, 3, .004)]
    for i in range(3):
        k = tourner(i * 120, 0, 0) @ A(0, 1, 0)
        v = np.array([a + d * .02, a + d * .14, a + d * .12 + k * .028, a - d * .01 + k * .03])
        for f in ([[0, 1, 2], [0, 2, 3]], [[0, 2, 1], [0, 3, 2]]):
            o.append(nu(v, np.tile(_u(np.cross(d, k)), (4, 1)), f, rgb("d8ccb8"), .3))
    return tout(*o)


def bois_de_cerf(L):
    c = crane((0, 0, 0), .9, (0, 0, 0), L, "cerf")
    f = Forme()
    t = [A(-.26, .03, 0), A(-.08, .06, .07), A(.12, .05, .05), A(.30, .12, -.06)]
    f.ajoute(meche(t, .026, .011), "a08760", .01)
    for i, q in ((0, (-.20, .16, .16)), (1, (.0, .20, .16)), (2, (.20, .21, .10))):
        f.ajoute(meche([t[i], q], .018, .006), "a08760", .012)
    m = f.maille([.008, .014, .026][L], [700, 200, 50][L])
    return tout(_teinte(m, "6d5638", "d8c49a", 9, 2))


def gravier(L, graine=1, R=.95, n=60, teintes=("6b5a45", "b59d78"), sable=("8a7048", "c9ab74"), t=.06, noirs=.0):
    r = _r(graine)
    o = [terre(R, R * .62, L, graine, .10, sable)]
    for i in range(int(n * [1, .5, .2][L])):
        a, q = i * 2.4, R * .92 * np.sqrt((i + .5) / n)
        s = t * r.uniform(.5, 1.5) * [1, 1.3, 2][L]
        c = ("26221f", "4a4038") if r.uniform() < noirs else ((("7c7a74", "b8b2a4"), teintes)[i % 2])
        o.append(pierre((np.cos(a) * q, .10 * (1 - (q / R) ** 2.5), np.sin(a) * q * .62), (s * 1.2, s * .7, s), min(2, L + 1), i, c))
    return tout(*o)


# ------------------------------------------------------------------ le feu, le bois, la pierre
def foyer(L, R=.62, n=14, t=.15, buches=0, brule=0):
    o = [cercle_de_pierres(R, n, t, L, 3, suie=1), braises(R * .92, L)]
    for i in range(buches):
        a = i / buches * 2 * np.pi + .3
        o.append(rondin((np.cos(a) * R * .72, .07, np.sin(a) * R * .72), (-np.cos(a) * R * .1, .30 + .05 * (i % 2), -np.sin(a) * R * .1), .055, .045, L, i, ("1f1611", "5b4030"), .03, "4a3626"))
    o.append(terre(R * 1.7, R * 1.5, L, 5, .015, pierres_=8))
    return tout(*o)


def tas_bois(L):
    r = _r(4)
    o = []
    ray = .105
    for k, n in enumerate((6, 5, 4, 3)):
        for i in range(n):
            x = (i - (n - 1) / 2) * ray * 2.06 + r.uniform(-.01, .01)
            y = ray + k * ray * 1.78
            z = r.uniform(-.06, .06)
            o.append(rondin((x, y, -.60 + z), (x + r.uniform(-.02, .02), y, .60 + z), ray * r.uniform(.88, 1.02), None, L, k * 9 + i, BOIS, .0, noeuds=.05))
    for s in (-1, 1):
        for z in (-.45, .45):
            o.append(rondin((s * .74, -.1, z), (s * .68, .80, z), .035, .028, L, int(5 + s + z * 4), SOMBRE, .02))
    if L < 2:
        t = np.linspace(-1.15, np.pi + 1.15, 18)
        o.append(corde(np.stack([np.cos(t) * .62, .06 + np.maximum(np.sin(t), -.05) * .74, 0 * t + .22], 1), .016, L))
    o.append(terre(1.0, .85, L, 2, .015, pierres_=4))
    return tout(*o)


def enclume(L, graine=1, e=1., outils=True):
    """L'aire de taille : un gros bloc plat, un percuteur, des rognons et un tapis d'éclats."""
    r = _r(graine)
    b = pierre((0, .20, 0), (.40, .24, .30), L, 3, ("55585a", "8f9391"), (0, 20, 0))
    b["v"][:, 1] = np.minimum(b["v"][:, 1], .36 + .012 * bruit(b["v"], 9, 1))
    k = b["v"][:, 1] > .345
    b["n"][k] = UP
    b["c"][k] = b["c"][k] * 1.25
    o = [b, terre(.95, .75, L, 6, .02, ("3f3122", "77604a"))]
    if outils:
        o += [pierre((.10, .42, .02), (.085, .065, .065), L, 5, ("6c5a48", "a48f74")), rondin((-.20, .385, .10), (.02, .40, .12), .022, .018, L, 2, BOIS)]
    o += eclats(L, 2, 14, .80, .045, ("2c2928", "7b746c"), .8, .02)
    for i, (x, z) in enumerate(((.62, .2), (-.58, .25), (.35, -.5))):
        o.append(pierre((x, .10, z), (.13, .10, .12), L, i + 4, ("a89c86", "ddd2bc")))
    return poser(tout(*o), e=e)


# ------------------------------------------------------------------ peaux et portiques
def peau_tendue(L, w, h, graine=1, ep=.012, creux=.05, teintes=("5a3b26", "a07a52", "caa77c")):
    """Une peau de bête, pattes et cou compris, dans le plan x-y, centrée."""
    n = [26, 14, 7][L]
    def bord(a):
        c, s = np.cos(a), np.sin(a)
        q = .80 + .20 * np.abs(np.sin(2 * a)) ** 5 * 2.1 + .10 * (np.abs(np.cos(a - np.pi / 2)) > .985) + .02 * np.sin(a * 11)
        return q
    def f(u, v):
        a = -u * 2 * np.pi
        q = (1 - v) * bord(a)
        x, y = np.cos(a) * q * w / 2, np.sin(a) * q * h / 2
        return np.stack([x, y, creux * (1 - (1 - v) ** 2) + .012 * nuage(np.stack([x, y, 0 * x], 1), 5, graine)], 1)
    cou = lambda p, u, v: melange(teintes, np.clip(.25 + .9 * np.abs(p[:, 0]) / (w / 2) + .35 * nuage(p, 4, graine), 0, 1))
    return nappe(f, n * 2, [8, 5, 3][L], cou, ep, True, .2)


def cadre_tanner(L):
    r = _r(2)
    o = []
    P = {"hg": A(-.72, 1.92, -.10), "hd": A(.72, 1.92, -.10), "bg": A(-.78, .28, .12), "bd": A(.78, .28, .12)}
    o += [rondin((-.86, -.12, .16), (-.68, 2.15, -.13), .055, .045, L, 1, BOIS, .02), rondin((.86, -.12, .16), (.68, 2.15, -.13), .055, .045, L, 2, BOIS, .02),
          rondin((-1.0, 1.92, -.10), (1.0, 1.95, -.10), .05, .042, L, 3, BOIS, .015), rondin((-1.02, .30, .12), (1.02, .27, .12), .05, .042, L, 4, BOIS, .015),
          rondin((-.55, -.1, -.85), (-.66, 1.85, -.14), .04, .035, L, 5, SOMBRE, .02), rondin((.55, -.1, -.85), (.66, 1.85, -.14), .04, .035, L, 6, SOMBRE, .02)]
    for p in P.values():
        o.append(ligature(p, (1, 0, 0), .066, L, 4, .014))
        o.append(ligature(p, (0, 1, 0), .068, L, 3, .014))
    s = poser(peau_tendue(L, 1.12, 1.30, 3, creux=.02), (0, 1.10, .01), (-8, 0, 0))
    o.append(s)
    if L < 2:
        for i in range(14):                                 # les lacets
            a = i / 14 * 2 * np.pi
            q = A(np.cos(a) * .50, 1.10 + np.sin(a) * .58, .01 - np.sin(a) * .08)
            t = max(abs(np.cos(a)) / .74, abs(np.sin(a)) / .80)
            b = A(np.cos(a) / t, 1.10 + np.sin(a) / t, .01 - np.sin(a) / t * .13)
            o.append(corde([q, b], .008, 1))
    o.append(terre(1.15, .85, L, 3, .015))
    return tout(*o)


def chevalet(L, x, h, w=.42, graine=1, e=.045):
    """Deux perches croisées et liées, en travers de z."""
    return [rondin((x + .02, -.12, -w), (x - .02, h + .25, w * .22), e, e * .75, L, graine, BOIS, .02), rondin((x - .02, -.12, w), (x + .03, h + .25, -w * .22), e, e * .75, L, graine + 1, BOIS, .02),
            ligature((x, h, 0), (1, 0, 0), e * 1.5, L, 4, .014), ligature((x, h, 0), (0, 1, .3), e * 1.5, L, 3, .014)]


def poisson_sec(L, p, l=.42, c=("5a5148", "a8957a")):
    f = Forme().ajoute(oeuf((0, 0, 0), (.028, l * .36, .06)), c[1], .01, lustre=.4).ajoute(bloc((0, -l * .42, 0), (.006, .05, .055), .004), c[0], .03).ajoute(oeuf((0, l * .33, 0), (.026, .06, .042)), c[0], .02)
    m = f.maille([.011, .02, .035][L], [240, 80, 24][L])
    m["c"] *= (.8 + .35 * np.sin(m["v"][:, 1] * 150))[:, None]
    return poser(m, p)


def viande(L, p, l=.42, graine=1):
    r = _r(graine)
    f = Forme().ajoute(oeuf((0, -.02, 0), (.055, l * .45, .085), (0, 0, r.uniform(-8, 8))), "7a3a2a", .02, lustre=.35).ajoute(meche([(0, l * .3, 0), (0, l * .52, 0)], .02, .012), "e8d8b8", .02)
    m = f.maille([.014, .024, .04][L], [240, 80, 24][L], lambda q: .012 * nuage(q, 14, graine))
    k = nuage(m["v"], 9, graine)
    z = m["v"][:, 1] > l * .36
    m["c"] = np.where(z[:, None], m["c"], melange(["4a1f18", "8a4030", "c47a5c"], .5 + .7 * k)) * (.6 + .4 * m["ao"])[:, None]
    return poser(m, p)


def sechoir(L):
    o = chevalet(L, -.95, 1.72, .46, 1) + chevalet(L, .95, 1.72, .46, 5)
    o.append(rondin((-1.20, 1.78, 0), (1.20, 1.76, 0), .045, .038, L, 9, BOIS, .012))
    for i, x in enumerate(np.linspace(-.72, .72, 6)):
        y = 1.36 - .05 * (i % 2)
        o.append(poisson_sec(L, (x, y, 0)) if i in (2, 5) else viande(L, (x, y, 0), .44 + .06 * (i % 3), i))
        if L < 2:
            o.append(corde([(x, y + .19, 0), (x, 1.80, .04), (x, 1.80, -.04), (x, y + .19, 0)], .007, 1))
    o.append(terre(1.3, .7, L, 4, .015))
    return tout(*o)


def peau_au_sol(L, plein=0, w=1.9, h=1.7):
    m = poser(peau_tendue(L, w, h, 5, .014, .03, ("7a5a3a", "b8946a", "dcc09a")), (0, .015, 0), (-90, 0, 0))
    o = [m]
    r = _r(3)
    for i in range([0, 9, 22][plein]):
        a, q = i * 2.4, .52 * np.sqrt((i + .3) / 22)
        p = (np.cos(a) * q, .10, np.sin(a) * q)
        if i % 4 == 0:
            o.append(viande(L, A(*p) + UP * .02, .3, i))
            o[-1]["v"] = (o[-1]["v"] - p) @ tourner(0, 40 * i, 82).T + p
        elif i % 4 == 1:
            o.append(poser(ballot(min(2, L + 1)), A(*p) - UP * .07, (0, i * 50, 0), .42))
        else:
            for k in range(5 if L < 2 else 2):
                b = A(np.cos(k * 1.3) * .045, .0 + .03 * (k == 4), np.sin(k * 1.3) * .045)
                o.append(pierre(A(*p) + b - UP * .04, (.035, .033, .035), min(2, L + 1), k + i, (("7a2a22", "b8483a"), ("6b4a2a", "a87c4a"))[i % 2]))
    return tout(*o)


# ------------------------------------------------------------------ les abris
def tente(L, R=1.45, H=2.75, n=11):
    """La tente de peaux : un cône de perches, des peaux cousues, l'ouverture devant."""
    r = _r(5)
    o = []
    for i in range(n):
        a = i / n * 2 * np.pi + .28
        b = A(np.cos(a) * (R + .02), -.08, np.sin(a) * (R + .02))
        h = A(-np.cos(a) * .30, H + .62 + r.uniform(-.12, .15), -np.sin(a) * .30)
        o.append(rondin(b, h, .042, .024, L, i, BOIS, .012))
    o.append(ligature((0, H - .02, 0), (0, 1, 0), .15, L, 6, .018))
    ouv = .42
    def f(u, v):
        a = np.pi / 2 - (u * (2 * np.pi - ouv) + ouv / 2)
        q = 1 - v * .93
        cr = .045 * np.cos(a * n * 1.0 - .28 * n)                          # la peau creuse entre les perches
        rr = (R + .05) * q * (1 + cr * (1 - v))
        y = v * H * .985 + .02 + .03 * np.sin(a * 13) * (1 - v) ** 6
        ev = np.exp(-((np.minimum(u, 1 - u)) / .02) ** 2) * (1 - v) * .10
        return np.stack([np.cos(a) * (rr + ev), y, np.sin(a) * (rr + ev)], 1)
    g = pelage(6, ("5a3d28", "8d6644", "b48d62"), 1.6, (.12, .27, .41, .58, .73, .88))
    def c(p, u, v):
        k = g(p, u, v) * (.80 + .25 * np.clip(v * 3, 0, 1))[:, None]
        for y in (.34, .63):
            k *= (1 - .45 * np.exp(-((v - y - .02 * np.sin(u * 40)) / .008) ** 2))[:, None]
        return k * (1 - .55 * np.clip((v - .86) / .14, 0, 1))[:, None]              # la fumée noircit le haut
    o.append(nappe(f, [66, 30, 14][L], [18, 8, 4][L], c, .02))
    # le rabat relevé, les piquets, les pierres qui tiennent le bas
    o.append(nappe(lambda u, v: np.stack([.30 + u * .52, .05 + v * 1.35, R * (1 - v * .46) + .06 + .10 * np.sin(u * np.pi) - u * .20], 1), [8, 4, 2][L], [8, 4, 2][L], pelage(9, ("6b4a31", "a07850", "c9a57c")), .02, trous=lambda u, v: u > 1 - v * .85))
    for i in range(12):
        a = i / 12 * 2 * np.pi + .13
        if abs((a - np.pi / 2 + np.pi) % (2 * np.pi) - np.pi) < .35:
            continue
        if i % 3 == 0:
            o.append(pierre((np.cos(a) * (R + .16), .07, np.sin(a) * (R + .16)), (.13, .10, .12), L, i))
        else:
            o.append(rondin((np.cos(a) * (R + .20), .16, np.sin(a) * (R + .20)), (np.cos(a) * (R + .06), -.08, np.sin(a) * (R + .06)), .02, .015, min(2, L + 1), i, SOMBRE))
    if L < 2:                                                 # la couture devant, en chevilles d'os
        for i in range(7):
            y = 1.45 + i * .16
            z = (R + .05) * (1 - y / H * .93) + .05
            o.append(tige([(-.07, y, z), (.07, y + .02, z)], .008, .008, OS[1], 4))
    o.append(terre(R * 1.18, R * 1.18, L, 6, .02))
    return tout(*o)


def _porte(a, demi):
    """Écart d'angle au seuil (la porte regarde +z)."""
    return np.abs((a - np.pi / 2 + np.pi) % (2 * np.pi) - np.pi) < demi


def hutte_herbes(L, R=1.95, H=2.65):
    r = _r(7)
    demi, hp = .30, 1.45
    o = []
    def dome(k):
        return R * np.sqrt(np.clip(1 - k ** 2.3, 0, 1)) * (1 - .04 * k), H * k
    def pt(a, k):
        w = a * 2 * np.pi
        k = np.clip(k, 0, .97)
        rr, y = dome(k)
        r2, y2 = dome(np.clip(k + .01, 0, .98))
        e = np.stack([np.cos(w), 0 * w, np.sin(w)], 1)
        t = _u(e * (r2 - rr)[:, None] + UP * (y2 - y)[:, None])
        # un auvent de paille au-dessus de la porte ; rien devant l'ouverture
        dans = _porte(w, demi) & (y < hp)
        p = e * rr[:, None] + UP * y[:, None]
        p[dans] = e[dans] * (R * .60) + UP * -.6
        return p, _u(np.cross(np.cross(e, UP), t)) * -1. if False else _u(e * t[:, 1:2] - UP * np.sum(t * e, 1)[:, None]), -t
    toit = chaume(pt, 10, lambda k: 2 * np.pi * dome(k)[0] + .5, L, 7, long=.52, larg=.06, ep=.035)
    o.append(toit)
    def f(u, v):
        w = -u * 2 * np.pi
        rr, y = dome(np.clip(v, 0, .985))
        return np.stack([np.cos(w) * (rr - .04), y, np.sin(w) * (rr - .04)], 1)
    trou = lambda u, v: _porte(-u * 2 * np.pi, demi) & (H * v < hp)
    o.append(nappe(f, [44, 24, 14][L], [12, 7, 4][L], lambda p, u, v: np.tile(rgb("4a3518"), (len(p), 1)) * (.8 + .3 * bruit(p, 9, 2))[:, None], .05, True, trous=trou))
    for y in (.62, 1.22, 1.78, 2.22):                                     # les cercles de cordes
        k = y / H
        rr = dome(k)[0] + .075
        t = np.linspace(np.pi / 2 + demi + .08, np.pi * 2.5 - demi - .08, [40, 20, 9][L]) if y < hp else np.linspace(0, 2 * np.pi, [40, 20, 9][L])
        o.append(tige(np.stack([np.cos(t) * rr, y + .015 * np.sin(t * 9), np.sin(t) * rr], 1), .022, .022, "7a5a36", [5, 4, 3][L]))
    for s in (-1, 1):                                                     # la porte
        x, z = np.sin(demi) * R * s, np.cos(demi) * R
        o.append(rondin((x * 1.05, -.1, z + .06), (x * .92, hp + .15, z - .05), .055, .045, L, 3 + s, BOIS, .01))
    o.append(rondin((-.78, hp + .05, R * .92), (.78, hp + .07, R * .92), .05, .045, L, 8, BOIS, .01))
    for i in range([9, 5, 0][L]):                                        # le bouquet du faîte
        a = i / 9 * 2 * np.pi
        o.append(tige([(0, H - .06, 0), (np.cos(a) * .06, H + .16, np.sin(a) * .06), (np.cos(a) * .15, H + .33, np.sin(a) * .15)], .028, .010, "c9a24e", 4))
    o.append(ligature((0, H + .07, 0), (0, 1, 0), .08, L, 4, .016))
    for i in range(9):
        a = i / 9 * 2 * np.pi + .5
        if not _porte(np.array([a]), .45)[0]:
            o.append(pierre((np.cos(a) * (R + .18), .07, np.sin(a) * (R + .18)), (.14, .11, .13), L, i))
    o.append(terre(R * 1.22, R * 1.22, L, 8, .02))
    return tout(*o)


def defense(L, pts, r=.075, graine=1):
    """Une défense de mammouth le long des points."""
    p = np.array(pts, float)
    t = np.linspace(0, 1, [12, 7, 4][L])
    from scipy.interpolate import CubicSpline
    q = CubicSpline(np.linspace(0, 1, len(p)), p)(t)
    m = tige(q, r, r * .25, "eadbb8", [8, 6, 4][L], None, .6)
    m["c"] = melange(["a88f62", "efe2c4", "f7efdc"], np.clip(np.repeat(t, [8, 6, 4][L]) * .8 + .25 * bruit(m["v"], 6, graine) + .1, 0, 1))
    return m


def hutte_mammouth(L, R=1.95, H=2.15):
    r = _r(3)
    demi, hp = .34, 1.30
    o = []
    dome = lambda k: (R * np.sqrt(np.clip(1 - k ** 2.2, 0, 1)), H * k)
    def f(u, v):
        w = -u * 2 * np.pi
        rr, y = dome(np.clip(v, 0, .99))
        rr = rr * (1 + .035 * np.sin(w * 8 + v * 5) + .02 * np.sin(w * 17))
        return np.stack([np.cos(w) * rr, y + .02 * np.sin(w * 5), np.sin(w) * rr], 1)
    g = pelage(8, ("3f2a1c", "7a573a", "b08a60"), 1.5, (.08, .2, .33, .47, .6, .71, .86))
    o.append(nappe(f, [56, 28, 14][L], [14, 8, 4][L], lambda p, u, v: g(p, u, v) * (1 - .4 * np.exp(-((v - .5 - .03 * np.sin(u * 30)) / .012) ** 2))[:, None], .04, True, trous=lambda u, v: _porte(-u * 2 * np.pi, demi) & (H * v < hp)))
    # deux défenses font la porte
    for s in (-1, 1):
        x = np.sin(demi) * R * s
        o.append(defense(L, [(x * 1.18, -.05, R * .98), (x * 1.45, .65, R * 1.10), (x * 1.0, 1.35, R * 1.02), (x * .02, 1.66, R * .82)], .085, 2 + s))
    # les grands os dressés contre le mur, les mâchoires au pied
    n = 13
    for i in range(n):
        a = np.pi / 2 + demi + .22 + i / (n - 1) * (2 * np.pi - 2 * demi - .44)
        e = A(np.cos(a), 0, np.sin(a))
        if i % 3 == 1:
            k = .55
            rr = [dome(x)[0] + .07 for x in (0, .3, .6, .82)]
            o.append(defense(L, [e * (rr[j] + .03) + UP * H * x for j, x in enumerate((0, .3, .6, .82))], .065, i))
        else:
            o.append(os_(e * (R + .12) - UP * .05, e * (dome(.42)[0] + .11) + UP * (H * .42 + r.uniform(-.1, .1)), .065, L, i))
        m = Forme().ajoute(meche([(-.20, .10, .10), (-.16, .06, -.02), (0, .05, -.07), (.16, .06, -.02), (.20, .10, .10)], .05, .05), OS[1], .02, lustre=.4).maille([.022, .035, .06][L], [220, 80, 26][L])
        if i % 2 == 0:
            o.append(poser(_teinte(m, *OS, 6, i, .5), e * (R + .20), (0, 90 - np.degrees(a), 0), 1.25))
    for i in range(7):                                                   # des pierres et des omoplates sur le toit
        a, k = i * 2.4, .80 + .02 * i
        rr, y = dome(k)
        p = A(np.cos(a) * rr, y + .05, np.sin(a) * rr)
        o.append(pierre(p, (.14, .07, .12), L, i) if i % 2 else pierre(p, (.22, .035, .15), L, i, OS, (np.sin(a) * 25, 40 * i, -np.cos(a) * 25)))
    o.append(terre(R * 1.25, R * 1.25, L, 9, .02))
    return tout(*o)


def torchis(graine=1, teintes=("7a5a3c", "a5835a", "c4a378")):
    def c(p, u, v):
        k = np.clip(.5 + .55 * nuage(p, 1.8, graine) + .20 * bruit(p, 22, graine), 0, 1)
        f = np.clip(np.abs(bruit(p * (1, 1.4, 1), 4.2, graine + 5)) * 9, 0, 1)               # les gerçures
        return melange(teintes, k) * (.72 + .28 * f)[:, None] * (.72 + .28 * np.clip(p[:, 1] / .5, 0, 1))[:, None]
    return c


def maison_torchis(L, R=2.15, mur=1.72, H=4.25):
    r = _r(2)
    demi, hp = .27, 1.50
    o = []
    trou = lambda u, v: _porte(-u * 2 * np.pi, demi) & (mur * v < hp)
    def f(u, v):
        w = -u * 2 * np.pi
        rr = R * (1 + .012 * np.sin(w * 6)) - .05 * v
        p = np.stack([np.cos(w) * rr, v * mur, np.sin(w) * rr], 1)
        return p + np.stack([np.cos(w), 0 * w, np.sin(w)], 1) * (.025 * nuage(p, 3, 4))[:, None]
    o.append(nappe(f, [70, 36, 18][L], [10, 6, 2][L], torchis(), .16, True, .08, trous=trou))
    for i in range(18):                                                 # les poteaux qui affleurent
        a = i / 18 * 2 * np.pi
        if _porte(np.array([a]), demi + .06)[0]:
            continue
        o.append(rondin((np.cos(a) * (R + .01), -.1, np.sin(a) * (R + .01)), (np.cos(a) * (R - .04), mur + .1, np.sin(a) * (R - .04)), .055, .05, L, i, BOIS, .008))
    o.append(cone_chaume(R + .62, mur - .28, .10, H, L, 2, 13, .12, long=.62, larg=.075, ep=.05))
    for i in range([14, 7, 0][L]):
        a = i / 14 * 2 * np.pi
        o.append(tige([(np.cos(a) * .05, H - .1, np.sin(a) * .05), (np.cos(a) * .10, H + .17, np.sin(a) * .10), (np.cos(a) * .24, H + .36, np.sin(a) * .24)], .035, .012, "c9a24e", 4))
    o.append(ligature((0, H + .08, 0), (0, 1, 0), .12, L, 5, .02))
    for i in range([18, 9, 0][L]):                                      # les perches sous l'avancée du toit
        a = (i + .5) / 18 * 2 * np.pi
        e = A(np.cos(a), 0, np.sin(a))
        o.append(rondin(e * (R - .1) + UP * (mur + .02), e * (R + .52) + UP * (mur - .28), .035, .03, 1, i, BOIS))
    for s in (-1, 1):
        x, z = np.sin(demi) * R * s, np.cos(demi) * R
        o.append(rondin((x * 1.04, -.12, z + .06), (x * 1.04, hp + .12, z + .05), .085, .078, L, 5 + s, BOIS, .006))
        o.append(rondin((x * 1.0, -.1, z - .10), (x * 1.0, hp, z - .10), .06, .055, min(2, L + 1), 7 + s, SOMBRE))
    o.append(rondin((-.86, hp + .10, R * .985 + .05), (.86, hp + .12, R * .985 + .05), .085, .08, L, 9, BOIS, .006))
    o.append(nappe(lambda u, v: np.stack([-.50 + u * .36 + .03 * np.sin(v * 7), .04 + v * (hp - .02), R * .93 + .05 * np.sin(u * 15)], 1), [10, 5, 2][L], [8, 4, 2][L], pelage(4), .02))   # la peau de la porte, repoussée
    n = 24
    for i in range(n):                                                  # le soubassement
        a = i / n * 2 * np.pi
        if not _porte(np.array([a]), demi + .09)[0]:
            s = r.uniform(.13, .22)
            o.append(pierre((np.cos(a) * (R + .13), s * .55, np.sin(a) * (R + .13)), (s, s * .8, s * 1.1), L, i, rot=(0, -np.degrees(a), 0)))
    o.append(pave((0, .02, R + .28), (.95, .07, .42), (0, 3, 0), L, 3, ("77736a", "a8a294"), .03))
    o += [rondin((1.05, .14, R + .30), (1.95, .14, R - .28), .12, .11, L, 3, BOIS), rondin((1.15, .34, R + .16), (1.85, .33, R - .18), .10, .09, L, 4, BOIS)]
    o.append(terre(R * 1.32, R * 1.32, L, 4, .02, pierres_=10))
    return tout(*o)


def couche(L, genre="feuilles"):
    if genre == "peaux":
        o = [poser(peau_tendue(L, 1.75, 1.35, 7, .05, .09, ("4b3121", "8a6242", "c9a57c")), (0, .03, 0), (-90, 0, 0))]
        f = Forme().ajoute(bloc((-.50, .15, 0), (.17, .08, .34), .07), "8a6242", 0).maille([.03, .05, .08][L], [500, 160, 50][L], lambda p: .02 * nuage(p, 8, 2))
        f["c"] = pelage(3, ("6b4a31", "a07850", "d2b48c"))(f["v"], 0, 0) * f["ao"][:, None]
        return tout(*o, f)
    r = _r(3)
    herbe = genre == "herbes"
    w, d, h = (.85, .60, .20) if genre == "feuilles" else (.42, .28, .12)
    fo = Forme().ajoute(oeuf((0, 0, 0), (w * .95, h, d * .95)), "5a4022", 0).maille([.06, .1, .16][L], None, lambda p: .04 * nuage(p, 4, 2))
    _teinte(fo, "3a2814", "7a5a30", 6, 1)
    n = [900, 300, 80][L]
    a, q = r.uniform(0, 6.283, n), np.sqrt(r.uniform(0, 1, n))
    p = np.stack([np.cos(a) * q * w, h * np.sqrt(np.clip(1 - q ** 2 * .9, 0, 1)) + r.uniform(0, .03, n), np.sin(a) * q * d], 1)
    nor = np.stack([np.cos(a) * q * .8, np.ones(n), np.sin(a) * q * .8], 1)
    b = r.uniform(0, 6.283, n)
    te = ("7a5a26", "b08a3e", "d8b868", "8a9040") if herbe else ("5a4a20", "8a7434", "b88a44", "5f7a30", "a3622c")
    fe = feuilles(p, np.stack([np.cos(b), r.normal(0, .15, n), np.sin(b)], 1), nor + r.normal(0, .25, (n, 3)), [.30, .45, .7][L] * r.uniform(.6, 1.2, n) * (1. if genre != "feuilles" else .8), melange(te, r.uniform(0, 1, n)), .85, 0, r, .3, .12 if herbe else .5, sorte=None if herbe else "f_ovale")
    return tout(fo, fe)


def _os_poses(L, l, graine=1):
    return [os_(a, b, r_, L, graine + i) for i, (a, b, r_) in enumerate(l)]


def campement(L, genre=1):
    """Un campement que d'autres ont laissé : abri effondré, foyer froid, restes."""
    o = [poser(foyer(L, .40, 11, .10), (-.35, 0, .85)), terre(2.0, 1.75, L, genre, .02, pierres_=14)]
    if genre == 1:
        P = [((-1.35, -.1, -.35), (-1.05, 1.95, -.95)), ((-.95, -.1, -1.45), (-1.10, 1.95, -.80)), ((.15, -.1, -1.5), (.05, 2.0, -.95)), ((1.5, -.1, -.25), (1.10, 1.75, -.95)), ((1.2, -.1, -1.55), (1.15, 1.8, -.80))]
        o += [rondin(a, b, .045, .035, L, i, BOIS, .02) for i, (a, b) in enumerate(P)]
        o.append(rondin((-1.3, 1.82, -.90), (1.35, 1.68, -.90), .04, .032, L, 9, BOIS, .02))
        f = lambda u, v: np.stack([-1.02 + u * 2.1, 1.80 - .10 * u - (1 - v) * (1.45 - .25 * np.sin(u * 9)) - .16 * np.sin(np.pi * u) * v * 0, -.90 - (1 - v) * .62 + .08 * np.sin(u * 14) * (1 - v)], 1)
        o.append(nappe(f, [30, 14, 7][L], [14, 7, 4][L], pelage(5, ("4a3020", "7d583a", "a88258")), .015, trous=lambda u, v: ((np.abs(u - .72) < .06) & (np.abs(v - .45) < .15)) | (v < .16 + .14 * np.sin(u * 23))))
        o += _os_poses(L, [((-1.3, .03, .5), (-1.0, .05, .75), .025), ((.5, .03, .55), (.9, .05, .45), .028), ((.75, .03, 1.1), (.95, .04, .85), .02), ((-1.0, .03, 1.2), (-.75, .04, 1.32), .02)])
        o.append(crane((.95, 0, .95), .7, (0, -30, 8), L, None, 2))
    elif genre == 2:
        for i in range(9):
            a = np.pi * (1.05 + i / 8 * .9)
            o.append(rondin((np.cos(a) * 1.5, -.1, np.sin(a) * 1.2 - .25), (np.cos(a) * .15, 1.55 + .2 * (i % 3) - .1 * i % .3, -.75), .045, .03, L, i, SOMBRE, .04))
        for s in (-1, 1):
            o.append(rondin((s * 1.2, -.1, .15), (-s * .15, 1.9, -.75), .05, .036, L, 20 + s, BOIS, .03))
        for k in range([26, 12, 5][L]):
            r = _r(k)
            a = np.pi * r.uniform(1.02, 1.98)
            y = r.uniform(.05, .9)
            q = 1 - y / 1.7
            p = A(np.cos(a) * 1.5 * q, y, np.sin(a) * 1.2 * q - .25 - .5 * (1 - q))
            t = A(-np.sin(a), r.uniform(-.3, .3), np.cos(a))
            o.append(rondin(p - t * .55, p + t * .55, .018, .009, min(2, L + 1), k, ("4a3524", "8a6c4a"), .07))
        o.append(feuilles_mortes(260, 1.45, 1.0, L, 3, .02, .15))
        o[-1]["v"][:, 2] -= .5
        o.append(poser(peau_tendue(L, 1.15, .85, 6, .014, .03), (.25, .03, 1.15), (-90, 20, 0)))
        o += _os_poses(L, [((1.0, .03, .9), (1.3, .05, .75), .025), ((1.15, .06, 1.05), (.95, .03, .75), .022), ((1.35, .03, 1.05), (1.15, .05, 1.2), .02)])
        o += [rondin((1.05, .08, .28), (1.6, .08, .15), .07, .065, L, 3, BOIS), rondin((1.08, .08, .44), (1.62, .08, .33), .07, .065, L, 4, BOIS), rondin((1.1, .21, .36), (1.6, .21, .25), .065, .06, L, 5, BOIS)]
    else:
        for s in (-1, 1):
            o += [rondin((s * 1.25, -.1, .25), (s * .78, 2.05, -.62), .05, .036, L, 3 + s, BOIS, .02), rondin((s * .95, -.1, -1.45), (s * .85, 2.05, -.42), .05, .036, L, 7 + s, BOIS, .02), ligature((s * .82, 1.86, -.52), (1, 0, 0), .07, L, 5, .014)]
        o.append(rondin((-1.05, 1.90, -.52), (1.08, 1.86, -.52), .042, .034, L, 9, BOIS, .015))
        f = lambda u, v: np.stack([-.62 + u * 1.45, 1.92 - (1 - v) * (1.7 - .5 * u), -.50 - (1 - v) * (.75 - .2 * u) + .07 * np.sin(u * 17) * (1 - v)], 1)
        o.append(nappe(f, [30, 14, 7][L], [16, 8, 4][L], pelage(11, ("6a5a4c", "94826e", "b8a890")), .012, trous=lambda u, v: v < .20 + .22 * np.abs(np.sin(u * 11)) + .1 * np.sin(u * 31) * (u > .4)))
        o += _os_poses(L, [((.35, .03, .8), (.7, .05, .7), .025), ((.55, .03, 1.15), (.7, .04, .98), .018)])
        t = np.linspace(0, 6 * np.pi, [60, 26, 0][L] or 2)
        if L < 2:
            o.append(corde(np.stack([1.15 + np.cos(t) * (.20 + t * .004), .02 + t * .0025, .95 + np.sin(t) * (.16 + t * .004)], 1), .013, L))
        o += eclats(L, 5, 8, .35, .04, ("2c2928", "7b746c"), .8, .02)
    return tout(*o)


MODELES = {
    "silex_sol": (silex, V(graine=1)), "silex_sol2": (silex, V(graine=2)), "pyrite_sol": (pyrite, {}),
    "branches_sol": (branches, V(graine=1)), "branches_sol2": (branches, V(graine=2)),
    "feuilles_mortes": (tas_de_feuilles, V(teintes=("5a3218", "9a5c28", "c88a3a", "7a6a30"))), "feuilles_mortes2": (tas_de_feuilles, V(teintes=("6b3a1a", "a86a2e", "8a4a20", "cfa04a"), graine=2, sorte="f_chene")),
    "feuilles_chene": (tas_de_feuilles, V(teintes=("5a3218", "9a5a26", "c07a34"), graine=3, sorte="f_chene")), "feuilles_hetre": (tas_de_feuilles, V(teintes=("7a2a18", "b04a22", "d07a34"), graine=4)),
    "feuilles_bouleau": (tas_de_feuilles, V(teintes=("a07a20", "d8b03a", "efd468"), graine=5, sorte="f_dentee")), "feuilles_saule": (tas_de_feuilles, V(teintes=("7a7a28", "b0a83c", "d8c85a"), graine=6, forme=.22, sorte="f_saule")),
    "feuilles_merisier": (tas_de_feuilles, V(teintes=("6a1c18", "a83222", "d05a30"), graine=7)), "feuilles_savane": (tas_de_feuilles, V(teintes=("8a7040", "b89a60", "d8c490"), graine=8, forme=.3)),
    "sable_sol": (galette, V(teintes=("b8965a", "ecd296"), mottes=2, h=.10)), "argile_sol": (galette, V(teintes=("5a5450", "8f8880"), graine=2, lustre=.5)), "ocre_sol": (galette, V(teintes=("6a221a", "b8482e"), graine=3, mottes=10)),
    "litiere_herbes": (couche, V(genre="herbes")), "lit_feuilles": (couche, V(genre="feuilles")), "couche_feuilles": (couche, V(genre="feuilles")), "couche_peaux": (couche, V(genre="peaux")),
    "souche_amadouvier": (souche_amadou, {}), "plume_sol": (plume, {}), "fleche_sol": (fleche, {}), "andouiller_sol": (bois_de_cerf, {}), "ballot": (ballot, {}),
    "moules": (moules, {}), "os_blanchi": (os_epars, V(graine=1)), "os_blanchi2": (os_epars, V(graine=2)),
    "carcasse_aurochs": (carcasse, V(l=2.0, h=.75, cornes="aurochs", tete=1.15)), "carcasse_cerf": (carcasse, V(l=1.45, h=.50, cornes="cerf", graine=2, tete=.8)), "carcasse_cheval": (carcasse, V(l=1.8, h=.62, graine=3, tete=1.1)),
    "graviers_etain": (gravier, V(R=1.05, n=70, noirs=.25)),
    "foyer_pierres": (foyer, V(buches=0)), "foyer_hutte": (foyer, V(R=.36, n=11, t=.09, buches=3)), "feu_tribu": (foyer, V(R=.95, n=15, t=.21, buches=7)),
    "tas_bois": (tas_bois, {}), "etabli_taille": (enclume, V(e=.62)), "aire_taille": (enclume, V(e=.95)),
    "cadre_tanner": (cadre_tanner, {}), "sechoir": (sechoir, {}),
    "peau_provisions": (peau_au_sol, V(plein=0)), "peau_provisions_e1": (peau_au_sol, V(plein=1)), "peau_provisions_e2": (peau_au_sol, V(plein=2)),
    "tente_peaux": (tente, {}), "hutte_herbes": (hutte_herbes, {}), "hutte_mammouth": (hutte_mammouth, {}), "maison_torchis": (maison_torchis, {}),
    "campement_abandonne_1": (campement, V(genre=1)), "campement_abandonne_2": (campement, V(genre=2)), "campement_abandonne_3": (campement, V(genre=3)),
}


def un(a, modeles=None):
    nom, d = a
    f, k = (modeles or MODELES)[nom]
    dit = []
    for L in range(3):
        o = f(L, **k)
        if "v" in o:
            o = {"argile": o}
        for m in o.values():
            m["ao"] = np.clip(m["ao"], 0, 1) * np.clip(.62 + m["v"][:, 1] * 1.6, .62, 1)
        ecrire(f"{d}/{nom}{['', '_moyen', '_loin'][L]}.glb", o)
        dit.append(sum(len(m["f"]) for m in o.values()))
    return nom, dit


from glb import ecrire


def main(modeles, un_):
    from multiprocessing import Pool
    d, noms = sys.argv[1], sys.argv[2:] or list(modeles)
    os.makedirs(d, exist_ok=True)
    with Pool(4) as p:
        for nom, dit in p.imap_unordered(un_, [(n, d) for n in noms]):
            print(nom, *dit, flush=True)


if __name__ == "__main__":
    main(MODELES, un)
