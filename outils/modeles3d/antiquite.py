"""Les bâtiments de l'Antiquité (dès le bronze) et ce qui se bâtit jusqu'au Moyen Âge. python antiquite.py dossier [noms]"""
from architecture import *
from village import pot, panier

V = dict
BRI, BRI2 = "a86a42", "c08a58"                       # briques crues, cuites
TUI, TUI2 = "94553c", "a8674a"
PAI = "c9a45c"
CAL, CAL2 = "cfc3a6", "b3a68c"                       # calcaire clair, plus gris
GRI = "8f8a80"
NOIR = "15110f"
TERRE_ = ("8a4a2a", "b8693d", "d48e5a")


def amphore(b, p, e=1., graine=1, rot=(0, 0, 0)):
    m = tour_([(.015, 0), (.05, .06), (.13, .30), (.15, .48), (.10, .62), (.045, .70), (.045, .80), (.065, .84)], b.L, terre_cuite(graine, TERRE_, ((.46, .02, "5a2c1a"),)), graine=graine)
    o = [m]
    if b.L < 2:
        for sg in (-1, 1):
            o.append(tige([(sg * .045, .79, 0), (sg * .11, .77, 0), (sg * .125, .66, 0), (sg * .10, .58, 0)], .012, .012, "a85c36", 5))
    b.a.append(poser(tout(*o), p, rot, e))


def jarre(b, p, e=1., graine=1, **k):
    b.a.append(poser(pot(b.L, 1., graine, **k), p, (0, graine * 50, 0), e))


def corbeille(b, p, r=.2, h=.24, graine=1, plein=None):
    b.a.append(poser(panier(b.L, r, h, graine, plein), p))


def ballot(b, p, t=(.5, .3, .34), c="b39a6a", rot=0.):
    f = Forme()
    f.ajoute(bloc((0, t[1] / 2, 0), (t[0] / 2, t[1] / 2, t[2] / 2), min(t) * .38), c)
    m = f.maille([.03, .06, .11][b.L], [700, 220, 60][b.L])
    m["c"] *= (.8 + .3 * bruit(m["v"], 9, 2))[:, None]
    o = [m]
    if b.L < 2:
        for x in (-.28, .28):
            o.append(poser(ligature((0, 0, 0), (1, 0, 0), .001, 1, 1), (0, -9, 0)))
            k = np.linspace(0, 2 * np.pi, 13)
            o.append(tige(np.stack([0 * k + x * t[0], t[1] / 2 + np.sin(k) * (t[1] / 2 + .012), np.cos(k) * (t[2] / 2 + .012)], 1), .012, .012, "6a4a2c", 4))
        o = [x for x in o if x["v"][:, 1].min() > -1]
    b.a.append(poser(tout(*o), p, (0, rot, 0)))


def maison_briques(b, l=4.9, p=4.1, h=2.65, c=BRI, etage=0, auvent=True, porte="6b4428", x=-.55, enduit=False, graine=1):
    """La maison à toit plat : briques, terrasse, dais de paille."""
    m = "enduit" if enduit else "brique"
    v = V(mat="planche", cadre="4a3322", jambage=c, linteau="6a4a30")
    b.boite(l, p, h, m, c, [por(l / 2 + x, .95, 1.95, c=porte, linteau="6a4a30"), fen(l * .82, 1.25, .5, .55, **v)], [fen(l * .3, 1.4, .5, .5, **v)], [fen(p * .4, 1.4, .5, .5, **v)], [fen(p * .32, 1.35, .5, .5, **v), fen(p * .7, 1.35, .5, .5, **v)])
    if b.L < 2:                                                                          # le soubassement, les poutres qui dépassent
        b.bloc((0, .10, -p / 2), (l + .16, .36, p + .16), "taille", GRI, sans=(2,))
        for i in range([9, 5][b.L]):
            z = (i + .5) / [9, 5][b.L]
            b.rond((l * (z - .5), h - .22, -.05), .055, .05, .26, "planche", "6a4a30", 7, axe=(0, 0, 1))
        if enduit:
            b.bloc((0, .45, .01), (l + .01, .5, .02), "enduit", TUI2, sans=(4,))
    ht = h
    if etage:                                                                            # une chambre sur la moitié du toit
        q = l * .52
        b.boite(q, p * .8, 2.0, m, c, [fen(q * .3, .7, .5, .6, **v), fen(q * .7, .7, .5, .6, **v)], [], [fen(p * .4, .7, .5, .6, **v)], [], x=(l - q) / 2 * etage, z=-p * .14, y0=h)
        b.bloc(((l - q) / 2 * etage, h + 2.02, -p * .54), (q + .12, .10, p * .8 + .12), "enduit", rgb(c) * 1.1)
    b.poly([(-l / 2, h, 0), (l / 2, h, 0), (l / 2, h, -p), (-l / 2, h, -p)], "terre", "c2a276")
    for (x0, z0, x1, z1) in ((-l / 2, 0, l / 2, 0), (-l / 2, -p, l / 2, -p), (-l / 2, 0, -l / 2, -p), (l / 2, 0, l / 2, -p)):
        b.barre((x0, h + .13, z0), (x1, h + .13, z1), .17, .32, m, rgb(c) * 1.06, cote=(0, 1, 0))
    if auvent:
        s = -etage if etage else (1 if graine % 2 else -1)
        q, r = l * .24, p * .26
        cx = s * l * .20
        for i in (-1, 1):
            for j in (-1, 1):
                b.rond((cx + i * q, h, -p / 2 + j * r), .05, .045, 1.75 + .16 * (j < 0), "planche", "7a5836", 7)
        b.pan((cx - q - .25, h + 1.70, -p / 2 + r + .28), (cx + q + .25, h + 1.70, -p / 2 + r + .28), (cx + q + .25, h + 1.98, -p / 2 - r - .28), (cx - q - .25, h + 1.98, -p / 2 - r - .28), "paille", PAI, .10)
    jarre(b, (l * .20, h, -p * .82), .8, graine)
    jarre(b, (-l / 2 + .55, 0, .42), .92, graine + 1, pleine="2b1d14")
    jarre(b, (-l / 2 + 1.02, 0, .55), .62, graine + 2)
    b.barre((l * .5 + .12, 0, -p * .72), (l * .5 + .12, h + .75, -p * .52), .05, .05, "planche", "7a5836")   # l'échelle
    b.barre((l * .5 + .12, 0, -p * .60), (l * .5 + .12, h + .75, -p * .40), .05, .05, "planche", "7a5836")
    if b.L == 0:
        for i in range(9):
            t = (i + .7) / 10
            b.barre((l * .5 + .12, t * (h + .75), -p * (.72 - .20 * t)), (l * .5 + .12, t * (h + .75), -p * (.60 - .20 * t)), .04, .04, "planche", "8a6844")


def maison_colombages(b, l=5.0, p=4.0, rdc=2.5, et=2.1, pt=2.3, rez="taille", crep="dccfae", bois="6e4d38", toit=TUI, mat="tuile", axe="x", graine=1, porte="7a4a2a", volets=None, lucarne=False):
    """Rez de pierre, étage à pans de bois en encorbellement, grand toit."""
    d = .28
    vi = V(cadre="5a4230")
    x = -.35 if graine % 2 else .7
    b.boite(l, p, rdc, rez, CAL2, [por(l / 2 + x, 1.0, 2.0, c=porte, claveaux="9a907c", arc=.25), fen(l * .18, 1.0, .75, .85, appui="9a907c", **vi), fen(l * .86, 1.0, .7, .85, appui="9a907c", **vi)], [fen(l * .5, 1.1, .7, .8, **vi)], [fen(p * .5, 1.1, .7, .8, **vi)], [fen(p * .35, 1.1, .7, .8, **vi)])
    L_, P_ = l + d * 2 * (axe == "z") + .1, p + d
    y0 = rdc
    if axe == "x":
        av = [fen(L_ * f, .62, .72, .92, volets=volets, **vi) for f in (.2, .5, .8)]
    else:
        av = [fen(L_ * f, .62, .72, .92, volets=volets, **vi) for f in (.3, .7)]
    murs = []
    z = d
    x0, x1, z1 = -L_ / 2, L_ / 2, z - P_ - .1
    px, pz = (pt, 0) if axe == "x" else (0, pt)
    co = [((x0, z), (x1, z), av, pz), ((x1, z), (x1, z1), [fen((P_ + .1) * .5, .62, .72, .92, **vi)], px), ((x1, z1), (x0, z1), [fen(L_ * .5, .62, .7, .9, **vi)], pz), ((x0, z1), (x0, z), [fen((P_ + .1) * .5, .62, .72, .92, **vi)], px)]
    b.bloc((0, rdc + .06, (z + z1) / 2), (L_ + .06, .20, P_ + .16), "planche", bois)
    for k, (a, c, tr, pi) in enumerate(co):
        P = b.mur(a, c, et, "enduit", crep, tr, y0, pi)
        W = np.hypot(a[0] - c[0], a[1] - c[1])
        n = max(3, int(round(W / .95)))
        t = [(0, .12, 1, .12), (0, .97, 1, .97), (.012, 0, .012, 1), (.988, 0, .988, 1)]
        for i in range(1, n):
            f = i / n
            if not any(q["x"] - q["l"] / 2 - .05 < f * W < q["x"] + q["l"] / 2 + .05 for q in tr):
                t.append((f, 0, f, 1))
        for q in tr:                                                                       # la fenêtre tient entre ses poteaux
            t += [((q["x"] - q["l"] / 2 - .07) / W, 0, (q["x"] - q["l"] / 2 - .07) / W, 1), ((q["x"] + q["l"] / 2 + .07) / W, 0, (q["x"] + q["l"] / 2 + .07) / W, 1), ((q["x"] - q["l"] / 2) / W, .27, (q["x"] + q["l"] / 2) / W, .27)]
        if b.L < 2:
            t += [(.02, .1, 1 / n, .95), (.98, .1, 1 - 1 / n, .95)]
            if k == 0 and b.L == 0:
                for q in tr:
                    a_, c_ = (q["x"] - .3) / W, (q["x"] + .3) / W
                    t += [(a_, .13, c_, .27), (c_, .13, a_, .27)]
        b.pans_de_bois(P, W, 0, et, t, bois)
        if pi:
            b.pans_de_bois(P, W, et, et + pi, [(.5, 0, .5, .95), (.18, .36, .82, .36), (.25, 0, .25, .48), (.75, 0, .75, .48), (.02, .02, .5, .97), (.98, .02, .5, .97)], bois)
    if b.L == 0:                                                                          # les abouts de solives sous l'étage
        for i in range(11):
            b.bloc((x0 + (i + .5) / 11 * L_, rdc - .06, z * .5), (.12, .13, z + .12), "planche", bois)
    b.toit2(L_, P_ + .1, rdc + et, pt, mat, toit, z=z, axe=axe, deb=.34, cote=.26, rive=bois)
    b.cheminee((L_ * .30 if axe == "x" else L_ * .28, rdc + et + pt * .3, z - P_ * .72), pt * .7 + .75, (.62, .5), "taille", CAL2)
    if lucarne and axe == "x":
        b.boite(.9, 1.5, .75, "enduit", crep, [fen(.45, .08, .55, .6, **vi)], y0=rdc + et + .35, x=-L_ * .16, z=z - .35, pignon=.45, axe="z")
        b.toit2(.9, 1.5, rdc + et + 1.10, .45, mat, toit, x=-L_ * .16, z=z - .35, axe="z", deb=.12, cote=.12)
    b.bloc((0, .06, -p / 2), (l + .2, .24, p + .2), "taille", GRI, sans=(2,))
    b.tonneau((-l / 2 + .35, 0, .42), plein="2c5663")
    b.arbuste((l / 2 - .35, 0, .38), .28)


def stele(b):
    b.bloc((0, .10, -.35), (1.5, .20, 1.1), "taille", "b98a5e", sans=(2,))
    b.bloc((0, .29, -.35), (1.15, .20, .8), "taille", "c2946a")
    b.rond((0, .38, -.35), .36, .30, 1.75, "metal", "23262b", [20, 12, 8][b.L], .65, galbe=[(0, .37), (.7, .33), (.92, .27), (1, .10)])
    r = np.random.default_rng(3)
    for i in range([13, 7, 0][b.L]):                                                       # les lois gravées, ligne à ligne
        y = .56 + i * [.075, .14, 1][b.L]
        for j in range(5):
            if r.uniform() < .85:
                a = (j - 2) * .26
                b.barre((np.sin(a) * .365, y, -.35 + np.cos(a) * .365), (np.sin(a + .17) * .365, y + .004, -.35 + np.cos(a + .17) * .365), .028, .008, "metal", "c9b98e", cote=(np.sin(a), 0, np.cos(a)), g=.5)
    b.boule((-.10, 1.76, -.06), .075, "metal", "b8975a", .6, n=8)
    b.boule((.12, 1.70, -.05), .06, "metal", "b8975a", .6, n=8)
    b.verdure((-.62, .06, .25), (.2, .08, .12), n=16, taille=.12)


def pressoir(b):
    b.dalle(3.4, 2.5, h=.10, c="8f8878")
    b.mur((-1.6, -2.2), (1.4, -2.2), 1.9, "taille", CAL2, ep=.3)
    b.bloc((-.1, .95, -2.36), (3.0, 1.9, .3), "taille", CAL2, sans=(5,))
    b.rond((-.35, .10, -1.1), .72, .70, .42, "taille", "a39a88", haut=True)                 # la maie
    b.rond((-.35, .515, -1.1), .60, .60, .02, "enduit", "6e5a3a")
    for i in range([5, 3, 1][b.L]):                                                         # les scourtins empilés
        b.rond((-.35, .52 + i * .13 * 5 / [5, 3, 1][b.L], -1.1), .46, .44, .125 * 5 / [5, 3, 1][b.L], "paille", "b89350", galbe=[(0, .42), (.5, .47), (1, .42)])
    b.barre((-1.45, 1.35, -2.15), (1.75, 1.12, .0), .24, .22, c="7a5232", cote=(0, 1, 0))
    b.bloc((-.35, 1.24, -1.35), (.6, .16, .6), "planche", "6a4528")
    b.rond((1.55, .10, -.12), .26, .24, .55, "taille", "8f897c")                            # le contrepoids
    b.rond((1.55, .62, -.12), .02, .02, .5, "enduit", "c2a36c", 5)
    b.barre((-.35, .40, -.42), (-.35, .34, -.12), .16, .06, "taille", "a39a88", cote=(0, 1, 0))
    jarre(b, (-.35, .08, .10), .66, 2, pleine="6f7a2a")
    amphore(b, (.45, .08, -.25), .95, 3)
    amphore(b, (.82, .08, -.40), .95, 5)
    corbeille(b, (-1.25, .08, -.25), .24, .26, 3, ("2f3a1c", "6b7a34"))


def poulailler(b):
    for x in (-.62, .62):
        for z in (-.25, -1.25):
            b.rond((x, -.1, z), .05, .045, .72, "planche", "6a4a30", 7)
    b.boite(1.5, 1.25, .85, "clin", "8a6238", [por(.45, .42, .55, .08, c=NOIR, porte="ouverte", seuil=False)], z=-.12, y0=.58)
    b.bloc((0, .57, -.75), (1.62, .07, 1.4), "planche", "7a5836")
    b.toit2(1.5, 1.25, 1.43, .55, "paille", PAI, z=-.12, deb=.25, cote=.2)
    b.barre((-.30, .60, -.05), (-.30, .02, .75), .30, .04, c="8a6844", cote=(0, 1, 0))
    if b.L == 0:
        for i in range(5):
            t = (i + .5) / 5
            b.barre((-.44, .64 - .58 * t, -.03 + .8 * t), (-.16, .64 - .58 * t, -.03 + .8 * t), .03, .03, c="6a4a30")
    b.barre((.25, .36, .28), (.95, .36, .28), .14, .10, c="6a4a30", cote=(0, 1, 0))
    b.a.append(poser(panier(b.L, .16, .14, 4, ("e6ddc8", "fbf6ea")), (.9, 0, -.05)))


def four_pain(b):
    b.bloc((0, .24, -.62), (1.5, .50, 1.2), "moellon", BRI2, sans=(2,))
    b.bloc((0, .50, -.60), (1.62, .07, 1.32), "taille", "a5794e")
    F = Forme()
    F.ajoute(oeuf((0, .52, -.68), (.64, .58, .54)), "9a6a48")
    F.creuse(bloc((0, .66, -.1), (.21, .17, .4), .08), "0c0807", .02)
    m = F.maille([.035, .06, .11][b.L], [2400, 700, 160][b.L])
    p = m["v"]
    m["c"] = m["c"] * (.78 + .4 * nuage(p, 3, 2) * .5 + .12 * bruit(p, 14, 3))[:, None] * (1 - .7 * np.exp(-((p[:, 0] / .26) ** 2 + ((p[:, 1] - .95) / .18) ** 2)) * (p[:, 2] > -.5))[:, None]
    b.a.append(m)
    b.rond((.0, 1.02, -.85), .10, .085, .24, "enduit", "a5683e", 10, c_haut=NOIR)
    b.barre((.62, .0, .02), (.95, 1.55, -.45), .035, .035, c="8a6844")                      # la pelle
    b.bloc((.99, 1.68, -.49), (.24, .30, .03), "planche", "a57c4c", (16, 30, -12))
    for i in range(3):
        b.boule((-.45 + .22 * i, .60, -.06 - .03 * i), .105, "enduit", "c4823c", .2, aplati=.6, n=10)
    for i in range(5 if b.L < 2 else 2):
        b.rond((-1.05 + .10 * (i % 3), .06 + .10 * (i // 3), -.95), .05, .045, .6, "planche", "6a4a30", 7, axe=(0, 0, 1), bas=True)


def bains(b, l=6.9, p=4.7):
    """Le bain public : portique de briques au toit de paille autour d'un bassin où l'on descend."""
    b.dalle(l + .3, p + .3, z=.15, h=.24, mat="carreau", c="c09468", bord=BRI)
    x0, z0 = l / 2, -p
    e = 1.25
    b.mur((x0, z0), (-x0, z0), 2.6, "brique", BRI)
    b.mur((-x0, z0), (x0, z0 + .001), 2.6, "brique", BRI)
    for s in (-1, 1):
        b.mur((s * x0, 0 if s > 0 else -p), (s * x0, -p if s > 0 else 0), 2.6, "brique", BRI)
        b.mur((s * (x0 - .14), -p if s > 0 else 0), (s * (x0 - .14), 0 if s > 0 else -p), 2.6, "brique", BRI)
    for x in np.linspace(-x0 + e, x0 - e, [5, 5, 3][b.L]):
        b.bloc((x, 1.3, z0 + e), (.36, 2.2, .36), "brique", BRI2)
    for s in (-1, 1):
        for z in (-.18, -p * .42):
            b.bloc((s * (x0 - e), 1.3, z), (.36, 2.2, .36), "brique", BRI2)
        b.barre((s * (x0 - e), 2.45, .05), (s * (x0 - e), 2.45, z0 + e), .2, .2, c="6a4a30")
    b.barre((-x0 + e, 2.45, z0 + e), (x0 - e, 2.45, z0 + e), .2, .2, c="6a4a30")
    y, k = 2.52, .62                                                                        # trois pans qui versent vers la cour
    f = .22
    b.pan((-x0 + e - f, y - .1, z0 + e + f), (x0 - e + f, y - .1, z0 + e + f), (x0 + .2, y + k, z0 - .2), (-x0 - .2, y + k, z0 - .2), "paille", PAI, .12)
    b.pan((-x0 + e + f, y - .1, .3), (-x0 + e + f, y - .1, z0 + e - f), (-x0 - .2, y + k, z0 - .2), (-x0 - .2, y + k, .3), "paille", PAI, .12)
    b.pan((x0 - e - f, y - .1, z0 + e - f), (x0 - e - f, y - .1, .3), (x0 + .2, y + k, .3), (x0 + .2, y + k, z0 - .2), "paille", PAI, .12)
    bx, bz, bl, bp = .15, -p * .40, l * .44, p * .46
    b.poly([(bx - bl / 2, .27, bz + bp / 2), (bx + bl / 2, .27, bz + bp / 2), (bx + bl / 2, .27, bz - bp / 2), (bx - bl / 2, .27, bz - bp / 2)], "eau", "2f7f8c", .9)
    for a, c, t in (((bx, bz + bp / 2 + .13), bl + .5, 0), ((bx, bz - bp / 2 - .13), bl + .5, 0), ((bx - bl / 2 - .13, bz), bp, 1), ((bx + bl / 2 + .13, bz), bp, 1)):
        b.bloc((a[0], .32, a[1]), (c, .22, .26) if not t else (.26, .22, c), "taille", "caa67c")
    for i in range(3):
        b.bloc((bx - bl / 2 + .22 + .26 * i, .34 - .035 * i, bz), (.28, .12 - .02 * i, bp * .7), "taille", "c09468")
    jarre(b, (x0 - .55, .22, -.35), 1.0, 1, pleine="3f7384")
    jarre(b, (x0 - 1.0, .22, -.15), .7, 2)
    b.barre((-x0 + .28, .5, -p * .35), (-x0 + .28, .5, -p * .8), .42, .08, c="8a6844", cote=(0, 1, 0))
    b.bloc((-x0 + .30, .64, -p * .5), (.34, .14, .5), "toile", "a8432c")


def forge(b):
    b.dalle(3.8, 3.5, h=.08, c="77706a")
    x0, z0 = 1.75, -3.2
    b.mur((x0, z0), (-x0, z0), 2.3, "moellon", GRI)
    b.mur((-x0, z0 + .2), (x0, z0 + .2), 2.3, "moellon", GRI)
    b.mur((x0, -1.0), (x0, z0), 2.3, "moellon", GRI)
    b.mur((x0 - .2, z0), (x0 - .2, -1.0), 2.3, "moellon", GRI)
    b.bloc((x0 - .1, 1.15, -1.0), (.2, 2.3, .02), "moellon", GRI)
    for x in (-x0 + .05, 0, x0 - .1):
        b.barre((x, .05, -.45), (x, 2.45, -.45), .16, .16, c="6e4f36")
    b.barre((-x0 - .1, 2.42, -.45), (x0 + .1, 2.42, -.45), .18, .2, c="6e4f36", cote=(0, 1, 0))
    b.barre((-x0 + .05, .05, z0 + .2), (-x0 + .05, 2.9, z0 + .2), .16, .16, c="6e4f36")
    b.pan((-x0 - .35, 2.28, .05), (x0 + .35, 2.28, .05), (x0 + .35, 3.55, z0 - .2), (-x0 - .35, 3.55, z0 - .2), "tuile", TUI)
    b.bloc((.72, .52, -2.45), (1.5, .95, .95), "brique", "8a5238", sans=(2,))                 # le foyer et sa hotte
    b.bloc((.72, 1.01, -2.45), (1.55, .06, 1.0), "taille", "77706a")
    b.poly([(.25, 1.05, -2.1), (1.2, 1.05, -2.1), (1.2, 1.05, -2.75), (.25, 1.05, -2.75)], "lumiere", "d8481a")
    b.fleche((.72, 1.75, -2.5), .70, 1.5, "brique", "7a4a34", n=4, deb=.02)
    b.cheminee((.72, 2.2, -2.65), 2.6, (.55, .55), "moellon", GRI)
    for i in range([14, 6, 3][b.L]):
        b.a.append(pierre((.35 + .11 * (i % 7), 1.07, -2.2 - .28 * (i // 7)), (.06, .05, .06), 2, i, ("1c1714", "6a2a14")))
    b.rond((-.45, .08, -1.45), .24, .22, .52, "planche", "6a4a30", 12)                        # billot et enclume
    b.bloc((-.45, .67, -1.45), (.26, .14, .18), "metal", "3b3e44", g=.7)
    b.bloc((-.42, .79, -1.45), (.58, .12, .20), "metal", "4a4e55", g=.8)
    b.rond((-.13, .79, -1.45), .075, .01, .26, "metal", "4a4e55", 8, .8, axe=(1, 0, 0))
    b.barre((-.62, .87, -1.48), (-.20, .90, -1.36), .035, .035, c="8a6844")
    b.bloc((-.62, .90, -1.48), (.10, .11, .20), "metal", "33363b", g=.7)
    b.tonneau((-1.25, .06, -.95), .27, .6, plein="2c5663")
    b.barre((-1.55, 1.75, z0 + .32), (-.15, 1.75, z0 + .32), .10, .05, c="6e4f36", cote=(0, 0, 1))
    for i in range(5 if b.L < 2 else 0):
        x = -1.45 + i * .29
        b.barre((x, 1.72, z0 + .37), (x, 1.15 + .08 * (i % 3), z0 + .37), .03, .03, c="8a6844")
        b.bloc((x, 1.12 + .08 * (i % 3), z0 + .38), (.05 + .09 * (i % 2), .16, .03), "metal", "555a61", g=.8)
    b.tas((1.25, .06, -.75), .38, .3, "171311", "3a3230", 22, .4, .08)


def bas_fourneau(b):
    F = Forme()
    F.ajoute(meche([(0, .05, -.62), (0, .7, -.62), (0, 1.35, -.62), (0, 1.62, -.62)], .58, .28), "86583c")
    F.creuse(meche([(0, 2., -.62), (0, 1.0, -.62)], .18, .2), "0c0807", .02)
    F.creuse(meche([(0, .12, .4), (0, .2, -.4)], .19, .16), "0c0807", .03)
    m = F.maille([.035, .06, .11][b.L], [2600, 800, 180][b.L])
    p = m["v"]
    m["c"] = m["c"] * (.72 + .5 * (nuage(p, 3, 5) * .5 + .5) + .12 * bruit(p, 12, 3))[:, None] * (1 - .65 * np.clip((p[:, 1] - 1.2) / .4, 0, 1))[:, None]
    b.a.append(m)
    b.poly([(-.14, .06, -.12), (.14, .06, -.12), (.12, .22, -.36), (-.12, .22, -.36)], "lumiere", "e2561c")
    b.a.append(cercle_de_pierres(.68, 13, .12, b.L, 6, 0, ("6f6c66", "a39d90")))
    b.a[-1]["v"][:, 2] -= .62
    b.a.append(poser(tour_([(.02, 0), (.09, 0), (.08, .55), (.075, .56)], b.L, terre_cuite(3)), (.50, .28, -.12), (62, 45, 0)))
    b.tas((-.78, 0, .02), .26, .2, "1d1b1c", "4a4448", 14, .6, .09)
    b.tas((.80, 0, -.05), .24, .17, "5a2a18", "a0522c", 14, .15, .08, 5)
    b.a.append(terre(1.15, 1.0, b.L, 3, .015, ("2c2320", "5b4a3d")))
    b.a[-1]["v"][:, 2] -= .5


def cadran_solaire(b):
    b.bloc((0, .08, -.45), (.95, .16, .95), "taille", CAL2, sans=(2,))
    b.bloc((0, .22, -.45), (.72, .13, .72), "enduit", CAL)
    b.bloc((0, .72, -.45), (.50, .90, .50), "enduit", CAL)
    if b.L < 2:
        for s, t in ((0, (.34, .62, .52)), (1, (.52, .62, .34))):
            b.bloc((0, .72, -.45), t, "enduit", rgb(CAL) * .82)
    b.bloc((0, 1.21, -.45), (.70, .10, .70), "enduit", CAL)
    b.rond((0, 1.26, -.45), .37, .36, .07, "enduit", "ddd2b8", [26, 14, 8][b.L])
    for i in range([12, 0, 0][b.L]):
        a = np.radians(-100 + i * 200 / 11)
        d = np.array([np.sin(a), 0, -np.cos(a)])
        b.barre(np.array([0, 1.335, -.40]) + d * .12, np.array([0, 1.335, -.40]) + d * .32, .012, .006, "metal", "4a3a28", cote=(0, 1, 0))
    b.poly([(0, 1.33, -.22), (0, 1.33, -.66), (0, 1.68, -.66)], "metal", "8a6a3a", .7, deux=True)


def fontaine(b, sec=False):
    b.rond((0, 0, -1.3), 1.42, 1.42, .16, "taille", CAL2)
    b.rond((0, .10, -1.3), 1.25, 1.25, .52, "taille", CAL, haut=False)
    b.rond((0, .10, -1.3), 1.02, 1.02, .52, "carreau", "6f8f8a", haut=False, dedans=True)
    k = [30, 16, 10][b.L]
    a = np.arange(k + 1) / k * 2 * np.pi
    for i in range(k):                                                                      # la margelle
        e0, e1 = np.array([np.sin(a[i]), 0, np.cos(a[i])]), np.array([np.sin(a[i + 1]), 0, np.cos(a[i + 1])])
        o = np.array([0, .62, -1.3])
        b.poly([o + e0 * 1.31, o + e1 * 1.31, o + e1 * .99, o + e0 * .99], "enduit", CAL)
        b.poly([o + e0 * 1.31 - Y * .09, o + e1 * 1.31 - Y * .09, o + e1 * 1.31, o + e0 * 1.31], "enduit", rgb(CAL) * .85)
    b.rond((0, .12 if sec else .47, -1.3), 1.03, 1.03, .01, "terre" if sec else "eau", "7a6a55" if sec else "2f7f8c", g=.1 if sec else .9)
    b.rond((0, .1, -1.3), .3, .2, 1.05, "enduit", CAL, [18, 10, 6][b.L], galbe=[(0, .30), (.12, .30), (.2, .17), (.75, .14), (1, .24)])
    b.rond((0, 1.12, -1.3), .2, .62, .20, "enduit", CAL, galbe=[(0, .18), (.5, .48), (.9, .62), (1, .62)], matiere_haut="terre" if sec else "eau", c_haut="7a6a55" if sec else "2f7f8c")
    b.rond((0, 1.3, -1.3), .10, .05, .42, "enduit", CAL, 10)
    b.boule((0, 1.78, -1.3), .10, "metal", "b8975a", .7, n=10)


def jet(b):
    """L'eau de la fontaine : des filets qui retombent (matière « chute » ailleurs) ; ici des gouttes de verre."""
    for i in range([16, 8, 4][b.L]):
        a = i / [16, 8, 4][b.L] * 2 * np.pi
        e = np.array([np.sin(a), 0, np.cos(a)])
        t = np.linspace(0, 1, [9, 5, 3][b.L])
        for r0, r1, y0, y1, h in ((.04, .34, 1.82, 1.33, .22), (.60, .80, 1.32, .48, .05)):
            p = np.stack([e * (r0 + (r1 - r0) * x) + Y * (y0 + (y1 - y0) * x * x + h * 4 * x * (1 - x) * (1 - x)) for x in t])
            for q0, q1 in zip(p[:-1], p[1:]):
                b.barre(q0, q1, .020, .020, "eau", "cfe8ec", g=.95)            # centrée : elle tourne sur elle-même


def four_a_chaux(b):
    b.rond((0, 0, -1.2), 1.12, .86, 2.1, "moellon", "a59d8c", galbe=[(0, 1.12), (.7, .95), (1, .92)], haut=False)
    b.rond((0, 1.55, -1.2), .66, .66, .56, "moellon", "4a423a", haut=False, dedans=True)
    b.rond((0, 1.75, -1.2), .68, .68, .02, "terre", "d9d2c4")
    k = [22, 14, 8][b.L]
    for i in range(k):
        a = i / k * 2 * np.pi
        b.a.append(pierre((np.sin(a) * .79, 2.13, -1.2 + np.cos(a) * .79), (.15, .09, .15), min(2, b.L + 1), i, ("8a8274", "b9b09c"), (0, np.degrees(a), 0)))
    b.bloc((0, .48, -.16), (1.0, .98, .30), "moellon", "a59d8c", sans=(2,))
    b.bloc((0, .36, .0), (.52, .72, .06), "enduit", NOIR)
    b.bloc((0, .80, .0), (.72, .16, .10), "taille", CAL2)
    b.poly([(-.2, .06, .035), (.2, .06, .035), (.16, .3, .035), (-.16, .3, .035)], "lumiere", "d8481a")
    b.tas((.35, 0, .32), .32, .18, "d9d6cc", "ffffff", 26, .1, .07)
    b.tas((-.95, 0, .05), .34, .24, "9a9486", "cfc8b6", 18, .1, .11, 4)
    for i in range(4 if b.L < 2 else 1):
        b.rond((1.0, .07 + .13 * (i // 2), -.25 - .14 * (i % 2)), .065, .06, .7, "planche", "6a4a30", 7, axe=(1, 0, .2), bas=True)


def agora(b, l=7.0, p=5.0):
    b.dalle(l, p, h=.16, mat="taille", c="b3aa96", bord=CAL2)
    q, z = 1.9, -p + .1
    for i in range(2):
        b.bloc((0, .22 + .12 * i, z + q / 2 - .06 * i), (l - .3 - .2 * i, .13, q + .5 - .22 * i), "taille", CAL)
    b.mur((l / 2 - .25, z), (-l / 2 + .25, z), 2.8, "taille", CAL, y0=.3)
    b.mur((-l / 2 + .25, z + .16), (l / 2 - .25, z + .16), 2.8, "enduit", "b8563a", y0=.3, trous=[por(1.4, .85, 1.95), por(l - 1.9, .85, 1.95)])
    for s in (-1, 1):
        b.mur(*(((s * (l / 2 - .25), z + q * .55), (s * (l / 2 - .25), z)) if s > 0 else ((s * (l / 2 - .25), z), (s * (l / 2 - .25), z + q * .55))), 2.8, "taille", CAL, y0=.3)
        b.mur(*(((s * (l / 2 - .41), z), (s * (l / 2 - .41), z + q * .55)) if s > 0 else ((s * (l / 2 - .41), z + q * .55), (s * (l / 2 - .41), z))), 2.8, "enduit", "b8563a", y0=.3)
    for x in np.linspace(-l / 2 + .4, l / 2 - .4, [7, 7, 5][b.L]):
        b.colonne((x, .42, z + q), 2.45, .155, CAL)
    b.barre((-l / 2 + .15, 3.0, z + q), (l / 2 - .15, 3.0, z + q), .26, .40, "enduit", CAL, cote=(0, 1, 0))
    if b.L == 0:
        for i in range(21):
            x = -l / 2 + .35 + i * (l - .7) / 20
            b.bloc((x, 3.02, z + q + .14), (.14, .2, .03), "enduit", "33566a" if i % 2 else "a8432c")
    b.toit2(l - .3, q + .1, 3.18, .75, "romaine", TUI2, z=z + q + .05, deb=.22, cote=.18)
    for s in (-1, 1):
        w = [(s * (l / 2 - .15), 3.18, z + q), (s * (l / 2 - .15), 3.18, z), (s * (l / 2 - .15), 3.9, z + q / 2)]
        b.poly(w if s > 0 else w[::-1], "enduit", CAL)
    b.bloc((.6, .30, -1.5), (.8, .28, .8), "taille", CAL2)                                    # l'autel, les bancs
    b.bloc((.6, .72, -1.5), (.55, .6, .55), "enduit", CAL)
    b.bloc((.6, 1.06, -1.5), (.72, .10, .72), "enduit", CAL)
    b.rond((.6, 1.11, -1.5), .14, .20, .10, "metal", "8a6a3a", 12, .6, c_haut="2b1d14")
    for x, zz, t in ((-1.9, -1.9, 0), (-2.4, -.6, 1), (2.6, -.9, 1)):
        a = (1.2, .10, .38) if not t else (.38, .10, 1.2)
        b.bloc((x, .55, zz), a, "enduit", CAL)
        for s in (-.42, .42):
            b.bloc((x + (0 if t else s), .34, zz + (s if t else 0)), (.16, .36, .3) if not t else (.3, .36, .16), "enduit", CAL2)
    b.arbuste((l / 2 - .5, .12, -.45), .30)
    b.arbuste((-l / 2 + .45, .12, -2.1), .26)


def caserne(b, l=8.0, p=5.3, drap="b02a24"):
    c, d = BRI, 1.55
    v = V(mat="planche", cadre="4a3322", jambage=c)
    b.boite(l, 2.3, 3.4, "brique", c, [por(1.6, .95, 1.95, c="5a3a24"), por(l / 2, .95, 1.95, c="5a3a24"), por(l - 1.6, .95, 1.95, c="5a3a24"), *rang(4, .5, 2.35, l, h=.6, **v)], [fen(2, 2, .4, .7, **v), fen(l - 2, 2, .4, .7, **v)], [fen(1.1, 2, .4, .7, **v)], [fen(1.1, 2, .4, .7, **v)], z=-p + 2.3)
    b.bloc((0, 3.38, -p + 1.15), (l + .1, .10, 2.4), "terre", "c2a276")
    for a, q in (((-l / 2, -p + 2.3), (l / 2, -p + 2.3)), ((l / 2, -p), (-l / 2, -p)), ((l / 2, -p + 2.3), (l / 2, -p)), ((-l / 2, -p), (-l / 2, -p + 2.3))):
        b.creneaux(a, q, 3.42, c, "brique", .36, .32, .16)
    m = 1.9                                                                               # la cour et son enceinte
    for x0, x1 in ((-l / 2, -2.45), (-.75, l / 2)):
        b.bloc(((x0 + x1) / 2, m / 2, -.12), (x1 - x0, m, .24), "brique", c, sans=(2,))
        b.creneaux((x0, -.12), (x1, -.12), m, c, "brique", .34, .30, .22)
    for s in (-1, 1):
        b.bloc((s * (l / 2 - .12), m / 2, (-p + 2.3) / 2), (.24, m, p - 2.3), "brique", c, sans=(2,))
        b.creneaux((s * (l / 2 - .12), 0), (s * (l / 2 - .12), -p + 2.3), m, c, "brique", .34, .30, .22)
    b.boite(1.85, 1.2, 2.9, "brique", rgb(BRI) * 1.05, [por(.925, 1.1, 2.1, c="5a3a24", arc=.5, claveaux="d0a678", battants=True)], [por(.925, 1.1, 2.1, c="5a3a24", seuil=False)], x=-1.6, z=.25)
    b.bloc((-1.6, 2.93, -.35), (2.0, .12, 1.35), "enduit", "c79464")
    for z in (.27, -.97):
        b.creneaux((-2.55, z), (-.65, z), 2.98, c, "brique", .32, .3, .16)
    b.poly([(-l / 2, .03, -.2), (l / 2, .03, -.2), (l / 2, .03, -p + 2.3), (-l / 2, .03, -p + 2.3)], "terre", "b8935e")
    for i in range([5, 5, 2][b.L]):                                                        # les boucliers au mur
        x = .1 + i * .85
        b.rond((x, 1.15, .02), .27, .24, .06, "metal", "b8903c" if i % 2 else "a8332a", [16, 10, 6][b.L], .6, axe=(0, 0, 1))
        b.boule((x, 1.15, .09), .08, "metal", "d9c07a", .8, n=8)
    for x in (.6, 2.9):                                                                    # râteliers de lances
        b.barre((x - .6, 1.0, -1.9), (x + .6, 1.0, -1.9), .08, .08, c="6e4f36")
        for i in range(6 if b.L < 2 else 3):
            q = x - .5 + i * .2 * (1 if b.L < 2 else 2)
            b.barre((q, .05, -1.72), (q, 2.05, -1.98), .032, .032, c="8a6844")
            b.fleche((q, 2.03, -1.98), .04, .2, "metal", "c9ccd2", n=4, deb=0)
        for s in (-.55, .55):
            b.barre((x + s, 0, -1.9), (x + s, 1.05, -1.9), .09, .09, c="6e4f36")
    b.drapeau((-2.35, 2.95, .15), 2.0, drap, "e3cf9a", .85)


def tete_de_cheval(b, p, c="6b3f24", graine=1):
    F = Forme()
    F.ajoute(meche([(0, -.35, -.35), (0, .0, -.08), (0, .22, .10)], .19, .12), c, .05)
    F.ajoute(meche([(0, .24, .08), (0, .10, .32), (0, -.04, .50)], .125, .075), c, .05)
    for s in (-1, 1):
        F.ajoute(meche([(s * .06, .30, .04), (s * .075, .44, .02)], .035, .008), c, .01)
        F.ajoute(boule((s * .095, .17, .20), .022), "120c0a", .004, lustre=.9)
        F.ajoute(boule((s * .045, -.02, .53), .016), "1d1210", .006)
    F.ajoute(meche([(0, .38, .02), (0, .22, -.14), (0, -.1, -.34)], .045, .05), "1d1412", .02)
    m = F.maille([.022, .045, .09][b.L], [1300, 380, 90][b.L])
    m["c"] *= (.8 + .3 * bruit(m["v"], 9, graine))[:, None]
    b.a.append(poser(m, p))


def ecurie(b, l=4.9, p=2.9):
    c = "7a5232"
    v = V(mat="planche", c="5a3a24", cadre="4a3020")
    x = [l * .2, l * .5, l * .8]
    b.boite(l, p, 2.35, "planche", c, [por(x[0], 1.05, 2.0, porte="ouverte", seuil=False), por(x[1], 1.0, 2.0, c="6a4428", seuil=False), por(x[2], 1.05, 2.0, porte="ouverte", seuil=False)], [fen(l * .5, 1.3, .8, .5, cadre="4a3020")], [], [], pignon=.0)
    for i in (0, 2):
        X = x[i] - l / 2
        b.bloc((X, .56, .0), (1.05, 1.08, .06), "planche", "8a6038")                         # demi-porte
        b.barre((X - .46, .12, .045), (X + .46, 1.0, .045), .09, .03, c="4a3020", cote=(0, 0, 1))
        tete_de_cheval(b, (X, 1.28, .02), ("6b3f24", "", "3b2a22")[i], i)
    for s in (-1, 1):
        w = [(s * l / 2, 2.35, 0), (s * l / 2, 2.35, -p), (s * l / 2, 3.25, -p * .45)]
        b.poly(w if s > 0 else w[::-1], "planche", c)
    b.pan((-l / 2 - .3, 2.12, .45), (l / 2 + .3, 2.12, .45), (l / 2 + .3, 3.28, -p * .45), (-l / 2 - .3, 3.28, -p * .45), "tuile", "7d6544")
    b.pan((l / 2 + .3, 2.15, -p - .35), (-l / 2 - .3, 2.15, -p - .35), (-l / 2 - .3, 3.28, -p * .45), (l / 2 + .3, 3.28, -p * .45), "tuile", "7d6544")
    b.faite((-l / 2 - .32, 3.36, -p * .45), (l / 2 + .32, 3.36, -p * .45), "6a5236")
    b.bloc((-.1, .22, .62), (1.5, .10, .36), "planche", "6a4a30")                           # l'auge
    for s in (-.7, .5):
        b.bloc((s, .1, .62), (.08, .24, .4), "planche", "5a3a24")
    b.poly([(-.8, .285, .76), (.6, .285, .76), (.6, .285, .48), (-.8, .285, .48)], "eau", "3f7384", .9)
    for i, (X, z) in enumerate(((l / 2 - .55, .55), (l / 2 - 1.0, .72))):                   # ballots de foin
        b.rond((X, .22, z - .2), .22, .22, .4, "paille", "d9b45c", 12, axe=(0, 0, 1), bas=True)


def tour_guet(b):
    c = "6a4a30"
    z = -1.45
    b.treillis(1.12, .82, -.1, 3.6, 3, c, .09, "planche", z=z)
    b.bloc((0, 3.62, z), (2.35, .12, 2.35), "planche", "8a6844")
    n = [11, 7, 1][b.L]
    for s in (-1, 1):
        for k in range(2):
            for i in range(n):
                t = ((i + .5) / n - .5) * 2.3
                h = 1.02 + .10 * (i % 2)
                w = 2.3 / n * .94
                b.bloc((t, 3.68 + h / 2, z + s * 1.13) if k else (s * 1.13, 3.68 + h / 2, z + t), (w, h, .06) if k else (.06, h, w), "planche", c)
    for x in (-1.0, 1.0):
        for zz in (-1.0, 1.0):
            b.barre((x, 3.6, z + zz), (x, 5.9, z + zz), .12, .12, c=c)
    b.toit2(2.0, 2.0, 5.85, .95, "tuile", "8a6a42", z=z + 1.0, deb=.35, cote=.3)
    for s in (-1, 1):
        w = [(s * 1.0, 5.85, z + 1), (s * 1.0, 5.85, z - 1), (s * 1.0, 6.75, z)]
        b.poly(w if s > 0 else w[::-1], "planche", "7a5836", deux=True)
    for s in (-.24, .24):                                                                   # l'échelle
        b.barre((s, 0, .35), (s, 3.75, -.28), .07, .06, c="7a5836")
    for i in range([11, 11, 0][b.L]):
        t = (i + .6) / 11.5
        b.barre((-.27, 3.75 * t, .35 - .63 * t), (.27, 3.75 * t, .35 - .63 * t), .045, .045, c="8a6844")
    b.rond((.55, 3.7, z + .5), .10, .16, .22, "metal", "3b3532", 10, .5, c_haut="1c1714")
    b.rond((-.72, 4.5, z + .9), .06, .02, .5, "metal", "d9c9a0", 10, .5, axe=(.5, .35, 1))        # la corne d'alarme


def port(b, l=8.0, p=5.2):
    """L'entrepôt du port, sur son quai (le ponton est à part)."""
    c = "d3ac66"
    b.dalle(l + .9, p + 1.8, z=1.6, h=.16, mat="taille", c="b8976a", bord="8f7450")
    v = V(cadre="5a3a24", arc=.3)
    b.boite(l, p * .72, 2.75, "enduit", c, [por(l / 2, 1.9, 2.3, c="6a4428", arc=.6, claveaux="a5643c", battants=True), fen(1.2, 1.1, .8, 1.0, **v), fen(l - 1.2, 1.1, .8, 1.0, **v)], [], [fen(p * .36, 1.1, .8, 1.0, **v)], [por(p * .36, 1.2, 2.1, c="6a4428", arc=.4)], pignon=1.9, y0=.12)
    for x0, x1 in ((-l / 2 - .03, -1.1), (1.1, l / 2 + .03)):
        b.bloc(((x0 + x1) / 2, .42, .02), (x1 - x0, .6, .05), "brique", TUI2, sans=(4,))
    b.toit2(l, p * .72, 2.87, 1.9, "romaine", TUI2, deb=.42, cote=.35, rive="6a4a30")
    x = l / 2 - .5                                                                           # la grue
    b.barre((x - .45, .1, 1.05), (x, 3.1, 1.05), .13, .13, c="6a4a30")
    b.barre((x + .45, .1, 1.05), (x, 3.1, 1.05), .13, .13, c="6a4a30")
    b.barre((x, .1, .45), (x, 3.1, 1.05), .13, .13, c="6a4a30")
    b.barre((x - .7, 2.75, 1.05), (x + .85, 3.75, 1.05), .13, .13, c="7a5836")
    b.rond((x + .8, 2.0, 1.05), .015, .015, 1.72, "enduit", "c2a36c", 5)
    b.caisse((x + .8, 1.5, 1.05), .55, "c79a4a")
    b.rond((x - .3, .75, .85), .13, .13, .5, "planche", "5a4029", 10, axe=(1, 0, 0), bas=True)
    for i in range([7, 4, 2][b.L]):
        amphore(b, (-l / 2 + .5 + .27 * (i % 4), .15, .65 + .27 * (i // 4)), .95, i)
        amphore(b, (1.7 + .27 * (i % 4), .15, .55 + .27 * (i // 4)), .95, i + 3)
    b.caisse((-1.9, .15, .75), .5, "b8905a", 12)
    b.caisse((-1.35, .15, .85), .42, "a37a48", -20)
    ballot(b, (-1.65, .57, .78), (.5, .28, .34), "e6ddc4", 30)
    b.drapeau((-l / 2 + .2, 4.4, -p * .36), 1.6, "2f4f86", None, .8)


def ponton(b):
    """Une travée de ponton, longue d'un mètre vers +z."""
    n = [5, 4, 1][b.L]
    for i in range(n):
        b.bloc((0, .30, (i + .5) / n), (1.7, .06, .96 / n), "clin", "8a6844")
    for x in (-.7, .7):
        b.barre((x, .22, 0), (x, .22, 1), .12, .10, c="6e4f36", cote=(0, 1, 0))
        b.rond((x * 1.12, -2.2, .5), .09, .08, 2.75, "planche", "5a4029", 8)


def thermes(b, l=7.4, p=5.4):
    c, r = "a85c3c", TUI2
    b.dalle(l + .3, p + .3, z=.15, h=.22, mat="taille", c=CAL2, bord=CAL2)
    v = V(cadre=CAL, linteau=CAL, appui=CAL)
    q, z0 = 2.0, -p
    # deux ailes, la rotonde à leur coin
    b.boite(l, q, 2.7, "brique", c, [por(l * .22, .9, 1.95, linteau=CAL), por(l * .78, .9, 1.95, linteau=CAL)], rang(5, .55, 1.4, l, h=.8, **v), [], [fen(q / 2, 1.4, .55, .8, **v)], z=z0 + q, y0=.2, pignon=.8)
    b.toit2(l, q, 2.9, .8, "romaine", r, z=z0 + q, deb=.25, cote=.2)
    for s in (-1, 1):
        x = s * (l / 2 - q / 2)
        b.boite(q, p - q + .1, 2.5, "brique", c, [por(q / 2, .95, 1.95, linteau=CAL)], [], [fen(1.6, 1.3, .55, .8, **v)] if s < 0 else [por(1.7, .9, 1.95, linteau=CAL)], [fen(1.6, 1.3, .55, .8, **v)] if s > 0 else [por(1.7, .9, 1.95, linteau=CAL)], x=x, z=0, y0=.2, pignon=.8, axe="z")
        b.toit2(q, p - q + .1, 2.7, .8, "romaine", r, x=x, z=0, axe="z", deb=.22, cote=.2)
        for i in (-1, 1):
            b.colonne((x + i * .78, .2, .28), 2.45, .13, CAL)
        b.bloc((x, 2.78, .30), (q + .1, .26, .42), "enduit", CAL)
    b.rond((0, .2, z0 + q + .35), 1.45, 1.45, 3.2, "brique", c)
    b.rond((0, 3.3, z0 + q + .35), 1.56, 1.56, .22, "enduit", CAL)
    b.boule((0, 3.5, z0 + q + .35), 1.45, "romaine", r, demi=True, aplati=.62)
    b.rond((0, 4.36, z0 + q + .35), .2, .16, .22, "enduit", CAL, 10)
    for i in range([5, 5, 0][b.L]):
        a = (i - 2) * .62
        e = np.array([np.sin(a), 0, np.cos(a)])
        b.bloc(np.array([0, 2.45, z0 + q + .35]) + e * 1.46, (.4, .62, .05), "vitre", CAL, (0, np.degrees(a), 0), g=.6)
    for x in (-.85, .85):
        b.colonne((x, .2, z0 + q + 1.95), 2.3, .13, CAL)
    b.bloc((0, 2.62, z0 + q + 1.95), (2.2, .24, .4), "enduit", CAL)
    b.poly([(-1.1, 2.74, z0 + q + 2.15), (1.1, 2.74, z0 + q + 2.15), (0, 3.25, z0 + q + 2.15)], "enduit", CAL)
    b.pan((1.2, 2.72, z0 + q + 2.2), (1.2, 2.72, z0 + q + 1.2), (0, 3.28, z0 + q + 1.2), (0, 3.28, z0 + q + 2.2), "romaine", r, .05)
    b.pan((-1.2, 2.72, z0 + q + 1.2), (-1.2, 2.72, z0 + q + 2.2), (0, 3.28, z0 + q + 2.2), (0, 3.28, z0 + q + 1.2), "romaine", r, .05)
    b.poly([(-1.25, .27, -.35), (1.25, .27, -.35), (1.25, .27, -1.35), (-1.25, .27, -1.35)], "eau", "3a94a0", .9)
    for x, z, t in ((0, -.24, (2.8, .22, .24)), (0, -1.46, (2.8, .22, .24)), (-1.36, -.85, (.24, .22, 1.3)), (1.36, -.85, (.24, .22, 1.3))):
        b.bloc((x, .30, z), t, "enduit", CAL)


def moulin_eau(b):
    """Le moulin, sur son quai au bord de la rivière (Axel, 1/1/2027 : « qu'il s'accroche à la rivière »). Son sol est à
    un demi-mètre au-dessus de l'eau, le mur de la roue à x = 0,9, la rive à x = 1,05 ; la roue, à part, trempe dans le
    vrai courant, entre le quai et le mur du coursier. Mesures : « roue_a_eau » de data/objets/antiquite.json."""
    l, p = 3.9, 3.6
    x = -1.05
    v = V(cadre="5a4230", appui=CAL2)
    b.boite(l, p, 2.5, "moellon", "a59d8c", [por(1.1, 1.0, 2.0, c="7a4a2a", arc=.35, claveaux="b5ab96"), fen(2.8, 1.05, .8, .85, volets="7a4a2a", **v)], [fen(3.0, 1.35, .55, .7, **v)], [fen(1.8, 1.1, .7, .8, **v)], [], x=x, pignon=1.9)
    b.toit2(l, p, 2.5, 1.9, "tuile", TUI, x=x, deb=.35, cote=.28, rive="5a4029")
    b.cheminee((x - 1.2, 3.2, -p * .7), 1.7, (.5, .5), "moellon", "a59d8c")
    b.bloc((x, -.95, -p / 2), (l + .16, 1.96, p + .16), "moellon", "958d7d", sans=(2,))                  # les fondations, sous la rive
    g = np.random.default_rng(8)
    zs = np.linspace(-4.15, .75, 8)                                                                      # le quai, en gros blocs inégaux
    for r in range(5):
        y = -1.95 + .42 * r
        for i in range(7):
            q = (zs[i] + zs[i + 1]) / 2 + (.18 if r % 2 else -.06)
            b.bloc((1.12 + .035 * g.standard_normal(), y, q), (.46, .415, (zs[1] - zs[0]) * .985), "taille", ["a8a08e", "9c9484", "b0a895"][(i + 2 * r) % 3], sans=(2,))
    for i in range(6):                                                                                   # sa margelle
        q = -3.95 + .79 * i
        b.bloc((1.12, .11, q), (.62, .12, .775), "taille", CAL2 if i % 2 else "b9b09b")
    X, Y0, Z = 1.85, .95, -1.75
    for i in range(9):                                                                                   # le mur du coursier, au ras de l'eau
        q = -4.0 + .55 * i
        b.bloc((2.58 + .03 * g.standard_normal(), -1.25, q), (.34, 1.66 + .05 * g.random(), .545), "taille", ["958d7d", "8b8475", "9f9786"][i % 3], sans=(2,))
    for s in (-.34, .34):                                                                                # le chevalet de l'essieu
        b.barre((2.58, -.5, Z + s), (2.58, Y0 - .12, Z + s * .35), .17, .17, c="6e4f36")
    b.bloc((2.58, Y0 - .17, Z), (.26, .16, .74), "planche", "5f432d")
    b.bloc((1.12, Y0 / 2 + .06, Z), (.34, Y0 - .30, .5), "taille", "b0a895")                               # le palier de pierre, sur le quai
    b.bloc((1.12, Y0 - .13, Z), (.30, .12, .42), "planche", "5f432d")
    b.rond((.80, Y0, Z), .125, .125, 1.98, "planche", "5a4029", 14, axe=(1, 0, 0), bas=True)
    for q in (.98, 2.44, 2.70):                                                                          # ses frettes de fer
        b.rond((q, Y0, Z), .138, .138, .05, "metal", "4a4a4c", 14, axe=(1, 0, 0), bas=True)
    for s in (-1, 1):                                                                                    # la vanne : deux poteaux, une planche levée
        b.barre((1.85 + .58 * s, -1.6, .62), (1.85 + .58 * s, 1.05, .62), .13, .13, c="6e4f36")
    b.barre((1.15, .98, .62), (2.55, .98, .62), .13, .14, c="6e4f36")
    b.bloc((1.85, .18, .62), (1.02, .62, .06), "planche", "7a5836")
    for s in (-.22, .22):
        b.barre((1.85 + s, .4, .62), (1.85 + s, 1.25, .62), .05, .05, c="5a4029")
    b.rond((x - .15, .42, .16), .40, .40, .13, "taille", "8f897c", [20, 12, 8][b.L], axe=(0, .25, 1), bas=True)       # la meule
    for i in range(3 if b.L < 2 else 1):
        ballot(b, (x + 1.5 + .05 * i, .0 + .24 * (i // 2), .38 + .1 * (i % 2)), (.42, .28, .34), "ddd2b4", 40 * i)


def moulin_eau_roue(b, r=1.9):
    """La roue à aubes, poussée par-dessous, centrée sur son axe (x)."""
    for s in (-.30, .30):
        b.roue((s, 0, 0), r * .93, (1, 0, 0), .08, "5a3f28", 8, "planche", .13)
        b.roue((s, 0, 0), r * .60, (1, 0, 0), .06, "634730", 0, "planche", .09)
    b.rond((-.38, 0, 0), .24, .24, .76, "planche", "4e3724", 12, axe=(1, 0, 0), bas=True)
    n = [20, 20, 10][b.L]
    for i in range(n):
        a = i / n * 2 * np.pi
        e = np.array([0, np.sin(a), np.cos(a)])
        t = np.array([0, np.cos(a), -np.sin(a)])
        b.barre(e * (r * .74), e * r, .74, .045, "planche", ["7a5836", "6b4c30", "84623e"][i % 3], cote=t)


def moulin_vent(b):
    """Le moulin sur pivot : les ailes sont à part."""
    l, p = 2.7, 3.0
    z = -.9
    for x, zz in ((-1.25, z + .1 - .2), (1.25, z - .1), (0, z - 1.5 + 2.9 - .2), (0, z - 2.9)):
        q = np.array([x, 0, zz if x == 0 else -p / 2 - .5])
        b.bloc(q + Y * .28, (.62, .60, .62), "taille", "8f8a80", sans=(2,))
        b.barre(q + Y * .55, (0, 1.75, -p / 2 - .5), .20, .20, c="6e4f36")
    c0 = -p / 2 - .5
    b.rond((0, .5, c0), .22, .20, 1.4, "planche", "4a3624", 10)
    y = 1.75
    b.bloc((0, y, c0), (l + .1, .22, p + .1), "planche", "5a4029")
    v = V(cadre="4a3020", mat="planche")
    b.boite(l, p, 2.7, "planche", "7a5638", [fen(l / 2, .5, .5, .55, **v)], [por(l / 2, .85, 1.85, .05, c="5a3a24", seuil=False)], [fen(p * .4, 1.1, .5, .6, **v)], [fen(p * .6, 1.1, .5, .6, **v)], z=c0 + p / 2, y0=y, pignon=1.35, axe="z")
    b.toit2(l, p, y + 2.7, 1.35, "tuile", "85503a", z=c0 + p / 2, axe="z", deb=.25, cote=.25, rive="4a3324")
    b.rond((0, y + 2.45, c0 + p / 2 - .3), .13, .11, .85, "planche", "4a3624", 10, axe=(0, .08, 1))
    q = c0 - p / 2                                                                         # l'escalier de derrière, le timon
    for s in (-.42, .42):
        b.barre((s, 0, q - 1.5), (s, y, q), .10, .16, c="6a4a30")
    for i in range([7, 7, 0][b.L]):
        t = (i + .7) / 7.6
        b.bloc((0, y * t, q - 1.5 * (1 - t)), (.84, .05, .22), "planche", "8a6844")
    ballot(b, (1.15, 0, .1), (.44, .30, .36), "ddd2b4", 20)


def moulin_vent_ailes(b, r=3.35):
    """Quatre ailes de toile, dans le plan (x, y), l'axe vers +z."""
    b.rond((0, 0, -.12), .17, .14, .34, "planche", "4a3624", 10, axe=(0, 0, 1), bas=True)
    for i in range(4):
        a = i * np.pi / 2 + .35
        e, t = np.array([np.sin(a), np.cos(a), 0]), np.array([np.cos(a), -np.sin(a), 0])
        n = np.array([0, 0, 1.])
        b.barre(e * .05, e * r, .10, .09, c="6e4f36", cote=n)
        P = lambda u, w: e * (r * (.24 + .76 * u)) + t * (.05 + .62 * w) + n * (.05 - .16 * w)
        b.poly([P(0, 0), P(0, 1), P(1, 1), P(1, 0)], "enduit", "e8dcc0", deux=True)
        for u in np.linspace(0, 1, [8, 5, 3][b.L]):
            b.barre(P(u, -.06) + n * .02, P(u, 1.03) + n * .02, .035, .03, c="8a6844", cote=n)
        for w in ((.0, .5, 1.) if b.L < 2 else (1.,)):
            b.barre(P(0, w) + n * .02, P(1, w) + n * .02, .035, .03, c="8a6844", cote=n)


def horloge(b):
    c = "9c9484"
    l = 2.5
    v = V(cadre="3b3029", arc=.18)
    b.bloc((0, .15, -l / 2), (l + .3, .5, l + .3), "taille", GRI, sans=(2,))
    b.boite(l, l, 5.0, "moellon", c, [por(l / 2, .95, 2.0, c="5a3a24", arc=.45, claveaux="c2b79e"), fen(l * .5, 4.2, .4, .5, **v)], [fen(l / 2, 2.3, .4, .8, **v)], [fen(l / 2, 1.6, .4, .8, **v), fen(l / 2, 3.4, .4, .8, **v)], [fen(l / 2, 1.6, .4, .8, **v), fen(l / 2, 3.4, .4, .8, **v)])
    for y in ([] if b.L == 2 else np.arange(.55, 4.9, .62)):                                # chaînes d'angle
        for sx in (-1, 1):
            for sz in (0, 1):
                k = int(round((y - .55) / .62)) % 2
                b.bloc((sx * (l / 2 - (.16 if k else .10)), y, -sz * l + (.10 if k else .16) * (2 * sz - 1)), (.40 if k else .26, .30, .26 if k else .40), "taille", CAL)
    b.horloge((0, 3.25, .0), .62)
    b.croupe(l, l, 5.0, 1.35, "ardoise", "4a5468", deb=.30)
    y = 5.75
    b.bloc((0, y, -l / 2), (1.45, .16, 1.45), "planche", "4a3624")
    for x in (-.6, .6):
        for z in (-.6, .6):
            b.barre((x, y, -l / 2 + z), (x, y + 1.35, -l / 2 + z), .13, .13, c="6e4f36")
    b.fleche((0, y + 1.32, -l / 2), .78, 1.45, "ardoise", "4a5468", n=4, bout="c9a24a")
    b.rond((0, y + .42, -l / 2), .33, .10, .52, "metal", "b8873a", [18, 10, 6][b.L], .75, galbe=[(0, .33), (.15, .27), (.7, .20), (1, .06)])
    b.boule((0, y + .40, -l / 2), .06, "metal", "4a3a28", .6, n=8)
    b.barre((-.6, y + 1.05, -l / 2), (.6, y + 1.05, -l / 2), .09, .09, c="604630")


def haut_fourneau(b):
    c = "9a8f7c"
    z = -1.7
    b.bloc((0, .95, z), (2.5, 1.9, 2.5), "taille", c, sans=(2,))
    b.bloc((0, 1.95, z), (2.7, .14, 2.7), "taille", CAL2)
    s4 = lambda w, y: [(-w, y, z + w), (w, y, z + w), (w, y, z - w), (-w, y, z - w)]
    A_, B_ = s4(1.15, 2.0), s4(.66, 5.0)
    for i in range(4):
        j = (i + 1) % 4
        b.poly([A_[i], A_[j], B_[j], B_[i]], "taille", c)
    b.bloc((0, 5.0, z), (1.5, .16, 1.5), "taille", CAL2)
    b.bloc((0, 5.10, z), (1.0, .06, 1.0), "enduit", NOIR)
    for x, zz, t in ((0, .71, (1.4, .28, .14)), (0, -.71, (1.4, .28, .14)), (.71, 0, (.14, .28, 1.4)), (-.71, 0, (.14, .28, 1.4))):
        b.bloc((x, 5.2, z + zz), t, "taille", c)
    P = b.mur((-.75, z + 1.41), (.75, z + 1.41), 1.6, "taille", c, [por(.75, 1.0, 1.35, porte="ouverte", arc=.45, claveaux=CAL, seuil=False)])
    b.poly([(-.3, .1, z + 1.40), (.3, .1, z + 1.40), (.22, .5, z + 1.30), (-.22, .5, z + 1.30)], "lumiere", "ff6a1e")
    b.bloc((0, .05, z + 2.0), (.36, .10, 1.4), "terre", "4a3a30")
    b.poly([(-.07, .11, z + 2.6), (.07, .11, z + 2.6), (.07, .11, z + 1.3), (-.07, .11, z + 1.3)], "lumiere", "ff5a14")
    b.barre((-1.7, 0, z + .4), (-1.7, 2.6, z + .4), .16, .16, c="6e4f36")                     # le soufflet
    b.barre((-2.3, 2.55, z + .4), (-1.0, 2.35, z + .4), .12, .12, c="6a4a30")
    b.barre((-2.25, .55, z + .4), (-1.25, .75, z + .4), .75, .07, c="6a4428", cote=(0, 1, 0))
    b.barre((-2.25, 1.15, z + .4), (-1.25, .85, z + .4), .75, .07, c="6a4428", cote=(0, 1, 0))
    b.barre((-2.15, .85, z + .4), (-1.3, .80, z + .4), .66, .36, "toile" if False else "enduit", "4a2f20", cote=(0, 1, 0))
    b.bloc((1.75, .2, z + .3), (.9, .4, 2.0), "planche", "5a4029", sans=(2,))
    b.poly([(1.4, .42, z + 1.25), (2.1, .42, z + 1.25), (2.1, .42, z - .65), (1.4, .42, z - .65)], "eau", "2f7f8c", .9)
    b.tas((1.2, 0, .2), .42, .32, "5a2a18", "a0522c", 24, .15, .10)
    b.tas((-1.35, 0, .15), .40, .30, "141112", "37302f", 24, .4, .09, 5)
    for sg in (-1, 1):
        b.bloc((sg * .82, .8, z + 1.33), (.16, 1.6, .16), "taille", c, sans=(2,))
    b.bloc((.62, .10, .35), (.7, .12, .2), "metal", "4a4e55", (0, 20, 0), g=.7)


def comptoir(b):
    c = "c08a58"
    b.bloc((0, .48, -.75), (2.5, .96, .75), "brique", c, sans=(2,))
    b.bloc((0, .99, -.75), (2.7, .09, .95), "planche", "9a7048")
    for x in (-1.25, 1.25):
        b.barre((x, 0, -.35), (x, 1.98, -.35), .08, .08, c="7a5836")
        b.barre((x, 0, -1.75), (x, 2.32, -1.75), .08, .08, c="7a5836")
    n = [6, 3, 1][b.L]                                                                      # le dais rayé, un peu creusé
    f = lambda t: (2.02 + .45 * t - .10 * np.sin(np.pi * t), .05 - 1.95 * t)
    for i in range(n):
        (y0, z0), (y1, z1) = f(i / n), f((i + 1) / n)
        b.poly([(-1.45, y0, z0), (1.45, y0, z0), (1.45, y1, z1), (-1.45, y1, z1)], "toile", "33679a", deux=True, o=(.12, 0, 0))
    b.poly([(-1.45, 1.80, .06), (1.45, 1.80, .06), (1.45, 2.02, .05), (-1.45, 2.02, .05)], "toile", "33679a", deux=True, o=(.12, 0, 0))
    jarre(b, (-.95, 1.03, -.85), .5, 1)
    amphore(b, (-.6, 1.03, -.95), .55, 2)
    corbeille(b, (-.15, 1.03, -.72), .19, .14, 3, ("a8332a", "d9603a"))
    corbeille(b, (.32, 1.03, -.78), .19, .14, 4, ("c9a03a", "ecd07a"))
    b.rond((.85, 1.03, -.75), .10, .06, .05, "metal", "b8873a", 12, .7)                      # la balance
    b.rond((.85, 1.08, -.75), .015, .012, .5, "metal", "b8873a", 6, .7)
    b.barre((.60, 1.56, -.75), (1.10, 1.56, -.75), .02, .02, "metal", "b8873a", g=.7)
    for s in (-.25, .25):
        b.rond((.85 + s, 1.24, -.75), .02, .10, .03, "metal", "d9b45c", 12, .8)
        for a in (-.07, .07):
            b.barre((.85 + s + a, 1.27, -.75), (.85 + s, 1.55, -.75), .006, .006, "metal", "8a6a3a")
    for i in range(4 if b.L < 2 else 2):
        b.bloc((.7 + .30 * (i % 2), .05 + .10 * (i // 2), .08), (.27, .09, .14), "metal", "a9adb3" if i % 2 else "b8743a", (0, 8 * i, 0), g=.7)
    ballot(b, (-1.0, 0, .05), (.55, .30, .36), "8a5a3a", 15)
    corbeille(b, (-.35, 0, .05), .22, .24, 5, ("6b7a34", "9fae5a"))


def charrette(b, plein=False):
    c = "8a6038"
    z = -.9
    b.bloc((0, .72, z), (1.05, .07, 1.55), "clin", c)
    for s in (-1, 1):
        b.bloc((s * .52, .95, z), (.05, .42, 1.55), "clin", "7a5232")
        for t in (-.7, 0, .7):
            b.barre((s * .555, .62, z + t), (s * .57, 1.20, z + t), .07, .05, c="6e4f36", cote=(1, 0, 0))
        b.roue((s * .72, .52, z - .1), .52, (1, 0, 0), .08, "5a3f28", 8, "planche", .17)
        b.barre((s * .34, .66, z + .8), (s * .30, .50, z + 2.25), .08, .08, c="7a5836")
    b.bloc((0, .95, z - .77), (1.05, .42, .05), "clin", "7a5232")
    b.barre((-.80, .52, z - .1), (.80, .52, z - .1), .09, .09, c="604630")
    b.barre((-.36, .52, z + 2.15), (.36, .52, z + 2.15), .07, .07, c="6a4a30")
    if plein:
        for i in range(7 if b.L < 2 else 4):
            b.rond((-.33 + .22 * (i % 4) + .11 * (i // 4), .86 + .18 * (i // 4), z - .72), .105, .095, 1.5, "planche", ["6a4a30", "7a5836"][i % 2], 9, axe=(0, 0, 1), bas=True)


def voie_pavee(b):
    b.bloc((0, .02, -1.35), (4.4, .12, 2.7), "taille", CAL2, sans=(2, 3))
    b.poly([(-2.2, .085, 0), (2.2, .085, 0), (2.2, .085, -2.7), (-2.2, .085, -2.7)], "pave", "9a9385")
    for z in (-.12, -2.58):
        b.bloc((0, .10, z), (4.4, .12, .24), "taille", "b3aa96", sans=(2,))


def bras_canal(b, long=.625, terre_=False):
    """Une demi-section de canal vers +x : deux margelles et l'eau entre elles."""
    c = "7a5a3c" if terre_ else "b3aa96"
    for s in (-1, 1):
        if terre_:
            b.poly([(0, -.02, s * .62), (long, -.02, s * .62), (long, .14, s * .42), (0, .14, s * .42)][::s], "terre", c)
            b.poly([(0, .14, s * .42), (long, .14, s * .42), (long, .0, s * .26), (0, .0, s * .26)][::s], "terre", rgb(c) * .7)
        else:
            b.bloc((long / 2, .06, s * .40), (long, .26, .22), "taille", c, sans=(0, 1, 2))
    b.poly([(0, .06, .30), (long, .06, .30), (long, .06, -.30), (0, .06, -.30)], "eau", "2f7f8c" if not terre_ else "5a7f78", .9)


def bras_canal_sec(b, long=.625, terre_=False):
    bras_canal(b, long, terre_)
    b.b[-1]["c"][:] = rgb("6a5540")
    b.b[-1]["s"][:] = (MAT["terre"] + .5) / 64


def cour(b, sorte=0):
    pass


def marche_etalage(b, k=1):
    """Ce que le marchand étale devant sa bête."""
    if k == 2:
        b.poly([(-.2, .03, .0), (1.7, .03, .0), (1.7, .03, -1.5), (-.2, .03, -1.5)], "paille", "c9a45c")
        for x, z, h in ((-.15, -.05, 1.69), (1.65, -.05, 1.69), (-.15, -1.45, 2.0), (1.65, -1.45, 2.0)):
            b.barre((x, 0, z), (x, h, z), .05, .05, c="7a5836")
        n = [5, 3, 1][b.L]
        for i in range(n):
            g = lambda t: (1.75 + .4 * t - .16 * np.sin(np.pi * t), .1 - 1.7 * t)
            (y0, z0), (y1, z1) = g(i / n), g((i + 1) / n)
            b.poly([(-.3, y0, z0), (1.8, y0, z0), (1.8, y1, z1), (-.3, y1, z1)], "enduit", "ddcfa8", deux=True)
        for i in range(3):
            b.bloc((.25 + .5 * (i % 2), .09 + .09 * i, -.55 - .3 * (i // 2)), (.55, .12, .38), "enduit", ["8a5a3a", "a8432c", "b39a6a"][i], (0, 20 * i, 0))
        amphore(b, (1.35, 0, .12), 1.0, 1)
        amphore(b, (1.62, 0, .0), .9, 2)
    else:
        jarre(b, (-1.2, 0, .1), .62, 1)
        jarre(b, (-.8, 0, .22), .45, 2)
        amphore(b, (-.45, 0, .1), .75, 3)
        ballot(b, (.35, 0, .2), (.62, .28, .38), "8a5a3a", 12)
        ballot(b, (.42, .26, .18), (.5, .2, .32), "b39a6a", -8)
        corbeille(b, (1.15, 0, .2), .22, .22, 4, ("2b2f45", "5a5f80") if k == 1 else ("a8743a", "d9b45c"))


ANTIQUITE = {
    "maison_briques": (maison_briques, {}), "maison_briques2": (maison_briques, V(etage=1, c="b57a4c", auvent=False, porte="7a4a2a", graine=2)), "maison_briques3": (maison_briques, V(enduit=True, c="d9c49a", x=.5, graine=3, porte="33566a")),
    "maison_briques4": (maison_briques, V(etage=-1, enduit=True, c="cf9f6c", graine=4, porte="5a3a24")), "maison_briques5": (maison_briques, V(l=5.2, p=3.9, c="9a5c3a", graine=5, x=.2)), "maison_briques6": (maison_briques, V(etage=1, c="c2946a", graine=6, porte="8a3a24")),
    "maison_colombages": (maison_colombages, {}), "maison_colombages2": (maison_colombages, V(axe="z", crep="d8b98a", bois="7a543c", graine=2, toit="8a4a30", pt=2.9, volets="4a6a4a")), "maison_colombages3": (maison_colombages, V(crep="cf9a6a", graine=3, lucarne=True, volets="7a2f24", rez="moellon")),
    "maison_colombages4": (maison_colombages, V(axe="z", crep="e6dcc4", bois="5c4638", toit="4a5468", mat="ardoise", graine=4, pt=3.0, porte="33566a")), "maison_colombages5": (maison_colombages, V(l=4.7, crep="c2ad84", toit="9a5f48", graine=5, volets="33566a")), "maison_colombages6": (maison_colombages, V(axe="z", l=4.6, crep="b88c6c", graine=6, pt=2.7, rez="moellon")),
    "stele_lois": (stele, {}), "pressoir": (pressoir, {}), "poulailler": (poulailler, {}), "four_pain": (four_pain, {}), "bains": (bains, {}), "forge": (forge, {}), "bas_fourneau": (bas_fourneau, {}), "cadran_solaire": (cadran_solaire, {}),
    "fontaine": (fontaine, {}), "fontaine_seche": (fontaine, V(sec=True)), "fontaine_jet": (jet, {}), "four_a_chaux": (four_a_chaux, {}), "agora": (agora, {}), "caserne": (caserne, {}), "ecurie": (ecurie, {}), "tour_guet": (tour_guet, {}), "port": (port, {}), "pont_ponton": (ponton, {}),
    "thermes": (thermes, {}), "moulin_eau": (moulin_eau, {}), "moulin_eau_roue": (moulin_eau_roue, {}), "moulin_vent": (moulin_vent, {}), "moulin_vent_ailes": (moulin_vent_ailes, {}), "horloge": (horloge, {}), "haut_fourneau": (haut_fourneau, {}), "comptoir": (comptoir, {}),
    "charrette": (charrette, {}), "charrette2": (charrette, V(plein=True)), "voie_pavee": (voie_pavee, {}), "etalage_marchand": (marche_etalage, V(k=1)), "etalage_marchand2": (marche_etalage, V(k=2)), "etalage_marchand3": (marche_etalage, V(k=3)),
    **{f"bras_{n}{s}{q}": (f, V(long=l, terre_=t)) for n, t in (("canal", False), ("canal_terre", True)) for s, l in (("", .625), ("_d", .884)) for q, f in (("", bras_canal), ("_sec", bras_canal_sec))},
}


def un_(a):
    return un(a, ANTIQUITE)


if __name__ == "__main__":
    from prehistoire import main
    main(ANTIQUITE, un_)
