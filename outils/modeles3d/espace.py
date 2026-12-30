"""Les engins des missions de la fenêtre de l'espace : satellite, télescope, atterrisseur, robot, bases, arche et sonde.
Ils ne servent qu'à la photo de leur icône et des tableaux, et ne partent donc pas avec le jeu :
  python espace.py ../../assets/modeles ; godot --import ; outils/lisse/rendus.gd -- 0 1 espace_a,espace_b… 640 ; effacer assets/modeles/espace_*,
  ranger assets/lisse/objets/espace_* dans outils/lisse/espace/
puis outils/lisse/espace.py."""
from cites import *
from nature import _u

BL, OR, GR, NO, ARG = "eceeed", "d9a441", "8a949a", "24282e", "c4ccd2"


def bombe(b, p, r, h, mat, c, n=28, g=.4, part=1., m=10):
    """Un dôme."""
    t = np.linspace(0, 1, m)
    b.rond(p, r, 0, h, mat, c, n, g, haut=False, galbe=[(np.sin(x * np.pi / 2 * part), r * np.cos(x * np.pi / 2 * part)) for x in t])


def panneau(b, o, u, w, l, h, n=6):
    """Une aile solaire : dalles bleues sur un cadre clair, des deux côtés."""
    o, u, w = np.asarray(o, float), _u(np.asarray(u, float)), _u(np.asarray(w, float))
    d = np.cross(u, w)
    q = lambda a, c, e=0: o + u * a + w * c + d * e
    b.poly([q(0, -h / 2, .02), q(l, -h / 2, .02), q(l, h / 2, .02), q(0, h / 2, .02)], "solaire", "9fc0e0", .9)
    b.poly([q(0, -h / 2, -.02), q(0, h / 2, -.02), q(l, h / 2, -.02), q(l, -h / 2, -.02)], "metal", GR, .5)
    for i in range(n + 1):
        b.barre(q(l * i / n, -h / 2), q(l * i / n, h / 2), .05, .09, "metal", BL, cote=d, g=.6)
    for s in (-1, 1):
        b.barre(q(0, s * h / 2), q(l, s * h / 2), .06, .09, "metal", BL, cote=d, g=.6)


def feuille_or(b, c, t, graine=3):
    """Un corps emballé dans sa couverture dorée, un peu froissée."""
    r = np.random.default_rng(graine)
    b.bloc(c, t, "metal", OR, g=.9)
    c, t = np.asarray(c, float), np.asarray(t, float)
    for ax in range(3):
        for s in (-1, 1):
            i, j = (ax + 1) % 3, (ax + 2) % 3
            for a in range(4):
                for e in range(4):
                    p, k = c.copy(), np.zeros(3)
                    p[ax] += s * t[ax] / 2
                    p[i] += (a - 1.5) * t[i] / 4
                    p[j] += (e - 1.5) * t[j] / 4
                    k[ax], k[i], k[j] = .02, t[i] / 4.1, t[j] / 4.1
                    b.bloc(p, k, "metal", ["e6b450", "c48a30", "f0c868"][r.integers(3)], tuple(r.uniform(-7, 7, 3)), g=.95)


def plat(b, p, r, d, c=BL):
    """Une grande antenne en coupe."""
    p, d = np.asarray(p, float), _u(np.asarray(d, float))
    g = [(0, .06)] + [((i / 9) ** 2, r * i / 9) for i in range(1, 10)]
    b.rond(p, .06, r, r * .36, "metal", c, 36, .4, galbe=g, axe=d, haut=False)
    b.rond(p + d * .02, .06, r, r * .36, "metal", "dfe4e6", 36, .5, galbe=g, axe=d, haut=False, dedans=True)
    b.rond(p + d * r * .35, r, r * 1.02, .05, "metal", GR, 36, .5, axe=d, haut=False)
    x = _u(np.cross(d, Y))
    y = np.cross(x, d)
    f = p + d * r * .95
    for i in range(3):
        a = i * 2.094 + .5
        b.barre(p + d * r * .36 + (x * np.cos(a) + y * np.sin(a)) * r * .97, f, .035, .035, "metal", GR, g=.5)
    b.boule(f, r * .10, "metal", NO, .5, n=10)


def satellite(b):
    feuille_or(b, (0, 0, 0), (1.3, 1.7, 1.2))
    for s in (-1, 1):
        b.barre((s * .6, 0, 0), (s * 1.25, 0, 0), .10, .10, "metal", ARG, g=.7)
        panneau(b, (s * 1.25, 0, 0), (s, 0, 0), (0, s * .92, -s * .38), 2.9, 1.35, 5)
    b.rond((0, .85, 0), .10, .10, .35, "metal", ARG, 12, .7)
    plat(b, (0, 1.15, 0), .85, (.25, .8, .55))
    b.rond((-.25, -.2, .6), .22, .20, .40, "metal", NO, 18, .5, axe=(0, 0, 1))
    b.rond((-.25, -.2, .97), .17, .17, .04, "vitre", "3f6a94", 18, .9, axe=(0, 0, 1))
    b.rond((.35, .3, .6), .08, .06, .55, "metal", BL, 10, .5, axe=(0, 0, 1))
    b.rond((0, -.85, 0), .12, .30, .38, "metal", "4d5257", 16, .5, haut=False, axe=(0, -1, 0))


def telescope(b):
    d = _u(np.array([.55, .62, .56]))
    P = lambda t: d * t
    b.rond(P(-2.1), .92, .92, 1.5, "metal", "d3dade", 36, .75, bas=True, axe=d)
    b.rond(P(-.6), .92, .70, .22, "metal", ARG, 36, .7, axe=d, haut=False)
    b.rond(P(-.4), .70, .70, 2.6, "metal", "e2e7ea", 36, .8, axe=d, haut=False)
    for t in (-1.95, -1.3, -.72, .2, 1.0, 1.9):
        r = .935 if t < -.6 else .715
        b.rond(P(t), r, r, .07, "metal", OR if t in (-1.3, 1.0) else GR, 36, .8, axe=d, haut=False)
    b.rond(P(2.18), .66, .66, .05, "metal", "0c0f16", 36, .4, axe=d)
    b.rond(P(-.3), .69, .69, 2.5, "metal", "1a1e26", 36, .3, axe=d, haut=False, dedans=True)
    x = _u(np.cross(d, Y))
    y = np.cross(x, d)
    c = P(2.2) - y * .70                                              # le couvercle ouvert
    n = _u(d * .75 - y * .55)
    b.rond(c + _u(-y + d * -.1) * .02 + n * .70, .70, .70, .05, "metal", BL, 36, .5, bas=True, axe=_u(np.cross(x, n)))
    for s in (-1, 1):
        b.barre(P(.1) + x * s * .68, P(.1) + x * s * 1.2, .08, .08, "metal", ARG, g=.7)
        panneau(b, P(.1) + x * s * 1.2, x * s, d * s, 1.5, 2.9, 3)
    plat(b, P(-1.4) + y * 1.05, .40, y + d * .2)


def patte(b, u, v, r=1.55):
    e = np.array([u, 0, v]) / np.hypot(u, v)
    t = np.array([-e[2], 0, e[0]])
    pied = e * r + Y * .06
    for s in (-1, 1):
        b.barre(e * .72 + t * s * .32 + Y * .75, pied + Y * .12, .06, .06, "metal", OR, g=.8)
    b.barre(e * .85 + Y * 1.35, pied + Y * .12, .10, .10, "metal", OR, g=.8)
    b.rond(pied - Y * .06, .30, .22, .09, "metal", OR, 18, .8, bas=True)


def sol(b, r, c1, c2, graine=1, n=26, creux=5):
    """Un rond de sol d'un autre monde, avec ses pierres et ses petits cratères."""
    g = np.random.default_rng(graine)
    b.rond((0, -.16, 0), r * .90, r, .16, "terre", c1, 48, .02, bas=True)
    for _ in range(n):
        a, d = g.uniform(0, 6.3), r * np.sqrt(g.uniform(.5, .92))
        t = g.uniform(.05, .20)
        b.boule((np.sin(a) * d, t * .3, np.cos(a) * d), t, "enduit", c2, .05, n=7)
    for _ in range(creux):
        a, d, t = g.uniform(0, 6.3), r * g.uniform(.6, .85), g.uniform(.14, .28)
        b.rond((np.sin(a) * d, -.005, np.cos(a) * d), t * 1.2, t * .8, .035, "terre", c2, 18, .02, haut=False)


def atterrisseur(b):
    for u, v in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        patte(b, u, v)
    feuille_or(b, (0, 1.05, 0), (1.55, .75, 1.55), 7)
    b.rond((0, .28, 0), .42, .20, .42, "metal", "4d5257", 20, .5, haut=False)
    b.rond((0, .28, 0), .40, .18, .40, "metal", "17191b", 20, .3, haut=False, dedans=True)
    b.rond((0, 1.42, 0), .72, .78, .95, "metal", ARG, 8, .7)                 # la cabine
    b.rond((0, 2.37, 0), .78, .42, .35, "metal", BL, 8, .6)
    b.rond((0, 2.72, 0), .24, .24, .16, "metal", GR, 16, .6)
    for s in (-1, 1):
        b.poly([(s * .10, 1.95, .80), (s * .42, 1.95, .70), (s * .26, 2.28, .74)][::s], "vitre", "2f5674", .9)
    b.bloc((0, 1.63, .78), (.42, .42, .06), "metal", NO, g=.5)
    for s in (-1, 1):
        b.bloc((s * .86, 1.85, .1), (.16, .22, .22), "metal", GR, g=.6)
        for q in (-1, 1):
            b.rond((s * .90, 1.85, .1 + q * .1), .03, .07, .13, "metal", "4d5257", 8, .5, axe=(0, 0, q))
    for i in range(6):                                                  # l'échelle
        b.bloc((0, .25 + i * .19, .92 + (1 - i / 6) * .28), (.36, .03, .04), "metal", ARG, g=.6)
    for s in (-1, 1):
        b.barre((s * .18, .15, 1.24), (s * .18, 1.4, .90), .03, .03, "metal", ARG, g=.6)
    plat(b, (.55, 2.75, -.2), .32, (.5, .5, .7))
    b.rond((-.3, 2.7, -.2), .02, .012, .9, "metal", ARG, 6, .5)


def robot(b):
    for s in (-1, 1):
        for i, z in enumerate((-1.05, 0, 1.05)):
            p = np.array([s * .95, .34, z])
            b.rond(p - (s * .17, 0, 0), .34, .34, .34, "metal", "4b5156", 24, .4, bas=True, axe=(s, 0, 0))
            b.rond(p + (s * .165, 0, 0), .24, .16, .03, "metal", ARG, 18, .7, axe=(s, 0, 0))
            for k in range(14):
                a = k / 14 * 6.2832
                b.bloc(p + (0, np.sin(a) * .34, np.cos(a) * .34), (.34, .035, .05), "metal", "2b2f33", (-np.degrees(a), 0, 0), g=.3)
        b.barre((s * .80, .36, -1.05), (s * .72, .80, -.45), .08, .08, "metal", ARG, g=.6)
        b.barre((s * .80, .36, 0), (s * .72, .80, -.45), .08, .08, "metal", ARG, g=.6)
        b.barre((s * .72, .80, -.45), (s * .72, .82, .5), .08, .08, "metal", ARG, g=.6)
        b.barre((s * .80, .36, 1.05), (s * .72, .82, .5), .08, .08, "metal", ARG, g=.6)
    b.bloc((0, .95, -.05), (1.25, .42, 2.0), "metal", BL, g=.5)
    b.bloc((0, 1.18, -.05), (1.6, .06, 2.2), "metal", ARG, g=.5)
    b.poly([(-.76, 1.215, .55), (.76, 1.215, .55), (.76, 1.215, -1.1), (-.76, 1.215, -1.1)], "solaire", "9fc0e0", .9)
    b.bloc((0, 1.0, -1.35), (.6, .5, .5), "metal", NO, (18, 0, 0), g=.4)
    b.rond((.38, 1.2, .78), .06, .05, .95, "metal", ARG, 12, .7)            # le mât et ses yeux
    b.bloc((.38, 2.25, .80), (.52, .30, .30), "metal", BL, (8, 0, 0), g=.5)
    for s in (-1, 1):
        b.rond((.38 + s * .14, 2.24, .94), .09, .09, .08, "metal", NO, 16, .5, axe=(0, -.14, 1))
        b.rond((.38 + s * .14, 2.23, 1.02), .065, .065, .01, "vitre", "4a8ab8", 16, .95, axe=(0, -.14, 1))
    a, c, d = np.array([-.35, .95, .95]), np.array([-.62, 1.45, 1.35]), np.array([-.45, .72, 1.85])   # le bras
    b.barre(a, c, .10, .10, "metal", ARG, g=.6)
    b.barre(c, d, .08, .08, "metal", ARG, g=.6)
    b.boule(c, .09, "metal", NO, .5, n=10)
    b.rond(d, .13, .10, .24, "metal", NO, 14, .5, bas=True, axe=(0, -.5, 1))
    plat(b, (-.5, 1.3, -.7), .34, (-.4, .8, .4))


def base(b, c1, c2, sorte=""):
    sol(b, 4.6, c1, c2, 4, 34)
    serre = sorte == "serre"
    for i, (x, z, r) in enumerate(((-1.45, .75, 1.55), (1.55, -.75, 1.75), (1.55, 1.95, .95))):
        b.rond((x, 0, z), r * 1.04, r * 1.02, .30, "metal", ARG, 36, .5)
        if serre:
            g = np.random.default_rng(i)
            b.rond((x, .3, z), r * .96, r * .96, .06, "jardin", "5f8a3a", 32, .05)
            for _ in range(int(26 * r)):
                a, d = g.uniform(0, 6.3), r * .8 * np.sqrt(g.uniform(0, 1))
                t = g.uniform(.12, .26) * r ** .5
                h = (.30 + g.uniform(0, .62) * (1 - (d / r) ** 2)) * r
                b.boule((x + np.sin(a) * d, .2 + h * .7, z + np.cos(a) * d), t, "enduit", ["4f8a34", "76ab46", "3a6e2c", "95bf56"][g.integers(4)], .1, n=8)
            m = 7                                                     # une verrière : rien que ses arceaux
            for k in range(m):
                a = k / m * np.pi
                e = np.array([np.sin(a), 0, np.cos(a)])
                T = np.linspace(0, np.pi, 19)
                q = [np.array([x, .3, z]) + e * np.cos(t) * r + Y * np.sin(t) * r * .92 for t in T]
                for u, w in zip(q, q[1:]):
                    b.barre(u, w, .045, .045, "metal", "f2f5f5", g=.6)
            for t in (.42, .85, 1.2):
                b.rond((x, .3 + np.sin(t) * r * .92, z), r * np.cos(t), r * np.cos(t), .04, "metal", "f2f5f5", 36, .6, haut=False)
        else:
            bombe(b, (x, .3, z), r, r * .88, "metal", BL, 40)
            for k in range(8):                                         # les côtes et les hublots allumés
                a = k / 8 * 2 * np.pi + .2
                e = np.array([np.sin(a), 0, np.cos(a)])
                T = np.linspace(0, 1.45, 9)
                q = [np.array([x, .3, z]) + (e * np.cos(t) + Y * np.sin(t) * .88) * (r + .01) for t in T]
                for u, w in zip(q, q[1:]):
                    b.barre(u, w, .05, .05, "metal", ARG, cote=e, g=.5)
                a += np.pi / 8
                e = np.array([np.sin(a), .36, np.cos(a)])
                p = np.array([x, .3, z]) + np.array([np.sin(a) * .93, .33, np.cos(a) * .93]) * r
                b.rond(p, .17, .17, .05, "metal", GR, 16, .6, axe=e)
                b.rond(p + _u(e) * .045, .125, .125, .02, "lumiere", "ffc46a", 16, .5, axe=e)
            b.rond((x, .3 + r * .86, z), .22, .18, .14, "metal", GR, 16, .5)
    for u, w in (((-.2, .42, .2), (.2, .42, -.1)), ((1.55, .42, .75), (1.55, .42, 1.2))):
        u, w = np.asarray(u, float), np.asarray(w, float)
        b.rond(u, .42, .42, np.linalg.norm(w - u), "metal", ARG, 18, .5, axe=w - u, haut=False)
    b.rond((-1.45, .42, 2.15), .48, .48, .5, "metal", ARG, 20, .5, axe=(0, 0, 1))       # le sas
    b.rond((-1.45, .42, 2.66), .34, .34, .02, "metal", "a8432f" if sorte != "mine" else "d8a030", 20, .5, axe=(0, 0, 1))
    if sorte == "mine":
        for i in range(16):                                            # le tas de minerai et le tapis qui le monte
            r = np.random.default_rng(i)
            b.boule((-2.9 + r.uniform(-.5, .5), .1 + r.uniform(0, .5), -1.7 + r.uniform(-.5, .5)), r.uniform(.16, .30), "enduit", ["9a9ca0", "b8bcc2", "74767c"][i % 3], .5, n=7)
        b.treillis(.5, .22, 0, 3.0, 6, GR, .06, x=-1.6, z=-2.2)
        b.roue((-1.6, 3.1, -2.2), .45, axe=(0, 0, 1), c=NO)
        b.barre((-1.7, 2.7, -2.1), (-2.9, .7, -1.7), .34, .06, "metal", NO, cote=(.5, 1, 0), g=.3)
    else:
        for s in (0, 1):
            panneau(b, (-3.5 + s * 1.35, .55, -1.9 - s * .25), (1, 0, -.18), (0, .72, -.69), 1.2, 1.0, 3)
            b.barre((-2.9 + s * 1.35, 0, -2.05 - s * .25), (-2.9 + s * 1.35, .6, -2.05 - s * .25), .07, .07, "metal", GR, g=.5)
        plat(b, (.2, .75, -2.6), .5, (-.4, .7, .6))
        b.rond((.2, 0, -2.6), .06, .06, .8, "metal", GR, 8, .5)


def arche(b, habitee=True):
    """Le long corps, son anneau habité, ses réacteurs. L'avant regarde +x."""
    X = np.array([1., 0, 0])
    R = lambda x, r0, r1, l, m, c, g=.5, n=28, **k: b.rond((x, 0, 0), r0, r1, l, m, c, n, g, axe=X, **k)
    R(-2.6, .50, .50, 5.4, "metal", BL, haut=False)
    b.rond((2.8, 0, 0), .5, 0, 1.3, "metal", BL, 28, .5, axe=X, haut=False, galbe=[(0, .5), (.3, .46), (.6, .34), (.85, .17), (1, .02)])
    for x in (-2.2, -1.2, 1.2, 2.2):
        R(x, .52, .52, .16, "metal", "5a6fb8" if abs(x) > 2 else GR, haut=False)
    for i in range(9 if habitee else 4):                               # une file de hublots
        for a in (.45, 1.2):
            e = np.array([0, np.sin(a), np.cos(a)])
            p = X * (-1.9 + i * .48) + e * .495
            b.rond(p, .065, .065, .025, "lumiere", "ffc46a", 10, .5, axe=e)
    for i in range(3 if not habitee else 4):
        a = i * 2 * np.pi / (3 if not habitee else 4) + .785
        e = np.array([0, np.sin(a), np.cos(a)]) * .44
        b.rond(X * -3.5 + e, .34, .30, 1.1, "metal", "aab2b8", 20, .6, axe=X, bas=True)
        b.rond(X * -4.0 + e, .40, .20, .55, "metal", "4d5257", 20, .5, axe=X, haut=False)
        b.rond(X * -3.98 + e, .36, .18, .1, "lumiere", "8ab4ff", 20, .5, axe=X, bas=True)
        b.rond(X * -5.6 + e, .02, .30, 1.65, "lumiere", "7aa8ff", 16, .5, axe=X, haut=False, galbe=[(0, .01), (.4, .12), (.8, .24), (1, .30)])
    if habitee:
        n, Rr = 40, 2.15
        P = lambda i, r=Rr: np.array([0, np.sin(i / n * 2 * np.pi) * r, np.cos(i / n * 2 * np.pi) * r])
        t = np.arange(17) / 16 * 2 * np.pi                               # le tore
        for i in range(n):
            u, w = P(i), P(i + 1)
            d = _u(w - u)
            b.rond(u - d * .01, .34, .34, np.linalg.norm(w - u) + .02, "metal", BL if i % 5 else "8fa0d8", 18, .5, axe=d, haut=False)
            e = _u(u + w)
            for s in (-1, 1):
                b.bloc((u + w) / 2 + X * s * .33 + e * .02, (.03, .13, .16), "lumiere", "ffc46a", (-np.degrees((i + .5) / n * 2 * np.pi) + 90, 0, 0), g=.5)
        for i in range(4):
            e = np.array([0, np.sin(i * np.pi / 2 + .5), np.cos(i * np.pi / 2 + .5)])
            b.rond(e * .45, .13, .13, Rr - .7, "metal", ARG, 14, .6, axe=e, haut=False)
        R(-.35, .62, .62, .7, "metal", ARG, bas=True)
    else:
        plat(b, (.9, .5, .1), .85, (.35, .9, .35))
        for s in (-1, 1):
            b.barre((-1.0, 0, s * .45), (-1.0, 0, s * .8), .08, .08, "metal", ARG, g=.6)
            panneau(b, (-1.0, 0, s * .8), (0, 0, s), (s, 0, 0), 2.0, 1.3, 4)
        b.barre((1.6, -.45, .1), (1.9, -1.4, .3), .05, .05, "metal", ARG, g=.6)
        b.boule((1.9, -1.45, .3), .13, "metal", OR, .8, n=12)


LUNE_, MARS_ = ("9b9a98", "bdbab4"), ("95614c", "6e4030")
ESPACE = {"satellite": (satellite, {}), "telescope": (telescope, {}), "atterrisseur": (atterrisseur, {}), "robot": (robot, {}),
          "base_lunaire": (base, V(c1=LUNE_[0], c2=LUNE_[1])), "mine_lunaire": (base, V(c1=LUNE_[0], c2=LUNE_[1], sorte="mine")),
          "base_martienne": (base, V(c1=MARS_[0], c2=MARS_[1])), "serre_martienne": (base, V(c1=MARS_[0], c2=MARS_[1], sorte="serre")),
          "arche": (arche, {}), "sonde": (arche, V(habitee=False))}

if __name__ == "__main__":
    import sys
    from glb import ecrire
    for nom in sys.argv[2:] or ESPACE:
        f, k = ESPACE[nom]
        b = Bat(0)
        f(b, **k)
        ecrire(f"{sys.argv[1]}/espace_{nom}.glb", b.rendre(0.))
        print(nom)
