"""Ce qui roule et ce qui meuble la ville : chariots, chars, engins de siège, trains, fusées, cours, étals, bornes, étendards.
Tout véhicule regarde +z ; ses roues sont des pièces à part (« _roue », axe x) que le jeu fait tourner.
python engins.py dossier [noms]"""
from navires import *
from nature import _u

FONTE, FERC, VERTL, BLEUL, ROUGEW, LAIT = "24272a", "6d767c", "2f5038", "2f4f78", "7d3228", "c9a24a"


def roue_bois(b, r=.62, rais=8, l=.10, c="8a6442", fer=True, axe=1.5):
    """Une paire de roues sur leur essieu."""
    k = [24, 12, 8][b.L]
    for x in (-axe / 2, axe / 2):
        A = np.arange(k + 1) / k * 2 * np.pi
        P = lambda t, q: np.array([x, np.sin(t) * q, np.cos(t) * q])
        for i in range(k):
            b.barre(P(A[i], r * .90), P(A[i + 1], r * .90), r * .15, l, "planche", c, cote=(1, 0, 0))
            if fer:
                b.barre(P(A[i], r * .985), P(A[i + 1], r * .985), r * .035, l * 1.08, "metal", "4a4a4c", cote=(1, 0, 0), g=.45)
        n = rais if b.L < 2 else max(4, rais // 2)
        for i in range(n):
            t = i / n * 2 * np.pi
            b.barre(P(t, r * .1), P(t, r * .86), r * .10, l * .55, "planche", c, cote=(1, 0, 0))
        b.rond((x - l * .8, 0, 0), r * .19, r * .19, l * 1.6, "planche", "6e4f36", [12, 8, 6][b.L], bas=True, axe=(1, 0, 0))
        b.rond((x + np.sign(x) * l * .55 - .03, 0, 0), r * .09, r * .09, .10, "metal", LAIT if fer else "4a4a4c", 8, .5, bas=True, axe=(1, 0, 0))
    b.rond((-axe / 2, 0, 0), .05, .05, axe, "planche", "5f4330", 8, axe=(1, 0, 0))


def roue_pleine(b, r=.60, l=.13, axe=1.4, c="8a6442"):
    for x in (-axe / 2, axe / 2):
        b.rond((x - l / 2, 0, 0), r, r, l, "planche", c, [24, 14, 8][b.L], bas=True, axe=(1, 0, 0))
        for s in (-1, 1) if b.L == 0 else ():
            for d in (-r * .42, r * .42):
                b.bloc((x + s * (l / 2 + .015), 0, d), (.04, np.sqrt(r * r - d * d) * 1.7, .09), "planche", "6e4f36")
        b.rond((x - l * .9, 0, 0), .12, .12, l * 1.8, "planche", "5f4330", 10, bas=True, axe=(1, 0, 0))
    b.rond((-axe / 2, 0, 0), .06, .06, axe, "planche", "5f4330", 8, axe=(1, 0, 0))


def caisse_char(b, l, p, y, h, c="a87c4c", bord=.05, ouvert=False, evase=0.):
    """Un fond et ses ridelles."""
    b.bloc((0, y, 0), (l, .08, p), "planche", "8a6442")
    for z in (-p * .32, p * .32):
        b.bloc((0, y - .09, z), (l * .98, .10, .12), "planche", "6e4f36")
    n = 3 if h > .3 else 2
    for i in range(n):
        yy = y + .10 + (h - .06) * (i + .5) / n
        e = evase * (yy - y)
        for s in (-1, 1):
            b.bloc((s * (l / 2 + e), yy, 0), (bord, h / n * .84, p), "planche", c)
        for s in (-1, 1) if not ouvert else (1,):
            b.bloc((0, yy, s * p / 2), (l + 2 * e, h / n * .84, bord), "planche", c)
    for s in (-1, 1):
        for z in (-p * .46, 0, p * .46):
            b.barre((s * (l / 2 + .04), y - .1, z), (s * (l / 2 + .04 + evase * h), y + h + .10, z), .07, .06, "planche", "6e4f36", cote=(s, 0, 0))


def brancards(b, y, z0, l=1.9, ecart=.50, monte=.12, joug=False):
    if joug:
        b.barre((0, y, z0 - .3), (0, y + monte, z0 + l), .10, .10, "planche", "7a5638", cote=(0, 1, 0))
        b.barre((-.62, y + monte + .07, z0 + l * .92), (.62, y + monte + .07, z0 + l * .92), .10, .10, "planche", "6e4f36", cote=(0, 1, 0))
        return
    for s in (-1, 1):
        b.barre((s * ecart * .8, y, z0 - .3), (s * ecart, y + monte, z0 + l), .07, .07, "planche", "7a5638", cote=(0, 1, 0))


def sac(b, p, r=.24, c="cdb88c", graine=0):
    p = np.asarray(p, float)
    k = [12, 8, 5][b.L]
    b.rond(p, r, .05, r * 1.75, "toile", c, k, galbe=[(0, r * .75), (.15, r), (.5, r * .98), (.75, r * .55), (.82, r * .28), (.88, r * .30), (1, r * .42)])
    if b.L == 0:
        b.rond(p + Y * r * 1.42, r * .31, r * .31, .035, "enduit", CORDE, k, haut=False)


def char_boeufs(b):
    caisse_char(b, 1.15, 1.75, .92, .42, evase=.10)
    brancards(b, .86, .8, 2.0, joug=True)
    for i, (x, z) in enumerate([(-.28, -.5), (.28, -.45), (-.25, .05), (.28, .1), (-.05, .5)]):
        sac(b, (x, .97, z), .27, ["cdb88c", "bfa878", "d6c49a"][i % 3])


def chariot_rayons(b):
    caisse_char(b, 1.10, 2.35, .98, .40, evase=.08)
    brancards(b, .90, 1.2, 1.9)
    for i, (x, z) in enumerate([(-.33, -.85), (0, -.85), (.33, -.85), (-.33, -.55), (.02, -.55), (.34, -.55)]):
        b.rond((x, 1.02, z), .1, .05, .72, "enduit", ["a5533f", "b06a45", "9a4a38"][i % 3], [12, 8, 5][b.L], galbe=[(0, .06), (.3, .16), (.62, .16), (.8, .06), (.95, .055), (1, .08)], c_haut="3a2018")
    for i in range([26, 10, 4][b.L]):
        a = i * 2.4
        r = .34 * np.sqrt(i / 26)
        b.boule((np.cos(a) * r * 1.2, 1.36 - r * .6, .05 + np.sin(a) * r), .085 * [1, 1.4, 2][b.L], "metal", ["b8402f", "c98a34", "8f9a3f"][i % 3], .35, n=7)
    b.bloc((0, 1.16, .05), (.95, .3, .85), "paille", "a88550")
    sac(b, (-.25, 1.02, .82), .25)
    sac(b, (.28, 1.02, .85), .24, "bfa878")


def chariot_bache(b):
    caisse_char(b, 1.20, 2.5, .98, .46, evase=.06)
    brancards(b, .90, 1.25, 1.9)
    n, m = [12, 8, 5][b.L], [10, 6, 3][b.L]
    G = np.zeros((m + 1, n + 1, 3))
    for i in range(m + 1):
        z = -1.42 + 2.84 * i / m
        creux = .045 * (1 - np.cos(i / m * 2 * np.pi * 4))
        for j in range(n + 1):
            a = np.pi * j / n
            G[i, j] = [np.cos(a) * (.74 - creux * .4) * (1 if abs(np.cos(a)) < .97 else .97), 1.34 + max(0, np.sin(a)) ** .72 * (1.10 - creux) - (.18 if j in (0, n) else 0), z]
    du, dv = np.gradient(G, axis=0), np.gradient(G, axis=1)
    N = _u(np.cross(du, dv))
    N = np.where((N * (G - [0, 1.2, 0])).sum(-1, keepdims=True) * 0 + np.sign((N[..., :2] * (G[..., :2] - [0, 1.2])).sum(-1, keepdims=True)) < 0, -N, N)
    i, j = np.meshgrid(np.arange(m), np.arange(n), indexing="ij")
    q = (i * (n + 1) + j).ravel()
    F = np.r_[np.c_[q, q + n + 1, q + n + 2], np.c_[q, q + n + 2, q + 1]]
    V = G.reshape(-1, 3)
    d = np.cross(V[F[0, 1]] - V[F[0, 0]], V[F[0, 2]] - V[F[0, 0]])
    if d @ N.reshape(-1, 3)[F[0, 0]] < 0:
        F = F[:, ::-1]
    uv = np.stack([V[:, 2], np.tile(np.linspace(0, 2.6, n + 1), m + 1)], 1)
    b.brut(V, N.reshape(-1, 3), F, "enduit", "dccfb0", uv)
    b.brut(V, -N.reshape(-1, 3), F[:, ::-1], "enduit", "8f8266", uv)
    for z in (-1.25,):
        b.poly([(np.cos(a) * .70, 1.34 + max(0, np.sin(a)) ** .72 * 1.05, z) for a in np.linspace(np.pi, 0, 9)], "enduit", "1d1815", deux=True)
    if b.L < 2:
        for i in range(0, m + 1, max(1, m // 4)):
            P = G[i] + (0, .012, 0)
            for a, d in zip(P[:-1], P[1:]):
                b.barre(a, d, .035, .03, "enduit", "a8966c", cote=(0, 0, 1))


def char_guerre(b):
    """Une caisse basse ouverte derrière, son front arrondi laqué de rouge, un carquois de javelots."""
    b.bloc((0, .72, 0), (1.10, .07, .95), "planche", "8a6442")
    n = [14, 8, 5][b.L]
    A = np.linspace(-np.pi * .5, np.pi * .5, n + 1)
    f = lambda a, h: np.array([np.sin(a) * .58, h, -.10 + max(0, np.cos(a)) * .55 - (.38 if abs(a) > 1.5 else 0)])
    H = lambda a: 1.16 + .36 * max(0, np.cos(a)) ** 1.2
    for a, d in zip(A[:-1], A[1:]):
        q = [f(a, .74), f(d, .74), f(d, H(d)), f(a, H(a))]
        b.poly(q, "metal", "8f3a34", .35, deux=True)
        b.barre(q[3], q[2], .06, .06, "enduit", LAIT, cote=(0, 0, 1), g=.4)
        b.barre(q[0], q[1], .06, .05, "enduit", LAIT, cote=(0, 0, 1), g=.4)
    b.rond((0, 1.12, .44), .17, .14, .05, "metal", LAIT, 14, .8, axe=(0, 0, 1))
    brancards(b, .70, .4, 2.3, monte=.30, joug=True)
    b.rond((.50, .95, -.12), .09, .10, .62, "enduit", "6e3a28", 10, axe=(.15, 1, .1), c_haut="1d1411")
    for i in range(4 if b.L < 2 else 2):
        p = np.array([.55 + (i % 2) * .07, 1.4, -.10 + (i // 2) * .07])
        q = p + (.12, .85, .05)
        b.barre(p, q, .025, .025, "planche", "b98f5c")
        b.rond(q, .035, .002, .16, "metal", "c9b26a", 5, .7, axe=q - p)


# ------------------------------------------------------------------------ les engins de siège
def belier(b):
    """Une galerie sur roues couverte de peaux ; le bélier est une pièce à part, pendue à ses cordes."""
    for s in (-1, 1):
        b.barre((s * .72, .52, -1.8), (s * .72, .52, 1.8), .16, .16, "planche", "7a5638")
        for z in (-1.6, 0, 1.6):
            b.barre((s * .72, .5, z), (s * .72, 1.75, z), .13, .13, "planche", "8a6442")
            b.barre((s * .72, 1.72, z), (0, 2.45, z), .11, .11, "planche", "8a6442")
        b.barre((s * .72, 1.75, -1.85), (s * .72, 1.75, 1.85), .12, .12, "planche", "7a5638")
    for z in (-1.6, 0, 1.6):
        b.barre((-.72, .52, z), (.72, .52, z), .13, .13, "planche", "7a5638")
    b.barre((0, 2.47, -1.95), (0, 2.47, 1.95), .13, .13, "planche", "6e4f36")
    for s in (-1, 1):
        q = [(s * 1.0, 1.42, 2.0 * s), (s * 1.0, 1.42, -2.0 * s), (0, 2.52, -2.0 * s), (0, 2.52, 2.0 * s)]
        b.pan(*q, "planche", "8a6040", ep=.05)
        if b.L < 2:
            r = np.random.default_rng(3)
            for i in range(5):                                                                         # les peaux mouillées contre le feu
                z0 = -1.95 + i * .80
                c = ["9a7a58", "7a5a40", "b08f68", "6a4a34", "a8855c"][(i + (s > 0) * 2) % 5]
                e = np.array([s * 1.10, 1.10, 0]) / np.hypot(1.1, 1.1)
                o = np.array([s * .80, .80, 0]) * .13
                P = lambda t, z: np.array([s * (1.05 - 1.02 * t), 1.36 + 1.13 * t, z]) + o
                n = 6
                ha = [P(.02 + .10 * r.uniform(), z0 + .82 * j / n) for j in range(n + 1)]
                hb = [P(.97, z0 + .82 * j / n) for j in range(n + 1)]
                for j in range(n):
                    w = [ha[j], ha[j + 1], hb[j + 1], hb[j]]
                    b.poly(w if s < 0 else w[::-1], "enduit", c, deux=True)


def belier_poutre(b):
    b.rond((0, 0, -1.7), .16, .17, 3.6, "planche", "7a5638", [14, 9, 6][b.L], bas=True, axe=(0, 0, 1))
    b.rond((0, 0, 1.75), .20, .22, .30, "metal", "6a6f74", [14, 9, 6][b.L], .5, bas=True, axe=(0, 0, 1))
    b.rond((0, 0, 2.05), .22, .06, .30, "metal", "7d8388", [14, 9, 6][b.L], .6, axe=(0, 0, 1))
    for z in (-1.2, -.2, 1.0):
        b.rond((0, 0, z), .19, .19, .07, "metal", "4a4d50", 12, .5, haut=False, axe=(0, 0, 1))
    for z in (-1.1, 1.1):
        for s in (-1, 1):
            cordage(b, (0, .12, z), (s * .10, 1.05, z), .035)


def bombarde_corps(b):
    """L'affût de bois ; le fût de fer cerclé est posé dessus."""
    for s in (-1, 1):
        b.barre((s * .42, .62, -1.35), (s * .42, .66, 1.25), .22, .22, "planche", "7a5638")
    for z in (-1.1, -.2, .8):
        b.bloc((0, .62, z), (.9, .16, .20), "planche", "8a6442")
    b.bloc((0, .95, -1.22), (.92, .75, .16), "planche", "8a6442")
    for s in (-1, 1):
        b.barre((s * .3, .9, -1.3), (s * .45, .1, -2.0), .10, .10, "planche", "7a5638")
    for z in (-.75, .55):
        b.bloc((0, .80, z), (.8, .22, .26), "planche", "6e4f36")


def bombarde_fut(b):
    k = [22, 12, 8][b.L]
    d = (0, .10, 1)
    p = np.array([0, 1.0, -1.05])
    e = _u(np.array(d, float))
    b.rond(p, .24, .24, .85, "metal", "54595e", k, .5, bas=True, axe=d)
    b.rond(p + e * .85, .33, .36, 1.55, "metal", "5d6368", k, .5, bas=True, axe=d, c_haut="0c0b0b")
    b.rond(p + e * 2.40, .40, .40, .12, "metal", "4d5257", k, .5, bas=True, axe=d, c_haut="0c0b0b")
    b.rond(p + e * 2.525, .36, .28, .01, "metal", "4d5257", k, .5, haut=False, axe=d)
    n = [11, 6, 0][b.L]
    for i in range(n):
        t = .10 + 2.2 * i / n
        r = .265 if t < .84 else .355 + .02 * (t - .85)
        b.rond(p + e * t, r + .02, r + .02, .075, "metal", "454a4e", k, .5, bas=True, axe=d)


def bras_chassis(b, l, p, y, c="8a6442"):
    for s in (-1, 1):
        b.barre((s * l / 2, y, -p / 2), (s * l / 2, y, p / 2), .15, .15, "planche", c)
    for z in (-p * .42, 0, p * .42):
        b.barre((-l / 2, y, z), (l / 2, y, z), .13, .13, "planche", "7a5638")


def catapulte(b):
    bras_chassis(b, 1.05, 2.5, .62)
    for s in (-1, 1):
        b.barre((s * .52, .62, .62), (s * .52, 1.85, .62), .17, .17, "planche", "8a6442")
        b.barre((s * .52, .66, -.55), (s * .52, 1.55, .58), .11, .11, "planche", "7a5638")
        b.barre((s * .52, .66, 1.15), (s * .52, 1.45, .68), .10, .10, "planche", "7a5638")
        for i in range(6 if b.L == 0 else 2):
            b.rond((s * (.24 + i * .045), .78, .15), .13, .13, .05, "toile", ["b09a6a", "9a8556"][i % 2], 10, bas=True, axe=(1, 0, 0))
    b.barre((-.62, 1.85, .62), (.62, 1.85, .62), .17, .17, "planche", "7a5638")
    b.bloc((0, 1.72, .53), (.50, .24, .10), "toile", "8f6f4a")                                       # le coussin où frappe le bras
    b.rond((-.62, .72, -1.05), .09, .09, 1.24, "planche", "7a5638", 10, bas=True, axe=(1, 0, 0))        # le treuil
    for s in (-1, 1):
        for a in (0, 1.57):
            e = np.array([0, np.cos(a), np.sin(a)]) * .34
            b.barre(np.array([s * .66, .72, -1.05]) - e, np.array([s * .66, .72, -1.05]) + e, .05, .05, "planche", "6e4f36", cote=(1, 0, 0))


def catapulte_bras(b):
    """Le bras et sa cuillère ; pivot à l'origine, dressé vers +y."""
    b.barre((0, 0, 0), (0, 1.55, 0), .13, .13, "planche", "8a6442", cote=(1, 0, 0))
    for y in (.3, .7, 1.1):
        b.rond((0, y, 0), .10, .10, .08, "toile", CORDE, 8)
    b.rond((0, 1.66, -.10), .06, .19, .14, "planche", "7a5638", 12, axe=(0, 0, 1), haut=False)
    b.rond((0, 1.66, -.09), .05, .18, .13, "planche", "5f4330", 12, axe=(0, 0, 1), haut=False, dedans=True)


def boulet_pierre(b):
    b.a.append(pierre((0, 0, 0), (.32, .30, .32), 2, 5, ("6e6a62", "a39d90")))


def trebuchet(b):
    bras_chassis(b, 1.35, 3.4, .50)
    for s in (-1, 1):
        for z in (-1.15, 1.15):
            b.barre((s * .67, .50, z), (s * .45, 2.75, 0), .15, .15, "planche", "8a6442")
        b.barre((s * .57, 1.5, -.62), (s * .57, 1.5, .62), .11, .11, "planche", "7a5638")
        b.barre((s * .67, .5, 0), (s * .47, 2.75, 0), .12, .12, "planche", "7a5638")
    b.rond((-.62, 2.78, 0), .08, .08, 1.24, "planche", "5f4330", 10, bas=True, axe=(1, 0, 0))
    b.bloc((0, .60, .5), (.42, .07, 2.2), "planche", "7a5638")


def trebuchet_bras(b):
    """La verge ; pivot à l'origine : le long bras vers +y, le contrepoids vers -y."""
    b.barre((0, -.75, 0), (0, 2.85, 0), .16, .16, "planche", "8a6442", cote=(1, 0, 0))
    for y in (-.5, .15, .8, 1.5, 2.2):
        b.rond((0, y, 0), .115, .115, .07, "metal", "4a4d50", 8, .4)
    b.barre((0, 2.80, 0), (0, 3.05, -.08), .03, .03, "metal", "4a4d50")


def trebuchet_poids(b):
    """La huche de pierres, pendue sous le bout court (origine : son crochet)."""
    for s in (-1, 1):
        b.barre((s * .30, 0, 0), (s * .33, -.55, 0), .06, .06, "metal", "4a4d50")
    b.boite(.80, .70, .62, "planche", "8a6442", z=.35, y0=-1.15)
    b.poly([(-.4, -1.15, .35), (-.4, -1.15, -.35), (.4, -1.15, -.35), (.4, -1.15, .35)], "planche", "6e4f36")
    r = np.random.default_rng(2)
    for i in range([12, 6, 2][b.L]):
        b.a.append(pierre((r.uniform(-.28, .28), -.58 + r.uniform(0, .1), r.uniform(-.24, .24)), (.26, .22, .26), 2, i, ("6e6a62", "a39d90")))


def echelle_siege(b, h=3.6):
    """Une échelle dressée, pied à l'origine."""
    for s in (-1, 1):
        b.barre((s * .27, 0, 0), (s * .22, h, 0), .075, .075, "planche", "9a7048")
    for i in range(int(h / .33)):
        y = .25 + i * .33
        b.barre((-.32 + .012 * i * .5, y, .02), (.32 - .012 * i * .5, y, .02), .055, .055, "planche", "b08a5a")
        if b.L == 0:
            for s in (-1, 1):
                b.rond((s * (.27 - .05 * y / h), y - .03, 0), .062, .062, .06, "toile", CORDE, 7)


# ------------------------------------------------------------------------ les trains (unités du dessin d'origine : 1,4/16 m)
KT = 1.4 / 16
HR = .10                                                                                             # le dessus du rail


def T(x, y, z):
    return np.array([y * KT, z * KT + HR, x * KT])


def tb(b, x0, x1, y0, y1, z0, z1, mat, c, g=.1, **k):
    a, d = T(x0, y0, z0), T(x1, y1, z1)
    b.bloc((a + d) / 2, np.abs(d - a), mat, c, g=g, **k)


def tr(b, a, d, r, mat, c, g=.3, r2=None, n=None, **k):
    a, d = T(*a), T(*d)
    b.rond(a, r * KT, (r2 or r) * KT, np.linalg.norm(d - a), mat, c, n or [20, 12, 7][b.L], g, bas=True, axe=d - a, **k)


def train_roue(b, r=4.2, rais=8, c="8f3a2c"):
    """Une paire de roues et leur essieu."""
    k = [24, 14, 8][b.L]
    R = r * KT
    for s in (-1, 1):
        x = s * 5.2 * KT
        A = np.arange(k + 1) / k * 2 * np.pi
        P = lambda t, q: np.array([x, np.sin(t) * q, np.cos(t) * q])
        b.rond((x - .055, 0, 0), R, R, .11, "metal", FERC, k, .6, haut=False, axe=(1, 0, 0))
        b.rond((x - .055, 0, 0), R * .84, R * .84, .11, "metal", c, k, .4, haut=False, axe=(1, 0, 0), dedans=True)
        b.rond((x - s * .055 - .015, 0, 0), R * 1.10, R * 1.10, .03, "metal", FERC, k, .6, haut=False, axe=(1, 0, 0))
        for e in (-.055, .055):
            for i in range(k):
                q = [P(A[i], R * .84) + (e, 0, 0), P(A[i], R) + (e, 0, 0), P(A[i + 1], R) + (e, 0, 0), P(A[i + 1], R * .84) + (e, 0, 0)]
                b.poly(q if e < 0 else q[::-1], "metal", c, .4)
        for i in range(rais if b.L < 2 else 4):
            t = i / (rais if b.L < 2 else 4) * 2 * np.pi
            b.barre(P(t, .02), P(t, R * .88), R * .12, .05, "metal", c, cote=(1, 0, 0), g=.4)
        b.rond((x - .08, 0, 0), R * .20, R * .20, .16, "metal", c, 10, .4, bas=True, axe=(1, 0, 0))
        b.rond((x + s * .08 - .02, 0, 0), .035, .035, .04, "metal", LAIT, 8, .7, bas=True, axe=(1, 0, 0))
    b.rond((-5.2 * KT, 0, 0), .06, .06, 10.4 * KT, "metal", FONTE, 8, .4, axe=(1, 0, 0))


def train_grande_roue(b):
    train_roue(b, 6.4, 10)


def train_bielle(b):
    """La bielle d'accouplement des deux côtés, à mener en rond autour de son repos."""
    for s in (-1, 1):
        x = s * 7.4 * KT
        b.barre((x, 0, -14.0 * KT), (x, 0, 1.5 * KT), .09, .05, "metal", "9aa2a6", cote=(1, 0, 0), g=.7)
        for z in (-14.0, 1.5):
            b.rond((x - .05, 0, z * KT), .075, .075, .10, "metal", "9aa2a6", 10, .7, bas=True, axe=(1, 0, 0))


def chassis_train(b, a, d, large=9., z=5.):
    for c in (-1, 1):
        tb(b, a, d, c * large / 2 - 1.1, c * large / 2 + 1.1, z, z + 2.0, "tole", FONTE, .3)
    for x in (a, d):
        tb(b, x - .9, x + .9, -large / 2 - 1.8, large / 2 + 1.8, z - .4, z + 2.4, "tole", ROUGEW, .3)
        s = -1 if x == a else 1
        for c in (-1, 1):
            tr(b, (x, c * 4.2, z + 1), (x + s * 1.9, c * 4.2, z + 1), .6, "metal", FERC, .5)
            tr(b, (x + s * 1.9, c * 4.2, z + 1), (x + s * 2.5, c * 4.2, z + 1), 1.5, "metal", FERC, .5)
        b.barre(T(x, 0, z + .8), T(x + s * 2.6, 0, z + .5), .05, .07, "metal", FERC, g=.5)
    if b.L == 0:
        for x in np.linspace(a + 5, d - 5, 3):
            tb(b, x - .6, x + .6, -large / 2, large / 2, z + .2, z + 1.4, "tole", FONTE)


def locomotive(b):
    chassis_train(b, -23, 23)
    z = 14.6
    for c in (-1, 1):
        tr(b, (12.5, c * 6.6, 8), (19.5, c * 6.6, 8), 2.3, "metal", FONTE, .4)
        tr(b, (12.2, c * 6.6, 8), (12.9, c * 6.6, 8), 2.6, "metal", LAIT, .7)
        tr(b, (19.2, c * 6.6, 8), (19.8, c * 6.6, 8), 2.6, "metal", LAIT, .7)
        tb(b, -20, 9.5, c * 6.4 - 1.3, c * 6.4 + 1.3, 13.0, 13.6, "tole", FONTE, .3)
        b.barre(T(-9, c * 6.6, 19.5), T(17, c * 6.6, 19.5), .035, .035, "metal", LAIT, g=.7)
        if b.L == 0:
            for x in (-7, 1, 9, 16):
                b.boule(T(x, c * 6.4, 19.5), .035, "metal", LAIT, .7, n=6)
    tr(b, (-9, 0, z), (17, 0, z), 5.4, "metal", VERTL, .5)
    for x in (-8.5, -2.5, 3.5, 9.5, 15.0):
        tr(b, (x, 0, z), (x + .9, 0, z), 5.62, "metal", LAIT, .8)
    tr(b, (17, 0, z), (21, 0, z), 5.75, "metal", FONTE, .4)
    tr(b, (21, 0, z), (21.5, 0, z), 4.4, "metal", "34383b", .4, r2=4.1)
    tr(b, (21.5, 0, z), (22.0, 0, z), 1.1, "metal", LAIT, .8)
    if b.L == 0:
        for i in range(12):
            a = i / 12 * 2 * np.pi
            b.boule(T(21.05, np.cos(a) * 5.1, z + np.sin(a) * 5.1), .025, "metal", FERC, .5, n=5)
        b.barre(T(21.9, -2.4, z), T(21.9, 2.4, z), .03, .02, "metal", FERC, g=.6)
    tr(b, (18.8, 0, z + 4), (18.8, 0, z + 17), 1.9, "metal", FONTE, .4, r2=2.3)
    tr(b, (18.8, 0, z + 5), (18.8, 0, z + 5.8), 2.5, "metal", LAIT, .8)
    tr(b, (18.8, 0, z + 16), (18.8, 0, z + 18.4), 2.3, "metal", LAIT, .8, r2=3.4, c_haut="0c0a0a")
    tr(b, (6.5, 0, z + 4), (6.5, 0, z + 8.6), 2.6, "metal", LAIT, .85)
    b.boule(T(6.5, 0, z + 8.6), 2.6 * KT, "metal", LAIT, .85, demi=True, n=[16, 10, 6][b.L])
    tr(b, (-3.5, 0, z + 4), (-3.5, 0, z + 8.4), .8, "metal", LAIT, .8)
    b.boule(T(-3.5, 0, z + 8.6), 1.1 * KT, "metal", LAIT, .8, n=8)
    tr(b, (22.2, 0, 20.5), (23.2, 0, 20.5), 1.5, "metal", LAIT, .7)                                     # le fanal
    tr(b, (23.2, 0, 20.5), (23.4, 0, 20.5), 1.2, "lumiere", "ffe0a8", .7)
    tb(b, -15.5, -9, -5.6, 5.6, 8, 21.5, "metal", VERTL, .4)
    tb(b, -15.9, -8.6, -5.9, 5.9, 20.9, 21.9, "metal", LAIT, .7)
    tb(b, -15.7, -15.4, -2.0, 2.0, 11.5, 15.5, "metal", "33373a", .4)                                   # la porte du foyer
    if b.L == 0:
        for y in (-3, 0, 3):
            tr(b, (-15.5, y, 18.5), (-15.9, y, 18.5), 1.0, "enduit", "efe6cf", .4)
    tb(b, -23, -15, -6.8, 6.8, 7.2, 8.2, "planche", "8a6442")
    for c in (-1, 1):
        tb(b, -22.5, -15, c * 6.6 - .35, c * 6.6 + .35, 8, 15.5, "metal", VERTL, .4)
        tb(b, -22.7, -14.8, c * 6.6 - .5, c * 6.6 + .5, 15.4, 16.2, "metal", LAIT, .7)
        for x in (-22.3, -14.5):
            b.barre(T(x, c * 6.4, 15), T(x, c * 6.4, 36), .055, .055, "metal", FERC, g=.5)
    toit_train(b, -24, -12.6, 7.8, 36, 1.6, "2e3336")


def toit_train(b, a, d, large, z, h, c, bord=True):
    n = [10, 6, 3][b.L]
    Y_ = np.linspace(-large, large, n + 1)
    f = lambda y: z + h * (1 - (y / large) ** 2)
    for y0, y1 in zip(Y_[:-1], Y_[1:]):
        q = [T(a, y0, f(y0)), T(a, y1, f(y1)), T(d, y1, f(y1)), T(d, y0, f(y0))]
        b.poly(q[::-1], "tole", c, .25, u=(0, 0, 1))
        b.poly([x - Y * .05 for x in q], "planche", "6e4f36")
        for s, x in ((-1, a), (1, d)):
            w = [T(x, y0, f(y0)), T(x, y1, f(y1)), T(x, y1, f(y1)) - Y * .06, T(x, y0, f(y0)) - Y * .06]
            b.poly(w if s < 0 else w[::-1], "enduit", rgb(c) * .7, deux=True)
    for s in (-1, 1):
        b.barre(T(a, s * large, z) - Y * .03, T(d, s * large, z) - Y * .03, .06, .06, "enduit", rgb(c) * .7)


def tender(b):
    chassis_train(b, -13, 13)
    tb(b, -13, 13, -7, 7, 7, 8, "tole", FONTE)
    for c in (-1, 1):
        tb(b, -13, 13, c * 7 - .4, c * 7 + .4, 8, 16, "metal", VERTL, .4)
        tb(b, -13.2, 13.2, c * 7 - .6, c * 7 + .6, 15.8, 16.5, "metal", LAIT, .7)
        for z in (9.4, 14.1):
            tb(b, -11, 11, c * 7.45 - .06, c * 7.45 + .06, z, z + .4, "enduit", LAIT, .5)
    tb(b, -13.4, -12.6, -7, 7, 8, 16, "metal", VERTL, .4)
    tb(b, -13.6, -12.4, -7.2, 7.2, 15.8, 16.5, "metal", LAIT, .7)
    tb(b, 10, 10.8, -7, 7, 8, 13, "metal", VERTL, .4)
    houille(b, -12.4, 10, 6.4, 10.5, 7.)


def houille(b, a, d, large, z, haut, graine=5):
    """Le charbon, en tas allongé."""
    r = np.random.default_rng(graine)
    n = [9, 5, 3][b.L]
    X, W = np.linspace(a, d, n * 2 + 1), np.linspace(-large, large, n + 1)
    h = lambda x, y: z + haut * max(0, 1 - abs((x - (a + d) / 2) / ((d - a) / 2)) ** 3) * max(0, 1 - (y / large) ** 2) ** .7
    for x0, x1 in zip(X[:-1], X[1:]):
        for y0, y1 in zip(W[:-1], W[1:]):
            q = [T(x0, y0, h(x0, y0)), T(x1, y0, h(x1, y0)), T(x1, y1, h(x1, y1)), T(x0, y1, h(x0, y1))]
            b.poly(q, "terre", "191a1c", .3)
    for i in range([46, 14, 4][b.L]):
        x, y = r.uniform(a + 3.2, d - 3.2), r.uniform(-large * .62, large * .62)      # rien ne passe à travers les planches
        t = r.uniform(.16, .30) * [1, 1.3, 2][b.L]
        m = pierre(T(x, y, h(x, y) + .3), (t, t * .8, t), 1, i, ("121315", "3a3d42"))
        m["g"][:] = .55
        b.a.append(m)


def wagon_houille(b, charge=True):
    chassis_train(b, -14, 14)
    k = [4, 2, 1][b.L]
    for c in (-1, 1):
        for i in range(k):
            z0, z1 = 7.5 + 10 * i / k, 7.5 + 10 * (i + 1) / k - .12
            y0, y1 = 5.8 + .24 * (z0 - 7.5), 5.8 + .24 * (z1 - 7.5)
            q = [T(-14.5, c * y0, z0), T(14.5, c * y0, z0), T(14.5, c * y1, z1), T(-14.5, c * y1, z1)]
            b.poly(q if c > 0 else q[::-1], "planche", ["8a6040", "7a5236", "946a48"][i % 3], deux=True, u=(0, 1, 0))
        for x in (-13.6, -4.8, 4.8, 13.6):
            b.barre(T(x, c * 6.0, 7), T(x, c * 8.5, 17.4), .09, .06, "metal", FONTE, cote=(c, 0, 0), g=.4)
        b.barre(T(-14.7, c * 8.25, 17.6), T(14.7, c * 8.25, 17.6), .09, .07, "metal", FONTE, g=.4)
    for s in (-1, 1):
        q = [T(s * 14.5, -5.8, 7.5), T(s * 14.5, 5.8, 7.5), T(s * 14.5, 8.2, 17.5), T(s * 14.5, -8.2, 17.5)]
        b.poly(q if s > 0 else q[::-1], "planche", "8a6040", deux=True)
        b.barre(T(s * 14.5, -8.3, 17.6), T(s * 14.5, 8.3, 17.6), .09, .07, "metal", FONTE, g=.4)
    b.poly([T(-14, -5.8, 7.6), T(14, -5.8, 7.6), T(14, 5.8, 7.6), T(-14, 5.8, 7.6)], "planche", "5f4330")
    if charge:
        houille(b, -14, 14, 7.7, 15.0, 5.4)


def wagon_couvert(b):
    chassis_train(b, -17, 17)
    tb(b, -17, 17, -7.4, 7.4, 7, 22, "planche", ROUGEW, .1)
    for c in (-1, 1):
        tb(b, -5.4, 5.4, c * 7.8 - .35, c * 7.8 + .35, 7.6, 20.8, "planche", "8f3f32", .1)
        for x in (-5.4, 0, 5.4):
            tb(b, x - .35, x + .35, c * 8.1 - .3, c * 8.1 + .3, 7.6, 20.8, "enduit", FONTE, .3)
        if b.L < 2:
            for x0, x1 in ((-5.2, 0), (0, 5.2)):
                b.barre(T(x0, c * 8.2, 8.4), T(x1, c * 8.2, 20), .05, .03, "enduit", FONTE, cote=(c, 0, 0))
            b.barre(T(-11, c * 8.1, 21.2), T(11, c * 8.1, 21.2), .06, .05, "metal", FERC, g=.5)
            for x in (-11.5, 11.5):
                for i in range(3):
                    tb(b, x - 2.4, x + 2.4, c * 7.5 - .2, c * 7.5 + .2, 16.6 + i * 1.1, 17.2 + i * 1.1, "enduit", "5a231c")
        for x in (-16.6, 16.6):
            tb(b, x - .5, x + .5, c * 7.5 - .4, c * 7.5 + .4, 7, 22, "enduit", FONTE, .3)
    for s in (-1, 1):
        b.poly([T(s * 17, y, 22 + 2.7 * (1 - (y / 8.3) ** 2)) for y in np.linspace(-7.4, 7.4, 7)] [::s] if False else [T(s * 17, y, 22 + 2.6 * (1 - (y / 7.6) ** 2)) for y in np.linspace(-7.4, 7.4, 7)][::-s], "planche", ROUGEW, deux=True)
    toit_train(b, -17.8, 17.8, 8.4, 22, 2.8, "4d5357")


def voiture(b):
    chassis_train(b, -20, 20)
    for c in (-1, 1):
        tb(b, -19, 19, c * 8.7 - .9, c * 8.7 + .9, 5.6, 6.2, "planche", "8a6442")
    tb(b, -19.6, 19.6, -7.4, 7.4, 7, 14.6, "metal", BLEUL, .45)
    tb(b, -19.6, 19.6, -7.35, 7.35, 14.6, 23, "enduit", "e2d8be", .2)
    for c in (-1, 1):
        for i in range(3):
            x0 = -19.5 + 13 * i
            for a, d in ((1.2, 4.0), (4.9, 7.9), (8.8, 11.6)):
                m, l = (a + d) / 2 + x0, d - a
                b.bloc(T(m, c * 7.42, 18.5), (.03, 5.4 * KT, l * KT), "vitre", "6e4f36", g=.7)
                if b.L == 0:
                    for q in (15.6, 21.4):
                        b.barre(T(x0 + a - .2, c * 7.5, q), T(x0 + d + .2, c * 7.5, q), .035, .04, "planche", "8a5a38", cote=(c, 0, 0))
                    for q in (a - .1, d + .1):
                        b.barre(T(x0 + q, c * 7.5, 15.6), T(x0 + q, c * 7.5, 21.4), .035, .04, "planche", "8a5a38", cote=(c, 0, 0))
            if b.L < 2:
                for a in (4.4, 8.4):
                    tb(b, x0 + a - .12, x0 + a + .12, c * 7.45 - .1, c * 7.45 + .1, 7.6, 22.4, "enduit", LAIT, .5)
                b.boule(T(x0 + 7.6, c * 7.8, 13.4), .05, "metal", LAIT, .8, n=6)
        tb(b, -19.8, 19.8, c * 7.5 - .12, c * 7.5 + .12, 14.2, 14.9, "enduit", LAIT, .5)
        tb(b, -19.8, 19.8, c * 7.45 - .1, c * 7.45 + .1, 7.0, 7.6, "enduit", LAIT, .5)
    for s in (-1, 1):
        tb(b, s * 19.7 - .1, s * 19.7 + .1, -7.5, 7.5, 14.2, 14.9, "enduit", LAIT, .5)
        b.poly([T(s * 19.6, y, 23 + 2.4 * (1 - (y / 7.6) ** 2)) for y in np.linspace(-7.35, 7.35, 7)][::-s], "enduit", "e2d8be", deux=True)
    toit_train(b, -20.6, 20.6, 8.5, 23, 2.7, "5a6166")
    for x in (-13, 0, 13):
        tr(b, (x, 0, 25.4), (x, 0, 27.4), 1.0, "metal", FONTE, .4)
        tr(b, (x, 0, 27.4), (x, 0, 28.2), 1.5, "metal", FONTE, .4, r2=.5)


def poteau_tele(b):
    from cites import poteau_telegraphe
    poteau_telegraphe(b, (0, 0, 0), 3.3)


def borne_rail(b):
    """Le butoir au bout d'une voie."""
    for s in (-1, 1):
        b.barre((s * .45, 0, 0), (s * .45, 1.0, 0), .16, .16, "planche", "5f4330")
        b.barre((s * .45, 0, -.8), (s * .45, .85, 0), .14, .14, "planche", "5f4330")
    b.bloc((0, .95, .05), (1.4, .26, .16), "planche", "a5432f")


# ------------------------------------------------------------------------ les fusées
def fusee_(b, sorte="etages"):
    k = [28, 16, 10][b.L]
    BL, NO = "e9ebea", "24282e"
    if sorte == "etages":
        H, R = 7.4, .46
        b.rond((0, .45, 0), R, R, H - 1.85, "metal", BL, k, .45)
        b.rond((0, H - 1.4, 0), R, .02, 1.4, "metal", BL, k, .45, haut=False, galbe=[(0, R), (.3, R * .93), (.6, R * .68), (.85, R * .32), (1, .02)])
        for y, h, c in ((1.0, .14, "a5432f"), (.55, .16, NO), (2.55, .28, NO), (4.4, .20, NO), (5.15, .14, NO)):
            b.rond((0, y, 0), R + .008, R + .008, h, "enduit", c, k, .4, haut=False)
        ail, al = NO, .62
    elif sorte == "reutilisable":
        H, R = 7.6, .52
        b.rond((0, .45, 0), R, R, H - 2.1, "metal", BL, k, .45)
        b.rond((0, H - 1.65, 0), R, .02, 1.65, "metal", NO, k, .45, haut=False, galbe=[(0, R), (.25, R * .95), (.55, R * .74), (.82, R * .38), (1, .02)])
        for y, h in ((3.9, .16), (.85, .10)):
            b.rond((0, y, 0), R + .008, R + .008, h, "enduit", NO, k, .4, haut=False)
        ail, al = NO, .70
        for i in range(2):
            a = i * np.pi + np.pi / 2
            e = np.array([np.sin(a), 0, np.cos(a)])
            b.poly([e * R * .95 + Y * 5.5, e * (R + .32) + Y * 5.4, e * (R + .32) + Y * 5.9, e * R * .95 + Y * 6.3], "metal", NO, deux=True)
    else:
        H, R = 8.0, .72
        b.rond((0, .5, 0), R, R, H - 2.6, "metal", "e6e9ee", k, .6)
        b.rond((0, H - 2.1, 0), R, .02, 2.1, "metal", "f0f2f4", k, .6, haut=False, galbe=[(0, R), (.25, R * .96), (.55, R * .76), (.82, R * .40), (1, .02)])
        for y in (1.35, 3.95):
            b.rond((0, y, 0), R + .008, R + .008, .12, "enduit", "5a6fb8", k, .4, haut=False)
        ail, al = "8f9ab0", .85
        for i in range(2):
            a = i * np.pi + np.pi / 2
            e = np.array([np.sin(a), 0, np.cos(a)])
            b.poly([e * R * .95 + Y * 3.9, e * (R + .42) + Y * 3.9, e * (R + .42) + Y * 4.6, e * R * .95 + Y * 5.2], "metal", ail, deux=True)
    if sorte != "etages":                                                                             # les hublots
        for i in range(3 if sorte == "reutilisable" else 6):
            y = (4.5 if sorte == "reutilisable" else 2.9) + i * .42
            b.rond((0, y, R - .02), .10, .10, .05, "metal", "9aa6b0", 12, .6, axe=(0, 0, 1))
            b.rond((0, y, R + .025), .075, .075, .012, "metal", "4a7a94", 12, .9, axe=(0, 0, 1))
    for i in range(4):
        a = i * np.pi / 2 + np.pi / 4
        e = np.array([np.sin(a), 0, np.cos(a)])
        t = np.array([np.cos(a), 0, -np.sin(a)]) * .035
        q = [e * R * .92 + Y * .35, e * (R + al * .55) + Y * .18, e * (R + al * .55) + Y * .80, e * R * .92 + Y * 1.7]
        b.poly([x + t for x in q][::-1], "metal", ail, .4)
        b.poly([x - t for x in q], "metal", ail, .4)
        for x, y in zip(q, q[1:] + q[:1]):
            b.poly([x - t, x + t, y + t, y - t], "metal", ail, .4, deux=True)
    for i in range(5 if sorte != "etages" else 4):                                                    # les tuyères
        a = i * 2 * np.pi / 4 + np.pi / 4
        p = (0, 0, 0) if i == 4 else (np.sin(a) * R * .52, 0, np.cos(a) * R * .52)
        b.rond(np.array(p) + Y * .05, .20, .11, .42, "metal", "4d5257", 12, .5, haut=False, galbe=[(0, .20), (.4, .16), (.8, .09), (1, .11)])
        b.rond(np.array(p) + Y * .05, .19, .10, .40, "metal", "17191b", 12, .3, haut=False, dedans=True, galbe=[(0, .19), (.4, .15), (.8, .08), (1, .10)])
    b.rond((0, .42, 0), R * .98, R, .05, "metal", NO, k, .3, bas=True)


# ------------------------------------------------------------------------ la rue : cours, étals, devants de porte
ADOBE = "c9a87c"


def muret(b, l, p, h=.62, porte=True, c=ADOBE):
    e = .24
    for s in (-1, 1):
        b.bloc((s * (l / 2 - e / 2), h / 2, -p / 2), (e, h, p), "enduit", c, sans=(2,))
    b.bloc((0, h / 2, -p + e / 2), (l - 2 * e, h, e), "enduit", c, sans=(2,))
    d = .85 if porte else 0
    if d:
        for s in (-1, 1):
            b.bloc((s * (l / 4 + d / 4 - e / 4), h / 2, -e / 2), (l / 2 - d / 2 - e / 2, h, e), "enduit", c, sans=(2,))
    for s in (-1, 1):
        b.bloc((s * (l / 2 - e / 2), h + .035, -p / 2), (e + .08, .09, p + .06), "taille", "d8c39a")
    b.bloc((0, h + .035, -p + e / 2), (l - 2 * e, .09, e + .08), "taille", "d8c39a")
    for s in (-1, 1):
        b.bloc((s * (l / 4 + d / 4 - e / 4), h + .035, -e / 2), (l / 2 - d / 2 - e / 2, .09, e + .08), "taille", "d8c39a")
    b.poly([(-l / 2 + e, .025, -e), (l / 2 - e, .025, -e), (l / 2 - e, .025, -p + e), (-l / 2 + e, .025, -p + e)], "terre", "a88a64")


def jarre(b, p, r=.20, h=.46, c="a8623f", creux=True):
    b.rond(p, r, r, h, "enduit", c, [16, 10, 6][b.L], .2, galbe=[(0, r * .55), (.25, r * .92), (.55, r), (.80, r * .72), (.90, r * .60), (1, r * .74)], c_haut="2a1712" if creux else c)


def linge(b, x0, x1, z, h=1.45, y=1.35):
    for x in (x0, x1):
        b.rond((x, 0, z), .045, .035, h, "planche", "7a5638", 7)
    cordage(b, (x0, h - .05, z), (x1, h - .05, z), .018, mou=.02)
    n = 3
    for i, c in enumerate(("e6dcc4", "a5533f", "d8c89a")):
        l = (x1 - x0) / n
        a, d = x0 + l * i + .06, x0 + l * (i + 1) - .06
        k = [5, 3, 1][b.L]
        H = [.62, .50, .70][i]
        X = np.linspace(a, d, k + 1)
        w = lambda j, v: (X[j], h - .06 - H * v, z + .05 * np.sin(j * 2.1 + i) * v)
        for j in range(k):
            b.poly([w(j, 1), w(j + 1, 1), w(j + 1, 0), w(j, 0)], "toile", c, deux=True)


def arbre_(b, p, h=1.7, r=1.05, graine=1, c=("2c4a20", "5a7d36", "8aa84f"), tronc="6e4f36"):
    p = np.asarray(p, float)
    b.rond(p, .15, .09, h, "planche", tronc, [10, 7, 5][b.L], galbe=[(0, .20), (.12, .15), (.6, .11), (1, .09)])
    for i in range(4 if b.L < 2 else 2):
        a = i * 1.7 + graine
        e = np.array([np.cos(a) * .6, .55, np.sin(a) * .6]) * r
        b.barre(p + Y * h * .72, p + Y * h * .72 + e, .07, .07, "planche", tronc)
    for x, y, z, q in ((0, .52, 0, .55), (.5, .25, .18, .42), (-.45, .3, .22, .42), (.1, .25, -.45, .40)):     # le cœur sombre du feuillage
        b.boule(p + np.array([x * r, h + y * r, z * r]), r * .72 * q, "terre", rgb(c[0]) * .55, aplati=.75, n=[9, 6, 5][b.L])
    for i, (x, y, z, q) in enumerate([(0, .55, 0, 1.), (.55, .25, .2, .75), (-.5, .3, .25, .75), (.1, .25, -.5, .72), (-.15, .85, .1, .65)]):
        b.verdure(p + np.array([x * r, h + y * r, z * r]), (r * .72 * q, r * .55 * q, r * .72 * q), c, int(150 + 130 * r), .20, graine * 7 + i)


def cour(b, n):
    l, p = 2.75, 2.35
    muret(b, l, p)
    if n == 1:
        arbre_(b, (-.45, 0, -1.45), 1.35, .95, 3)
        jarre(b, (.75, 0, -.65))
        jarre(b, (.95, 0, -1.1), .16, .36, "b87a52")
    elif n == 2:
        linge(b, -.95, .75, -1.55)
        b.bloc((.70, .20, -.70), (.62, .06, .32), "planche", "a8835a")
        for x in (.48, .92):
            b.bloc((x, .09, -.7), (.06, .18, .26), "planche", "7a5638")
        b.rond((-.6, 0, -.75), .22, .28, .24, "planche", "9a7048", 14, c_haut="7f9aa8", matiere_haut="eau")
    elif n == 3:
        for i in range(4):
            z = -.55 - i * .40
            b.bloc((0, .05, z), (1.95, .12, .24), "terre", "6b4a34")
            for j in range([9, 6, 3][b.L]):
                x = -.88 + 1.76 * j / [8, 5, 2][b.L]
                b.verdure((x, .17, z), (.10, .09, .09), (("3a5a24", "6f9a3c", "a8c060") if i % 2 else ("2f5a34", "5a8a52", "9ab87a")), 16, .13, i * 9 + j)
    elif n == 4:
        r = np.random.default_rng(4)
        for k_ in range(4):
            for j in range(5 - k_ if b.L < 2 else 3 - k_ // 2):
                b.rond((-1.0 + .02 * k_, .10 + k_ * .16, -1.55 + (j + k_ * .5) * .19 + .0), .092, .088, 1.05, "planche", ["8a6442", "7a5638", "9a7450"][(j + k_) % 3], 8, bas=True, axe=(1, 0, 0), c_haut="c9a878")
        b.rond((.55, 0, -1.2), .19, .18, .34, "planche", "7a5638", 12, c_haut="c9a878")                  # le billot et sa hache
        b.barre((.45, .42, -1.2), (.85, .72, -1.15), .04, .04, "planche", "a8835a")
        b.bloc((.46, .42, -1.2), (.16, .12, .04), "metal", "8a9298", g=.6)
        for i in range(10 if b.L == 0 else 3):
            b.bloc((.55 + r.uniform(-.5, .4), .04, -1.0 + r.uniform(-.5, .5)), (.12, .02, .05), "planche", "d0b080", (0, r.uniform(0, 180), 0))
    else:
        for x in (-.95, .45):
            for z in (-.75, -1.9):
                b.rond((x, 0, z), .05, .04, 1.45 if z < -1 else 1.25, "planche", "7a5638", 7)
        b.poly([(-1.05, 1.22, -.62), (.55, 1.22, -.62), (.55, 1.48, -2.0), (-1.05, 1.48, -2.0)], "toile", "c9b98f", deux=True)
        b.bloc((-.25, .42, -1.35), (1.0, .06, .5), "planche", "a8835a")
        for x in (-.65, .15):
            b.bloc((x, .2, -1.35), (.07, .4, .42), "planche", "7a5638")
        jarre(b, (-.45, .45, -1.35), .10, .20)
        jarre(b, (.05, .45, -1.3), .09, .16, "c98f60")
        jarre(b, (.85, 0, -.65), .22, .50)


def devant(b, n):
    if n == 1:
        jarre(b, (-.35, 0, -.1), .20, .44)
        jarre(b, (.08, 0, -.2), .16, .34, "b87a52")
        jarre(b, (.42, 0, 0), .13, .28, "96543a")
    elif n == 2:
        for k_ in range(3):
            for j in range(3 - k_):
                b.rond((-.42, .09 + k_ * .155, -.3 + (j + k_ * .5) * .19), .09, .088, .85, "planche", ["8a6442", "7a5638", "9a7450"][(j + k_) % 3], [10, 7, 5][b.L], bas=True, axe=(1, 0, 0), c_haut="c9a878")
    elif n == 3:
        b.bloc((0, .10, -.1), (.92, .10, .36), "planche", "8a6442")
        for s in (-1, 1):
            b.bloc((0, .22, -.1 + s * .17), (.96, .24, .06), "planche", "9a7048")
            b.bloc((s * .46, .22, -.1), (.06, .24, .30), "planche", "7a5638")
        b.poly([(-.43, .28, .04), (.43, .28, .04), (.43, .28, -.24), (-.43, .28, -.24)], "eau", "6f98a8")
    elif n == 4:
        sac(b, (-.28, 0, -.12), .23)
        sac(b, (.24, 0, -.18), .22, "bfa878")
        sac(b, (.0, 0, .10), .18, "d6c49a")
    elif n == 5:
        b.bloc((0, .15, -.1), (.55, .30, .55), "planche", "8a6442", sans=(2,))
        b.bloc((0, .305, -.1), (.46, .02, .46), "terre", "5a4030")
        b.arbuste((0, .30, -.1), .40, .42)
        if b.L < 2:
            r = np.random.default_rng(2)
            for i in range(12):
                d = _u(r.normal(0, 1, 3) * (1, .6, 1) + Y * .3)
                b.boule(np.array([0, .72, -.1]) + d * .40, .035, "enduit", ["d8a0a8", "e6d8c0"][i % 2], n=6)
    else:
        linge(b, -.42, .42, -.1, 1.25)


def place_arbre(b):
    t = 2.3
    for s in (-1, 1):
        b.bloc((s * (t / 2 - .12), .19, -t / 2), (.24, .38, t), "taille", "b8ab92", sans=(2,))
        b.bloc((0, .19, -t / 2 + s * (t / 2 - .12)), (t - .48, .38, .24), "taille", "b8ab92", sans=(2,))
    b.poly([(-t / 2 + .2, .32, -.2), (t / 2 - .2, .32, -.2), (t / 2 - .2, .32, -t + .2), (-t / 2 + .2, .32, -t + .2)], "terre", "6b5038")
    arbre_(b, (0, .3, -t / 2), 2.1, 1.75, 5)
    jarre(b, (t / 2 + .15, 0, -.35), .17, .36)
    for i in range(4 if b.L < 2 else 0):
        b.verdure((np.cos(i * 1.6) * .7, .38, -t / 2 + np.sin(i * 1.6) * .7), (.22, .10, .2), n=26, taille=.13, graine=i + 40)


def etal(b, n):
    l, p = 1.65, .95
    b.bloc((0, .80, -p / 2), (l, .07, p), "planche", "a8835a")
    b.boite(l * .96, p * .9, .76, "planche", "8a6442" if n == 1 else "9a7048", z=-.05)
    for x in (-l / 2 + .03, l / 2 - .03):
        b.rond((x, 0, .10), .04, .035, 1.85, "planche", "6e4f36", 7)
        b.rond((x, 0, -p - .05), .04, .035, 2.15, "planche", "6e4f36", 7)
    q = [(-l / 2 - .15, 1.72, .28), (l / 2 + .15, 1.72, .28), (l / 2 + .15, 2.18, -p - .15), (-l / 2 - .15, 2.18, -p - .15)]
    if n == 1:
        k = [8, 6, 4][b.L]
        for i in range(k):
            a, d = i / k, (i + 1) / k
            f = lambda t, z: np.array(q[0 if not z else 3], float) + (np.array(q[1 if not z else 2], float) - q[0 if not z else 3]) * t
            c = "a5432f" if i % 2 else "e8dcc0"
            b.poly([f(a, 0), f(d, 0), f(d, 1), f(a, 1)], "enduit", c, deux=True)
            b.poly([f(a, 0) - Y * .20, f(d, 0) - Y * .20, f(d, 0), f(a, 0)], "enduit", c, deux=True)
    else:
        b.pan(*q, "paille", "c0a060", ep=.06)
    r = np.random.default_rng(n)
    G = [("c0472f", "metal"), ("d09a3a", "metal"), ("7f9a3f", "metal"), ("b87a4a", "enduit")] if n == 1 else [("d8c39a", "enduit"), ("7f8fa0", "metal"), ("b87a4a", "enduit"), ("c98a34", "metal")]
    for i, (c, m) in enumerate(G):
        x = -l / 2 + l * (i + .5) / 4
        b.bloc((x, .90, -.35), (l / 4 * .86, .14, .58), "planche", "8a6442", (12, 0, 0))
        for j in range([14, 6, 3][b.L]):
            b.boule((x + r.uniform(-.13, .13), 1.0 - r.uniform(0, .02), -.35 + r.uniform(-.22, .22)), .06 * [1, 1.3, 1.7][b.L], m, rgb(c) * r.uniform(.85, 1.1), .3, n=7)
    jarre(b, (-l / 2 - .28, 0, .05), .19, .40)
    if n == 2:
        b.rond((l / 2 + .28, 0, .05), .20, .24, .34, "paille", "b08d5a", 14, c_haut="8f6f4a")


# ------------------------------------------------------------------------ bornes, étendards, trophées
BLASONS = ["b0463a", "3f5f9a", "6f8f3a", "e6dcc4", "3f8f82", "c98a34", "4a3428", "c9a45a", "33509a", "8a8f94"]


def borne(b, c=None):
    k = [14, 9, 6][b.L]
    b.rond((0, 0, 0), .27, .22, 1.15, "moellon", "8f8b82", k, haut=False)
    b.boule((0, 1.15, 0), .22, "enduit", "9a968c", demi=True, n=k)
    b.rond((0, -.05, 0), .40, .34, .16, "moellon", "7a766e", k)
    if c:
        b.rond((0, .72, 0), .245, .238, .20, "enduit", c, k, haut=False)
    b.rond((0, 1.0, .19), .07, .07, .04, "enduit", "6e6a62", 10, axe=(0, 0, 1))
    if b.L < 2:
        for i in range(4):
            a = i * 1.7
            b.a.append(pierre((np.cos(a) * .42, .04, np.sin(a) * .42), (.16, .12, .14), 2, i, ("6e6a62", "a39d90")))


def embleme(b, n, p, r, vers=(0, 0, 1), c="e6dcc4"):
    """Le signe de chaque peuple, en relief léger : soleil, lune, montagne, taureau, vague, épi, étoile, arbre, losange, tour."""
    p, d = np.asarray(p, float), np.asarray(vers, float)
    x = np.cross(Y, d)
    P = lambda a, q: p + x * a * r + Y * q * r
    t = lambda a, q, l=.16: b.barre(P(*a), P(*q), l * r, .012, "enduit", c, cote=d)
    if n == 0:
        b.rond(p, r * .36, r * .36, .014, "enduit", c, 12, axe=d)
        for i in range(8):
            a = i * np.pi / 4
            t((np.cos(a) * .5, np.sin(a) * .5), (np.cos(a) * .85, np.sin(a) * .85), .13)
    elif n == 1:
        A = np.linspace(.7, 2 * np.pi - .7, 9)
        for a, e in zip(A[:-1], A[1:]):
            t((np.cos(a) * .6, np.sin(a) * .6), (np.cos(e) * .6, np.sin(e) * .6), .32 * np.sin((a + e) / 4) ** 2 + .04)
    elif n == 2:
        for a, q in (((-.8, -.45), (-.2, .5)), ((-.2, .5), (.15, -.05)), ((.0, .2), (.35, .65)), ((.35, .65), (.8, -.45)), ((-.8, -.45), (.8, -.45))):
            t(a, q)
    elif n == 3:
        b.rond(P(0, -.25), r * .34, r * .34, .014, "enduit", c, 10, axe=d)
        for s in (-1, 1):
            t((s * .2, .05), (s * .62, .25)); t((s * .62, .25), (s * .60, .75), .12)
    elif n == 4:
        for y in (-.4, .1, .6):
            for i in range(4):
                t((-.8 + i * .4, y - .1 * (i % 2)), (-.4 + i * .4, y - .1 * ((i + 1) % 2)), .13)
    elif n == 5:
        for s in (-.45, 0, .45):
            t((s, -.7), (s, .7), .16)
    elif n == 6:
        for i in range(5):
            a, e = i * 4 * np.pi / 5 + np.pi / 2, (i + 1) * 4 * np.pi / 5 + np.pi / 2
            t((np.cos(a) * .8, np.sin(a) * .8), (np.cos(e) * .8, np.sin(e) * .8), .15)
    elif n == 7:
        t((0, -.8), (0, 0), .16)
        b.rond(P(0, .25), r * .45, r * .45, .014, "enduit", c, 10, axe=d)
    elif n == 8:
        for a, q in (((0, .8), (.55, 0)), ((.55, 0), (0, -.8)), ((0, -.8), (-.55, 0)), ((-.55, 0), (0, .8))):
            t(a, q)
    else:
        t((0, -.75), (0, .35), .5)
        for s in (-.32, 0, .32):
            t((s, .35), (s, .7), .18)


def etendard(b, n):
    b.rond((0, 0, 0), .035, .028, 2.7, "planche", "8a6442", 8)
    b.rond((0, 2.7, 0), .05, .005, .20, "metal", LAIT, 6, .8)
    b.barre((0, 2.55, 0), (.86, 2.55, 0), .035, .035, "planche", "7a5638", cote=(0, 0, 1))
    c = BLASONS[n]
    k = [6, 3, 1][b.L]
    Y_ = np.linspace(0, 1, k + 1)
    f = lambda x, v: np.array([.04 + x * .80, 2.53 - v * 1.0 + (.14 if abs(x - .5) < .01 and v > .99 else 0), .05 * np.sin(v * 4) * v])
    for a, d in zip(Y_[:-1], Y_[1:]):
        for x0, x1 in ((0, .5), (.5, 1)):
            b.poly([f(x0, d), f(x1, d), f(x1, a), f(x0, a)], "enduit", c, deux=True)
    clair = "e6dcc4" if n not in (3, 7) else "4a3428"
    embleme(b, n, (.44, 2.08, .055), .26, (0, 0, 1), clair)
    embleme(b, n, (.44, 2.08, -.035), .26, (0, 0, -1), clair)
    for x in (.02, .86):
        b.barre((x, 2.53, 0), (x, 2.46, 0), .06, .05, "metal", LAIT, g=.6)


def bouclier_blason(b, n):
    """L'écu rond d'un peuple, tenu par le milieu ; la face vers +z."""
    k = [22, 12, 8][b.L]
    c = BLASONS[n]
    b.rond((0, 0, -.02), .34, .33, .03, "planche", "8a6442", k, bas=True, axe=(0, 0, 1))
    b.rond((0, 0, .01), .325, .26, .035, "metal", c, k, .35, axe=(0, 0, 1), galbe=[(0, .325), (.5, .30), (1, .20)])
    b.rond((0, 0, -.015), .355, .355, .04, "metal", "8a8f94", k, .6, haut=False, axe=(0, 0, 1))
    embleme(b, n, (0, 0, .045), .22, (0, 0, 1), "e6dcc4" if n not in (3, 7) else "4a3428")


def trophee(b):
    """Les armes prises, dressées sur un poteau."""
    b.rond((0, 0, 0), .5, .42, .14, "moellon", "8f8b82", 14)
    b.rond((0, .1, 0), .06, .05, 1.75, "planche", "7a5638", 8)
    b.barre((-.55, 1.35, 0), (.55, 1.35, 0), .07, .07, "planche", "7a5638")
    b.boule((0, 1.78, 0), .19, "metal", LAIT, .8, demi=True, n=14, aplati=1.1)
    b.rond((0, 1.76, 0), .23, .21, .05, "metal", LAIT, 14, .8)
    b.rond((0, 1.96, 0), .02, .05, .16, "enduit", "a5432f", 8)
    for s in (-1, 1):
        a, q = np.array([s * .30, .1, .12]), np.array([s * .52, 2.05, .06])
        b.barre(a, q, .035, .035, "planche", "a8835a")
        b.rond(q, .05, .003, .22, "metal", "b9c2c6", 5, .7, axe=q - a)
    b.rond((0, 1.05, .08), .27, .22, .05, "metal", "8f3a34", 16, .4, axe=(0, 0, 1))
    b.boule((0, 1.05, .14), .07, "metal", LAIT, .8, n=8)


def reverbere_(b):
    b.reverbere((0, 0, 0), 2.5)


def seau_(b):
    b.rond((0, 0, 0), .13, .17, .26, "planche", "9a7048", [14, 9, 6][b.L], c_haut="7fa8b8", matiere_haut="eau")
    for y in (.05, .20):
        b.rond((0, y, 0), .14 + y * .15, .145 + y * .15, .025, "metal", "4a4d50", [14, 9, 6][b.L], .5, haut=False)


def ponton(b, l=1.):
    """Un mètre de quai sur pilotis (z de 0 à -1)."""
    b.bloc((0, .30, -.5), (2.0, .09, 1.0), "planche", "9a7a55")
    for s in (-1, 1):
        b.rond((s * .88, -1.2, -.5), .11, .10, 1.85, "planche", "6e4f36", 8)
        b.barre((s * .9, .22, 0), (s * .9, .22, -1), .12, .10, "planche", "7a5638", cote=(0, 1, 0))
    for i in range(5 if b.L == 0 else 0):
        b.bloc((0, .352, -.1 - i * .2), (1.98, .012, .012), "enduit", "3a2a1c")


def voie_travee(b):
    """Un mètre de voie, le long de z : le lit de pierres, deux traverses, deux rails dont le dessus est à HR."""
    r = np.random.default_rng(5)
    c = "8b857b"
    for s in (1, -1):
        b.poly([(s * .62, .015, .5), (s * 1.02, -.10, .5), (s * 1.02, -.10, -.5), (s * .62, .015, -.5)][::s], "moellon", c, u=(0, 0, 1))
    b.poly([(-.62, .015, .5), (.62, .015, .5), (.62, .015, -.5), (-.62, .015, -.5)], "moellon", "827c72", u=(0, 0, 1))
    if b.L == 0:
        for k in range(26):
            x = r.uniform(-.9, .9)
            y = .02 - max(0, abs(x) - .62) * .28
            b.boule((x, y, r.uniform(-.48, .48)), r.uniform(.025, .05), "enduit", ["9a948a", "7c766d", "a8a196"][k % 3], .1, n=5)
    if b.L < 2:
        for z in (-.25, .25):
            b.bloc((r.uniform(-.02, .02), .025, z), (1.36, .07, .17), "planche", "4d3a2b", rot=(0, r.uniform(-.03, .03), 0), sans=(2,))
            for s in (1, -1):
                b.bloc((s * 5.2 * KT, .064, z), (.17, .014, .10), "metal", "4a3b32", g=.2, sans=(2,))
    for s in (1, -1):
        x = s * 5.2 * KT
        b.bloc((x, HR - .012, 0), (.055, .024, 1.0), "metal", "b9bcbd", g=.85, sans=(2, 4, 5))
        b.bloc((x, HR - .036, 0), (.024, .03, 1.0), "metal", "5d4a3f", g=.25, sans=(2, 3, 4, 5))
        b.bloc((x, HR - .055, 0), (.09, .012, 1.0), "metal", "5d4a3f", g=.25, sans=(2, 4, 5))


ENGINS = {
    "piece_voie": (voie_travee, {}),
    "char_boeufs": (char_boeufs, {}), "char_boeufs_roue": (roue_pleine, {}), "chariot_rayons": (chariot_rayons, {}), "chariot_rayons_roue": (roue_bois, V(r=.56, rais=10, axe=1.42)), "chariot_bache": (chariot_bache, {}), "chariot_bache_roue": (roue_bois, V(r=.60, rais=12, axe=1.52)),
    "char_guerre": (char_guerre, {}), "char_guerre_roue": (roue_bois, V(r=.60, rais=6, axe=1.44, c="a8703f", l=.07)),
    "belier": (belier, {}), "belier_poutre": (belier_poutre, {}), "siege_roue": (roue_pleine, V(r=.42, axe=1.75, l=.15)), "bombarde_affut": (bombarde_corps, {}), "bombarde_fut": (bombarde_fut, {}), "catapulte": (catapulte, {}), "catapulte_bras": (catapulte_bras, {}), "boulet_pierre": (boulet_pierre, {}),
    "trebuchet": (trebuchet, {}), "trebuchet_bras": (trebuchet_bras, {}), "trebuchet_poids": (trebuchet_poids, {}), "echelle_siege": (echelle_siege, {}),
    "train_locomotive": (locomotive, {}), "train_tender": (tender, {}), "train_houille": (wagon_houille, {}), "train_vide": (wagon_houille, V(charge=False)), "train_couvert": (wagon_couvert, {}), "train_voiture": (voiture, {}),
    "train_roue": (train_roue, {}), "train_grande_roue": (train_grande_roue, {}), "train_bielle": (train_bielle, {}), "poteau_telegraphe": (poteau_tele, {}), "butoir": (borne_rail, {}),
    "fusee_etages": (fusee_, V(sorte="etages")), "fusee_reutilisable": (fusee_, V(sorte="reutilisable")), "vaisseau_colonie": (fusee_, V(sorte="colonie")),
    "place_arbre": (place_arbre, {}), "etal_1": (etal, V(n=1)), "etal_2": (etal, V(n=2)), "trophee": (trophee, {}), "reverbere": (reverbere_, {}), "seau": (seau_, {}), "ponton": (ponton, {}), "borne_nue": (borne, {}),
}
ENGINS |= {f"cour_{i}": (cour, V(n=i)) for i in range(1, 6)} | {f"devant_{i}": (devant, V(n=i)) for i in range(1, 7)}
ENGINS |= {f"borne_{i}": (borne, V(c=c)) for i, c in enumerate(BLASONS)} | {f"etendard_{i}": (etendard, V(n=i)) for i in range(10)} | {f"bouclier_{i}": (bouclier_blason, V(n=i)) for i in range(10)}


def un_(a):
    nom, d = a
    from glb import ecrire
    f, k = ENGINS[nom]
    dit = []
    for L in range(3):
        b = Bat(L)
        f(b, **k)
        o = b.rendre(0.)
        if "argile" in o:
            o["argile"]["ao"] = np.clip(o["argile"]["ao"], 0, 1)
        ecrire(f"{d}/{nom}{['', '_moyen', '_loin'][L]}.glb", o)
        dit.append(sum(len(m["f"]) for m in o.values()))
    return nom, dit


if __name__ == "__main__":
    from prehistoire import main
    main(ENGINS, un_)
