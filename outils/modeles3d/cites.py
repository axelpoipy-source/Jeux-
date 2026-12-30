"""Les bâtiments du Moyen Âge, de l'industrie, de l'ère moderne et du futur. python cites.py dossier [noms]"""
from antiquite import *
from nature import _u

ARD, ARD2 = "4d5669", "5b6475"
BOIS_ = "6e4d38"
ROUGE = "8c4634"                                       # la brique des usines
FER = "3a4046"
ZINC = "6f7a80"


def croix(b, p, h=.6, c="c9a24a"):
    p = np.asarray(p, float)
    b.barre(p, p + Y * h, .05, .05, "metal", c, g=.8)
    b.barre(p + (-h * .28, h * .66, 0), p + (h * .28, h * .66, 0), .05, .05, "metal", c, g=.8)


def contrefort(b, x, z, h, sens=(0, 0, 1), c=CAL2, l=.34, p=.42):
    d = np.asarray(sens, float)
    R = np.stack([np.cross(Y, d), Y, d])
    q = np.array([x, 0, z], float)
    b.bloc(q + Y * h * .5 + d * p * .5, (l, h, p), "taille", c, repere=R, sans=(2,))
    b.bloc(q + Y * h * .22 + d * p * .62, (l * 1.12, h * .44, p * 1.24), "taille", c, repere=R, sans=(2,))
    if b.L < 2:
        b.bloc(q + Y * (h + .02) + d * p * .5, (l * 1.1, .10, p * 1.1), "enduit", CAL, repere=R)


def ogive(x, y, l, h, **k):
    return fen(x, y, l, h, **{**V(arc=min(h * .45, l * .85), ogive=True, verre="vitrail", cadre="b9ae98", claveaux=CAL, large=.09), **k})


def rosace(b, p, r, vers=(0, 0, 1)):
    p, d = np.asarray(p, float), np.asarray(vers, float)
    b.rond(p, r * 1.16, r * 1.12, .10, "enduit", CAL, [26, 16, 10][b.L], axe=d)
    b.rond(p + d * .08, r, r, .03, "vitrail", "ffffff", [26, 16, 10][b.L], axe=d)
    x = np.cross(Y, d)
    if b.L < 2:
        for i in range([12, 6][b.L]):
            a = i / [12, 6][b.L] * 2 * np.pi
            e = x * np.sin(a) + Y * np.cos(a)
            b.barre(p + d * .12 + e * r * .22, p + d * .12 + e * r, .045, .03, "enduit", CAL, cote=d)
        b.rond(p + d * .10, r * .24, r * .2, .05, "enduit", CAL, 12, axe=d)


# ------------------------------------------------------------------ Moyen Âge
def monastere(b, l=7.4, p=6.6):
    c = "c4b89c"
    v = V(cadre="5a4230", arc=.2)
    q = 2.3
    b.dalle(l + .2, p + .2, z=.1, h=.10, mat="taille", c=CAL2)
    # l'église à droite, le logis à gauche, le cloître entre eux
    X = l / 2 - 1.35
    b.boite(2.7, p, 3.2, "taille", c, [por(1.35, 1.1, 2.1, c="7a4a2a", arc=.55, claveaux=CAL)], [ogive(1.35, 1.3, .7, 1.6)], [ogive((i + .5) * p / 5, 1.5, .5, 1.15) for i in range(5)], [ogive((i + .5) * p / 5, 1.5, .5, 1.15) for i in range(5)], x=X, y0=.08, pignon=1.9, axe="z")
    b.toit2(2.7, p, 3.28, 1.9, "tuile", TUI, x=X, axe="z", deb=.3, cote=.15)
    rosace(b, (X, 3.35, .02), .42)
    croix(b, (X, 5.2, .1), .55)
    b.boite(1.7, 1.7, 5.4, "taille", c, [ogive(.85, 4.2, .55, .95, verre="vitre")], [ogive(.85, 4.2, .55, .95, verre="vitre")], [ogive(.85, 4.2, .55, .95, verre="vitre")], [ogive(.85, 4.2, .55, .95, verre="vitre")], x=X, z=-p * .55, y0=.08)
    b.fleche((X, 5.45, -p * .55 - .85), .9, 1.9, "tuile", TUI, n=4)
    croix(b, (X, 7.3, -p * .55 - .85), .6)
    b.boite(l - 2.7, q, 2.7, "taille", c, [por(1.2, .9, 1.95, c="7a4a2a", arc=.3), fen(2.6, 1.1, .6, .9, **v), fen(3.8, 1.1, .6, .9, **v)], [fen(1 + i * 1.3, 1.1, .6, .9, **v) for i in range(3)], [fen(1.1, 1.1, .6, .9, **v)], [], x=-1.35, z=-p + q, y0=.08, pignon=0)
    b.toit2(l - 2.7, q, 2.78, 1.35, "tuile", TUI, x=-1.35, z=-p + q, deb=.3, cote=.15)
    b.boite(q, p - q, 2.7, "taille", c, [fen(.7, 1.1, .6, .9, **v), fen(1.6, 1.1, .6, .9, **v)], [], [fen(1 + i * 1.3, 1.1, .6, .9, **v) for i in range(3)], [], x=-l / 2 + q / 2, z=0, y0=.08, pignon=1.35, axe="z")
    b.toit2(q, p - q + .6, 2.78, 1.35, "tuile", TUI, x=-l / 2 + q / 2, z=0, axe="z", deb=.3, cote=.15)
    x0, x1, z1 = -l / 2 + q, X - 1.35, -p + q                                                     # la galerie du cloître
    for (a, c_, d, e) in (((x0 + .75, 1.95, -.2), (x0 + .75, 1.95, z1), (x0, 2.45, z1), (x0, 2.45, -.2)), ((x0, 1.95, z1 + .75), (x1, 1.95, z1 + .75), (x1, 2.45, z1), (x0, 2.45, z1)), ((x1 - .75, 1.95, z1), (x1 - .75, 1.95, -.2), (x1, 2.45, -.2), (x1, 2.45, z1))):
        b.pan(a, c_, d, e, "tuile", TUI, .05)
    for i in range([5, 5, 3][b.L]):
        t = i / ([5, 5, 3][b.L] - 1)
        for x in (x0 + .72, x1 - .72):
            b.rond((x, .1, -.25 + (z1 + .95) * t), .07, .06, 1.85, "enduit", CAL, 8)
    b.poly([(x0 + .85, .13, -.25), (x1 - .85, .13, -.25), (x1 - .85, .13, z1 + .85), (x0 + .85, .13, z1 + .85)], "jardin", "4f7a38", u=(0, 0, 1))
    m = (x0 + x1) / 2
    b.rond((m, .1, -1.9), .36, .36, .5, "taille", CAL, 12, matiere_haut="eau", c_haut="2f7f8c")
    for x, z in ((m - .75, -1.0), (m + .75, -1.0), (m - .75, -2.8), (m + .75, -2.8)):
        b.arbuste((x, .1, z), .2)
    b.bloc((m, .45, -.05), (x1 - x0 - .9, .7, .2), "taille", c, sans=(2,)) if False else None
    for s in (-1, 1):
        b.bloc((m + s * .62, .55, -.05), (.26, 1.0, .26), "taille", CAL, sans=(2,))
        b.bloc((m + s * (.62 + (x1 - x0) / 4 - .2), .35, -.05), ((x1 - x0) / 2 - .75, .6, .18), "taille", c, sans=(2,))


def tour_ronde(b, p, r, h, c, toit=True, mat="taille", ht=1.5, coul=ARD):
    p = np.asarray(p, float)
    b.rond(p, r * 1.05, r, h, mat, c)
    b.rond(p + Y * (h - .25), r, r * 1.16, .22, "enduit", rgb(c) * .85)
    b.rond(p + Y * (h - .05), r * 1.16, r * 1.16, .42, mat, c, haut=not toit)
    k = [11, 8, 5][b.L]
    if toit:
        b.fleche(p + Y * (h + .36), r * 1.16, ht, "ardoise", coul, bout="c9a24a")
    else:
        for i in range(k):
            a = i / k * 2 * np.pi
            e = np.array([np.sin(a), 0, np.cos(a)])
            b.bloc(p + Y * (h + .52) + e * r * 1.08, (r * .34, .34, .16), mat, c, (0, np.degrees(a), 0), sans=(2,))
    if b.L < 2:
        for y, a in ((h * .42, .1), (h * .72, -.5), (h * .55, 1.5), (h * .6, -1.6)):
            e = np.array([np.sin(a), 0, np.cos(a)])
            b.bloc(p + Y * y + e * (r + .0), (.10, .5, .06), "enduit", "14110f", (0, np.degrees(a), 0))


def chateau_fort(b, l=8.4, p=6.6):
    c = "b0a898"
    b.poly([(-l / 2, .04, 0), (l / 2, .04, 0), (l / 2, .04, -p), (-l / 2, .04, -p)], "terre", "a08c68")
    e, h = .5, 2.9
    for a, q in (((-l / 2, 0), (-.95, 0)), ((.95, 0), (l / 2, 0))):
        b.mur(a, q, h, "taille", c, [fen((q[0] - a[0]) / 2, 1.2, .16, .7, nu=True, verre="enduit", cadre="14110f")])
        b.bloc(((a[0] + q[0]) / 2, h - .05, -e / 2), (q[0] - a[0], .10, e), "taille", CAL2)
        b.mur((q[0], -e), (a[0], -e), h, "taille", c)
        b.creneaux(a, q, h, c)
    for s in (-1, 1):
        a, q = ((l / 2, 0), (l / 2, -p)) if s > 0 else ((-l / 2, -p), (-l / 2, 0))
        b.mur(a, q, h, "taille", c, [fen(p * f, 1.2, .16, .7, nu=True, verre="enduit", cadre="14110f") for f in (.3, .55, .8)])
        b.bloc((s * (l / 2 - e / 2), h - .05, -p / 2), (e, .10, p), "taille", CAL2)
        b.mur((q[0] - s * e, q[1]), (a[0] - s * e, a[1]), h, "taille", c)
        b.creneaux(a, q, h, c)
    b.mur((l / 2, -p), (-l / 2, -p), h, "taille", c)
    b.mur((-l / 2, -p + e), (l / 2, -p + e), h, "taille", c)
    b.bloc((0, h - .05, -p + e / 2), (l, .10, e), "taille", CAL2)
    b.creneaux((l / 2, -p), (-l / 2, -p), h, c)
    for x, z in ((-l / 2, 0), (l / 2, 0), (l / 2, -p), (-l / 2, -p)):
        tour_ronde(b, (x * .97, 0, z), .78, 3.9, c)
    b.boite(1.9, 1.1, 3.6, "taille", c, [por(.95, 1.25, 2.3, porte="ouverte", arc=.6, claveaux=CAL, seuil=False)], [por(.95, 1.25, 2.3, porte="ouverte", seuil=False)], z=.22)
    b.bloc((0, 3.62, -.33), (2.0, .10, 1.2), "taille", CAL2)
    for z in (.22, -.88):
        b.creneaux((-.95, z), (.95, z), 3.66, c)
    if b.L < 2:                                                                                 # la herse, à demi levée
        for i in range(7):
            b.barre((-.54 + i * .18, 1.05, .12), (-.54 + i * .18, 2.3, .12), .035, .035, "metal", FER, g=.5)
        for i in range(4):
            b.barre((-.6, 1.2 + i * .28, .13), (.6, 1.2 + i * .28, .13), .035, .035, "metal", FER, g=.5)
    b.bloc((0, .06, .85), (1.35, .08, 1.3), "planche", "7a5638")
    for s in (-1, 1):
        b.barre((s * .6, .10, 1.4), (s * .6, 2.4, .24), .03, .03, "metal", FER, g=.5)
    q, H = 3.0, 7.2                                                                             # le donjon
    z0 = -p + 1.0 + q
    v = V(arc=.25, cadre="3b3029", claveaux=CAL, large=.08)
    b.boite(q, q, H, "taille", c, [por(q / 2, .9, 1.9, c="5a3a24", arc=.3), fen(.8, 3.0, .45, .85, **v), fen(2.2, 3.0, .45, .85, **v), fen(1.5, 5.0, .5, .9, **v)], [], [fen(1.5, 3.0, .45, .85, **v), fen(1.5, 5.0, .5, .9, **v)], [fen(1.5, 3.0, .45, .85, **v), fen(1.5, 5.0, .5, .9, **v)], z=z0)
    b.bloc((0, H + .02, z0 - q / 2), (q + .36, .30, q + .36), "taille", CAL2)
    r = q / 2 + .16
    for a, w in (((-r, z0 - q / 2 + r), (r, z0 - q / 2 + r)), ((r, z0 - q / 2 + r), (r, z0 - q / 2 - r)), ((r, z0 - q / 2 - r), (-r, z0 - q / 2 - r)), ((-r, z0 - q / 2 - r), (-r, z0 - q / 2 + r))):
        b.creneaux(a, w, H + .17, c, h=.42)
    tour_ronde(b, (r - .35, 0, z0 - q + .35), .55, H + 1.2, c, False)
    b.drapeau((r - .35, H + 1.6, z0 - q + .35), 1.7, "2f4f86", "d9b45c", .9)
    b.boite(1.6, p - 2.6, 1.9, "moellon", CAL2, [], [], [], [por(1.2, .8, 1.7, seuil=False)], x=-l / 2 + e + .8, z=-1.4)
    b.pan((-l / 2 + e + 1.8, 1.8, -1.2), (-l / 2 + e + 1.8, 1.8, -p + 1.0), (-l / 2 + e, 2.7, -p + 1.0), (-l / 2 + e, 2.7, -1.2), "tuile", TUI)


def draperie(b):
    l, p = 3.6, 3.0
    v = V(cadre=BOIS_)
    P = b.mur((-l / 2 - .5, 0), (l / 2 - .5, 0), 2.4, "enduit", "dccfae", [por(2.7, .95, 1.95, c="7a4a2a"), fen(1.1, .95, 1.4, 1.0, **v)])
    X = -.5
    b.boite(l, p, 2.4, "enduit", "dccfae", [por(2.7, .95, 1.95, c="7a4a2a"), fen(1.1, .95, 1.4, 1.0, **v)], [fen(1.8, 1, .7, .8, **v)], [], [fen(1.5, 1, .7, .8, **v)], x=X, pignon=1.9)
    for a, q in (((X - l / 2, 0), (X + l / 2, 0)), ((X + l / 2, 0), (X + l / 2, -p)), ((X - l / 2, -p), (X - l / 2, 0))):
        W = np.hypot(a[0] - q[0], a[1] - q[1])
        o = np.array([a[0], 0, a[1]])
        u = np.array([q[0] - a[0], 0, q[1] - a[1]]) / W
        n = np.cross(u, Y)
        f = lambda x, y, z=0., o=o, u=u, n=n: o + u * x + Y * y + n * z
        b.pans_de_bois(f, W, 0, 2.4, [(0, .04, 1, .04), (0, .97, 1, .97), (.02, 0, .02, 1), (.98, 0, .98, 1), (.5 if W < 3.3 else .56, 0, .5 if W < 3.3 else .56, 1), (.02, .05, .12, .95) if W > 3.3 else (.02, .05, .3, .95)], BOIS_)
        if W < 3.3:
            b.pans_de_bois(f, W, 2.4, 4.3, [(.5, 0, .5, .95), (.2, .36, .8, .36)], BOIS_)
    b.toit2(l, p, 2.4, 1.9, "tuile", TUI, x=X, deb=.35, cote=.25, rive=BOIS_)
    b.cheminee((X + .9, 3.2, -p * .7), 1.7, (.5, .5), "taille", CAL2)
    for i, (c, z) in enumerate((("33679a", .15), ("d0a03c", -.75), ("a8332a", -1.65))):          # les draps qui sèchent
        x0, x1 = 1.45, 2.55
        for x in (x0, x1):
            b.barre((x, 0, z - .1), (x, 1.75, z - .1), .06, .06, c="7a5638")
        b.barre((x0 - .1, 1.70, z - .1), (x1 + .1, 1.70, z - .1), .05, .05, c="7a5638")
        k = [8, 4, 1][b.L]
        for j in range(k):
            f = lambda t: (x0 + .06 + (x1 - x0 - .12) * t, z - .06 + .05 * np.sin(t * 9 + i))
            (a, za), (e, ze) = f(j / k), f((j + 1) / k)
            b.poly([(a, .42, za), (e, .42, ze), (e, 1.72, ze - .03), (a, 1.72, za - .03)], "enduit", c, deux=True)
    b.tonneau((-2.05, 0, .55), .34, .55, "7d5532", "8a2430")                                      # la cuve de teinture, le métier au dehors
    b.barre((-1.5, .75, .45), (-.4, .75, .45), .5, .06, c="8a6844", cote=(0, 1, 0))
    for x in (-1.4, -.5):
        b.barre((x, 0, .45), (x, .75, .45), .07, .4, c="6e4f36", cote=(0, 0, 1))
    b.bloc((-.95, .83, .45), (.9, .10, .42), "toile", "a8332a")


def hotel_de_ville(b, l=5.6, p=5.0):
    c = "cdbf9f"
    b.dalle(l + .3, p + .3, z=.15, h=.16, mat="taille", c=CAL2)
    v = V(arc=.3, cadre="5a4230", claveaux=CAL, large=.09, appui=CAL)
    q = 1.9
    ar = [por(x, 1.0, 2.1, porte="ouverte", arc=.5, claveaux=CAL, seuil=False) for x in (.95,)]
    b.boite(l, p, 4.6, "taille", c, [por(.95, 1.05, 2.1, porte="ouverte", arc=.5, claveaux=CAL, seuil=False), por(l - .95, 1.05, 2.1, porte="ouverte", arc=.5, claveaux=CAL, seuil=False), fen(.6, 2.8, .55, 1.1, **v), fen(1.4, 2.8, .55, 1.1, **v), fen(l - 1.4, 2.8, .55, 1.1, **v), fen(l - .6, 2.8, .55, 1.1, **v)],
            [fen((i + .5) * l / 4, 2.8, .6, 1.1, **v) for i in range(4)], *[[fen((i + .5) * p / 3, y, .6, 1.1, **v) for i in range(3) for y in (.9, 2.8)] for _ in range(2)], y0=.1, pignon=2.4)
    b.bloc((0, 2.62, -p / 2), (l + .14, .14, p + .14), "enduit", CAL)
    b.toit2(l, p, 4.7, 2.4, "ardoise", ARD, deb=.22, cote=.10)
    for x in (-1.9, 1.9):
        b.boite(.8, 1.2, .8, "taille", c, [fen(.4, .1, .45, .6, **V(cadre="5a4230"))], x=x, z=-.45, y0=4.95, pignon=.6, axe="z")
        b.toit2(.8, 1.2, 5.75, .6, "ardoise", ARD, x=x, z=-.45, axe="z", deb=.10, cote=.08)
    b.boite(q, q, 7.0, "taille", c, [por(q / 2, 1.15, 2.2, c="7a4a2a", arc=.6, claveaux=CAL, battants=True), fen(q / 2, 2.9, .8, 1.3, **v), *[ogive(q * f, 5.35, .42, 1.2, verre="vitre") for f in (.3, .7)]], [], [ogive(q * f, 5.35, .42, 1.2, verre="vitre") for f in (.3, .7)], [ogive(q * f, 5.35, .42, 1.2, verre="vitre") for f in (.3, .7)], z=.35, y0=.1)
    b.horloge((0, 4.78, .36), .36)
    for y in (2.62, 5.25, 7.05):
        b.bloc((0, y, .35 - q / 2), (q + .16, .14, q + .16), "enduit", CAL)
    r, m = q / 2 + .05, .35 - q / 2
    for a, w in (((-r, m + r), (r, m + r)), ((r, m + r), (r, m - r)), ((r, m - r), (-r, m - r)), ((-r, m - r), (-r, m + r))):
        b.creneaux(a, w, 7.12, c, l=.26, h=.3, e=.14)
    b.fleche((0, 7.1, m), .74, 2.6, "ardoise", ARD, n=4)
    b.drapeau((0, 9.55, m), 1.1, "a8332a", "d9b45c", .8)


def universite(b, l=7.2, p=5.6):
    c = "c9bc9e"
    b.dalle(l + .2, p + .2, z=.1, h=.12, mat="taille", c="a89f8c")
    v = V(cadre="5a4230", arc=.2, appui=CAL)
    q = 2.3
    z1 = -p + q
    vit = [ogive((i + .5) * (l - .2) / 6, 1.0, .62, 2.0) for i in range(6)]
    b.boite(l, q, 3.5, "taille", c, [por(1.0, .95, 2.1, c="7a4a2a", arc=.45, claveaux=CAL), *[ogive(2.2 + i * 1.15, .9, .65, 2.0) for i in range(4)]], [ogive((i + .5) * l / 6, 1.0, .6, 1.9) for i in range(6)], [], [ogive(q / 2, 1.0, .9, 2.2)], z=z1, y0=.1, pignon=1.7)
    b.toit2(l, q, 3.6, 1.7, "tuile", TUI, z=z1, deb=.25, cote=.12)
    for i in range(5):
        contrefort(b, -l / 2 + 1.6 + i * 1.15, z1, 2.9, (0, 0, 1), CAL2, .26, .3)
    b.boite(q, p - q, 3.3, "taille", c, [por(q / 2, 1.05, 2.1, c="7a4a2a", arc=.5, claveaux=CAL, battants=True)], [], [fen(.8 + i * 1.2, y, .6, .85, **v) for i in range(3) for y in (.7, 2.0)], [por(.9 + i * 1.05, .75, 1.85, porte="ouverte", arc=.38, claveaux=CAL, seuil=False) for i in range(3)], x=-l / 2 + q / 2, y0=.1, pignon=1.6, axe="z")
    b.toit2(q, p - q + .5, 3.4, 1.6, "tuile", TUI, x=-l / 2 + q / 2, axe="z", deb=.25, cote=.12)
    tour_ronde(b, (-l / 2 + q + .25, .1, z1 + .25), .52, 4.6, c, ht=1.7)
    x0 = -l / 2 + q                                                                             # la cour : une chaire, des bancs
    b.bloc((x0 + 3.6, .5, -1.2), (.6, .9, .5), "planche", "7a5232", sans=(2,))
    b.barre((x0 + 3.28, 1.0, -1.0), (x0 + 3.92, 1.0, -1.0), .5, .05, c="8a6038", cote=(0, .85, .5))
    for i in range(3):
        b.bloc((x0 + 1.4 + .75 * i, .42, -1.05), (.30, .06, 1.5), "planche", "8a6038")
        for s in (-.55, .55):
            b.bloc((x0 + 1.4 + .75 * i, .25, -1.05 + s), (.26, .3, .07), "planche", "6e4f36")
    for a, w in ((x0 + .1, x0 + 1.6), (x0 + 2.9, l / 2)):
        b.bloc(((a + w) / 2, .42, -.1), (w - a, .66, .2), "taille", CAL2, sans=(2,))
        b.bloc(((a + w) / 2, .78, -.1), (w - a + .06, .08, .28), "enduit", CAL)
    b.bloc((l / 2 - .1, .42, z1 / 2), (.2, .66, -z1), "taille", CAL2, sans=(2,))


def cathedrale(b, l=5.4, p=8.0):
    """La nef file vers le nord, deux tours en façade, la flèche à la croisée."""
    c = "cabfa6"
    b.bloc((0, .10, -p / 2), (l + .7, .34, p + .8), "taille", CAL2, sans=(2,))
    b.marches(0, .42, 3.4, 2, .12, .26)
    n, y0 = 2.7, .24                                                                            # nef haute, bas-côtés
    H, hb = 5.6, 2.7
    P0 = p - 1.5
    for s in (-1, 1):
        a, w = ((s * n / 2, -1.5), (s * n / 2, -p)) if s > 0 else ((s * n / 2, -p), (s * n / 2, -1.5))
        k = 5
        b.mur(a, w, H, "taille", c, [ogive((i + .5) * P0 / k, 3.45, .72, 1.75) for i in range(k)], y0)
        X = s * l / 2
        a, w = ((X, -1.5), (X, -p + .5)) if s > 0 else ((X, -p + .5), (X, -1.5))
        L2 = P0 - .5
        b.mur(a, w, hb, "taille", c, [ogive((i + .5) * L2 / k, .75, .62, 1.55) for i in range(k)], y0)
        b.mur(*(((X, -p + .5), (s * n / 2, -p + .5)) if s > 0 else ((s * n / 2, -p + .5), (X, -p + .5))), hb, "taille", c, y0=y0)
        q = [(X * 1.05, y0 + hb - .08, -1.5), (X * 1.05, y0 + hb - .08, -p + .4), (s * n / 2, y0 + 3.4, -p + .4), (s * n / 2, y0 + 3.4, -1.5)]
        b.pan(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "ardoise", ARD, .05)
        for i in range(k + 1):                                                                 # contreforts et arcs-boutants
            z = -1.6 - i * L2 / k
            contrefort(b, X, z, 3.5, (s, 0, 0), CAL2, .26, .42)
            b.fleche((X + s * .22, 3.55, z), .15, .62, "enduit", CAL, n=4, deb=.03)
            if b.L < 2:
                t = np.linspace(0, 1, [6, 4][b.L])
                A_ = [np.array([X + s * .1 + (s * n / 2 - X - s * .1) * u, 3.3 + 1.65 * np.sin(u * np.pi / 2), z]) for u in t]
                for g, h in zip(A_[:-1], A_[1:]):
                    b.barre(g, h, .16, .14, "enduit", CAL, cote=(0, 0, 1))
    b.toit2(n, P0, y0 + H, 1.9, "ardoise", ARD, z=-1.5, axe="z", deb=.16, cote=.05)
    b.mur((n / 2, -p), (-n / 2, -p), H, "taille", c, [ogive(n / 2, 1.6, 1.3, 3.4)], y0, 1.9)
    b.fleche((0, y0 + H + 1.5, -p * .62), .42, 4.0, "ardoise", ARD, n=8)
    croix(b, (0, y0 + H + 5.4, -p * .62), .6)
    t = 1.75                                                                                    # la façade
    por_ = V(c="7a4a2a", ogive=True, claveaux=CAL, large=.16, battants=True, seuil=False)
    b.boite(l - 2 * t + .2, 1.6, 6.3, "taille", c, [por((l - 2 * t + .2) / 2, 1.25, 2.5, arc=1.0, **por_)], [], [], [], y0=y0, pignon=1.0, axe="z")
    rosace(b, (0, 4.45, .02), .82)
    for s in (-1, 1):
        x = s * (l / 2 - t / 2)
        ab = lambda: [ogive(t * f, 6.3, .42, 1.5, verre="vitre", cadre="3b3029") for f in (.3, .7)]
        b.boite(t, t, 8.2, "taille", c, [por(t / 2, .95, 2.1, arc=.8, **por_), ogive(t / 2, 3.3, .7, 1.9), *ab()], ab(), [ogive(t / 2, 3.3, .6, 1.7), *ab()], [ogive(t / 2, 3.3, .6, 1.7), *ab()], x=x, z=.10, y0=y0)
        for y in (2.95, 5.75, 8.40):
            b.bloc((x, y0 + y - .1, .10 - t / 2), (t + .14, .14, t + .14), "enduit", CAL)
        for sx in (-1, 1):
            contrefort(b, x + sx * (t / 2 - .14), .10, 6.6, (0, 0, 1), CAL2, .24, .20)
        b.fleche((x, y0 + 8.35, .10 - t / 2), t / 2, 2.2, "ardoise", ARD, n=4)
        croix(b, (x, y0 + 10.5, .10 - t / 2), .5)
        for i in (-1, 1):
            for j in (-1, 1):
                b.fleche((x + i * t * .44, y0 + 8.35, .10 - t / 2 + j * t * .44), .14, .8, "enduit", CAL, n=4, deb=.02)
    b.bloc((0, y0 + 2.95, .06), (l - 2 * t + .3, .16, .3), "enduit", CAL)
    if b.L < 2:                                                                                 # la galerie des rois
        for i in range(7):
            x = -.72 + i * .24
            b.rond((x, y0 + 3.02, .10), .055, .045, .32, "enduit", CAL, 6)
            b.boule((x, y0 + 3.40, .10), .05, "enduit", CAL, n=6)


def halle(b, l=6.4, p=4.4):
    b.dalle(l, p, h=.14, mat="pave", c="a59d8c")
    for x in np.linspace(-l / 2 + .45, l / 2 - .45, 5):
        for z in (-.45, -p / 2, -p + .45):
            if z == -p / 2 and abs(x) > l * .4:
                continue
            b.bloc((x, .27, z), (.36, .30, .36), "taille", CAL2)
            b.barre((x, .4, z), (x, 2.5, z), .22, .22, c=BOIS_)
            if b.L == 0:
                for s in (-1, 1):
                    b.barre((x, 1.85, z), (x + s * .45, 2.42, z), .10, .10, c=BOIS_)
    for z in (-.45, -p + .45):
        b.barre((-l / 2 + .2, 2.5, z), (l / 2 - .2, 2.5, z), .22, .2, c=BOIS_, cote=(0, 1, 0))
    b.croupe(l, p, 2.6, 2.5, "tuile", TUI, deb=.42)
    y = 4.75
    b.bloc((0, y + .3, -p / 2), (.95, .8, .95), "planche", BOIS_)
    for s in (-1, 1):
        for a in ((s * .48, 0), (0, s * .48)):
            b.bloc((a[0], y + .42, -p / 2 + a[1]), (.02 if a[0] else .5, .42, .5 if a[0] else .02), "enduit", "17110d")
    b.fleche((0, y + .68, -p / 2), .55, 1.05, "ardoise", ARD, n=4, bout="c9a24a")
    for i, (x, c1, c2) in enumerate(((-1.9, "7a1f2a", "b8323a"), (-.5, "a07a34", "d9b566"), (.9, "4a6a2a", "8aa552"))):        # les étals dessous
        b.bloc((x, .85, -1.35), (1.15, .06, .7), "planche", "9a7048")
        for s in (-.5, .5):
            b.bloc((x + s, .48, -1.35), (.08, .7, .6), "planche", "6e4f36", sans=(2,))
        b.poly([(x - .55, .30, -.98), (x + .55, .30, -.98), (x + .55, .88, -.99), (x - .55, .88, -.99)], "toile", ["33679a", "a8432c", "4a7a4a"][i])
        L, b.L = b.L, min(b.L + 1, 2)
        corbeille(b, (x - .25, .88, -1.3), .2, .16, i, (c1, c2))
        corbeille(b, (x + .25, .88, -1.35), .18, .14, i + 5, (c2, c1))
        b.L = L
    b.tonneau((2.35, .14, -.6), .27, .66)
    b.tonneau((2.85, .14, -.8), .27, .66)
    ballot(b, (2.5, .14, -1.6), (.6, .34, .42), "ddd2b4", 15)


def hotel_dieu(b, l=7.2, p=5.2):
    c = "d3c8ae"
    b.dalle(l + .2, p + .2, z=.1, h=.12, mat="carreau", c="b0a48c")
    v = V(cadre="5a4230", appui=CAL, linteau=CAL)
    q = 2.4
    z1 = -p + q
    b.boite(l, q, 2.7, "taille", c, [por(3.1, .95, 2.0, c="7a4a2a", arc=.3, claveaux=CAL), *[fen(4.1 + i * .95, 1.0, .6, 1.0, **v) for i in range(3)]], rang(6, .6, 1.0, l, h=1.0, **v), [], [por(q / 2, 1.0, 2.1, c="7a4a2a", arc=.45, claveaux=CAL)], z=z1, y0=.1, pignon=2.3)
    b.toit2(l, q, 2.8, 2.3, "vernis", "8a3a2c", z=z1, deb=.32, cote=.15, faite="c9a03a")
    b.boite(q, p - q, 2.7, "taille", c, [fen(.7, 1.0, .6, 1.0, **v), fen(1.7, 1.0, .6, 1.0, **v)], [], rang(2, .6, 1.0, p - q, h=1.0, **v), [por(1.4, .95, 2.0, c="7a4a2a")], x=-l / 2 + q / 2, y0=.1, pignon=2.3, axe="z")
    b.toit2(q, p - q + .9, 2.8, 2.3, "vernis", "8a3a2c", x=-l / 2 + q / 2, axe="z", deb=.32, cote=.15, faite="c9a03a")
    for x in (-.1, 1.5, 2.9):                                                                   # les lucarnes pointues
        b.boite(.7, 1.1, .7, "planche", BOIS_, [fen(.35, .08, .4, .55, cadre="d8d0c0")], x=x, z=z1 - .15, y0=3.0, pignon=.75, axe="z")
        b.toit2(.7, 1.1, 3.7, .75, "ardoise", ARD, x=x, z=z1 - .15, axe="z", deb=.12, cote=.14)
        b.rond((x, 4.4, z1 + .0), .02, .01, .4, "metal", "c9a24a", 6, .8)
    b.fleche((l / 2 - .9, 4.85, z1 - q / 2), .26, 2.1, "ardoise", ARD, n=8, bout=None)
    croix(b, (l / 2 - .9, 6.85, z1 - q / 2), .45)
    b.pan((-l / 2 + q, 2.05, z1 + .95), (l / 2 - 2.2, 2.05, z1 + .95), (l / 2 - 2.2, 2.7, z1), (-l / 2 + q, 2.7, z1), "tuile", TUI, .05)     # la galerie
    for i in range(4):
        b.barre((-l / 2 + q + .25 + i * .85, .1, z1 + .88), (-l / 2 + q + .25 + i * .85, 2.05, z1 + .88), .13, .13, c=BOIS_)
    x = .25                                                                                     # le puits de la cour, le jardin des simples
    b.rond((x, .1, -1.05), .46, .46, .62, "taille", CAL, haut=False)
    b.rond((x, .1, -1.05), .45, .45, .60, "eau", "1f4a58", g=.9)
    for s in (-1, 1):
        b.barre((x + s * .46, .1, -1.05), (x + s * .14, 2.0, -1.05), .04, .04, "metal", FER, g=.5)
    b.rond((x, 1.55, -1.05), .10, .10, .16, "metal", FER, 10, .5)
    for i in range(2):
        b.bloc((l / 2 - 1.2, .2, -.65 - i * 1.05), (1.9, .2, .75), "planche", "7a5638", sans=(2,))
        b.verdure((l / 2 - 1.2, .36, -.65 - i * 1.05), (.85, .16, .28), n=70, taille=.14, graine=i + 1, c=(("2f4a22", "5f8038", "8aa552"), ("3a5a4a", "7a9a7a", "b0a0cc"))[i])


def nitriere(b, l=4.0, p=2.7):
    for x in (-l / 2 + .15, l / 2 - .15):
        for z, h in ((-.2, 2.05), (-p + .1, 2.05)):
            b.barre((x, 0, z), (x, h, z), .15, .15, c=BOIS_)
    for z in (-.2, -p + .1):
        b.barre((-l / 2, 2.05, z), (l / 2, 2.05, z), .15, .15, c=BOIS_, cote=(0, 1, 0))
    b.toit2(l, p - .2, 2.1, .95, "paille", PAI, z=-.05, deb=.4, cote=.35)
    b.mur((l / 2, -p + .1), (-l / 2, -p + .1), 1.1, "moellon", "d6cdbc")
    b.mur((-l / 2, -p + .28), (l / 2, -p + .28), 1.1, "moellon", "e2dccf")
    b.bloc((0, 1.08, -p + .19), (l, .06, .22), "taille", CAL2)
    b.tas((.9, 0, -1.5), .85, .55, "8a7a5e", "d9d2c0", 26, .1, .12, 2)
    b.rond((-.95, .28, -1.0), .42, .46, .5, "metal", "33302e", [18, 10, 6][b.L], .5, galbe=[(0, .28), (.4, .44), (.9, .42), (1, .47)], c_haut="d9d6cc", matiere_haut="eau")
    for i in range(3):
        a = i * 2.1
        b.barre((-.95 + .3 * np.sin(a), 0, -1.0 + .3 * np.cos(a)), (-.95 + .3 * np.sin(a), .4, -1.0 + .3 * np.cos(a)), .05, .05, "metal", "2a2624")
        b.rond((-.95 - .3 * np.cos(a), .06, -1.0), .06, .05, .5, "planche", "6e4f36", 7, axe=(np.sin(a), .1, np.cos(a)), bas=True)
    b.poly([(-1.15, .07, -.85), (-.75, .07, -.85), (-.75, .07, -1.15), (-1.15, .07, -1.15)], "lumiere", "e2561c")
    b.tonneau((-.2, 0, -.4), .22, .45, plein="cfcabd")
    b.tonneau((1.6, 0, -.35), .24, .6)


def bombarde(b):
    z = -.9
    b.bloc((0, .10, z), (.95, .2, 1.9), "planche", "7a5638", sans=(2,))
    for s in (-1, 1):
        b.bloc((s * .40, .36, z - .05), (.14, .4, 1.6), "planche", "6e4f36")
    b.bloc((0, .72, z - 1.0), (1.0, 1.3, .16), "planche", "7a5638")
    d = _u(np.array([0, .16, 1.]))
    o = np.array([0, .52, z - .85])
    b.rond(o, .22, .22, .6, "metal", "4a5058", [18, 12, 8][b.L], .65, axe=d, bas=True)
    b.rond(o + d * .6, .31, .30, 1.25, "metal", "545b64", [18, 12, 8][b.L], .65, axe=d, bas=True, haut=False)
    b.rond(o + d * 1.84, .30, .22, .01, "metal", "3a4046", [18, 12, 8][b.L], .5, axe=d, c_haut="0b0a0a")
    for t, r in ((.05, .25), (.3, .25), (.6, .345), (.9, .345), (1.2, .345), (1.5, .345), (1.76, .36)):
        b.rond(o + d * t, r, r, .08, "metal", "33383e", [18, 12, 8][b.L], .6, axe=d, bas=True)
    for x, y, zz in ((.85, .19, -.35), (1.2, .19, -.55), (.88, .19, -.75), (.97, .48, -.55)):
        b.boule((x, y, zz), .19, "enduit", "a59d8c", n=[14, 9, 6][b.L])
    b.tonneau((-.85, 0, -1.3), .2, .42)


# ------------------------------------------------------------------ Industrie
FEN = V(cadre="d9d2c2", appui="b9ae98", linteau="b9ae98")
GRF = V(cadre="cfd4d2", arc=.38, claveaux="b9ae98", large=.10, appui="b9ae98")


def brique(b, l, p, h, av=(), ar=(), g=(), d=(), c=ROUGE, bandes=(), socle=True, **k):
    """Un corps de brique, son socle de pierre et ses bandeaux clairs."""
    x, z, y0 = k.get("x", 0.), k.get("z", 0.), k.get("y0", 0.)
    b.boite(l, p, h, "brique", c, av, ar, g, d, **k)
    if socle:
        b.bloc((x, y0 + .08, z - p / 2), (l + .12, .30, p + .12), "taille", "9a9385", sans=(2,))
    for y in bandes:
        b.bloc((x, y0 + y, z - p / 2), (l + .08, .11, p + .08), "enduit", "c9bea6", sans=() if b.L else ())


def houillere(b):
    x, z = .9, -1.6
    b.a.append(terre(2.6, 1.7, b.L, 3, .03, ("4a4038", "8a7a62")))
    b.a[-1]["v"][:, 2] -= 1.4
    b.boite(2.3, 2.2, 2.2, "planche", "8a6844", [por(1.0, .95, 1.95, c="5a3a24", seuil=False)], [fen(1.1, 1, .6, .6, cadre="4a3020")], [fen(1.1, 1, .6, .6, cadre="4a3020")], [], x=-.75, z=-1.0, pignon=1.0, axe="z")
    b.toit2(2.3, 2.2, 2.2, 1.0, "planche", "7a6248", x=-.75, z=-1.0, axe="z", deb=.25, cote=.2)
    b.treillis(.85, .38, -.05, 5.0, 4, "6e4f36", .11, "planche", x=x, z=z)                          # le chevalement
    b.bloc((x, 5.05, z), (1.05, .12, 1.05), "planche", "6e4f36")
    b.barre((x - .25, 0, z - 2.1 + .2), (x - .25, 5.0, z - .3), .15, .15, c="6e4f36")
    b.barre((x + .25, 0, z - 2.1 + .2), (x + .25, 5.0, z - .3), .15, .15, c="6e4f36")
    b.bloc((x, .12, z), (1.7, .24, 1.7), "taille", "7a736a", sans=(2, 3))
    b.poly([(x - .85, .24, z + .85), (x + .85, .24, z + .85), (x + .85, .24, z - .85), (x - .85, .24, z - .85)], "enduit", "0d0b0a")
    for s in (-.07, .07):
        b.barre((x + s, .3, z), (x + s, 5.5, z), .02, .02, "metal", "8a8f94", g=.6)
    b.tas((-1.75, 0, .1), .95, .85, "131214", "38363c", 70, .55, .14)
    b.tas((-2.6, 0, .75), .5, .42, "131214", "38363c", 26, .55, .12, 4)
    for s in (-.28, .28):                                                                           # les rails et la berline
        b.barre((-.9, .05, .75 + s), (2.6, .05, .75 + s), .05, .07, "metal", "6a6e72", cote=(0, 1, 0), g=.6)
    for i in range([10, 6, 0][b.L]):
        b.bloc((-.7 + i * 3.2 / [10, 6, 1][b.L], .02, .75), (.12, .06, .85), "planche", "5a4632")
    b.bloc((.7, .52, .75), (.95, .5, .62), "metal", "4a4442", g=.4)
    b.tas((.7, .74, .75), .36, .22, "131214", "38363c", 18, .55, .10, 6)
    for sx in (-.3, .3):
        for s in (-.28, .28):
            b.roue((.7 + sx, .18, .75 + s), .15, (0, 0, 1), .05, "2f2c2b", 4)


def houillere_roue(b):
    """La molette du puits, sur son axe (x)."""
    b.roue((0, 0, 0), .62, (1, 0, 0), .09, "2f3236", 8, "metal", .16)


def pompe_a_feu(b):
    l, p = 3.2, 3.4
    x = -1.0
    v = {**FEN, "l": .6}
    f = lambda W: [fen(W * a, y, .55, .85, **FEN) for y in (2.6, 4.2) for a in (.25, .75)]
    brique(b, l, p, 5.4, [por(1.0, .95, 2.0, c="4a5a4a", linteau="b9ae98"), fen(2.3, .9, .6, .95, **FEN), *f(l)], f(l), [fen(1.7, y, .55, .85, **FEN) for y in (.9, 2.6, 4.2)], [fen(1.0, .9, .55, .85, **FEN), fen(1.7, 3.9, 1.1, 1.3, nu=True, verre="enduit", cadre="17130f")], bandes=(1.95, 3.7), x=x, pignon=1.6)
    b.toit2(l, p, 5.4, 1.6, "ardoise", ARD2, x=x, deb=.25, cote=.15)
    b.usine((x - .4, 6.3, -p * .55), 3.4, .36, ROUGE)
    b.dalle(1.5, 1.5, x=2.35, z=-.95, h=.2, mat="taille", c="8f8778")                                   # le puits de mine
    b.poly([(1.85, .21, -1.4), (2.85, .21, -1.4), (2.85, .21, -2.05), (1.85, .21, -2.05)], "enduit", "0d0b0a")
    b.bloc((2.35, .22, -.45), (.7, .3, 1.3), "planche", "6e4f36", sans=(2,))
    b.poly([(2.06, .38, .18), (2.64, .38, .18), (2.64, .38, -1.05), (2.06, .38, -1.05)], "eau", "2f7f8c", .9)
    b.tas((-2.3, 0, .55), .6, .45, "131214", "38363c", 34, .55, .12)


def pompe_a_feu_balancier(b):
    """Le grand balancier : l'axe (z) au milieu, la chaîne du puits au bout."""
    b.barre((-1.55, 0, 0), (1.6, 0, 0), .34, .28, c="7a5638", cote=(0, 0, 1))
    b.barre((-1.4, .30, 0), (1.4, .30, 0), .06, .10, "metal", FER, cote=(0, 0, 1), g=.5)
    for s in (-1.4, 1.4):
        b.barre((s, .15, 0), (s, .32, 0), .08, .12, "metal", FER, g=.5)
    b.bloc((1.62, 0, 0), (.24, .95, .3), "planche", "8a6038")
    b.rond((0, 0, -.35), .10, .10, .7, "metal", FER, 10, .5, axe=(0, 0, 1), bas=True)


def pompe_a_feu_tige(b):
    b.barre((0, -3.6, 0), (0, 0, 0), .05, .05, "metal", "4a4e52", g=.5)
    b.barre((0, -3.6, 0), (0, -2.4, 0), .12, .12, "metal", "6a6e72", g=.6)


def observatoire(b):
    c = "cfc6b2"
    z = -1.85
    b.rond((0, 0, z), 1.72, 1.72, .3, "taille", CAL2)
    b.rond((0, .2, z), 1.55, 1.48, 3.9, "taille", c)
    for y in (2.15, 4.05):
        b.rond((0, y, z), 1.64, 1.64, .16, "enduit", CAL)
    b.rond((0, 4.18, z), 1.44, 1.44, .5, "enduit", "8a9a90")
    b.boule((0, 4.65, z), 1.44, "metal", "5f8f7c", .35, demi=True, n=[28, 16, 10][b.L])
    for i in range([12, 6, 0][b.L]):
        a = i / [12, 6, 1][b.L] * 2 * np.pi
        t = np.linspace(0, np.pi / 2 * .96, 6)
        q = [np.array([np.sin(a) * np.cos(u) * 1.45, 4.65 + np.sin(u) * 1.45, z + np.cos(a) * np.cos(u) * 1.45]) for u in t]
        for g, h in zip(q[:-1], q[1:]):
            b.barre(g, h, .05, .02, "metal", "4a7566", cote=g - (0, 4.65, z), g=.4)
    t = np.linspace(.15, np.pi / 2 + .1, [8, 5, 3][b.L])                                           # la fente et la lunette
    a = .45
    q = [np.array([np.sin(a) * np.cos(u) * 1.47, 4.65 + np.sin(u) * 1.47, z + np.cos(a) * np.cos(u) * 1.47]) for u in t]
    for g, h in zip(q[:-1], q[1:]):
        b.barre(g, h, .42, .03, "enduit", "12161a", cote=g - (0, 4.65, z))
    d = _u(np.array([np.sin(a) * .72, .70, np.cos(a) * .72]))
    o = np.array([0, 4.75, z])
    b.rond(o + d * .6, .15, .15, 1.0, "metal", "b8873a", 14, .75, axe=d)
    b.rond(o + d * 1.5, .19, .20, .55, "metal", "c99a4a", 14, .75, axe=d, c_haut="1a2630")
    for a, y, h in ((0, .95, 0), (-.75, 1.0, 1), (.75, 1.0, 1), (0, 2.75, 1), (-.75, 2.75, 1), (.75, 2.75, 1), (1.6, 2.75, 1), (-1.6, 1.0, 1), (-1.6, 2.75, 1)):
        e = np.array([np.sin(a), 0, np.cos(a)])
        if h:
            b.bloc((0, y + .5, z) + e * 1.515, (.56, .95, .06), "enduit", CAL, (0, np.degrees(a), 0))
            b.bloc((0, y + .5, z) + e * 1.53, (.44, .82, .06), "vitre", "d9d2c2", (0, np.degrees(a), 0), g=.7)
        else:
            b.bloc((0, 1.35, z) + e * 1.56, (1.2, 2.36, .22), "enduit", CAL, (0, np.degrees(a), 0))
            b.bloc((0, 1.25, z) + e * 1.60, (.92, 2.0, .20), "planche", "4a5a4a", (0, np.degrees(a), 0))
    b.marches(0, -.12, 1.5, 1, .16, .4)
    b.boite(1.9, 2.1, 2.2, "taille", c, [fen(1.1, .9, .6, .9, **FEN)], [], [], [fen(1, .9, .6, .9, **FEN)], x=2.05, z=-1.0, pignon=.7)
    b.toit2(1.9, 2.1, 2.2, .7, "ardoise", ARD2, x=2.05, z=-1.0, deb=.2, cote=.1)


def haut_fourneau_coke(b):
    x, z = .7, -2.3
    brique(b, 3.0, 3.0, 1.9, [por(1.5, 1.3, 1.6, porte="ouverte", arc=.55, claveaux="b9ae98", seuil=False)], bandes=(1.85,), x=x, z=z + 1.5)
    b.rond((x, 1.9, z), 1.28, .92, 4.6, "brique", ROUGE, haut=False, galbe=[(0, 1.28), (.35, 1.22), (1, .92)])
    for y, r in ((2.1, 1.29), (3.0, 1.26), (3.9, 1.2), (4.8, 1.10), (5.7, 1.0)):
        b.rond((x, y, z), r + .02, r, .13, "metal", FER, haut=False, g=.5)
    b.rond((x, 6.45, z), 1.10, 1.14, .34, "metal", FER, g=.5, c_haut="0c0a0a")
    b.poly([(x - .5, .12, z + 1.52), (x + .5, .12, z + 1.52), (x + .4, .8, z + 1.45), (x - .4, .8, z + 1.45)], "lumiere", "ff6a1e")
    b.poly([(x - .10, .06, .9), (x + .10, .06, .9), (x + .10, .06, z + 1.5), (x - .10, .06, z + 1.5)], "lumiere", "ff5a14")
    for s in (-.18, .18):
        b.barre((x + s, .06, z + 1.5), (x + s, .06, .95), .14, .12, "terre", "4a3a30", cote=(0, 1, 0))
    # le plan incliné du gueulard
    a, d = np.array([x + 3.0, .2, z]), np.array([x + .7, 7.1, z])
    for s in (-.3, .3):
        b.barre(a + (0, 0, s), d + (0, 0, s), .10, .16, "metal", FER, cote=(0, 0, 1), g=.4)
    for i in range([12, 6, 0][b.L]):
        q = a + (d - a) * (i + .5) / [12, 6, 1][b.L]
        b.barre(q - (0, 0, .3), q + (0, 0, .3), .06, .06, "metal", FER, g=.4)
    for t in (.3, .6):
        q = a + (d - a) * t
        for s in (-.3, .3):
            b.barre((q[0], 0, z + s), q + (0, 0, s), .09, .09, "metal", FER, g=.4)
    b.bloc(a + (d - a) * .55 + (.12, .2, 0), (.5, .45, .5), "metal", "4a4e52", (0, 0, 18), g=.4)
    brique(b, 2.6, 2.4, 2.0, [por(.75, .9, 1.7, porte="ouverte", arc=.4, claveaux="b9ae98", seuil=False), por(1.85, .9, 1.7, porte="ouverte", arc=.4, claveaux="b9ae98", seuil=False)], [], [fen(1.2, .8, .6, .8, **FEN)], [], x=-2.55, z=-1.1, pignon=.9)
    b.toit2(2.6, 2.4, 2.0, .9, "ardoise", ARD2, x=-2.55, z=-1.1, deb=.2, cote=.15)
    b.tas((2.35, 0, .25), .7, .55, "131214", "3a383e", 44, .55, .13)
    b.tas((1.35, 0, .75), .5, .38, "4a261a", "7a4430", 30, .15, .12, 3)


def sheds(b, l, p, y, n, h, mur, c, toit="ardoise", ct=ARD2, verre="vitre", cadre="8f9a9c", x=0., z=0.):
    """Un toit en dents de scie : n dents, le côté droit (à l'ouest) vitré, l'autre en pente."""
    w = l / n
    for i in range(n):
        x0, x1 = x - l / 2 + i * w, x - l / 2 + (i + 1) * w
        b.pan((x1 + .02, y, z + .12), (x1 + .02, y, z - p - .12), (x0 + .10, y + h, z - p - .12), (x0 + .10, y + h, z + .12), toit, ct, .05)
        b.poly([(x0, y, z - p), (x0, y, z), (x0 + .10, y + h, z), (x0 + .10, y + h, z - p)], verre, cadre, .5)
        for zz, s in ((z, 1), (z - p, -1)):
            q = [(x0, y, zz), (x1, y, zz), (x0 + .10, y + h, zz)]
            b.poly(q if s > 0 else q[::-1], mur, c)
            if b.L < 2:
                b.barre((x1, y + .05, zz + s * .06), (x0 + .10, y + h + .05, zz + s * .06), .04, .16, "enduit", "8f8778", cote=(0, 0, 1)) if False else None


def atelier_machines(b, l=5.6, p=4.6):
    g_ = [fen((i + .5) * p / 3, .8, .8, 1.3, **GRF) for i in range(3)]
    brique(b, l, p, 2.7, [fen(.8, .8, .8, 1.3, **GRF), por(l / 2, 1.7, 2.3, porte="ouverte", linteau="b9ae98", seuil=False), fen(l - .8, .8, .8, 1.3, **GRF)], rang(4, .8, .8, l, h=1.3, **GRF), g_, g_, bandes=(2.62,))
    sheds(b, l, p, 2.7, 3, 1.15, "brique", ROUGE)
    b.usine((l * .22, 2.6, -p * .62), 5.0, .38, ROUGE, socle=False)
    for s in (-1, 1):                                                                                 # les battants bleus
        b.bloc((s * 1.05, 1.18, .18), (.06, 2.2, .85), "planche", "46647a", (0, s * 24, 0))
    b.bloc((0, .5, -.6), (.8, .8, .7), "metal", "3f5a4a", g=.5)                                      # une machine dans l'ombre
    b.roue((0, .95, -.4), .55, (0, 0, 1), .10, "3a3f44", 6)
    b.roue((1.35, .62, .55), .62, (.3, 0, 1), .12, "33383c", 6)                                       # un volant contre le mur
    for i in range(5 if b.L < 2 else 2):
        b.bloc((-2.05, .06 + .10 * (i % 3), .45 + .22 * (i // 3) + .05 * (i % 3)), (1.3, .08, .14), "metal", "5f676d", (0, 6 * i - 8, 0), g=.6)


def filature(b, l=5.4, p=4.4):
    y = (.75, 2.35, 3.95, 5.55)
    f = lambda W, n, y=y: [fen((i + .5) / n * W, a, .55, .95, **FEN) for a in y for i in range(n)]
    av = [t for t in f(l, 6) if not (t["y"] < 1 and 1.8 < t["x"] < 3.6)]
    brique(b, l, p, 7.0, [por(l / 2, 1.3, 2.1, c="46584c", arc=.5, claveaux="b9ae98", battants=True), *av], f(l, 6), f(p, 4), f(p, 4), bandes=(1.95, 3.55, 5.15, 6.92), pignon=1.5)
    b.toit2(l, p, 7.0, 1.5, "ardoise", ARD2, deb=.22, cote=.12)
    b.bloc((-.4, 8.55, -p / 2), (2.8, .30, .7), "vitre", "9aa4a6", g=.5)
    b.toit2(2.8, .7, 8.7, .25, "ardoise", ARD2, x=-.4, z=-p / 2 + .35, deb=.08, cote=.06, ep=.03)
    b.boite(.6, .6, .7, "planche", "d9d2c2", [], x=1.6, z=-p / 2 + .3, y0=8.35)
    b.fleche((1.6, 9.05, -p / 2), .32, .6, "ardoise", ARD2, n=4, bout="c9a24a")
    b.usine((l * .30, 6.6, -p * .80), 5.0, .38, ROUGE, socle=False)
    for i, (x, z, y_) in enumerate(((1.15, .45, 0), (1.65, .55, 0), (1.4, .5, .4))):
        b.caisse((x, y_, z), .46, "d9cfb8", 10 * i)


def gare(b, l=7.6, p=3.4):
    b.dalle(l + .5, p + 2.6, z=2.0, h=.28, mat="carreau", c="a59d90", bord="8f8778")
    v = V(cadre="3f6a68", arc=.32, claveaux="b9ae98", large=.10)
    brique(b, l, p, 2.9, [fen(.75, .55, .8, 1.9, **v), por(1.95, 1.0, 2.2, c="3f6a68", arc=.35, claveaux="b9ae98"), por(3.2, 1.0, 2.2, c="3f6a68", arc=.35, claveaux="b9ae98"), por(l - 3.2, 1.0, 2.2, c="3f6a68", arc=.35, claveaux="b9ae98"), por(l - 1.95, 1.0, 2.2, c="3f6a68", arc=.35, claveaux="b9ae98"), fen(l - .75, .55, .8, 1.9, **v)], rang(6, .8, .8, l, h=1.5, **v), [fen(p / 2, .8, .8, 1.5, **v)], [fen(p / 2, .8, .8, 1.5, **v)], y0=.2, bandes=(2.85,), pignon=1.4)
    b.toit2(l, p, 3.1, 1.4, "ardoise", ARD2, deb=.2, cote=.15)
    b.bloc((0, 3.75, -.1), (2.0, 1.4, .22), "brique", ROUGE)                                          # le fronton et l'heure
    b.bloc((0, 4.5, -.1), (2.2, .14, .34), "enduit", "b9ae98")
    b.poly([(-1.0, 4.55, .02), (1.0, 4.55, .02), (0, 5.05, .02)], "brique", ROUGE, deux=True)
    b.horloge((0, 3.85, .02), .46)
    for x in (-l * .33, l * .33):
        b.cheminee((x, 3.9, -p * .55), 1.0, (.7, .4), "brique", ROUGE, 3)
    y0, y1, z1 = 3.0, 2.75, 1.65                                                                    # la marquise de verre
    b.poly([(-l / 2, y1, z1), (l / 2, y1, z1), (l / 2, y0, .03), (-l / 2, y0, .03)], "verre", "5f8a88", .6, deux=True)
    b.barre((-l / 2 - .05, y1, z1), (l / 2 + .05, y1, z1), .10, .20, "metal", "3f6a68", cote=(0, 1, 0), g=.4)
    if b.L == 0:
        for i in range(25):
            x = -l / 2 + (i + .5) * l / 25
            b.poly([(x - .10, y1 - .1, z1 + .055), (x + .10, y1 - .1, z1 + .055), (x, y1 - .3, z1 + .055)][::-1], "metal", "3f6a68", deux=True)
    for x in np.linspace(-l / 2 + .3, l / 2 - .3, 6):
        b.rond((x, .28, z1 - .15), .10, .06, .5, "metal", "3f6a68", 8, .5)
        b.rond((x, .7, z1 - .15), .05, .045, 2.05, "metal", "3f6a68", 8, .5)
        b.barre((x, 2.65, z1 - .15), (x, 2.95, .1), .06, .08, "metal", "3f6a68", g=.4)
    b.bloc((-1.0, .72, .95), (1.5, .06, .4), "clin", "8a6038")
    b.bloc((-1.0, .98, .74), (1.5, .36, .05), "clin", "8a6038", (-12, 0, 0))
    for s in (-.6, .6):
        b.bloc((-1.0 + s, .5, .92), (.06, .45, .4), "metal", FER)
    b.bloc((1.35, .50, 1.1), (.7, .42, .4), "planche", "7a2f24", (0, 15, 0))                          # les malles
    b.bloc((1.45, .83, 1.08), (.5, .24, .32), "planche", "9a7048", (0, -8, 0))
    b.reverbere((3.0, .28, 1.75), 2.2)
    b.reverbere((-3.0, .28, 1.75), 2.2)


def maison_ouvriere(b, l=4.9, p=4.0, c=ROUGE, porte="46584c", n=2, bow=False, graine=1, toit=ARD2):
    y = [.85, 2.75, 4.55][:n]
    x = l * (.30 if graine % 2 else .70)
    xs = [l * f for f in (.18, .5, .82)]
    av = [fen(a, v_, .72, 1.15, **FEN) for v_ in y for a in xs if not (v_ < 1 and abs(a - x) < .75)]
    brique(b, l, p, .35 + 1.85 * n + .2, [por(x, .95, 2.1, c=porte, linteau="b9ae98"), *av], [fen(a, v_, .7, 1.1, **FEN) for v_ in y for a in xs[::2]], [fen(p * .5, v_, .7, 1.1, **FEN) for v_ in y], [fen(p * .5, v_, .7, 1.1, **FEN) for v_ in y], c=c, bandes=[2.38 + 1.85 * i for i in range(n)], pignon=1.6)
    h = .55 + 1.85 * n
    b.toit2(l, p, h, 1.6, "ardoise", toit, deb=.22, cote=.08)
    for s in (-1, 1):
        b.cheminee((s * (l / 2 - .35), h + .6, -p * .5), 1.75, (.45, .8), "brique", c, 1)
        if b.L < 2:
            for z in (-.22, .22):
                b.rond((s * (l / 2 - .35), h + 2.43, -p * .5 + z), .085, .07, .26, "enduit", "a8583a", 8, c_haut="120e0c")
    b.marches(x - l / 2, .05, 1.3, 2, .10, .22)
    X = x - l / 2
    b.bloc((X, 2.42, .16), (1.35, .10, .45), "enduit", "b9ae98")
    if bow:
        q = l * (.70 if graine % 2 else .30) - l / 2
        b.boite(1.4, .45, 2.0, "enduit", "d9d2c2", [fen(.7, .6, 1.1, 1.2, cadre="e6e0d2")], x=q, z=.42, y0=.2)
        b.pan((q - .85, 2.15, .52), (q + .85, 2.15, .52), (q + .7, 2.5, 0), (q - .7, 2.5, 0), "ardoise", toit, .04)
    b.reverbere((-l / 2 + .15, 0, .65) if x > l / 2 else (l / 2 - .15, 0, .65), 2.3)
    if graine % 3 == 0:
        for s in (-1, 1):
            b.arbuste((X + s * .95, 0, .35), .24)


def hopital(b, l=6.0, p=4.0):
    c = "c9bc9a"
    y = (.85, 2.75)
    f = lambda W, n: [fen((i + .5) / n * W, a, .65, 1.15, **FEN) for a in y for i in range(n)]
    av = [t for t in f(l, 6) if not 1.9 < t["x"] < l - 1.9]
    b.boite(l, p, 4.4, "taille", c, av, f(l, 6), f(p, 3), f(p, 3), pignon=1.6)
    b.bloc((0, .08, -p / 2), (l + .14, .32, p + .14), "taille", "9a9385", sans=(2,))
    for h in (2.35, 4.35):
        b.bloc((0, h, -p / 2), (l + .1, .12, p + .1), "enduit", CAL)
    b.toit2(l, p, 4.4, 1.6, "ardoise", ARD2, deb=.22, cote=.1)
    b.boite(2.1, 1.0, 5.0, "enduit", "d9cfb8", [por(1.05, 1.15, 2.2, c="4a6460", arc=.35, claveaux=CAL, battants=True), fen(.6, 3.0, .5, 1.2, **FEN), fen(1.5, 3.0, .5, 1.2, **FEN)], z=.45, pignon=.9, axe="z")
    b.toit2(2.1, 1.0, 5.0, .9, "ardoise", ARD2, z=.45, axe="z", deb=.14, cote=.10)
    b.rond((0, 4.85, .47), .34, .34, .05, "enduit", "f4efe4", [20, 12, 8][b.L], axe=(0, 0, 1))
    for t in ((.42, .13, .03), (.13, .42, .03)):
        b.bloc((0, 4.85, .54), t, "enduit", "b3261e")
    b.marches(0, .5, 1.9, 2, .12, .26)
    for x in (-1.9, 1.9):
        b.cheminee((x, 5.1, -p * .6), 1.2, (.7, .4), "taille", CAL2, 3)
    b.rond((0, 5.9, -p / 2), .38, .38, .7, "enduit", "8fa39a", 10)
    b.boule((0, 6.6, -p / 2), .42, "metal", "5f8f7c", .4, demi=True, n=12)
    b.rond((0, 7.0, -p / 2), .03, .02, .4, "metal", "c9a24a", 6, .8)
    for x in (-2.3, 2.3, -1.4, 1.4):
        b.arbuste((x, 0, .5), .30)


def cabinet_physique(b, l=4.6, p=3.6):
    c = "cfc6b2"
    b.boite(l, p, 2.9, "taille", c, [por(1.0, .95, 2.1, c="7a4a3a", linteau=CAL), fen(l - 1.6, .6, 1.8, 1.7, cadre="e0dac8", arc=.75, claveaux=CAL, large=.12)], rang(3, .75, .9, l, h=1.2, **FEN), [fen(p / 2, .9, .8, 1.2, **FEN)], [fen(p * .3, .9, .7, 1.2, **FEN), fen(p * .7, .9, .7, 1.2, **FEN)], pignon=1.4)
    b.bloc((0, .08, -p / 2), (l + .14, .32, p + .14), "taille", "9a9385", sans=(2,))
    b.toit2(l, p, 2.9, 1.4, "ardoise", ARD2, deb=.22, cote=.12)
    b.bloc((.5, 3.95, -p * .27), (1.9, .55, .9), "vitre", "9aa4a6", (0, 0, 0), g=.5)                    # la verrière
    b.pan((-.5, 4.18, -p * .27 + .5), (1.5, 4.18, -p * .27 + .5), (1.5, 4.5, -p * .5), (-.5, 4.5, -p * .5), "verre", "7d8f92", .04)
    b.cheminee((-1.3, 3.5, -p * .55), 1.5, (.7, .45), "brique", ROUGE, 3)
    b.rond((l / 2 - .3, 3.0, -p * .5), .035, .02, 3.2, "metal", "8a8f94", 6, .6)                       # le paratonnerre
    b.boule((l / 2 - .3, 6.2, -p * .5), .11, "metal", "c9923a", .85, n=10)
    b.rond((1.7, .0, .4), .16, .13, .75, "planche", "7a5232", 10)                                      # un globe, une bouteille de Leyde
    b.boule((1.7, .96, .4), .22, "eau", "33679a", .4, n=16)
    b.roue((1.7, .96, .4), .27, (.4, .2, 1), .02, "b8873a", 0)


def poteau_telegraphe(b, p, h=5.0):
    p = np.asarray(p, float)
    b.rond(p, .10, .07, h, "planche", "6e4f36", 8)
    for y in (h - .35, h - .8):
        b.barre(p + (-.55, y, 0), p + (.55, y, 0), .10, .09, c="7a5638")
        for x in (-.45, -.18, .18, .45):
            b.rond(p + (x, y + .04, 0), .045, .03, .15, "verre", "cfe0dc", 8, .8)


def bureau_telegraphe(b, l=3.8, p=3.4):
    brique(b, l, p, 2.9, [por(.75, .95, 2.1, c="46584c", linteau="b9ae98"), fen(2.4, .75, 1.7, 1.35, **FEN)], [fen(1.9, .9, .8, 1.2, **FEN)], [fen(1.7, .9, .7, 1.2, **FEN)], [fen(1.0, .9, .7, 1.2, **FEN), fen(2.4, .9, .7, 1.2, **FEN)], pignon=1.4)
    b.toit2(l, p, 2.9, 1.4, "ardoise", ARD2, deb=.22, cote=.12)
    b.cheminee((-.9, 3.5, -p * .55), 1.5, (.7, .45), "brique", ROUGE, 3)
    b.poly([(-.5, 1.95, .85), (1.5, 1.95, .85), (1.5, 2.42, .02), (-.5, 2.42, .02)], "toile", "33679a", deux=True)
    b.poly([(-.5, 1.72, .86), (1.5, 1.72, .86), (1.5, 1.95, .85), (-.5, 1.95, .85)], "toile", "33679a", deux=True)
    poteau_telegraphe(b, (l / 2 + .55, 0, -.3))
    b.bloc((l / 2 + .05, 2.6, -.5), (.12, .3, .3), "planche", "7a5638")
    for x in (-.45, -.18, .18):
        q = pendre((l / 2 + .55 + x, 4.35, -.3), (l / 2 + .1, 2.75, -.5), .10, 6)
        for g, h in zip(q[:-1], q[1:]):
            b.barre(g, h, .014, .014, "metal", "1b1b1c")
    b.bloc((-l / 2 + .35, .55, .3), (.34, 1.1, .28), "metal", "a8332a", g=.5)                         # la boîte aux lettres
    b.bloc((-l / 2 + .35, .92, .445), (.2, .04, .01), "enduit", "120e0c")


def acierie(b, l=6.0, p=4.4):
    fb = lambda W, n: [fen((i + .5) / n * W, .7, .8, 1.8, **GRF) for i in range(n)]
    av = [fen(.85, .7, .8, 1.8, **GRF), fen(l - .85, .7, .8, 1.8, **GRF), por(l / 2, 2.5, 2.9, porte="ouverte", arc=1.1, claveaux="b9ae98", seuil=False)]
    brique(b, l, p, 3.8, av, fb(l, 5), fb(p, 3), fb(p, 3), bandes=(3.72,), pignon=1.5)
    b.toit2(l, p, 3.8, 1.5, "tole", "6a7276", deb=.2, cote=.12)
    b.bloc((0, 5.35, -p / 2), (l * .72, .42, .9), "clin", "7d878b")
    b.toit2(l * .72, .9, 5.56, .28, "tole", "6a7276", z=-p / 2 + .45, deb=.12, cote=.1, ep=.03)
    b.usine((l * .30, 3.4, -p * .74), 6.4, .42, ROUGE, socle=False)
    b.usine((l * .46, 2.0, -p * .92), 5.4, .32, ROUGE, socle=False)
    o = np.array([0, 1.35, -.55])                                                                      # le convertisseur qui verse
    d = _u(np.array([-.55, .8, .15]))
    b.rond(o - d * .75, .52, .30, 1.6, "metal", "4a4e54", [18, 12, 8][b.L], .5, axe=d, bas=True, galbe=[(0, .42), (.15, .56), (.6, .56), (1, .30)], matiere_haut="lumiere", c_haut="ffb040")
    b.rond(o - d * .1, .60, .60, .18, "metal", "33383c", [18, 12, 8][b.L], .5, axe=d, bas=True)
    for s in (-.72, .72):
        b.bloc((s, .68, -.55), (.22, 1.36, .3), "metal", "3a3f44", sans=(2,), g=.4)
    b.poly([(-.62, 1.1, -.38), (-.50, 1.1, -.38), (-.46, 2.05, -.42), (-.58, 2.05, -.42)], "lumiere", "ffa030", deux=True)
    b.rond((-.56, .02, -.38), .3, .34, .6, "metal", "3a3f44", 14, .5, matiere_haut="lumiere", c_haut="ff7a1e")
    b.tas((-1.9, 0, .55), .65, .48, "131214", "38363c", 36, .55, .12)
    for i in range(6 if b.L < 2 else 3):
        b.bloc((1.35 + .42 * (i % 3) + .2 * (i // 3), .10 + .19 * (i // 3), .65), (.36, .17, .95), "metal", "8a949c", g=.8)


def puits_petrole(b):
    x, z = -.6, -2.0
    b.a.append(terre(3.0, 2.0, b.L, 3, .03, ("2a221c", "6a5240")))
    b.a[-1]["v"][:, 2] -= 1.7
    b.treillis(1.25, .42, 0, 7.4, 6, "7a5638", .10, "planche", x=x, z=z)
    b.bloc((x, 7.45, z), (1.25, .12, 1.25), "planche", "6e4f36")
    b.roue((x, 7.85, z), .32, (1, 0, 0), .08, "33383c", 6)
    b.rond((x, 0, z), .09, .09, 7.6, "metal", "3a3f44", 8, .5)
    b.boite(1.7, 1.6, 1.6, "planche", "8a6844", [por(1.2, .7, 1.45, c="5a3a24", seuil=False)], x=2.3, z=-1.4, pignon=.6)
    b.toit2(1.7, 1.6, 1.6, .6, "tole", "7a7f80", x=2.3, z=-1.4, deb=.18, cote=.14)
    b.rond((2.7, 1.9, -2.3), .12, .12, 1.7, "metal", "3a3f44", 10, .4, c_haut="0c0a0a")
    b.rond((-2.2, 0, -.7), .62, .60, .95, "planche", "7a5638", c_haut="14100e", matiere_haut="tole")
    for y in (.2, .72):
        b.rond((-2.2, y, -.7), .64, .64, .06, "metal", FER, haut=False, g=.5)
    for i, (X, Z) in enumerate(((-1.35, .15), (-.95, .3), (-1.12, -.15))):
        b.rond((X, 0, Z), .2, .2, .58, "metal", "3f6484", 12, .5)
        for y in (.18, .38):
            b.rond((X, y, Z), .212, .212, .03, "metal", "35556f", 12, .5, haut=False)
    b.barre((1.0, 0, -1.8), (.75, 1.9, -1.8), .16, .16, c="6e4f36")
    b.barre((.5, 0, -1.8), (.75, 1.9, -1.8), .16, .16, c="6e4f36")


def puits_petrole_balancier(b):
    b.barre((-1.4, 0, 0), (1.55, 0, 0), .26, .22, c="8a6038", cote=(0, 0, 1))
    b.barre((-1.32, 0, 0), (-1.32, -1.1, 0), .05, .05, "metal", "4a4e52", g=.5)
    b.rond((0, 0, -.2), .08, .08, .4, "metal", FER, 8, .5, axe=(0, 0, 1), bas=True)


def lampe_arc(b, p, h=2.9):
    p = np.asarray(p, float)
    b.rond(p, .10, .05, h, "metal", FER, 8, .5)
    q = [p + (0, h, 0), p + (.1, h + .3, .1), p + (.3, h + .38, .3), p + (.45, h + .2, .45)]
    for g, w in zip(q[:-1], q[1:]):
        b.barre(g, w, .05, .05, "metal", FER, g=.5)
    b.boule(p + (.45, h + .05, .45), .16, "lumiere", "f2f4ff", .5, n=12)


def halle_dynamos(b, l=6.0, p=4.0):
    fb = lambda W, n: [fen((i + .5) / n * W, .6, 1.0, 2.0, **{**GRF, "arc": .5}) for i in range(n)]
    brique(b, l, p, 3.4, [fen(1.1, .6, 1.5, 2.1, **{**GRF, "arc": .7}), por(l / 2, 1.1, 2.3, c="4a6460", linteau="b9ae98"), fen(l - 1.1, .6, 1.5, 2.1, **{**GRF, "arc": .7})], fb(l, 4), fb(p, 2), fb(p, 2), bandes=(3.32,), pignon=1.3)
    b.toit2(l, p, 3.4, 1.3, "ardoise", ARD2, deb=.2, cote=.12)
    k = 1.3 / (p / 2)
    for s in (-1, 1):                                                                                   # les verrières du toit
        z = -p / 2 + s * p * .24
        q = [(-l * .36, 4.7 - k * p * .40 + .13, -p / 2 + s * p * .40), (l * .36, 4.7 - k * p * .40 + .13, -p / 2 + s * p * .40), (l * .36, 4.7 - k * p * .10 + .13, -p / 2 + s * p * .10), (-l * .36, 4.7 - k * p * .10 + .13, -p / 2 + s * p * .10)]
        b.poly(q if s > 0 else [q[1], q[0], q[3], q[2]], "vitre", "8f9a9c", .5)
    b.usine((l * .28, 3.0, -p * .78), 6.6, .40, ROUGE, socle=False)
    b.marches(0, .05, 1.6, 1, .14, .3)
    lampe_arc(b, (-l / 2 + .1, 0, .55))
    lampe_arc(b, (l / 2 - .9, 0, .55))


# ------------------------------------------------------------------ Ère moderne
BET, BET2, BLEU = "b9b6ae", "9a978f", "2f4a5a"
CREM = "d6cdb6"
MOD = V(cadre="3d4a50", appui="aaa598")


def acrotere(b, l, p, y, c=BET, x=0., z=0., h=.28, sol="7f7d78"):
    """Un toit plat et son rebord."""
    b.poly([(x - l / 2, y, z), (x + l / 2, y, z), (x + l / 2, y, z - p), (x - l / 2, y, z - p)], "terre", sol)
    for a, d, t in ((0, 0, (l + .10, h, .16)), (0, -p, (l + .10, h, .16)), (-l / 2, -p / 2, (.16, h, p + .1)), (l / 2, -p / 2, (.16, h, p + .1))):
        b.bloc((x + a, y + h / 2 - .06, z + d), t, "enduit", c)


def centrale_electrique(b, l=6.2, p=5.0):
    h = 4.3
    f = lambda W, n, s=(): [fen((i + .5) / n * W, .8, .85, 2.7, cadre="2f4a50", nu=False) for i in range(n) if i not in s]
    brique(b, l, p, h, [*f(l, 6, (5,)), por(l - .6, .95, 2.2, c="35604c", linteau="b9ae98")], f(l, 6), f(p, 4), f(p, 4), c="9a4e3a")
    if b.L < 2:
        for i in range(7):
            b.bloc((-l / 2 + i * l / 6, h / 2, .05), (.22, h, .14), "brique", "8a4634", sans=(2,))
    acrotere(b, l, p, h, "c9bea6")
    b.bloc((0, h + .28, -p / 2), (l * .72, .5, 1.3), "vitre", "7d8f92", g=.5)
    b.poly([(-l * .36, h + .55, -p / 2 + .65), (l * .36, h + .55, -p / 2 + .65), (l * .36, h + .55, -p / 2 - .65), (-l * .36, h + .55, -p / 2 - .65)], "tole", "8f9a9c")
    b.usine((-1.6, 3.8, -p * .82), 7.4, .55, "9a4e3a", socle=False)
    b.usine((.4, 3.8, -p * .82), 6.0, .55, "9a4e3a", socle=False)
    for i, x in enumerate((l / 2 + .1 - .9, l / 2 - .0)):                                                  # les transformateurs
        z = .75 if i == 0 else .35
        b.bloc((x, .42, z), (.62, .75, .5), "metal", "3f6a52", g=.4, sans=(2,))
        for j in range(5 if b.L == 0 else 0):
            b.bloc((x - .24 + .12 * j, .4, z + .27), (.03, .6, .08), "metal", "35583f")
        for s in (-.18, 0, .18):
            b.rond((x + s, .8, z), .05, .05, .34, "enduit", "e6e0d0", 8, .6, galbe=[(0, .035), (.15, .07), (.3, .035), (.5, .07), (.65, .035), (.85, .06), (1, .03)])


def fonderie_aluminium(b, l=6.2, p=4.8):
    f = lambda W, n: [fen((i + .5) / n * W, .9, .8, 1.1, **MOD) for i in range(n)]
    b.boite(l, p, 2.7, "enduit", CREM, [*[t for t in f(l, 5) if t["x"] < l * .68], por(l * .82, 1.5, 2.2, c="4a5a62", mat="tole", fer=False, linteau="9a978f")], f(l, 5), f(p, 4), f(p, 4))
    b.bloc((0, .1, -p / 2), (l + .1, .3, p + .1), "beton", BET2, sans=(2,))
    sheds(b, l, p, 2.7, 4, 1.2, "enduit", CREM, "tole", "a9b0b2", "vitre", "5f7a80")
    b.usine((-1.0, 2.5, -p * .85), 4.8, .38, "9a4e3a", socle=False)
    for i in range(6 if b.L < 2 else 2):
        b.bloc((l * .32 - .25 + .3 * (i % 3) + .12 * (i // 3), .08 + .13 * (i // 3), .65), (.26, .12, .6), "metal", "cfd6da", g=.9)


def tracteur(b, p, c="3f7a4a"):
    p = np.asarray(p, float)
    b.bloc(p + (0, .62, .35), (.42, .40, 1.0), "metal", c, g=.5)
    b.bloc(p + (0, .60, .87), (.38, .36, .04), "metal", "33383c", g=.5)
    b.rond(p + (.0, .8, .55), .04, .035, .55, "metal", "33383c", 8, .5)
    b.bloc(p + (0, .55, -.35), (.55, .3, .6), "metal", c, g=.5)
    b.bloc(p + (0, .92, -.45), (.36, .08, .34), "metal", "a8332a", g=.4)
    b.bloc(p + (0, 1.08, -.62), (.36, .28, .05), "metal", "a8332a", g=.4)
    b.roue(p + (0, .98, -.05), .16, (0, .5, -.8), .03, "1b1b1c", 3)
    for s in (-1, 1):
        b.roue(p + (s * .46, .52, -.42), .52, (1, 0, 0), .24, "1d1c1c", 0, "enduit")
        b.rond(p + (s * .46 - .09, .52, -.42), .36, .36, .18, "metal", "a8332a", 14, .5, axe=(1, 0, 0), bas=True)
        b.roue(p + (s * .36, .26, .72), .26, (1, 0, 0), .14, "1d1c1c", 0, "enduit")
        b.rond(p + (s * .36 - .06, .26, .72), .17, .17, .12, "metal", "a8332a", 10, .5, axe=(1, 0, 0), bas=True)


def hangar_tracteurs(b, l=4.2, p=3.4):
    c = "8c4036"
    v = V(cadre="e6dfcc")
    b.boite(l, p, 2.5, "planche", c, [por(l / 2, 1.9, 2.2, porte="ouverte", seuil=False)], [fen(l / 2, 1, .8, .8, **v)], [fen(p * f, 1, .7, .8, **v) for f in (.3, .7)], [fen(p * f, 1, .7, .8, **v) for f in (.3, .7)], pignon=1.7, axe="z")
    for s in (-1, 1):
        b.bloc((s * 1.47, 1.15, .06), (.95, 2.2, .06), "planche", "d9cfb4")
        if b.L < 2:
            b.barre((s * 1.05, .12, .10), (s * 1.9, 2.15, .10), .10, .03, c=c, cote=(0, 0, 1))
    b.bloc((0, 3.2, .02), (.7, .7, .06), "vitre", "e6dfcc", g=.5)
    b.toit2(l, p, 2.5, 1.7, "tole", "7d8a94", axe="z", deb=.25, cote=.2, rive="e6dfcc")
    tracteur(b, (-.55, 0, .75))
    b.rond((l / 2 - .3, .3, .45), .3, .3, .55, "paille", "d9b45c", 14, axe=(1, 0, .2), bas=True)


def immeuble(b, l=4.4, p=4.2, n=7, c="cfc8b8", base="b0a68f", balcon=False, toile="4a8a6a", graine=1):
    e = 1.62                                                                                                # les étages du jeu sont bas : une façade de ville en réduction
    v = V(cadre="3d4a50", appui="b9b2a2")
    xs = [(i + .5) / 4 for i in range(4)]
    f = lambda W, k=4: [fen((i + .5) / k * W, 2.75 + j * e, .58, 1.0, **v) for j in range(n - 1) for i in range(k)]
    h = 2.45 + (n - 1) * e + .15
    b.boite(l, p, h, "enduit", c, [fen(1.35, .55, 1.9, 1.5, cadre="3d4a50"), por(l - .95, 1.0, 2.1, c="3f6a58", mat="vitre", fer=False, linteau="b9b2a2"), *f(l)], f(l), f(p), f(p))
    for x0, x1, z in ((-l / 2, l / 2, 0),):
        b.bloc((0, .10, -p / 2), (l + .14, .3, p + .14), "taille", BET2, sans=(2,))
        b.bloc((0, 2.42, -p / 2), (l + .16, .18, p + .16), "enduit", base)
    if b.L < 2:
        for j in range(1, n - 1, 2):
            b.bloc((0, 2.55 + j * e, -p / 2), (l + .06, .07, p + .06), "enduit", rgb(c) * .86)
        for s in (-1, 1):
            for z in (0, -p):
                b.bloc((s * l / 2, h / 2 + 1.2, z), (.24, h - 2.4, .24), "enduit", rgb(c) * .92)
    if balcon:
        for j in range(0, n - 1, 1 if b.L == 0 else 2):
            y = 2.68 + j * e
            for x in (-l * .25, l * .25):
                b.bloc((x, y - .02, .26), (1.5, .08, .5), "enduit", BET)
                b.bloc((x, y + .28, .50), (1.5, .52, .04), "metal" if graine % 2 else "enduit", "3d4a50" if graine % 2 else c, g=.4)
                if (j + int(x > 0) + graine) % 3 == 0:
                    b.verdure((x + .3, y + .6, .44), (.35, .10, .10), n=20, taille=.14, graine=j + 2)
    acrotere(b, l, p, h, base)
    b.bloc((-.3, h + .55, -p * .55), (1.7, 1.0, 1.5), "enduit", rgb(c) * .95)
    b.rond((1.2, h, -p * .7), .42, .42, .9, "planche", "7a5638", 14)
    b.fleche((1.2, h + .9, -p * .7), .42, .35, "metal", ZINC, deb=.05)
    if toile:
        x0, x1 = -l / 2 + .25, -l / 2 + 2.45
        b.poly([(x0, 1.95, .95), (x1, 1.95, .95), (x1, 2.38, .06), (x0, 2.38, .06)], "toile", toile, deux=True)
        b.poly([(x0, 1.75, .96), (x1, 1.75, .96), (x1, 1.95, .95), (x0, 1.95, .95)], "toile", toile, deux=True)


def antenne_radio(b, l=3.0, p=2.6):
    b.boite(l, p, 2.6, "enduit", CREM, [fen(.7, .95, .7, .95, **MOD), por(l / 2, .9, 2.0, c="7a2f2a", fer=False), fen(l - .7, .95, .7, .95, **MOD)], [], rang(2, .7, .95, p, h=.95, **MOD), rang(2, .7, .95, p, h=.95, **MOD))
    b.bloc((0, .1, -p / 2), (l + .1, .3, p + .1), "beton", BET2, sans=(2,))
    acrotere(b, l, p, 2.6, "3f7a66")
    b.treillis(.75, .06, 2.6, 8.6, 9, "a8332a", .05, z=-p / 2)
    b.rond((0, 8.5, -p / 2), .03, .02, .9, "metal", "d9d4c8", 6, .6)
    b.boule((0, 9.45, -p / 2), .09, "lumiere", "ff3a2a", .5, n=8)


def voiture(b, p, c="3f6a4a", rot=0., haut="8a6844"):
    s = Bat(b.L)
    s.bloc((0, .55, .0), (.72, .30, 1.9), "metal", c, g=.6)
    s.bloc((0, .68, .58), (.56, .28, .75), "metal", c, g=.6)
    s.bloc((0, .66, .97), (.50, .34, .05), "metal", "c9ccd0", g=.9)
    s.bloc((0, 1.0, -.35), (.74, .62, 1.0), "vitre", "2f3a3c", g=.6)
    s.bloc((0, 1.34, -.35), (.84, .08, 1.15), "enduit", haut)
    s.bloc((0, .78, -.35), (.78, .22, 1.04), "metal", c, g=.6)
    for sg in (-1, 1):
        for z in (.62, -.62):
            s.roue((sg * .40, .28, z), .28, (1, 0, 0), .10, "1d1c1c", 8, "enduit", .22)
            s.bloc((sg * .42, .60, z), (.18, .05, .68), "metal", "1f2426", g=.6)
        s.bloc((sg * .42, .36, 0), (.14, .05, .75), "metal", "1f2426", g=.5)
        s.boule((sg * .24, .72, 1.0), .085, "lumiere", "ffe6b0", .7, n=10)
    t = tourner(0, rot, 0).T
    for m in s.b:
        m["v"], m["n"] = m["v"] @ t + np.asarray(p, float), m["n"] @ t
        b.b.append(m)


def garage(b, l=4.8, p=3.6):
    b.boite(l, p, 2.7, "brique", "9a4e3a", [por(1.6, 2.2, 2.2, porte="ouverte", linteau="c9bea6", seuil=False), fen(3.7, .85, 1.3, 1.2, **MOD)], rang(3, .9, .9, l, h=1.0, **MOD), rang(2, .8, .9, p, h=1.0, **MOD), rang(2, .8, .9, p, h=1.0, **MOD))
    b.bloc((0, 2.62, -p / 2), (l + .08, .36, p + .08), "enduit", CREM)
    acrotere(b, l, p, 2.8, CREM)
    b.bloc((.3, 3.05, -p * .5), (1.7, .5, 1.2), "vitre", "7d8f92", g=.5)
    b.bloc((1.7, 3.05, -p * .3), (.45, .5, .45), "metal", "5a6066", g=.4)
    b.bloc((-.8, 2.78, .10), (1.5, .36, .08), "metal", "a8332a", g=.4)
    if b.L < 2:
        for i in range(5):
            b.bloc((-1.3 + i * .25, 2.78, .15), (.13, .18, .02), "enduit", "f0e6cc")
    voiture(b, (-1.5, 0, 1.0), "3f6a4a", -28)
    b.bloc((1.6, .62, .85), (.36, 1.15, .28), "metal", "a8332a", g=.6)                                       # la pompe à essence
    b.bloc((1.6, .9, 1.0), (.24, .26, .03), "enduit", "f0e6cc")
    b.boule((1.6, 1.38, .85), .17, "lumiere", "fff0d0", .6, n=12)
    b.bloc((1.6, .05, .85), (.8, .12, .6), "beton", BET)


def aerodrome(b, l=5.4, p=3.6):
    c = "cfc6a8"
    n = [14, 8, 6][b.L]
    a = np.linspace(0, np.pi, n + 1)
    H, R = 1.0, l / 2
    pt = lambda t, z, r=R: np.array([-np.cos(t) * r, H + np.sin(t) * r * .82, z])
    for i in range(n):
        q = [pt(a[i], .12), pt(a[i + 1], .12), pt(a[i + 1], -p - .12), pt(a[i], -p - .12)]
        q = [q[1], q[0], q[3], q[2]]
        nn = [_u(np.array([-np.cos(t) * .82, np.sin(t), 0])) for t in (a[i + 1], a[i], a[i], a[i + 1])]
        s0, s1 = a[i] * R, a[i + 1] * R
        nr = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0]))
        F_ = [(0, 1, 2), (0, 2, 3)] if nr @ nn[0] > 0 else [(0, 2, 1), (0, 3, 2)]
        U = [(.12, s1), (.12, s0), (-p - .12, s0), (-p - .12, s1)]
        b.brut(q, nn, F_, "tole", "a3aeb4", U, .4)
        b.brut(np.array(q) * (1, 1, 1) - np.array(nn) * .06, -np.array(nn), [f[::-1] for f in F_], "tole", "6a7276", U, .2)
        for z, sg in ((0, 1), (-p, -1)):
            w = [pt(a[i], z, R - .02), np.array([0, H, z]), pt(a[i + 1], z, R - .02)]
            b.poly(w if sg > 0 else w[::-1], "planche", c)
    b.boite(l - .04, p, H, "planche", c, [por(l / 2, 3.2, .99, porte="ouverte", seuil=False)], [], [fen(p * f, .25, .7, .6, **MOD) for f in (.3, .7)], [fen(p * f, .25, .7, .6, **MOD) for f in (.3, .7)])
    b.poly([(-1.6, .02, .03), (1.6, .02, .03), (1.6, 2.35, .03), (-1.6, 2.35, .03)], "enduit", "14110f")
    for s in (-1, 1):
        for i in range(2):
            b.bloc((s * (1.85 + .28 * i), 1.18, .10 + .05 * i), (.8, 2.3, .05), "planche", "3f7a5a")
    b.bloc((0, 2.75, .05), (.9, .5, .05), "vitre", "3d4a50", g=.5)
    # le biplan devant la porte
    y, z, r = .75, 1.0, "a8332a"
    b.rond((0, y, z + .75), .24, .20, .35, "metal", "8a8f94", 12, .7, axe=(0, 0, 1), bas=True)
    b.rond((0, y, z + .75), .25, .10, 2.1, "enduit", r, 12, .3, axe=(0, .08, -1), galbe=[(0, .25), (.4, .23), (1, .08)])
    for dy in (-.18, .62):
        b.bloc((0, y + dy, z + .35), (3.2, .05, .58), "enduit", "e6dcc4")
        for s in (-1, 1):
            b.bloc((s * 1.35, y + dy, z + .35), (.35, .055, .585), "enduit", r)
    for s in (-1.1, -.3, .3, 1.1):
        for dz in (.12, .55):
            b.barre((s, y - .15, z + dz), (s, y + .6, z + dz), .035, .035, c="8a6038")
    b.bloc((0, y + .15, z - 1.25), (1.0, .04, .34), "enduit", "e6dcc4")
    b.bloc((0, y + .38, z - 1.28), (.04, .5, .36), "enduit", r)
    b.barre((-.62, y + .1, z + 1.12), (.62, y - .1, z + 1.12), .10, .03, c="7a5232", cote=(0, 0, 1))
    for s in (-.35, .35):
        b.barre((s * .5, y - .15, z + .5), (s, .22, z + .5), .04, .04, "metal", FER)
        b.roue((s, .22, z + .5), .22, (1, 0, 0), .07, "1d1c1c", 0, "enduit", .5)
    b.rond((l / 2 + .25, 0, .3), .04, .03, 3.6, "metal", "e6e0d2", 8, .5)                                       # la manche à air
    for i, cc in enumerate(("a8332a", "f0ead8", "a8332a")):
        b.rond((l / 2 + .25 + .26 * i, 3.45 - .03 * i, .3), .16 - .03 * i, .13 - .03 * i, .26, "enduit", cc, 10, axe=(1, -.12, 0), haut=False)


def usine_engrais(b, l=6.2, p=4.6):
    b.dalle(l, p, h=.12, mat="beton", c=BET2, bord=BET2)
    b.boite(3.0, 2.6, 2.4, "brique", "9a4e3a", [fen(.6, .8, .7, 1.0, **MOD), por(1.55, .9, 1.95, c="4a5a62", fer=False), fen(2.45, .8, .7, 1.0, **MOD)], [], rang(2, .7, .8, 2.6, h=1.0, **MOD), [], x=-1.4, z=-.6, y0=.1, pignon=1.1, axe="z")
    b.toit2(3.0, 2.6, 2.5, 1.1, "tole", "6f7f8c", x=-1.4, z=-.6, axe="z", deb=.2, cote=.2)
    b.bloc((-1.4, 3.0, -.57), (.55, .45, .05), "vitre", "3d4a50", g=.5)
    for x, z, r, h in ((.7, -3.4, .42, 7.2), (1.75, -3.6, .32, 5.4), (2.45, -2.9, .45, 4.0)):                 # les colonnes
        b.rond((x, .1, z), r * 1.25, r * 1.25, .25, "beton", BET)
        b.rond((x, .1, z), r, r, h, "metal", "dfe3e4", g=.7, haut=False)
        b.boule((x, h + .1, z), r, "metal", "dfe3e4", .7, demi=True, aplati=.6, n=[20, 12, 8][b.L])
        for y in (.35, .62, .88) if b.L < 2 else (.62,):
            b.rond((x, h * y, z), r * 1.5, r * 1.5, .07, "metal", "7f8a94", g=.5, bas=True)
            b.rond((x, h * y + .5, z), r * 1.5, r * 1.5, .04, "metal", "7f8a94", g=.5, haut=False)
    for y, x0, x1, z0, z1 in ((4.4, .7, 1.75, -3.4, -3.6), (3.2, 1.75, 2.45, -3.6, -2.9), (2.2, -.2, .7, -2.0, -3.4), (6.2, .7, 1.75, -3.4, -3.6)):
        b.barre((x0, y, z0), (x1, y - .5, z1), .12, .12, "metal", "d0a03c", g=.5)
    b.boule((1.75, 1.35, -1.1), .85, "metal", "e0d8c0", .5, n=[22, 14, 8][b.L])                                 # la sphère d'ammoniac
    b.rond((1.75, 1.32, -1.1), .87, .87, .10, "metal", "3f7a5a", g=.5, haut=False)
    for i in range(6):
        a = i / 6 * 2 * np.pi
        b.barre((1.75 + .8 * np.sin(a), .1, -1.1 + .8 * np.cos(a)), (1.75 + .8 * np.sin(a), 1.3, -1.1 + .8 * np.cos(a)), .07, .07, "metal", "7f8a94", g=.5)
    for i in range(6 if b.L < 2 else 3):
        ballot(b, (-.1 + .5 * (i % 3), .12 + .24 * (i // 3), -.05), (.46, .28, .34), "e6ddc4", 8 * i)


def laboratoire(b, l=5.0, p=4.0):
    f = lambda W, n, y=(.95, 2.75): [fen((i + .5) / n * W, a, .75, 1.15, **MOD) for a in y for i in range(n)]
    av = [t for t in f(l, 5) if not (t["y"] < 1 and 1.8 < t["x"] < 3.2)]
    b.boite(l, p, 4.4, "enduit", CREM, [por(l / 2, 1.1, 2.1, c="3f7a66", mat="vitre", fer=False), *av], f(l, 5), f(p, 4), f(p, 4))
    b.bloc((0, .1, -p / 2), (l + .1, .3, p + .1), "beton", BET2, sans=(2,))
    b.bloc((0, 2.45, -p / 2), (l + .06, .12, p + .06), "enduit", BET)
    acrotere(b, l, p, 4.4, "e0d9c6")
    b.bloc((0, 2.42, .6), (1.7, .14, 1.2), "enduit", "e6e0d2")
    for s in (-.7, .7):
        b.rond((s, 0, 1.08), .05, .05, 2.36, "metal", "cfd4d6", 8, .7)
    b.bloc((0, 2.95, .10), (.62, .62, .08), "enduit", "f4f1e8")
    for t in ((.40, .13, .03), (.13, .40, .03)):
        b.bloc((0, 2.95, .16), t, "lumiere", "3aa06a")
    q = [(-1.3, 4.45, -1.0), (1.3, 4.45, -1.0), (1.3, 4.45, -3.0), (-1.3, 4.45, -3.0)]                           # la serre du toit
    w = [(-.9, 5.4, -1.5), (.9, 5.4, -1.5), (.9, 5.4, -2.5), (-.9, 5.4, -2.5)]
    for i in range(4):
        j = (i + 1) % 4
        b.poly([q[i], q[j], w[j], w[i]], "vitre", "4a7078", .6)
    b.poly(w, "vitre", "4a7078", .6)


def centrale_nucleaire(b, l=8.2, p=6.2):
    b.dalle(l, p, h=.12, mat="beton", c="a3a19b", bord=BET2)
    for x, z, e in ((.0, -4.35, 1.05), (2.55, -3.5, .92)):                                                     # les tours de refroidissement
        g = [(0, 1.55), (.2, 1.30), (.45, 1.08), (.7, 1.0), (.88, 1.04), (1, 1.10)]
        g = [(t, r * e) for t, r in g]
        n = [30, 18, 10][b.L]
        b.rond((x, .75 * e, z), 1, 1, 6.6 * e, "beton", "cfcdc5", n, haut=False, galbe=g)
        b.rond((x, .75 * e + 6.6 * e * .55, z), 1, 1, 6.6 * e * .45, "beton", "6f6d68", n, haut=False, dedans=True, galbe=[(0, 1.0 * e), (.6, .98 * e), (1, 1.06 * e)])
        b.rond((x, 5.9 * e, z), 1.0 * e, 1.0 * e, .02, "enduit", "1b2226", n)
        for i in range([16, 10, 0][b.L]):
            a = i / [16, 10, 1][b.L] * 2 * np.pi
            u = np.array([np.sin(a), 0, np.cos(a)])
            c0 = np.array([x, .1, z])
            v_ = np.array([np.sin(a + .15), 0, np.cos(a + .15)])
            b.barre(c0 + u * 1.66 * e, c0 + v_ * 1.54 * e + Y * .75 * e, .07, .07, "beton", BET)
            b.barre(c0 + v_ * 1.66 * e, c0 + u * 1.54 * e + Y * .75 * e, .07, .07, "beton", BET)
        b.rond((x, .05, z), 1.35 * e, 1.35 * e, .5, "enduit", "2a3438", n)
    x = -2.6                                                                                                 # l'enceinte du réacteur
    b.rond((x, .1, -2.6), 1.25, 1.25, 2.3, "beton", "e0d8c0", haut=False)
    b.boule((x, 2.4, -2.6), 1.25, "beton", "e0d8c0", demi=True, aplati=.85, n=[28, 16, 10][b.L])
    b.rond((x, 2.2, -2.6), 1.28, 1.28, .22, "enduit", "3f7a5a", haut=False)
    f = [fen(.5 + i * .72, .9, .55, .85, **MOD) for i in range(4)]
    b.boite(4.2, 1.7, 2.2, "enduit", "d9d8d2", [*f, por(3.6, .85, 1.95, c="4a6a84", fer=False)], [], [], [fen(.85, .9, .7, .85, **MOD)], x=-1.2, z=-.15, y0=.1)
    b.bloc((-1.2, 2.2, -1.0), (4.28, .30, 1.78), "enduit", "3f7a5a")
    acrotere(b, 4.2, 1.7, 2.33, "d9d8d2", x=-1.2, z=-.15, h=.2)
    b.barre((-2.2, 2.6, -1.0), (-2.4, 2.9, -1.9), .22, .22, "metal", "aeb6ba", g=.6)


def usine_puces(b, l=6.2, p=4.2):
    b.boite(l, p, 2.6, "enduit", "dfe2e2", [fen(1.45, .7, 2.2, 1.1, cadre="7d9aa0"), por(l * .55, 1.2, 2.1, c="7d9aa0", mat="vitre", fer=False), fen(l - 1.25, .7, 1.9, 1.1, cadre="7d9aa0")], [fen(l / 2, .7, 4.4, 1.1, cadre="7d9aa0")], [fen(p / 2, .7, 2.6, 1.1, cadre="7d9aa0")], [fen(p / 2, .7, 2.6, 1.1, cadre="7d9aa0")])
    b.bloc((0, 2.25, -p / 2), (l + .06, .16, p + .06), "enduit", "33757f")
    b.bloc((0, .1, -p / 2), (l + .1, .3, p + .1), "beton", BET2, sans=(2,))
    acrotere(b, l, p, 2.6, "eceeed")
    for i in range(3):                                                                                         # les groupes de froid
        x = -1.9 + i * 1.9
        b.bloc((x, 2.95, -p * .68), (1.25, .7, .95), "tole", "d3d8da", g=.4)
        for s in (-.3, .3):
            b.rond((x + s, 3.3, -p * .68), .24, .24, .08, "metal", "4a5258", 14, .4, c_haut="15191c")
    for z in (-.5, -.85, -1.2):
        b.barre((-l / 2 + .4, 2.72, z), (l / 2 - .4, 2.72, z), .10, .10, "metal", "cfd6da", g=.7)
    for x in (l / 2 + .05, l / 2 - .55):
        z = .55 if x > l / 2 else .7
        b.rond((x, 0, z), .3, .3, 1.75, "metal", "eceff0", g=.7, haut=False)
        b.boule((x, 1.75, z), .3, "metal", "eceff0", .7, demi=True, n=[18, 10, 8][b.L])
        b.rond((x, .9, z), .31, .31, .10, "metal", "33757f", haut=False)
    b.bloc((.35, 2.35, .45), (1.7, .10, .9), "enduit", "eceeed")


def champ_solaire(b, l=6.4, p=4.0):
    k = 4
    for i in range(k):
        z = -.45 - i * p / k
        a, c, h = .95, .28, 1.05
        q = [(-l / 2, c, z + .42), (l / 2, c, z + .42), (l / 2, h, z - .38), (-l / 2, h, z - .38)]
        b.poly(q, "solaire", "c3ccd2", .8)
        b.poly([x for x in q[::-1]], "metal", "8a9298", .4)
        n = np.array([0, .74, .67])
        for u, w in ((0, 1), (3, 2)):
            b.barre(q[u], q[w], .05, .05, "metal", "c3ccd2", g=.7)
        for x in np.linspace(-l / 2, l / 2, 6 if b.L < 2 else 3):
            b.barre((x, c, z + .42), (x, h, z - .38), .05, .05, "metal", "c3ccd2", cote=n, g=.7)
            b.barre((x * .97, 0, z - .1), (x * .97, .72, z - .06), .06, .06, "metal", "7f888e", g=.5)
    b.bloc((l / 2 - .3, .5, .35), (.6, 1.0, .5), "enduit", "dcd6c2", sans=(2,))
    b.bloc((l / 2 - .3, .5, .62), (.4, .8, .04), "metal", "3f7a66", g=.4)


def centre_spatial(b, l=7.6, p=7.4):
    b.dalle(l, p, h=.14, mat="beton", c="a3a19b", bord=BET2)
    x, z = .3, -4.0
    b.bloc((x, .4, z + .3), (2.8, .6, 2.6), "beton", BET, sans=(2,))                                             # le pas de tir et sa fosse
    b.poly([(x - .8, .71, z + 1.2), (x + .8, .71, z + 1.2), (x + .8, .71, z - .3), (x - .8, .71, z - .3)], "enduit", "14181c")
    b.treillis(.52, .52, .6, 11.2, 12, "a8432f", .07, x=x, z=z - 1.4)
    b.bloc((x, 11.3, z - 1.4), (1.3, .35, 1.3), "metal", "8a949a", g=.5)
    b.rond((x, 11.45, z - 1.4), .04, .02, .8, "metal", "d9d4c8", 6, .6)
    b.boule((x, 12.3, z - 1.4), .09, "lumiere", "ff3a2a", .5, n=8)
    for y in (3.4, 6.2, 9.0):
        b.barre((x, y, z - .9), (x, y, z + .05), .5, .28, "metal", "8a949a", cote=(0, 1, 0), g=.5)
    b.boite(2.3, 1.7, 2.0, "enduit", CREM, [fen(.95, .7, 1.3, .8, **MOD), por(1.9, .6, 1.8, c="33506a", fer=False)], [], [fen(.85, .7, 1.0, .8, **MOD)], [], x=-l / 2 + 1.35, z=-.5, y0=.1)
    b.bloc((-l / 2 + 1.35, 2.05, -1.35), (2.38, .24, 1.78), "enduit", "33757f")
    acrotere(b, 2.3, 1.7, 2.12, CREM, x=-l / 2 + 1.35, z=-.5, h=.18)
    b.boule((-l / 2 + 1.1, 2.2, -1.4), .36, "enduit", "eceeed", demi=True, n=14)
    for X, Z in ((l / 2 - 1.0, -.95), (l / 2 - 1.1, -2.55)):
        b.boule((X, 1.25, Z), .62, "metal", "e6e8e8", .6, n=[20, 12, 8][b.L])
        for i in range(5):
            a = i / 5 * 2 * np.pi
            b.barre((X + .55 * np.sin(a), .1, Z + .55 * np.cos(a)), (X + .52 * np.sin(a), 1.1, Z + .52 * np.cos(a)), .06, .06, "metal", "7f8a94", g=.5)
        b.barre((X - .5, .35, Z), (x + 1.35, .35, z + .8), .08, .08, "metal", "cfd6da", g=.6)
    for i in range(4 if b.L < 2 else 0):
        b.bloc((-1.2 + i * .75, .17, -.5), (.42, .02, .12), "enduit", "d9b45c", (0, 0, 0))


def fusee(b):
    """La fusée debout sur son pas de tir."""
    b.rond((0, .75, 0), .42, .42, 6.2, "metal", "eceae4", g=.6, haut=False)
    b.rond((0, 6.95, 0), .42, .0, 1.5, "metal", "eceae4", g=.6, haut=False, galbe=[(0, .42), (.4, .33), (.8, .15), (1, .02)])
    for y, c in ((1.2, "2b2f33"), (3.6, "a8332a"), (6.4, "2b2f33")):
        b.rond((0, y, 0), .425, .425, .35, "metal", c, g=.6, haut=False)
    for s in (0, 1, 2, 3):
        a = s * np.pi / 2 + np.pi / 4
        e = np.array([np.sin(a), 0, np.cos(a)])
        b.poly([e * .4 + Y * .55, e * .95 + Y * .30, e * .95 + Y * .9, e * .4 + Y * 1.9], "metal", "a8332a", .5, deux=True)
        b.rond(e * .2 + Y * .30, .16, .10, .45, "metal", "5a6066", 10, .6)
    b.boule((0, 5.6, .38), .13, "vitre", "3d4a50", .8, n=10)


def parabole(b, p, r=.5, d=(-.5, .7, .6)):
    p, d = np.asarray(p, float), _u(np.asarray(d, float))
    b.rond(p, .06, .05, .5, "metal", "aeb6ba", 8, .5)
    o = p + Y * .55
    b.rond(o, .05, r, r * .34, "enduit", "eceeed", [18, 12, 8][b.L], galbe=[(0, .05), (.25, r * .55), (1, r)], axe=d, haut=False)
    b.rond(o + d * .02, .05, r * .98, r * .33, "enduit", "d3d8da", [18, 12, 8][b.L], galbe=[(0, .05), (.25, r * .54), (1, r * .98)], axe=d, haut=False, dedans=True)
    b.barre(o, o + d * r * .8, .03, .03, "metal", "7f888e", g=.5)
    b.boule(o + d * r * .8, .05, "metal", "3a4046", .5, n=6)


def verre_et_dalles(b, l, p, y0, n, e, c="8fa3aa", x=0., z=0., dalle="dfe2e2", ep=.22, deb=.10):
    """Des étages de mur-rideau entre leurs dalles."""
    for i in range(n):
        y = y0 + i * e
        for a, q in (((x - l / 2, z), (x + l / 2, z)), ((x + l / 2, z), (x + l / 2, z - p)), ((x + l / 2, z - p), (x - l / 2, z - p)), ((x - l / 2, z - p), (x - l / 2, z))):
            b.poly([(a[0], y, a[1]), (q[0], y, q[1]), (q[0], y + e, q[1]), (a[0], y + e, a[1])], "verre", c, .6)
        b.bloc((x, y + e - ep / 2, z - p / 2), (l + deb * 2, ep, p + deb * 2), "enduit", dalle)


def centre_calcul(b, l=5.0, p=4.2):
    b.bloc((0, .1, -p / 2), (l + .2, .3, p + .2), "beton", BET2, sans=(2,))
    verre_et_dalles(b, l, p, .2, 4, 1.25, "4a6a78", dalle="33424c", ep=.26, deb=.03)
    b.bloc((-.6, 1.15, .06), (1.2, 2.0, .14), "vitre", "a9c0c6", g=.6)
    b.bloc((-.6, 2.25, .4), (1.6, .10, .8), "metal", "aeb6ba", g=.5)
    for s in (-1, 1):
        for z in (0, -p):
            b.bloc((s * l / 2, 2.7, z), (.2, 5.0, .2), "metal", "6a8088", g=.5)
    y = 5.2
    acrotere(b, l, p, y, "4a5c66")
    parabole(b, (-1.6, y, -1.2), .55)
    parabole(b, (-.6, y, -2.6), .42, (.4, .7, .6))
    b.rond((1.3, y, -p * .6), .22, .13, 3.6, "enduit", "eceeed", [14, 10, 6][b.L])
    for h, r in ((2.1, .5), (2.8, .42)):
        b.rond((1.3, y + h, -p * .6), r * .7, r, .16, "metal", "aeb6ba", [16, 10, 8][b.L], .5, bas=True)
        for i in range([6, 4, 0][b.L]):
            a = i / [6, 4, 1][b.L] * 2 * np.pi
            b.bloc((1.3 + np.sin(a) * r * .95, y + h + .02, -p * .6 + np.cos(a) * r * .95), (.12, .34, .10), "enduit", "d9cfb0", (0, np.degrees(a), 0))
    b.rond((1.3, y + 3.6, -p * .6), .06, .03, 1.9, "metal", "a8332a", 8, .5)
    b.boule((1.3, y + 5.5, -p * .6), .08, "lumiere", "ff3a2a", .5, n=8)


def feuillage_etage(b, l, p, y, n, x=0., z=0., graine=1, part=1.):
    r = np.random.default_rng(graine)
    k = max(1, int(n * [1, .7, .4][b.L]))
    for i in range(k):
        t = (i + .5) / n * (n / k)
        for a, q in (((-l / 2, .08), (l / 2, .08)), ((l / 2 + .08, 0), (l / 2 + .08, -p)), ((-l / 2 - .08, -p), (-l / 2 - .08, 0))):
            if r.uniform() < part:
                w = np.array([x + a[0] + (q[0] - a[0]) * t, y, z + a[1] + (q[1] - a[1]) * t])
                long = abs(q[0] - a[0]) / k * .55
                b.verdure(w, (max(long, .12), .24, max(abs(q[1] - a[1]) / k * .55, .12)), n=54, taille=.19, graine=graine * 31 + i)


# ------------------------------------------------------------------ Le futur
def ferme_verticale(b, l=4.6, p=4.2, n=6, e=1.3):
    b.bloc((0, .1, -p / 2), (l + .2, .3, p + .2), "beton", BET, sans=(2,))
    b.boite(l, p, 1.2, "enduit", "eceeed", [por(l / 2, 1.1, 1.15, c="3f7a5a", mat="vitre", fer=False, seuil=False)], y0=.2)
    b.bloc((0, 1.2, .02), (1.15, 2.05, .06), "vitre", "3f7a5a", g=.6)
    verre_et_dalles(b, l, p, .9, n, e, "8fc3b8", dalle="f0f2f0", ep=.16, deb=.16)
    for i in range(n):
        feuillage_etage(b, l, p, .9 + i * e + .10, 6, graine=i + 1)
        if b.L == 0:                                                                                     # les rampes de lumière rose
            b.bloc((0, .9 + i * e + .98, -.05), (l * .9, .03, .03), "lumiere", "e08ac0")
    y = .9 + n * e
    acrotere(b, l, p, y, "f0f2f0", h=.3)
    b.poly([(-l / 2 + .25, y + .28, -.25), (l / 2 - .25, y + .28, -.25), (l / 2 - .25, y + .55, -p + .25), (-l / 2 + .25, y + .55, -p + .25)], "solaire", "9fc0c6", .8)
    for s in (-1, 1):
        b.bloc((s * 1.6, .28, .45), (1.1, .4, .5), "beton", BET, sans=(2,))
        b.verdure((s * 1.6, .6, .45), (.5, .22, .22), n=60, taille=.18, graine=9 + s)


def centrale_fusion(b, l=8.2, p=5.8):
    b.dalle(l, p, h=.14, mat="beton", c="b3b1ab", bord=BET2)
    x, z = 1.15, -3.0
    n = [40, 24, 12][b.L]
    b.rond((x, .1, z), 2.65, 2.5, .75, "enduit", "e6e8e8", n)
    b.rond((x, .8, z), 2.12, 2.12, 1.7, "metal", "c9ced2", n, .6, haut=False)
    b.rond((x, 1.45, z), 2.16, 2.16, .42, "lumiere", "7a86ff", n, .5, haut=False)
    for i in range([24, 14, 0][b.L]):
        a = i / [24, 14, 1][b.L] * 2 * np.pi
        b.bloc((x + 2.2 * np.sin(a), 1.65, z + 2.2 * np.cos(a)), (.13, 1.7, .22), "metal", "b87a4a" if i % 3 == 0 else "aab2b8", (0, np.degrees(a), 0), g=.7)
    b.rond((x, 2.5, z), 2.42, 2.30, .28, "enduit", "f2f3f2", n, bas=True)
    b.rond((x, 2.78, z), 2.1, .55, .55, "metal", "e0e4e6", n, .7, galbe=[(0, 2.1), (.6, 1.4), (1, .55)])
    for r in (1.9, 1.35, .9):
        b.rond((x, 2.80 + (2.1 - r) * .30, z), r, r - .03, .05, "metal", "aab2b8", n, .6, haut=False)
    b.rond((x, 3.3, z), .48, .42, .45, "lumiere", "8a96ff", [20, 12, 8][b.L])
    b.rond((x, 3.75, z), .5, .46, .10, "metal", "e0e4e6", [20, 12, 8][b.L], .7, bas=True)
    b.boite(2.3, 2.0, 2.1, "enduit", "eceeed", [fen(.7, .75, .9, .9, cadre="4a50a0"), por(1.7, .8, 1.9, c="5058b0", mat="vitre", fer=False)], [], [fen(1, .75, 1.2, .9, cadre="4a50a0")], [], x=-2.75, z=-1.0, y0=.1)
    b.bloc((-2.75, 2.1, -2.0), (2.4, .26, 2.1), "enduit", "4a50a0")
    acrotere(b, 2.3, 2.0, 2.2, "eceeed", x=-2.75, z=-1.0, h=.16)
    b.barre((-1.6, 1.1, -2.6), (-.9, 1.1, -2.8), .4, .4, "metal", "aab2b8", g=.6)
    b.verdure((-2.8, .3, -.5), (.9, .22, .2), n=50, taille=.18)


def tour_jardin(b, l=4.4, p=4.0, n=9, e=1.55, graine=1, c="8fa9b3", dalle="e6e8e6", arbre=True):
    b.bloc((0, .1, -p / 2), (l + .3, .3, p + .3), "beton", BET, sans=(2,))
    r = np.random.default_rng(graine)
    q = l
    for i in range(n):
        q = l if i < n - 2 else l - .5 * (i - n + 3)
        verre_et_dalles(b, q, p - (l - q), .2 + i * e, 1, e, c, z=-(l - q) / 2, dalle=dalle, ep=.20, deb=.26 if i % 1 == 0 else .1)
        y = .2 + (i + 1) * e
        if i < n - 1:
            feuillage_etage(b, q + .25, p - (l - q) + .2, y + .06, 4, z=-(l - q) / 2 + .10, graine=graine * 17 + i, part=.62)
    b.bloc((0, 1.15, .06), (1.2, 1.9, .10), "vitre", "eceeed", g=.6)
    y = .2 + n * e
    b.poly([(-q / 2, y + .02, 0), (q / 2, y + .02, 0), (q / 2, y + .02, -p), (-q / 2, y + .02, -p)], "jardin", "4f7a38") if False else None
    for i in range(5 if arbre else 0):                                                                    # le jardin du toit
        a = i * 1.35
        X, Z = np.cos(a) * q * .25, -p / 2 + np.sin(a) * p * .2
        b.rond((X, y, Z), .06, .04, .7, "planche", "6e4f36", 6)
        b.verdure((X, y + 1.0, Z), (.62, .5, .62), n=110, taille=.24, graine=i + graine * 3)
    if b.L < 2:
        for s in (-1, 1):
            b.bloc((s * 1.7, .3, .55), (.9, .4, .45), "beton", BET, sans=(2,))
            b.verdure((s * 1.7, .62, .55), (.42, .22, .2), n=44, taille=.18, graine=5 + s)


CITES = {
    "monastere": (monastere, {}), "chateau_fort": (chateau_fort, {}), "draperie": (draperie, {}), "hotel_de_ville": (hotel_de_ville, {}), "universite": (universite, {}), "cathedrale": (cathedrale, {}), "halle": (halle, {}), "hotel_dieu": (hotel_dieu, {}), "nitriere": (nitriere, {}), "bombarde": (bombarde, {}),
    "houillere": (houillere, {}), "houillere_roue": (houillere_roue, {}), "pompe_a_feu": (pompe_a_feu, {}), "pompe_a_feu_balancier": (pompe_a_feu_balancier, {}), "pompe_a_feu_tige": (pompe_a_feu_tige, {}), "observatoire": (observatoire, {}), "haut_fourneau_coke": (haut_fourneau_coke, {}), "atelier_machines": (atelier_machines, {}),
    "filature": (filature, {}), "gare": (gare, {}), "hopital": (hopital, {}), "cabinet_physique": (cabinet_physique, {}), "bureau_telegraphe": (bureau_telegraphe, {}), "acierie": (acierie, {}), "puits_petrole": (puits_petrole, {}), "puits_petrole_balancier": (puits_petrole_balancier, {}), "halle_dynamos": (halle_dynamos, {}),
    "maison_ouvriere": (maison_ouvriere, {}), "maison_ouvriere2": (maison_ouvriere, V(graine=2, c="7d4438", porte="33506a", bow=True)), "maison_ouvriere3": (maison_ouvriere, V(graine=3, c="9a5a40", porte="7a2f2a", n=3)), "maison_ouvriere4": (maison_ouvriere, V(graine=4, c="a08a6a", porte="46584c", toit="6a4a40")), "maison_ouvriere5": (maison_ouvriere, V(graine=5, c="84402f", porte="2f4a3a", bow=True, l=4.7)), "maison_ouvriere6": (maison_ouvriere, V(graine=6, c="8f5644", porte="5a3a5a", n=3, bow=True)),
    "centrale_electrique": (centrale_electrique, {}), "fonderie_aluminium": (fonderie_aluminium, {}), "hangar_tracteurs": (hangar_tracteurs, {}), "antenne_radio": (antenne_radio, {}), "garage": (garage, {}), "aerodrome": (aerodrome, {}), "usine_engrais": (usine_engrais, {}), "laboratoire": (laboratoire, {}),
    "immeuble": (immeuble, {}), "immeuble2": (immeuble, V(n=6, c="b8a890", base="8f8068", balcon=True, toile="a8432c", graine=2)), "immeuble3": (immeuble, V(n=8, c="d8d3c4", base="aab0ae", balcon=True, toile=None, graine=3)), "immeuble4": (immeuble, V(n=5, c="a8705a", base="cfc6b2", toile="33679a", graine=4)), "immeuble5": (immeuble, V(n=7, c="a9b3b0", base="7f8a88", balcon=True, toile="c99a3a", graine=5)), "immeuble6": (immeuble, V(n=6, c="d2bfa0", base="a08a6a", toile="7a3a4a", graine=6)),
    "centrale_nucleaire": (centrale_nucleaire, {}), "usine_puces": (usine_puces, {}), "champ_solaire": (champ_solaire, {}), "centre_spatial": (centre_spatial, {}), "fusee": (fusee, {}), "centre_calcul": (centre_calcul, {}), "ferme_verticale": (ferme_verticale, {}), "centrale_fusion": (centrale_fusion, {}),
    "tour_jardin": (tour_jardin, {}), "tour_jardin2": (tour_jardin, V(graine=2, n=8, c="a3b0a8", dalle="d8cfb8")), "tour_jardin3": (tour_jardin, V(graine=3, n=10, l=4.1, c="7f9cae")), "tour_jardin4": (tour_jardin, V(graine=4, n=8, c="9fb8b0", dalle="f2f2ee")),
}


def un_(a):
    return un(a, CITES)


if __name__ == "__main__":
    from prehistoire import main
    main(CITES, un_)
