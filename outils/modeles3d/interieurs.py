"""L'intérieur des habitations en 3D : la pièce entière, sans plafond, aux mesures de data/carte/interieurs.json.
python interieurs.py dossier [bâtiments] : piece_<bâtiment>.glb, le milieu du seuil à l'origine, le fond vers -z.
Trois matières : « mur » (s'efface entre l'oeil et le personnage), « sol_dedans », « vitre » (le jour de dehors)."""
import json
from prehistoire import *
from prehistoire import _r
from argile import _v
from nature import _u, _teinte
from flore import tige

ICI = os.path.dirname(os.path.abspath(__file__))
CONF = json.load(open(ICI + "/../../data/carte/interieurs.json"))["batiments"]
DEMI, HP = .66, 1.66          # la porte : demi-largeur, hauteur
HAUT = 3.4                    # les murs se perdent dans l'ombre au-dessus


def ss(a, b, x):
    x = np.clip((x - a) / (b - a), 0, 1)
    return x * x * (3 - 2 * x)


class Piece:
    def __init__(s, nom):
        c = CONF[nom]
        s.a, s.b, s.n = c["largeur"] / 32, c["hauteur"] / 32, c["exposant"]
        if s.n:
            t = np.linspace(0, 2 * np.pi, 4001)
            co, si = np.cos(t), np.sin(t)
            q = np.stack([s.a * np.sign(co) * np.abs(co) ** (2 / s.n), s.b * np.sign(si) * np.abs(si) ** (2 / s.n)], 1)
            l = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
            s.q, s.l, s.tour = q, l / l[-1], l[-1]

    def bord(s, u):
        """Le tour du sol, u de 0 à 1 (0 : à droite, 0,25 : la porte, 0,75 : le fond), centré sur la pièce."""
        u = np.mod(u, 1)
        return np.stack([np.interp(u, s.l, s.q[:, 0]), np.interp(u, s.l, s.q[:, 1])], -1)

    def pt(s, u, y, r=1., dehors=.05):
        u = np.atleast_1d(np.asarray(u, float))
        q = s.bord(u)
        q = q * np.reshape(r, (-1, 1)) * (1 + dehors / min(s.a, s.b))
        return np.stack([q[:, 0], np.broadcast_to(y, len(q)), q[:, 1] - s.b], 1)

    def devant(s, u, marge=0.):
        q = s.bord(np.asarray(u, float))
        return (np.abs(q[..., 0]) < DEMI + marge) & (q[..., 1] > 0)


def sans_dos(m, p, y0=1.15):
    """Le dos des murs, vu de dehors, ne se montre qu'au ras du sol : par-dessus, l'oeil plonge dans la pièce."""
    f = m["f"]
    c = m["v"][f].mean(1)
    n = np.cross(m["v"][f[:, 1]] - m["v"][f[:, 0]], m["v"][f[:, 2]] - m["v"][f[:, 0]])
    dehors = np.sum(n * (c - A(0, 0, -p.b)) * (1, 0, 1), 1) > 0
    y = np.repeat((c[::2, 1] + c[1::2, 1]) / 2, 2)             # deux triangles par carreau : ensemble
    m["f"] = f[~(np.repeat(dehors[::2], 2) & (y > y0))]
    return m


def ombre(m, haut=HAUT, bas=.60):
    """Le haut des murs se perd dans le noir ; le pied reste un peu sombre."""
    y = m["v"][:, 1] / haut
    m["c"] = m["c"] * ((1 - ss(bas, .99, y)) * (.70 + .30 * ss(0, .10, y)))[:, None]
    m["ao"] = m["ao"] * (1 - .85 * ss(bas, .97, y))
    return m


def perche(P, r0, r1, graine, teintes=BOIS, cotes=8):
    m = tige(P, r0, r1, teintes[1], cotes, None, .15)
    _teinte(m, *teintes, 7, graine, .5)
    return m


def mur_rond(p, prof, couleur, nu_=110, nv=34, ep=.05, haut=HAUT, bosse=None, y0=-.02):
    def f(u, v):
        y = y0 + v * (haut - y0)
        o = p.pt(u, y, prof(y / haut))
        if bosse is not None:
            o[:, [0, 2]] += (o[:, [0, 2]] - [0, -p.b]) * bosse(o, u, v)[:, None]
        return o
    return sans_dos(nappe(f, nu_, nv, couleur, ep, True, .1, trous=lambda u, v: p.devant(u) & (y0 + v * (haut - y0) < HP)), p)


def entree(p, graine=3, teintes=BOIS, linteau=True, os_blanc=False):
    """Les deux montants, le linteau et la dalle du seuil."""
    zz = -p.b * (1 - (1 - (DEMI / p.a) ** p.n) ** (1 / p.n)) if p.n else 0.
    o = []
    for s in (-1, 1):
        o.append(rondin((s * (DEMI + .06), -.05, zz + .04), (s * (DEMI + .02), HP + .12, zz - .02), .075, .065, 0, graine + s, teintes, .01))
    if linteau:
        o.append(rondin((-DEMI - .25, HP + .05, zz + .0), (DEMI + .25, HP + .07, zz + .0), .07, .062, 0, graine + 5, teintes, .01))
        for s in (-1, 1):
            o.append(ligature((s * (DEMI + .02), HP + .04, zz), (0, 1, 0), .09, 0, 4, .013))
    return o


def sol_rond(p, teintes, graine=1, brins=None, nb=0, taille=.10, cailloux=26):
    def f(u, v):
        q = 1 - v
        o = p.pt(-u + .0, 0, q, .16)
        o[:, 1] = .012 * nuage(o * (1, 0, 1), 1.6, graine) * ss(0, .1, v) - .012
        return o
    def c(o, u, v):
        k = np.clip(.52 + .34 * nuage(o, 1.1, graine) + .26 * nuage(o, 4.5, graine + 2) + .12 * bruit(o, 20, graine), 0, 1)
        bord = ss(0, .20, v)
        return melange(teintes, k) * (.55 + .45 * bord)[:, None]
    s = [nappe(f, 120, 40, c, .02, True, .12)]
    # la terre foulée du seuil déborde un peu dehors
    s.append(poser(terre(DEMI + .25, .55, 0, graine, .012, teintes), (0, -.004, .10)))
    r = _r(graine)
    for i in range(cailloux):
        u = r.uniform(0, 1)
        if p.devant(u, .1):
            continue
        t = r.uniform(.018, .045)
        s.append(pierre(p.pt(u, t * .4, r.uniform(.72, .97))[0], (t, t * .7, t), 1, graine + i))
    if nb:
        u, q = r.uniform(0, 1, nb), np.sqrt(r.uniform(0, 1, nb))
        q = np.where(r.uniform(0, 1, nb) < .55, 1 - (1 - q) * .5, q) * .99       # davantage contre les murs
        o = p.pt(u, .012, q)
        o[:, 1] += r.uniform(0, .02, nb)
        s.append(brins(r, o, nb, taille))
    return tout(*s)


def feuilles_sol(r, o, n, taille):
    a = r.uniform(0, 6.28, n)
    return feuilles(o, np.stack([np.cos(a), r.normal(0, .10, n), np.sin(a)], 1), np.tile(UP, (n, 1)) + r.normal(0, .3, (n, 3)), taille * r.uniform(.7, 1.3, n),
                    melange(("5a3a1e", "8a5c2c", "a8803c", "6d7434"), r.uniform(0, 1, n)), .85, 0, r, .5, .7, sorte="f_chene")


def paille_sol(r, o, n, taille):
    a = r.uniform(0, 6.28, n)
    return feuilles(o, np.stack([np.cos(a), r.normal(0, .05, n), np.sin(a)], 1), np.tile(UP, (n, 1)) + r.normal(0, .3, (n, 3)), taille * 2.6 * r.uniform(.6, 1.3, n),
                    melange(("8a6a34", "b99550", "d9bf80"), r.uniform(0, 1, n)), .9, 0, r, .3, .055)


def pied_de_pierres(p, n, t=.10, graine=1, teintes=("6f6c66", "a39d90"), dehors=.16):
    o = []
    r = _r(graine)
    for i in range(n):
        u = (i + .5) / n
        if not p.devant(np.array(u), .12):
            k = t * r.uniform(.8, 1.25)
            o.append(pierre(p.pt(u, k * .5, 1, dehors)[0], (k * 1.2, k * .8, k), 0, graine * 7 + i, teintes))
    return o


# ------------------------------------------------------------------ les maisons rondes
def branches_(p):
    """L'abri : des perches appuyées, des branchages encore verts tressés derrière."""
    H = 2.7
    prof = lambda t: 1 - .50 * np.clip(t, 0, 1) ** 1.35
    r = _r(4)
    o = [mur_rond(p, prof, lambda q, u, v: melange(("241a10", "4a3a20", "3d4420"), np.clip(.5 + .7 * nuage(q, 4, 2), 0, 1)), 90, 22, .05, H)]
    n = 2600
    u, y = r.uniform(0, 1, n), r.uniform(.02, H * .97, n)
    ok = ~(p.devant(u, .08) & (y < HP + .1))
    u, y = u[ok], y[ok]
    q = p.pt(u, 0, prof(y / H), .02)
    q[:, 1] = y
    dedans = _u((A(0, 0, -p.b) - q) * (1, 0, 1) + r.normal(0, .15, (len(q), 3)))
    tg = np.cross(dedans, UP) * np.sign(r.uniform(-1, 1, len(q)))[:, None]
    d = _u(tg * .6 + r.normal(0, .5, (len(q), 3)) - UP * .6)
    o.append(feuilles(q + dedans * .03, d, dedans, .17 * r.uniform(.7, 1.3, len(q)), melange(("2c3a18", "4d6426", "71813a", "8a7434", "6b4726"), r.uniform(0, 1, len(q))), r.uniform(.55, 1, len(q)), 0, r, .5, .65, sorte="f_chene"))
    for i in range(17):
        u = (i + .5) / 17
        if p.devant(np.array(u), .10):
            continue
        yy = np.linspace(-.05, H, 7)
        P = p.pt(np.full(7, u + r.uniform(-.006, .006)), yy, prof(np.clip(yy / H, 0, 1)), -.03)
        o.append(perche(P, .045, .026, i))
    for k, y in enumerate((.55, 1.15, 1.80, 2.3)):                # les gaules tressées en travers
        us = np.linspace(.25 + .13, 1.25 - .13, 60) if y < HP else np.linspace(0, 1, 70)
        P = p.pt(us, y, prof(y / H), .0)
        P[:, 1] += .04 * np.sin(us * 40 + k)
        o.append(perche(P, .020, .018, 20 + k, ("5a452e", "a5835a"), 6))
    o += entree(p) + pied_de_pierres(p, 22, .08, 2)
    return ombre(tout(*o), H, .66), sol_rond(p, ("2f2216", "5a432c", "7d6242"), 3, feuilles_sol, 420, .12)


def chaume_(p):
    H = 3.1
    prof = lambda t: np.sqrt(np.clip(1 - (.80 * np.clip(t, 0, 1)) ** 2.3, 0, 1))
    r = _r(5)
    o = [mur_rond(p, prof, lambda q, u, v: melange(("3a2a14", "6b5230", "8a6c3c"), np.clip(.5 + .5 * nuage(q, 3, 2) + .25 * np.sin(u * p.tour * 40 + 3 * nuage(q, 2, 1)), 0, 1)), 200, 26, .05, H)]
    n = 5200                                                          # la paille, brin à brin, vue de dedans
    u, y = r.uniform(0, 1, n), r.uniform(.05, H * .97, n)
    ok = ~(p.devant(u, .05) & (y < HP + .1))
    u, y = u[ok], y[ok]
    q = p.pt(u, 0, prof(y / H), .02)
    q[:, 1] = y
    dedans = _u((A(0, 0, -p.b) - q) * (1, 0, 1))
    haut = p.pt(u, 0, prof(np.minimum(y / H + .05, 1)), .02)
    haut[:, 1] = y + .05 * H
    d = _u(_u(haut - q) + r.normal(0, .10, (len(q), 3)))
    o.append(feuilles(q + dedans * .02, d, dedans, .40 * r.uniform(.6, 1.3, len(q)), melange(PAILLE, r.uniform(0, .9, len(q))), r.uniform(.6, 1, len(q)), 0, r, .3, .05))
    for i in range(19):
        u = (i + .5) / 19
        if p.devant(np.array(u), .10):
            continue
        yy = np.linspace(-.05, H, 9)
        o.append(perche(p.pt(np.full(9, u), yy, prof(np.clip(yy / H, 0, 1)), -.03), .042, .026, i))
    for k, y in enumerate((.60, 1.20, 1.80, 2.35, 2.75)):
        us = np.linspace(.25 + .09, 1.25 - .09, 70) if y < HP else np.linspace(0, 1, 80)
        o.append(perche(p.pt(us, y, prof(y / H), -.07), .022, .022, 30 + k, ("6b4c2c", "b08a58"), 6))
        for i in range(19):
            u = (i + .5) / 19
            if not (p.devant(np.array(u), .10) and y < HP):
                o.append(ligature(p.pt(u, y, prof(y / H), -.05)[0], (0, 1, 0), .052, 1, 3, .008))
    o += entree(p) + pied_de_pierres(p, 26, .09, 5)
    return ombre(tout(*o), H, .66), sol_rond(p, ("3a2a1a", "6b4f32", "8f7148"), 4, paille_sol, 900)


def _peau_dedans(graine, coutures):
    def c(q, u, v):
        k = .5 + .55 * nuage(q, 1.5, graine) + .10 * bruit(q, 26, graine)
        # chaque peau a sa teinte ; entre deux, une couture claire
        i = np.floor(u * coutures + .12 * np.sin(v * 7))
        k = k + .22 * np.sin(i * 12.9 + np.floor(v * 2.2 + .4 * np.sin(i * 5)) * 7.7)
        f = np.abs(np.mod(u * coutures + .12 * np.sin(v * 7), 1) - .5)
        col = melange(("4a2a18", "7a4a2c", "a56c40", "c48f5c"), np.clip(k, 0, 1))
        return col * (1 - .55 * np.exp(-((f - .5) / .018) ** 2))[:, None]
    return c


def peaux_(p):
    H = 3.3
    prof = lambda t: 1 - .62 * np.clip(t, 0, 1)
    n = 15
    r = _r(7)
    o = [mur_rond(p, prof, _peau_dedans(6, n), 210, 34, .02, H, lambda q, u, v: -.022 * (1 + np.cos(u * n * 2 * np.pi + np.pi)) * (1 - v * .6) * 0 + .018 * np.cos(u * n * 2 * np.pi))]
    for i in range(n):
        u = (i + .5) / n
        if p.devant(np.array(u), .06):
            continue
        a, b = p.pt(u, -.06, 1, -.05)[0], p.pt(u, H, prof(1), -.05)[0]
        o.append(rondin(a, b, .050, .034, 0, i, BOIS, .012))
        for y in (.9, 1.7, 2.4):                                   # les liens qui tiennent la peau à la perche
            o.append(ligature(a + (b - a) * (y / H), b - a, .055, 1, 3, .009))
    for i in range(n):                                              # les coutures en lanière
        u = i / n + .001
        if p.devant(np.array(u), .15):
            continue
        for k in range(26):
            y = .15 + k * .11
            c = p.pt(np.array([u - .0022, u + .0022]), y + np.array([-.02, .02]), prof(y / H), .02)
            o.append(tige(c, .007, .007, "d8bd8c", 4))
    o += entree(p) + pied_de_pierres(p, 30, .10, 8)
    # la peau de la porte, rejetée sur le côté
    zz = -p.b * (1 - (1 - (DEMI / p.a) ** p.n) ** (1 / p.n))
    o.append(nappe(lambda u, v: np.stack([DEMI + .02 - u * .34 + .03 * np.sin(v * 6), HP * (1 - v * .96), zz - .06 - .05 * np.sin(u * 12 + v * 2)], 1), 14, 12, pelage(9, ("5a3826", "8f633f", "c09a6c")), .02))
    return ombre(tout(*o), H, .62), sol_rond(p, ("33241a", "5e4630", "82664a"), 5, paille_sol, 160)


def os_piece(p):
    H = 3.0
    prof = lambda t: np.sqrt(np.clip(1 - (.80 * np.clip(t, 0, 1)) ** 2.2, 0, 1))
    n = 14
    o = [mur_rond(p, prof, _peau_dedans(11, n), 210, 34, .03, H, lambda q, u, v: .014 * np.cos(u * n * 2 * np.pi))]
    for i in range(n * 2):
        u = (i + .5) / (n * 2)
        if p.devant(np.array(u), .12):
            continue
        yy = np.linspace(-.05, H, 9)
        P = p.pt(np.full(9, u), yy, prof(np.clip(yy / H, 0, 1)), -.05)
        if i % 2 == 0:
            m = tige(P, .078, .036, OS[1], 10, None, .55)                 # une défense par arceau
            m["c"] = melange(["8a7450", "d8c8a0", "f3ead2"], np.clip(.55 + .5 * nuage(m["v"], 2.5, i) + .18 * bruit(m["v"], 14, i), 0, 1))
            o.append(m)
        else:
            o.append(perche(P, .040, .026, i))
    for k, y in enumerate((1.05, 1.95, 2.5)):
        us = np.linspace(.25 + .10, 1.25 - .10, 70) if y < HP else np.linspace(0, 1, 80)
        o.append(perche(p.pt(us, y, prof(y / H), .0), .024, .024, 40 + k, ("5a4028", "9a7650"), 6))
    r = _r(9)
    for i in range(30):                                            # le pied : mâchoires et gros os
        u = (i + .5) / 30
        if p.devant(np.array(u), .16):
            continue
        c = p.pt(np.array([u - .012, u + .012]), .09 + .02 * (i % 2), 1, .12)
        o.append(os_(c[0], c[1], .055, 0, i))
    o += pied_de_pierres(p, 22, .09, 3)
    zz = -p.b * (1 - (1 - (DEMI / p.a) ** p.n) ** (1 / p.n))
    for s in (-1, 1):                                              # la porte entre deux défenses
        x = DEMI + .05
        o.append(defense(0, [(s * x, -.05, zz + .05), (s * (x + .16), .70, zz + .10), (s * (x - .06), 1.42, zz + .04), (s * .04, 1.86, zz - .06)], .085, 4 + s))
    return ombre(tout(*o), H, .64), sol_rond(p, ("33241a", "5e4630", "7f6348"), 6, paille_sol, 160)


def torchis_(p):
    M, H = 1.95, 3.6                                              # le mur, puis le dessous du toit de chaume
    r = _r(6)
    def c(q, u, v):
        k = np.clip(.55 + .45 * nuage(q, 1.4, 4) + .16 * bruit(q, 18, 4), 0, 1)
        f = np.clip(np.abs(bruit(q * (1, 1.3, 1), 3.6, 9)) * 10, 0, 1)
        return melange(("7a5a3c", "a5835a", "cbab7e"), k) * (.76 + .24 * f)[:, None]
    un1 = lambda t: np.ones_like(np.asarray(t, float))
    o = [mur_rond(p, un1, c, 200, 20, .14, M, lambda q, u, v: .012 * nuage(q, 2.4, 3) * (v < .98))]
    # le dessous du toit : la paille entre les chevrons
    pr = lambda y: 1.03 - .62 * (y - M) / (H - M)
    def ft(u, v):
        y = M - .04 + v * (H - M + .04)
        return p.pt(u, y, pr(y), .05)
    o.append(sans_dos(nappe(ft, 200, 14, lambda q, u, v: melange(("3f2f18", "6b5230", "8f7040"), np.clip(.5 + .4 * nuage(q, 3, 5) + .3 * np.sin(u * p.tour * 42 + 2 * nuage(q, 2, 1)), 0, 1)), .05, True), p))
    n = 2600
    u, y = r.uniform(0, 1, n), r.uniform(M, H * .97, n)
    q = p.pt(u, 0, pr(y), .03)
    q[:, 1] = y
    h = p.pt(u, 0, pr(y + .1), .03)
    h[:, 1] = y + .1
    bas = _u(np.cross(np.cross(_u(h - q), UP), _u(h - q)) * -1)
    bas *= -np.sign(np.sum(bas * (q - A(0, 0, -p.b)) * (1, 0, 1), 1, keepdims=True))
    o.append(feuilles(q + bas * .02, _u(_u(h - q) + r.normal(0, .08, (n, 3))), bas, .42 * r.uniform(.6, 1.3, n), melange(PAILLE, r.uniform(0, .85, n)), r.uniform(.6, 1, n), 0, r, .3, .05))
    n = 18
    for i in range(n):
        u = (i + .5) / n
        if not p.devant(np.array(u), .10):
            o.append(rondin(p.pt(u, -.06, 1, -.05)[0], p.pt(u, M + .08, 1, -.05)[0], .070, .062, 0, i, BOIS, .008))
        o.append(rondin(p.pt(u, M + .02, pr(M), -.05)[0], p.pt(u, H, pr(H), -.05)[0], .050, .036, 0, i + 30, BOIS, .01))
    us = np.linspace(0, 1, 90)
    o.append(perche(p.pt(us, M + .06, 1, -.07), .060, .060, 77))      # la sablière
    for y in (2.35, 2.85):
        o.append(perche(p.pt(us, y, pr(y), .0), .022, .022, int(y * 9), ("6b4c2c", "a5835a"), 6))
    # la vannerie d'osier au bas du mur, là où l'enduit est tombé
    for j in range(8):
        y = .10 + j * .062
        uu = np.linspace(.60, .90, 150)
        P = p.pt(uu, y, 1, -.005)
        P[:, [0, 2]] += (P[:, [0, 2]] - [0, -p.b]) * (.011 * np.sin(uu * p.tour * 14 + np.pi * j))[:, None]
        o.append(perche(P, .024, .024, 50 + j, ("5a4128", "a07c50"), 5))
    o += entree(p) + pied_de_pierres(p, 40, .11, 5)
    return ombre(tout(*o), H, .60), sol_rond(p, ("3a2a1a", "6b4f32", "92744a"), 7, paille_sol, 1300)


# ------------------------------------------------------------------ les maisons carrées
def cotes(p):
    """Les quatre murs : (origine, sens, vers le dedans, longueur)."""
    a, z = p.a + .04, -2 * p.b - .04
    return [(A(-a, 0, z), A(1, 0, 0), A(0, 0, 1), 2 * a), (A(a, 0, z), A(0, 0, 1), A(-1, 0, 0), -z), (A(-a, 0, 0), A(0, 0, -1), A(1, 0, 0), -z), (A(a, 0, .04), A(-1, 0, 0), A(0, 0, -1), 2 * a)]


def libre(p, k, x, l, y, trous):
    """Vrai où il y a du mur : ni porte (mur 3) ni fenêtre."""
    ok = np.ones(np.broadcast(x, y).shape, bool)
    if k == 3:
        ok &= ~((np.abs(x - l / 2) < DEMI) & (y < HP + .10))
    for kk, cx, cy, w, h in trous:
        if kk == k:
            ok &= ~((np.abs(x - cx) < w / 2) & (np.abs(y - cy) < h / 2))
    return ok


def murs(p, couleur, trous=(), H=HAUT, y0=0., pas=.10, relief=.006, ep=.12):
    o = []
    for k, (q, d, n, l) in enumerate(cotes(p)):
        nu_, nv = int(l / pas), int((H - y0) / pas)
        def f(u, v, q=q, d=d, n=n, l=l):
            P = q + np.outer(u * l, d) + np.outer(y0 + v * (H - y0), UP)
            return P + n * (relief * nuage(P, 2.6, 3))[:, None]
        o.append(sans_dos(nappe(f, nu_, nv, couleur, ep, False, .12, trous=lambda u, v, k=k, l=l: ~libre(p, k, u * l, l, y0 + v * (H - y0), trous)), p))
    return o


def planches_sol(p, teintes, large=.24, graine=1):
    r = _r(graine)
    o, z, i = [], 0.18, 0
    while z > -2 * p.b - .1:
        x = -p.a - .1 - r.uniform(0, 1.6)
        while x < p.a + .1:
            l = r.uniform(1.6, 2.8)
            x0, x1 = max(x, -p.a - .1), min(x + l, p.a + .1)
            if x1 - x0 > .05:
                m = pave(((x0 + x1) / 2, -.035 + r.uniform(-.003, .003), z - large / 2), (x1 - x0 - .010, .07, large - .010), (0, 0, 0), 0, i, teintes, .008, .34)
                m["c"] *= r.uniform(.80, 1.10)
                o.append(m)
            x += l
            i += 1
        z -= large
    return tout(*o)


def dalles_sol(p, teintes, c=.48, graine=1):
    r = _r(graine)
    o = []
    for i in range(int(2 * p.a / c) + 2):
        for j in range(int(2 * p.b / c) + 2):
            m = pave((-p.a - .1 + (i + .5) * c, -.03 + r.uniform(-.004, .004), .16 - (j + .5) * c), (c - .018, .06, c - .018), (0, r.uniform(-.5, .5), 0), 0, i * 31 + j, teintes, .012, .30)
            m["c"] *= r.uniform(.74, 1.12) * (1 + .25 * nuage(m["v"], 1.1, 2))[:, None]
            o.append(m)
    o.append(pave((0, -.09, -p.b), (2 * p.a + .3, .06, 2 * p.b + .4), (0, 0, 0), 2, 1, ("2e241b", "4a3a2b"), 0))
    return tout(*o)


def fenetre(p, k, cx, cy, w, h, teintes=("5a3d28", "9a7450"), croix=(2, 3), losange=False):
    """Le cadre et les petits bois ; la vitre va dans sa propre matière."""
    q, d, n, l = cotes(p)[k]
    c = q + d * cx + UP * cy
    o = []
    e = .075
    for s in (-1, 1):
        o.append(poutre(c + d * s * (w / 2) - UP * (h / 2 + e), c + d * s * (w / 2) + UP * (h / 2 + e), e, .16, 0, 3 + s, d, teintes=teintes))
        o.append(poutre(c - d * (w / 2 + e) + UP * s * (h / 2), c + d * (w / 2 + e) + UP * s * (h / 2), e, .16, 0, 7 + s, UP, teintes=teintes))
    o.append(poutre(c - d * (w / 2 + .14) - UP * (h / 2 + .06) + n * .06, c + d * (w / 2 + .14) - UP * (h / 2 + .06) + n * .06, .05, .22, 0, 9, UP, teintes=teintes))
    for i in range(1, croix[0]):
        x = -w / 2 + w * i / croix[0]
        o.append(poutre(c + d * x - UP * h / 2 - n * .02, c + d * x + UP * h / 2 - n * .02, .028, .035, 0, i, d, teintes=teintes))
    for i in range(1, croix[1]):
        y = -h / 2 + h * i / croix[1]
        o.append(poutre(c - d * w / 2 + UP * y - n * .02, c + d * w / 2 + UP * y - n * .02, .028, .035, 0, i, UP, teintes=teintes))
    v = np.array([c + d * a * w / 2 + UP * b * h / 2 - n * .05 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    return tout(*o), nu(v, np.tile(n, (4, 1)), [[0, 1, 2], [0, 2, 3]], np.array([rgb("b9cfe0"), rgb("b9cfe0"), rgb("e9f0ee"), rgb("e9f0ee")]), .9)


def porte_carree(p, teintes):
    o = []
    for s in (-1, 1):
        o.append(poutre((s * (DEMI + .05), -.02, .02), (s * (DEMI + .05), HP + .16, .02), .13, .22, 0, 2 + s, (1, 0, 0), teintes=teintes))
    o.append(poutre((-DEMI - .20, HP + .14, .02), (DEMI + .20, HP + .14, .02), .15, .24, 0, 5, (0, 1, 0), teintes=teintes))
    return o


def enduit(teintes, graine=3, ech=1.0):
    def c(q, u, v):
        k = np.clip(.60 + .34 * nuage(q, ech, graine) + .10 * bruit(q, 16, graine), 0, 1)
        return melange(teintes, k)
    return c


def par_mur(p, f):
    o = []
    for k, (q, d, n, l) in enumerate(cotes(p)):
        o += f(k, q, d, n, l)
    return o


def briques_(p):
    """L'enduit clair en bas, sous un filet rouge ; la brique nue au-dessus, deux niches dans le mur du fond."""
    r = _r(3)
    base = 1.45
    trous = [(0, 2 * p.a * t, 2.05, .56, .90) for t in (.24, .78)]
    o = murs(p, enduit(("4a2c20", "5d3a2a")), trous, HAUT, 0., .14, 0.)
    def bas(k, q, d, n, l):
        bords = lambda x: base + .16 * nuage(np.stack([x + k * 9, 0 * x, 0 * x], 1), 1.3, 5)
        def f(u, v):
            P = q + np.outer(u * l, d) + np.outer(v * bords(u * l), UP)
            return P + n * (.045 + .006 * nuage(P, 2.6, 3))[:, None]
        def c(P, u, v):
            k_ = enduit(("b08a5c", "cfae7c", "e6cc9e"), 3)(P, u, v)
            t = ss(.022, .010, np.abs(P[:, 1] - 1.02)) * 0 + (np.abs(P[:, 1] - 1.02) < .030)
            return k_ + (rgb("8c2f24") - k_) * (t * .9)[:, None]
        return [nappe(f, int(l / .10), 44, c, .05, False, .15, trous=lambda u, v: ~libre(p, k, u * l, l, v * base, trous))]
    o += par_mur(p, bas)
    def br(k, q, d, n, l):
        s = []
        for j in range(int((HAUT - 1.2) / .105)):
            y = 1.25 + j * .105
            for i in range(int(l / .30) + 1):
                x = (i + .5 * (j % 2)) * .30 + .02
                if x > l - .05 or not libre(p, k, np.array(x), l, np.array(y), trous):
                    continue
                m = pave(q + d * x + UP * y + n * (.012 + r.uniform(0, .012)), (.285, .092, .05), (0, np.degrees(np.arctan2(-d[2], d[0])), 0), 2, i * 7 + j, ("6b3323", "a8583a"), 0, .15)
                m["c"] *= r.uniform(.70, 1.20)
                s.append(m)
        return s
    o += par_mur(p, br)
    for _, cx, cy, w, h in trous:                                    # les niches et leur appui
        q, d, n, l = cotes(p)[0]
        c = q + d * cx + UP * cy
        o.append(pave(c - n * .22, (w + .1, h + .1, .04), (0, 0, 0), 0, 3, ("3a2218", "5a3624"), 0))
        for s in (-1, 1):
            o.append(pave(c - n * .10 + d * s * (w / 2 + .02), (.05, h + .06, .26), (0, 0, 0), 0, 4, ("5a3022", "8f4c34"), 0))
        o.append(pave(c - UP * (h / 2 + .03) + n * .02, (w + .26, .08, .40), (0, 0, 0), 0, 5, ("8f7a5a", "cdb58c"), .015))
        o.append(pave(c + UP * (h / 2 + .03) + n * .02, (w + .26, .10, .14), (0, 0, 0), 0, 6, ("5a3022", "9a5238"), .01))
        o.append(poser(tour_([(.05, 0), (.10, .10), (.13, .22), (.08, .34), (.09, .38)], 0, terre_cuite(int(cx * 7)), lustre=.35), c - UP * (h / 2 - .01) - n * .05))
    o += porte_carree(p, ("4a3122", "8a6440"))
    return ombre(tout(*o), HAUT, .70), dalles_sol(p, ("6e3b28", "a8603e", "bf7c54")), None


def boiseries(p, k, trous, y0, y1, large, teintes, graine=1):
    q, d, n, l = cotes(p)[k]
    s = []
    for i in range(int(l / large)):
        x = (i + .5) * l / int(l / large)
        if k == 3 and abs(x - l / 2) < DEMI + large / 2:
            continue
        s.append(poutre(q + d * x + UP * y0 + n * .02, q + d * x + UP * y1 + n * .02, l / int(l / large) - .012, .035, 0, i + k * 40, d, teintes=teintes))
    return s


def colombages_(p):
    W = 2 * p.a
    trous = [(0, W * t, 2.25, .72, .95) for t in (.19, .81)]
    B = ("3a271b", "7d5a3c")
    o = murs(p, enduit(("b8935f", "d8b983", "ecd7ab"), 3, .8), trous, HAUT, 0., .11, .014)
    r = _r(4)
    def bois(k, q, d, n, l):
        s = []
        P = lambda x, y: q + d * x + UP * y + n * .035
        for y, e in ((.10, .20), (1.35, .17), (3.05, .20)):
            if k == 3 and y < HP:
                for a, b in ((0, l / 2 - DEMI), (l / 2 + DEMI, l)):
                    s.append(poutre(P(a, y), P(b, y), e, .13, 0, int(y * 9) + k, UP, teintes=B))
            else:
                s.append(poutre(P(0, y), P(l, y), e, .13, 0, int(y * 9) + k, UP, teintes=B))
        nb = max(3, round(l / 1.45))
        xs = np.linspace(.09, l - .09, nb + 1)
        for i, x in enumerate(xs):
            if k == 3 and abs(x - l / 2) < DEMI + .15:
                continue
            if all(kk != k or abs(x - cx) > w / 2 + .08 for kk, cx, cy, w, h in trous):
                s += [poutre(P(x, a), P(x, b), .17, .15, 0, i * 3 + k, d, teintes=B, biseau=0.) for a, b in ((0, 1.35), (1.35, 2.4), (2.4, 3.05), (3.05, HAUT))]
        for i in range(nb):                                           # les croix de Saint-André
            a, b = xs[i] + .08, xs[i + 1] - .08
            if (i + k) % 2 == 0 and not (k == 3 and a < l / 2 + DEMI and b > l / 2 - DEMI):
                s.append(poutre(P(a, .20), P(b, 1.27), .12, .09, 0, i, None if False else _u(np.cross(_u(P(b, 1.27) - P(a, .20)), n)), teintes=B))
                s.append(poutre(P(b, .20), P(a, 1.27), .12, .08, 0, i + 9, _u(np.cross(_u(P(a, 1.27) - P(b, .20)), n)), teintes=B))
        return s
    o += par_mur(p, bois)
    vi = []
    for t in trous:
        c, v = fenetre(p, *t, croix=(4, 5), teintes=B)
        o.append(c)
        vi.append(v)
    o += porte_carree(p, B)
    return ombre(tout(*o), HAUT, .78), planches_sol(p, ("4a3322", "8a6644")), tout(*vi)


def ouvrier_(p):
    W = 2 * p.a
    trous = [(0, W * t, 2.0, .85, 1.30) for t in (.20, .80)]
    def papier(q, u, v):
        x = q[:, 0] + q[:, 2]
        k = enduit(("c9a873", "dcc08c", "ecd9ae"), 3, .9)(q, u, v)
        ray = np.abs(np.mod(x / .36, 1) - .5) < .17
        k = np.where(ray[:, None], k * (.80, .78, .70), k)
        fl = (np.abs(np.mod(x / .36 + .5, 1) - .5) < .17) & (np.abs(np.mod(q[:, 1] / .30, 1) - .5) < .15)
        return np.where(fl[:, None], rgb("94463a") * .8 + k * .2, k)
    o = murs(p, papier, trous, HAUT, 0., .06, .004)
    for k in range(4):
        o += boiseries(p, k, trous, .12, 1.12, .20, ("33456b", "5b74a0"))
    def lisse(k, q, d, n, l):
        s = []
        for y, e, t in ((.07, .16, .06), (1.16, .08, .08), (3.0, .14, .10)):
            for a, b in (((0, l / 2 - DEMI), (l / 2 + DEMI, l)) if k == 3 and y < HP else ((0, l),)):
                s.append(poutre(q + d * a + UP * y + n * .03, q + d * b + UP * y + n * .03, e, t, 0, int(y * 9), UP, teintes=("4a3524", "80603f") if y < 3 else ("2f4a38", "557a5c")))
        return s
    o += par_mur(p, lisse)
    vi = []
    for t in trous:
        c, v = fenetre(p, *t, croix=(2, 2), teintes=("b89a66", "e8d5a6"))
        o.append(c)
        vi.append(v)
    # la cheminée de brique au milieu du mur du fond, son manteau, sa grille
    r = _r(5)
    z = -2 * p.b
    for j in range(31):
        y = .055 + j * .108
        for i in range(6):
            x = -.75 + (i + .25 + .5 * (j % 2)) * .27
            if abs(x) < .46 and y < 1.12 and y + .3 * abs(x) < 1.18 or x > .80:
                continue
            m = pave((x, y, z + .13), (.258, .096, .30), (0, 0, 0), 1, i * 5 + j, ("6b3323", "b0603e"), .008, .15)
            m["c"] *= r.uniform(.75, 1.15)
            o.append(m)
    o.append(pave((0, .60, z + .03), (1.1, 1.2, .04), (0, 0, 0), 0, 3, ("0f0c0b", "231b17"), 0))
    o.append(pave((0, 1.30, z + .20), (1.86, .09, .46), (0, 0, 0), 0, 4, ("4a3122", "8a6440"), .015))
    o.append(pave((0, .02, z + .45), (1.7, .06, .50), (0, 0, 0), 0, 5, ("5a5148", "8f857a"), .02))
    for i in range(7):
        o.append(tige([(-.33 + i * .11, .05, z + .24), (-.33 + i * .11, .30, z + .24)], .010, .010, "1f1c1c", 5, None, .5))
    o.append(tige([(-.36, .28, z + .24), (.36, .28, z + .24)], .012, .012, "1f1c1c", 5, None, .5))
    for i in range(9):
        o.append(pierre((-.25 + i * .06, .09 + .03 * (i % 3), z + .15), (.05, .04, .05), 1, i, ("171311", "3a2f28")))
    o.append(poser(tour_([(.10, 0), (.11, .05), (.12, .22), (.05, .30), (0.01, .32)], 0, lambda q, u, v: np.tile(rgb("6b4a30"), (len(q), 1)), lustre=.5), (0, 1.35, z + .22)))
    o.append(disque_droit((0, 1.49, z + .345), .075))
    for s in (-1, 1):
        o.append(tige([(s * .6, 1.35, z + .22), (s * .6, 1.55, z + .22)], .035, .018, "c9a24e", 8, None, .8))
        o.append(tige([(s * .6, 1.55, z + .22), (s * .6, 1.68, z + .22)], .016, .014, "efe6cf", 8, None, .4))
    o += porte_carree(p, ("4a3524", "80603f"))
    return ombre(tout(*o), HAUT, .74), planches_sol(p, ("4a3423", "876345"), .20), tout(*vi)


def disque_droit(c, r):
    t = np.linspace(0, 2 * np.pi, 21)[:-1]
    v = np.r_[[c], np.stack([c[0] + np.cos(t) * r, c[1] + np.sin(t) * r, np.full(20, c[2])], 1)]
    return nu(v, np.tile([0, 0, 1.], (21, 1)), [[0, 1 + i, 1 + (i + 1) % 20] for i in range(20)], rgb("f1e9d2"), .7)


def moderne_(p, jardin=False):
    W = 2 * p.a
    trous = [(0, W * t, 1.95, 1.15, 1.55) for t in (.20, .80)]
    o = murs(p, enduit(("c8a878", "dcc296", "efdcb6"), 3, .6), trous, HAUT, 0., .12, .003)
    B = ("5d3826", "95604a")
    def bas(k, q, d, n, l):
        s = []
        nb = round(l / .85)
        for i in range(nb):
            x = (i + .5) * l / nb
            if k == 3 and abs(x - l / 2) < DEMI + .40:
                continue
            w = l / nb
            s.append(poutre(q + d * (x - w / 2) + UP * .50 + n * .015, q + d * (x + w / 2) + UP * .50 + n * .015, .90, .03, 0, i, UP, teintes=B))
            s.append(poutre(q + d * (x - w * .38) + UP * .50 + n * .035, q + d * (x + w * .38) + UP * .50 + n * .035, .56, .03, 0, i + 20, UP, teintes=("7a4c38", "b07a5e"), biseau=.014))
        for y, e, t in ((.06, .14, .07), (.97, .07, .08), (3.0, .12, .08)):
            for a, b in (((0, l / 2 - DEMI), (l / 2 + DEMI, l)) if k == 3 and y < HP else ((0, l),)):
                s.append(poutre(q + d * a + UP * y + n * .03, q + d * b + UP * y + n * .03, e, t, 0, int(y * 9), UP, teintes=B))
        return s
    o += par_mur(p, bas)
    vi = []
    for t in trous:
        c, v = fenetre(p, *t, croix=(2, 2), teintes=("8f5c46", "c99a7a"))
        o.append(c)
        vi.append(v)
    if jardin:                                                       # le vert qui court le long des murs et des fenêtres
        r = _r(8)
        P, D, N = [], [], []
        for k, (q, d, n, l) in enumerate(cotes(p)):
            x = np.arange(0, l, .035)
            y = 2.92 - .16 * np.abs(np.sin(x * 1.7 + k)) - r.uniform(0, .22, len(x)) * (np.sin(x * 5) > -.3)
            P.append(q + np.outer(x, d) + np.outer(y, UP) + n * r.uniform(.04, .16, (len(x), 1)))
        for _, cx, cy, w, h in trous:
            q, d, n, l = cotes(p)[0]
            x = r.uniform(-w / 2, w / 2, 90)
            P.append(q + d * cx + np.outer(x, d) + np.outer(cy - h / 2 + r.uniform(.0, .22, 90), UP) + n * r.uniform(.04, .20, (90, 1)))
            o.append(pave(q + d * cx + UP * (cy - h / 2 - .03) + n * .13, (w + .1, .14, .18), (0, 0, 0), 0, 5, ("7a4030", "b0664a"), .012))
        P = np.concatenate(P)
        m = len(P)
        nn = _u((A(0, 1.2, -p.b) - P) + r.normal(0, .5, (m, 3)))
        o.append(feuilles(P, _u(r.normal(0, .7, (m, 3)) - UP * .8), nn, .15 * r.uniform(.7, 1.3, m), melange(("2c4a20", "4c7a2e", "86a84a"), r.uniform(0, 1, m)), .9, 0, r, .5, .7, sorte="f_ovale"))
    o += porte_carree(p, B)
    return ombre(tout(*o), HAUT, .80), planches_sol(p, ("5a3f2a", "9a7450"), .18), tout(*vi)


STYLES = {"branches": branches_, "chaume": chaume_, "peaux": peaux_, "os": os_piece, "torchis": torchis_, "briques": briques_, "colombages": colombages_, "ouvrier": ouvrier_, "moderne": moderne_, "jardin": lambda p: moderne_(p, True)}


def une(a):
    nom, d = a
    r = STYLES[CONF[nom]["style"]](Piece(nom))
    o = {"mur": r[0], "sol_dedans": r[1]}
    if len(r) > 2 and r[2] is not None:
        o["vitre"] = r[2]
    for m in o.values():
        m["ao"] = np.clip(m["ao"], 0, 1)
    ecrire(f"{d}/piece_{nom}.glb", o)
    return nom, sum(len(m["f"]) for m in o.values())


if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool(4) as q:
        for nom, n in q.imap_unordered(une, [(n, sys.argv[1]) for n in (sys.argv[2:] or CONF)]):
            print(nom, n, flush=True)
