"""Ce que portent les bêtes au travail : tapis de selle, sangles, bride, collier, bât, joug. Chaque pièce est dessinée dans
le repère de la bête debout (faune.py « ESPECES ») ; le jeu l'attache à un os : le corps pour la selle, le bât et le collier,
la tête pour la bride. python harnais.py dossier [noms]"""
from navires import *
from faune import ESPECES, reperes, var
from nature import _u

CUIR, CUIR2, BOUCLE = "5a3522", "3a2216", "c9a24a"


class Bete:
    def __init__(s, nom):
        s.t = ESPECES[nom]
        s.G, s.T, s.R = s.t["G"], np.array(s.t["tronc"]), reperes(s.t)

    def tronc(s, z, a, o=.014):
        """Un point du corps : z le long (m), a l'angle depuis le dos (radians), o l'écart de la peau (m)."""
        q = z / s.G
        y, l, h = (np.interp(q, s.T[:, 0], s.T[:, k]) for k in (1, 2, 3))
        return np.array([np.sin(a) * (l * s.G + o), y * s.G + np.cos(a) * (h * s.G + o), z])

    def tete(s, u, a, o=.010):
        K = np.array(s.t["tete"])
        h, l, e = (np.interp(u, K[:, 0], K[:, k]) for k in (1, 2, 3))
        lt = s.R["lt"]
        return s.R["dans_tete"](u, h) + s.R["ha"] * np.cos(a) * (e * lt + o) + np.array([np.sin(a) * (l * lt + o), 0, 0])


def drap(b, f, nu, nv, mat, c, g=.12, ourlet=None, deux=True):
    """Une étoffe : f(u, v) donne ses points, u et v de 0 à 1."""
    U, V_ = np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1)
    P = np.array([[f(u, v) for v in V_] for u in U])
    for i in range(nu):
        for j in range(nv):
            col = ourlet if ourlet and (j in (0, nv - 1) or i in (0, nu - 1)) else c
            b.poly([P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]], mat, col, g, deux=deux)


def ruban(b, pts, l, e, c, mat="enduit", n=None, g=.35):
    """Une lanière qui suit des points ; n : le côté, un par point."""
    for i in range(len(pts) - 1):
        b.barre(pts[i], pts[i + 1], l, e, mat, c, cote=(0, 0, 1) if n is None else n[i], g=g)


def sangle(b, B, z, c=CUIR, l=.05, o=.018, a0=0, a1=2 * np.pi):
    k = [28, 16, 9][b.L]
    A = np.linspace(a0, a1, k + 1)
    ruban(b, [B.tronc(z, a, o) for a in A], .012, l, c, n=[_u(np.array([np.sin(a), np.cos(a), 0])) for a in A])


def tapis_selle(b, nom="cheval_domestique"):
    """Le tapis de couleur, teint par le jeu."""
    B = Bete(nom)
    z0, z1, a1 = -.29 * B.G, .16 * B.G, 1.72
    f = lambda u, v: B.tronc(z0 + (z1 - z0) * u, a1 * (1 - 2 * v), .020 + .012 * (1 - abs(1 - 2 * v)))
    drap(b, f, [8, 4, 2][b.L], [18, 10, 6][b.L], "enduit", "e8e2d4", ourlet="c8beaa")


def harnais_selle(b, nom="cheval_domestique"):
    """Les sangles, la selle de cuir et ses étriers, le collier de poitrail."""
    B = Bete(nom)
    G = B.G
    sangle(b, B, .085 * G, o=.034)
    f = lambda u, v: B.tronc((-.20 + .29 * u) * G, .74 * (1 - 2 * v), .050 + .075 * (abs(2 * u - 1) ** 3.2) * (1 - abs(1 - 2 * v)) ** .6)
    drap(b, f, [10, 6, 3][b.L], [8, 6, 4][b.L], "enduit", "7a4a2c", .45, ourlet=CUIR2)
    for s in (-1, 1):                              # le poitrail, une lanière qui passe devant ; la croupière
        P = [B.tronc(.085 * G, s * 1.30, .03), B.tronc(.26 * G, s * 1.42, .03), B.tronc(.40 * G, s * 1.75, .03), B.tronc(.445 * G, s * 2.5, .03) * (0, 1, 1) + (0, 0, .02)]
        ruban(b, P, .012, .040, CUIR, n=[_u(np.array([s, 0, .6]))] * 4)
        P = [B.tronc(-.20 * G, s * .55, .05), B.tronc(-.40 * G, s * .60, .03), B.tronc(-.56 * G, s * .85, .025)]
        ruban(b, P, .012, .030, CUIR, n=[_u(np.array([s * .6, .8, 0]))] * 3)
    b.rond(B.tronc(.43 * G, np.pi * .86, .05) * (0, 1, 1), .035, .03, .015, "metal", BOUCLE, 10, .8, axe=(0, 0, 1))


def bride(b, nom="cheval_domestique"):
    B = Bete(nom)
    k = [18, 10, 6][b.L]
    A = np.linspace(0, 2 * np.pi, k + 1)
    ha = B.R["ha"]
    n = lambda a: _u(ha * np.cos(a) + np.array([np.sin(a), 0, 0]))
    for u, o in ((.62, .012), (.28, .012)):
        ruban(b, [B.tete(u, a, o) for a in A], .009, .024, CUIR, n=[n(a) for a in A])
    for s in (-1, 1):
        P = [B.tete(u, s * a, .014) for u, a in ((.62, 1.75), (.45, 1.5), (.28, 1.25), (.10, 1.0), (.03, .35))]
        ruban(b, P, .009, .022, CUIR, n=[(s, 0, 0)] * 5)
        q = B.tete(.76, s * 2.0, .012)
        ruban(b, [B.tete(.62, s * 1.75, .014), q], .009, .018, CUIR, n=[(s, 0, 0)] * 2)
        b.rond(q - (s * .006, 0, 0), .026, .026, .012, "metal", BOUCLE, 10, .8, axe=(s, 0, 0))


def collier_trait(b, nom="cheval_domestique"):
    """Le collier d'épaule rembourré, ses attelles de bois, la sellette et les traits qui tirent."""
    B = Bete(nom)
    G = B.G
    C = np.array([[z, y, a, h] for z, y, a, h in B.t["cou"]])
    bas, haut = np.array([0, .60 * G, .43 * G]), np.array([0, 1.12 * G, .30 * G])
    c, d = (bas + haut) / 2, (haut - bas) / 2
    k = [30, 18, 10][b.L]
    A = np.linspace(0, 2 * np.pi, k + 1)
    P = [c + d * np.cos(a) * 1.0 + np.array([np.sin(a) * .185 * G * (1 - .22 * np.cos(a)), 0, 0]) for a in A]
    av = _u(np.cross((1, 0, 0), d))
    for i in range(k):
        b.barre(P[i], P[i + 1], .10, .11, "enduit", "8a5a36", cote=av, g=.4)
        b.barre(P[i] + av * .05, P[i + 1] + av * .05, .045, .03, "planche", "4a3020", cote=av)
    sangle(b, B, .02 * G, o=.022)
    drap(b, lambda u, v: B.tronc((-.03 + .10 * u) * G, .5 * (1 - 2 * v), .035), 2, 6, "enduit", CUIR, .4)
    for s in (-1, 1):
        q = c + np.array([s * .20 * G, -.05, -.03])
        ruban(b, [q, B.tronc(.02 * G, s * 1.62, .03), B.tronc(-.45 * G, s * 1.62, .05), np.array([s * .24 * G, .66 * G, -.86 * G])], .014, .045, CUIR, n=[(s, 0, 0)] * 4)
        b.rond(q, .03, .03, .02, "metal", BOUCLE, 10, .8, axe=(s, 0, 0))
    sangle(b, B, -.42 * G, o=.020, a0=-1.6, a1=1.6)


def bat(b, nom="ane"):
    """Le bât de l'âne : une couverture teinte, deux paniers d'osier pleins de pierre à étain, un ballot de lin."""
    B = Bete(nom)
    G = B.G
    drap(b, lambda u, v: B.tronc((-.42 + .62 * u) * G, 1.55 * (1 - 2 * v), .02), [6, 4, 2][b.L], [14, 8, 6][b.L], "enduit", "a8442f", ourlet="d8b45a")
    for z in (-.28, .06):
        sangle(b, B, z * G, o=.03, l=.035)
        for s in (-1, 1):
            b.barre(B.tronc(z * G, s * .8, .03), B.tronc(z * G, -s * .25, .20), .05, .04, "planche", "7a5638", cote=(0, 0, 1))
    for s in (-1, 1):
        p = B.tronc(-.11 * G, s * 1.5, .02) + np.array([s * .16, -.20, 0])
        b.rond(p, .15, .20, .38, "paille", "a5783f", [16, 10, 6][b.L], bas=True, haut=False)
        for h in (.02, .20, .37):
            b.rond(p + (0, h, 0), .155 + h * .13, .158 + h * .13, .03, "paille", "6b4a28", [16, 10, 6][b.L], haut=False)
        for i in range([12, 6, 3][b.L]):
            a = i * 2.4
            r = .15 * np.sqrt((i + .4) / 12)
            b.boule(p + (np.cos(a) * r, .37 + .03 * (i % 3), np.sin(a) * r), .052 * [1, 1.3, 1.8][b.L], "enduit", ["33302f", "4a4440", "27262a"][i % 3], .5, n=6)
        ruban(b, [p + (0, .36, .12), B.tronc(-.02 * G, s * .5, .10), B.tronc(-.02 * G, 0, .12)], .02, .02, CORDE)
    t = B.tronc(-.11 * G, 0, .10)
    b.rond(t + (0, .08, -.30), .13, .13, .60, "toile", "d9caa4", [14, 9, 6][b.L], bas=True, axe=(0, 0, 1))
    for z in (-.18, .02, .20):
        b.rond(t + (0, .08, z), .137, .137, .02, "enduit", CORDE, [14, 9, 6][b.L], haut=False, axe=(0, 0, 1))


def joug_seul(b, nom="vache"):
    """La courroie qui tient la bête sous le joug, et ses sonnailles."""
    B = Bete(nom)
    G = B.G
    c, k = np.array([0, .84 * G, .47 * G]), [24, 14, 8][b.L]
    A = np.linspace(0, 2 * np.pi, k + 1)
    P = [c + np.array([np.sin(a) * .145 * G, np.cos(a) * .25 * G, -np.cos(a) * .06 * G]) for a in A]
    ruban(b, P, .02, .05, CUIR, n=[_u(p - c) for p in P])
    q = min(P, key=lambda p: p[1])
    b.rond(q + (0, -.13, .02), .055, .035, .11, "metal", BOUCLE, 10, .7, bas=True)


HARNAIS = {"tapis_selle": (tapis_selle, {}), "harnais_selle": (harnais_selle, {}), "bride": (bride, {}), "harnais_trait": (collier_trait, {}), "harnais_bat": (bat, {}), "bride_ane": (bride, V(nom="ane")), "harnais_joug": (joug_seul, {})}

if __name__ == "__main__":
    import engins
    from prehistoire import main
    engins.ENGINS.update(HARNAIS)
    main(HARNAIS, engins.un_)
