"""Le mobilier des grands bâtiments (data/carte/plans_interieurs.json « mobilier ») : un modèle par sorte, mob_<nom>.glb.
python mobilier.py dossier [noms]. Chaque meuble est centré sur sa place au sol, regarde +z et s'adosse vers -z.
Deux matières : « bati_dedans », et « bati_mur » pour ce qui est haut (plus de 1,35 m), qui s'efface entre l'oeil et le personnage."""
import json
import os
import sys
from architecture import *
from architecture import _u
from glb import ecrire

ICI = os.path.dirname(os.path.abspath(__file__))
CHENE, NOYER, PIN, NOIR, BLANC, CREME = "8a6340", "5a3a26", "b58a58", "1f1e1f", "e8e6df", "e6d9bd"
FER, ACIER, LAITON, CUIVRE, FONTE = "4a4d50", "a9afb3", "c39a45", "8f5a42", "2b2c2f"
ROUGE, BLEU, VERT, OCRE = "9c3b31", "3c5d80", "4c6b4a", "b9873c"
FEUILLES = ("24431f", "467433", "86a84a")
PIERRE = "b3a891"


# ---------------------------------------------------------------- gestes communs
def pieds(b, l, p, h, e=.06, c=NOYER, mat="planche", y0=0.):
    for x in (-1, 1):
        for z in (-1, 1):
            b.bloc((x * (l / 2 - e), y0 + (h - y0) / 2, z * (p / 2 - e)), (e, h - y0, e), mat, c, sans=(2,))


def plateau(b, l, p, h, c=CHENE, e=.05, x=0., z=0., mat="planche", g=.35):
    b.bloc((x, h - e / 2, z), (l, e, p), mat, c, g=g)


def chaise_(b, x=0., z=0., rot=0., c=CHENE, assise="8b3f34", dossier=.92):
    s = Bat(b.L)
    pieds(s, .42, .42, .44, .04, c)
    s.bloc((0, .46, 0), (.44, .05, .44), "enduit", assise, g=.15)
    for q in (-1, 1):
        s.bloc((q * .19, .46 + (dossier - .46) / 2, -.19), (.04, dossier - .44, .04), "planche", c)
    for y in (.62, .74, dossier - .05):
        s.bloc((0, y, -.19), (.38, .07, .025), "planche", c)
    coller(b, s, (x, 0, z), rot)


def coller(b, s, p, rot=0., e=1.):
    t = tourner(0, rot, 0).T
    for m in s.b:
        m["v"], m["n"] = m["v"] @ t * e + np.asarray(p, float), m["n"] @ t
        b.b.append(m)
    for m in s.a:
        m["v"], m["n"] = m["v"] @ t * e + np.asarray(p, float), m["n"] @ t
        b.a.append(m)


def livres(b, x0, x1, y, z, p=.17, graine=1, h=(.20, .30)):
    r = np.random.default_rng(graine)
    x = x0
    cs = ("7a2f2a", "2f4a63", "3f5a3c", "8a6a34", "5a3a52", "6b4a30", "b8a47c", "33343c")
    while x < x1 - .03:
        w, t = r.uniform(.03, .065), r.uniform(*h)
        b.bloc((x + w / 2, y + t / 2, z), (w * .94, t, p), "enduit", cs[r.integers(len(cs))], g=.3, sans=(2,))
        x += w if r.uniform() > .06 else w + .09


def armoire_(b, l, p, h, c, portes=2, poignee=LAITON, mat="planche", corniche=True):
    b.bloc((0, h / 2, 0), (l, h, p), mat, c, sans=(2,))
    if corniche:
        b.bloc((0, h + .02, .01), (l + .07, .07, p + .06), mat, c)
        b.bloc((0, .05, .01), (l + .03, .10, p + .03), mat, c, sans=(2,))
    w = l / portes
    for i in range(portes):
        x = -l / 2 + w * (i + .5)
        for y0, y1 in ((.16, h * .48), (h * .52, h - .10)):
            b.bloc((x, (y0 + y1) / 2, p / 2 + .008), (w - .07, y1 - y0, .02), mat, rgb(c) * 1.18)
            b.bloc((x, (y0 + y1) / 2, p / 2 + .018), (w - .19, y1 - y0 - .12, .02), mat, rgb(c) * .86)
        b.boule((x + (w * .38 if i % 2 == 0 else -w * .38), h * .5, p / 2 + .035), .02, "metal", poignee, .8, n=8)


def coussin(b, c, t, coul, g=.05, rot=(0, 0, 0)):
    """Un coussin : une boîte aux bords tombants."""
    c, t = np.asarray(c, float), np.asarray(t, float)
    b.bloc(c, (t[0] - .05, t[1], t[2] - .05), "enduit", coul, rot, g)
    b.bloc(c, (t[0], t[1] * .62, t[2]), "enduit", rgb(coul) * .93, rot, g)


def verre_(b, c, t, coul="a8c4c8"):
    b.bloc(c, t, "metal", coul, g=.95)


def cadran(b, p, r=.07, c="efe6cf", vers=(0, 0, 1)):
    d = _u(np.asarray(vers, float))
    b.rond(np.asarray(p, float), r * 1.15, r * 1.1, .03, "metal", LAITON, 14, .8, axe=d)
    b.rond(np.asarray(p, float) + d * .03, r, r, .004, "enduit", c, 14, .5, axe=d)
    x = np.cross(Y, d) if abs(d[1]) < .9 else np.array([1., 0, 0])
    w = np.cross(d, x)
    b.barre(np.asarray(p, float) + d * .038, np.asarray(p, float) + d * .038 + (x * .5 + w * .7) * r, r * .10, .004, "metal", "8a1f1a", cote=d)


def pot_(b, p, r=.16, h=.28, c="a8583a"):
    b.rond(p, r * .72, r, h, "enduit", c, 14, .25, haut=True, c_haut="2c2018", matiere_haut="terre")
    b.rond(np.asarray(p, float) + Y * h * .86, r * 1.08, r * 1.08, h * .16, "enduit", c, 14, .25, haut=False)


def plante_(b, p, h=.8, r=.35, n=70, graine=1, c=FEUILLES, sorte="f_ovale"):
    p = np.asarray(p, float)
    q = np.random.default_rng(graine)
    for i in range(5):
        a = i * 1.26 + graine
        b.barre(p, p + (np.cos(a) * r * .5, h * .8, np.sin(a) * r * .5), .014, .014, "enduit", c[1])
    b.verdure(p + Y * h * .62, (r, h * .42, r), c, n, .17, graine, sorte)


def engrenage_(b, p, r, axe, l=.08, c=LAITON, dents=20, rais=5):
    b.roue(p, r, axe, l, c, rais, "metal", .16)
    d = _u(np.asarray(axe, float))
    x = _u(np.cross(d, Y if abs(d[1]) < .9 else (0, 0, 1.)))
    y = np.cross(d, x)
    for i in range(dents):
        a = i / dents * 2 * np.pi
        e = x * np.cos(a) + y * np.sin(a)
        b.barre(np.asarray(p, float) + e * r * .96, np.asarray(p, float) + e * r * 1.10, r * .14, l, "metal", c, cote=d, g=.6)


def ecran_(b, c, l, h, coul="2f6b7a", rot=(0, 0, 0)):
    c = np.asarray(c, float)
    b.bloc(c, (l, h, .05), "metal", "26282c", rot, .5)
    m = tourner(*rot)
    b.bloc(c + m @ np.array([0, 0, .028]), (l - .05, h - .05, .006), "lumiere", coul, rot, .6)


def lampe_(b, p, c="ffdca0", r=.10, abat="3f6b52"):
    """Une lampe de bureau."""
    p = np.asarray(p, float)
    b.rond(p, .08, .06, .03, "metal", LAITON, 12, .7)
    b.rond(p, .012, .012, .30, "metal", LAITON, 6, .7)
    b.rond(p + Y * .27, r * 1.25, r * .6, .11, "enduit", abat, 14, .5, haut=True)
    b.rond(p + Y * .25, r * .7, r * .7, .03, "lumiere", c, 10, .4, bas=True)


# ---------------------------------------------------------------- chez soi
def lit_double(b, c=BLEU, bois=NOYER):
    b.bloc((0, .22, 0), (1.5, .24, 2.0), "planche", bois)
    b.bloc((0, .52, -1.0), (1.56, 1.04, .07), "planche", bois, sans=(2,))
    b.bloc((0, .30, .99), (1.56, .58, .06), "planche", bois, sans=(2,))
    coussin(b, (0, .42, .02), (1.44, .20, 1.90), "e4ddcd")
    coussin(b, (0, .50, .28), (1.52, .13, 1.36), c)
    b.bloc((0, .575, -.33), (1.50, .025, .20), "enduit", rgb(c) * 1.6)
    for x in (-.36, .36):
        coussin(b, (x, .58, -.72), (.60, .14, .38), "efe9dc", rot=(12, 0, 0))


def lit_simple(b, c=ROUGE, bois=CHENE, l=.9):
    b.bloc((0, .22, 0), (l, .22, 1.9), "planche", bois)
    b.bloc((0, .44, -.94), (l + .04, .88, .06), "planche", bois, sans=(2,))
    b.bloc((0, .28, .94), (l + .04, .54, .05), "planche", bois, sans=(2,))
    coussin(b, (0, .40, .0), (l - .05, .18, 1.80), "e4ddcd")
    coussin(b, (0, .47, .26), (l + .02, .12, 1.28), c)
    coussin(b, (0, .54, -.68), (l * .7, .13, .36), "efe9dc", rot=(12, 0, 0))


def lit_superpose(b, c=VERT):
    pieds(b, .98, 1.98, 1.75, .07, CHENE)
    for y in (.30, 1.20):
        b.bloc((0, y, 0), (.94, .10, 1.94), "planche", CHENE)
        coussin(b, (0, y + .12, 0), (.86, .14, 1.84), "e0d7c2")
        coussin(b, (0, y + .17, .28), (.90, .10, 1.24), c)
        coussin(b, (0, y + .23, -.70), (.60, .11, .32), "efe9dc")
    for y in (.45, .75, 1.05, 1.35):
        b.bloc((.47, y, .75), (.03, .04, .40), "planche", CHENE)
    b.bloc((.47, .85, .56), (.04, 1.3, .04), "planche", CHENE)


def armoire(b):
    armoire_(b, 1.25, .55, 1.95, NOYER)


def commode(b, c=CHENE):
    b.bloc((0, .42, 0), (1.05, .78, .46), "planche", c)
    plateau(b, 1.12, .52, .86, rgb(c) * .9)
    for i in range(3):
        b.bloc((0, .18 + i * .24, .235), (.96, .21, .02), "planche", rgb(c) * 1.15)
        for x in (-.28, .28):
            b.boule((x, .18 + i * .24, .26), .018, "metal", LAITON, .8, n=8)
    lampe_(b, (-.35, .86, -.02), abat="c9a06a")
    b.rond((.30, .86, 0), .05, .035, .14, "enduit", BLEU, 12, .6, galbe=[(0, .035), (.4, .06), (.8, .03), (1, .04)])


def canape(b, c="6b7f5c"):
    b.bloc((0, .20, .02), (1.96, .22, .80), "enduit", rgb(c) * .8)
    b.bloc((0, .50, -.34), (1.96, .66, .20), "enduit", c)
    for x in (-1, 1):
        b.bloc((x * .93, .40, .02), (.16, .48, .82), "enduit", c)
        b.rond((x * .93, .64, -.39), .09, .09, .82, "enduit", c, 12, .05, axe=(0, 0, 1), bas=True)
        coussin(b, (x * .43, .40, .06), (.84, .18, .70), rgb(c) * 1.12)
        coussin(b, (x * .43, .68, -.18), (.80, .40, .17), rgb(c) * 1.05, rot=(-12, 0, 0))
    coussin(b, (.66, .62, .0), (.38, .36, .13), OCRE, rot=(-18, 14, 8))
    for x in (-.9, .9):
        for z in (-.32, .34):
            b.bloc((x, .05, z), (.05, .10, .05), "planche", NOYER)


def fauteuil(b, c="8b4a3a"):
    b.bloc((0, .22, 0), (.78, .24, .74), "enduit", rgb(c) * .8)
    b.bloc((0, .58, -.31), (.78, .78, .16), "enduit", c, (-6, 0, 0))
    for x in (-1, 1):
        b.bloc((x * .36, .42, .02), (.12, .44, .74), "enduit", c)
    coussin(b, (0, .42, .05), (.58, .17, .62), rgb(c) * 1.15)
    for x in (-.33, .33):
        for z in (-.30, .30):
            b.bloc((x, .05, z), (.05, .10, .05), "planche", NOYER)


def table_basse(b):
    pieds(b, .92, .52, .38, .045, NOYER)
    plateau(b, .98, .58, .42, NOYER)
    plateau(b, .84, .44, .16, CHENE, .02)
    livres(b, -.34, -.16, .16, 0, .2, 3)
    b.bloc((.20, .435, .04), (.28, .03, .20), "enduit", BLEU, (0, 14, 0), .3)
    b.rond((-.22, .42, .02), .035, .045, .07, "enduit", "e8e0cf", 12, .6, c_haut="4a2c18")


def table_manger(b, nap="d9c9a4"):
    pieds(b, 1.30, .84, .72, .07, CHENE)
    plateau(b, 1.40, .92, .76, CHENE)
    b.bloc((0, .765, 0), (.44, .012, .94), "enduit", nap)
    for x in (-.42, .42):
        for s in (-1, 1):
            b.rond((x, .765, s * .28), .11, .12, .012, "enduit", BLANC, 16, .7)
            b.rond((x + .17, .765, s * .24), .028, .034, .10, "metal", "b9d0d4", 10, .95)
            chaise_(b, x, s * .62, 180 if s > 0 else 0, CHENE, "7a5a38")
    b.rond((0, .77, 0), .12, .17, .07, "enduit", "a86a3c", 16, .4, c_haut="3a2414")
    for i, c in enumerate(("b43a2c", "c9a03a", "7a9a3a", "b4502c")):
        b.boule((.07 * np.cos(i * 1.6), .86, .07 * np.sin(i * 1.6)), .045, "enduit", c, .5, n=10)


def cuisine(b, c="7f9a94"):
    b.bloc((0, .43, 0), (2.4, .82, .58), "enduit", rgb(c) * .6, sans=(2,))
    for i in range(4):
        x = -.9 + i * .6
        if i == 2:
            continue
        b.bloc((x, .36, .30), (.56, .50, .02), "enduit", c, g=.3)
        b.bloc((x, .73, .30), (.56, .16, .02), "enduit", c, g=.3)
        for y in (.56, .73):
            b.bloc((x, y, .325), (.18, .02, .02), "metal", ACIER, g=.8)
    b.bloc((.30, .42, .30), (.58, .66, .03), "metal", "d9dada", g=.7)              # le four
    b.bloc((.30, .38, .32), (.42, .34, .02), "metal", "16181a", g=.9)
    b.bloc((.30, .62, .34), (.44, .025, .03), "metal", ACIER, g=.9)
    b.bloc((0, .88, .01), (2.44, .06, .64), "enduit", "cfc4ae", g=.5)
    for x, z in ((.17, -.12), (.43, -.12), (.17, .13), (.43, .13)):
        b.rond((x, .91, z), .085, .085, .012, "metal", FONTE, 14, .5)
        b.rond((x, .922, z), .05, .05, .004, "metal", "3a2420", 12, .4)
    b.rond((.43, .925, -.12), .09, .10, .14, "metal", "8c3a30", 16, .6, c_haut="5a2a18")
    b.bloc((-.60, .912, 0), (.52, .006, .40), "metal", ACIER, g=.9)
    b.bloc((-.60, .914, 0), (.44, .006, .32), "metal", "6a7074", g=.7)
    b.barre((-.60, .91, -.24), (-.60, 1.16, -.24), .025, .025, "metal", ACIER, g=.9)
    b.barre((-.60, 1.15, -.25), (-.60, 1.13, -.06), .02, .02, "metal", ACIER, g=.9)
    b.bloc((-1.0, .92, .02), (.30, .02, .22), "planche", PIN)
    b.boule((-1.0, .97, .02), .055, "enduit", "c0892f", .2, n=10)
    b.bloc((0, 1.22, -.285), (2.4, .62, .01), "carreau", "dfe3da", g=.6)


def frigo(b):
    b.bloc((0, .88, 0), (.64, 1.76, .60), "enduit", "e9e7df", g=.6)
    b.bloc((0, 1.30, .31), (.60, .80, .03), "enduit", "f3f1ea", g=.7)
    b.bloc((0, .48, .31), (.60, .78, .03), "enduit", "f3f1ea", g=.7)
    for y in (1.05, .74):
        b.bloc((-.24, y, .34), (.03, .22, .03), "metal", ACIER, g=.9)
    for x, y, c in ((.08, 1.42, ROUGE), (.17, 1.34, OCRE), (.05, 1.25, BLEU)):
        b.bloc((x, y, .33), (.09, .08, .006), "enduit", c)


def baignoire(b):
    b.bloc((0, .28, 0), (1.62, .54, .72), "enduit", BLANC, g=.6, sans=(2, 3))
    for s in (-1, 1):
        b.bloc((s * .77, .55, 0), (.09, .05, .74), "enduit", "f4f2ec", g=.8)
        b.bloc((0, .55, s * .33), (1.62, .05, .08), "enduit", "f4f2ec", g=.8)
    b.poly([(-.73, .44, .30), (.73, .44, .30), (.73, .44, -.30), (-.73, .44, -.30)], "eau", "7fb4bd", .9)
    for s in (-1, 1):
        b.poly([(-.73, .57, s * .295), (.73, .57, s * .295), (.73, .40, s * .295), (-.73, .40, s * .295)][::s], "enduit", "dfe4e2", .6)
    b.barre((-.72, .57, 0), (-.72, .78, 0), .03, .03, "metal", ACIER, g=.9)
    b.barre((-.72, .76, 0), (-.58, .73, 0), .025, .025, "metal", ACIER, g=.9)


def lavabo(b):
    b.rond((0, 0, -.05), .09, .07, .66, "enduit", BLANC, 12, .6)
    b.bloc((0, .74, 0), (.56, .16, .42), "enduit", "f4f2ec", g=.8)
    b.poly([(-.21, .823, .15), (.21, .823, .15), (.21, .823, -.12), (-.21, .823, -.12)], "enduit", "b8c6c8", .8)
    b.barre((0, .82, -.15), (0, .96, -.15), .025, .025, "metal", ACIER, g=.9)
    b.barre((0, .95, -.16), (0, .93, -.03), .02, .02, "metal", ACIER, g=.9)
    b.bloc((0, 1.42, -.20), (.52, .66, .02), "planche", NOYER)
    b.bloc((0, 1.42, -.187), (.44, .58, .01), "metal", "c4d6da", g=.98)


def wc(b):
    b.rond((0, 0, .06), .12, .19, .38, "enduit", BLANC, 16, .7)
    b.rond((0, .38, .06), .21, .21, .035, "enduit", "f6f4ee", 18, .8)
    b.bloc((0, .60, -.22), (.40, .40, .18), "enduit", BLANC, g=.7)
    b.boule((0, .82, -.22), .02, "metal", ACIER, .9, n=8)


def etagere_livres(b, l=1.5, c=NOYER, graine=1, h=2.1):
    b.bloc((0, h / 2, -.15), (l, h, .03), "planche", rgb(c) * .7)
    for x in (-1, 1):
        b.bloc((x * (l / 2 - .02), h / 2, 0), (.045, h, .32), "planche", c, sans=(2,))
    k = 5
    for i in range(k + 1):
        y = .06 + i * (h - .09) / k
        b.bloc((0, y, 0), (l, .035, .32), "planche", c)
        if i < k:
            livres(b, -l / 2 + .06, l / 2 - .08, y + .018, -.01, .2, graine * 9 + i, (.20, .31))
    b.bloc((0, h + .03, .01), (l + .08, .07, .36), "planche", c)


def bibliotheque(b):
    etagere_livres(b, 1.1, CHENE, 4, 1.85)


def bureau(b, c=CHENE):
    plateau(b, 1.35, .68, .76, c)
    for x in (-.5, .5):
        b.bloc((x, .36, 0), (.34, .70, .60), "planche", rgb(c) * .9, sans=(2,))
        for i in range(3):
            b.bloc((x, .15 + i * .21, .305), (.29, .18, .02), "planche", rgb(c) * 1.2)
            b.boule((x, .15 + i * .21, .325), .014, "metal", LAITON, .8, n=8)
    lampe_(b, (-.48, .76, -.14))
    b.bloc((.02, .765, .06), (.34, .01, .25), "enduit", "efe6cf", (0, 4, 0))
    b.bloc((.38, .785, -.10), (.24, .05, .30), "enduit", "7a2f2a", (0, -12, 0), .3)
    b.rond((-.20, .76, -.18), .03, .03, .05, "metal", "26242c", 8, .8)


def bureau_chaise(b):
    s = Bat(b.L)
    bureau(s)
    coller(b, s, (0, 0, .28), 180)
    chaise_(b, 0, -.36, 0)


def television(b):
    b.bloc((0, .22, 0), (1.20, .40, .40), "planche", NOYER, sans=(2,))
    b.bloc((0, .22, .205), (1.10, .30, .01), "planche", rgb(NOYER) * 1.3)
    b.bloc((0, .46, 0), (.34, .05, .20), "metal", NOIR, g=.5)
    b.bloc((0, .80, 0), (1.05, .62, .06), "metal", NOIR, g=.7)
    b.bloc((0, .80, .033), (.99, .56, .006), "lumiere", "27506a", g=.9)


def plante_pot(b, graine=1):
    pot_(b, (0, 0, 0), .20, .34)
    plante_(b, (0, .30, 0), 1.0, .38, 110, graine)


def plante_palme(b):
    pot_(b, (0, 0, 0), .22, .40, "d9d4c6")
    for i in range(9):
        a = i * 2.4
        p = np.array([0, .38, 0])
        d = np.array([np.cos(a), 0, np.sin(a)])
        l = .45 + .12 * (i % 3)
        q = [p + d * l * t + Y * (1.15 * t * (1.25 - .55 * t)) for t in np.linspace(0, 1, 5)]
        for u, v in zip(q[:-1], q[1:]):
            b.barre(u, v, .012, .012, "enduit", FEUILLES[1])
        b.verdure(q[-1] - d * .12, (.16, .10, .16), FEUILLES, 22, .22, i + 2, "f_ovale")


def tapis(b, c="8c3b32", c2="d8b98a"):
    b.bloc((0, .008, 0), (2.0, .016, 1.35), "enduit", c)
    for t, k in ((.90, c2), (.84, c), (.62, c2), (.58, rgb(c) * .7)):
        b.bloc((0, .009 + .003 * (1 - t) * 4, 0), (2.0 * t, .016, 1.35 * t), "enduit", k)
    for i in range(20):
        for s in (-1, 1):
            b.bloc((s * 1.03, .006, -.64 + i * .067), (.07, .006, .018), "enduit", c2)


def lampadaire(b):
    b.rond((0, 0, 0), .15, .13, .03, "metal", LAITON, 16, .7)
    b.rond((0, 0, 0), .014, .014, 1.45, "metal", LAITON, 8, .8)
    b.rond((0, 1.32, 0), .22, .14, .28, "lumiere", "e0b070", 18, .3, haut=False)
    b.rond((0, 1.32, 0), .215, .135, .28, "enduit", "efdcb0", 18, .1, haut=False, dedans=True)


def machine_laver(b):
    b.bloc((0, .44, 0), (.62, .88, .60), "enduit", "eceae4", g=.6, sans=(2,))
    b.rond((0, .42, .30), .21, .21, .03, "metal", ACIER, 20, .9, axe=(0, 0, 1))
    b.rond((0, .42, .325), .16, .15, .012, "metal", "26343c", 20, .95, axe=(0, 0, 1))
    b.bloc((0, .80, .305), (.58, .12, .01), "enduit", "c9ccca", g=.5)
    b.boule((.20, .80, .32), .03, "metal", ACIER, .9, n=10)


def velo(b, c="2f6b5a"):
    for z in (-.48, .48):
        b.roue((0, .34, z), .33, (1, 0, 0), .03, "24252a", 10, "metal", .10)
    for p, q in (((0, .34, -.48), (0, .36, -.02)), ((0, .36, -.02), (0, .80, -.18)), ((0, .78, -.17), (0, .80, .34)), ((0, .36, -.02), (0, .74, .36)), ((0, .34, -.48), (0, .78, -.17)), ((0, .34, .48), (0, .92, .34))):
        b.barre(p, q, .035, .035, "metal", c, g=.6)
    b.bloc((0, .88, -.20), (.13, .05, .24), "enduit", NOIR)
    b.barre((-.24, .94, .30), (.24, .94, .30), .025, .025, "metal", ACIER, g=.9)
    b.bloc((0, .78, .56), (.30, .20, .22), "paille", "a37c48")


def boites_lettres(b):
    b.bloc((0, 1.15, -.10), (1.8, 1.10, .16), "metal", "7a6a54", g=.4)
    for j in range(4):
        for i in range(8):
            x, y = -.787 + i * .225, .74 + j * .265
            b.bloc((x, y, -.01), (.205, .245, .02), "metal", LAITON if (i + j) % 7 else "a8843c", g=.75)
            b.bloc((x, y + .06, .003), (.13, .018, .01), "enduit", "1a1612")
            b.bloc((x, y - .04, .003), (.06, .035, .008), "enduit", "efe6cf")
    b.bloc((0, .56, -.06), (1.86, .05, .26), "planche", NOYER)


def comptoir(b, l=2.4, c=NOYER):
    b.bloc((0, .50, 0), (l, .98, .56), "planche", c, sans=(2,))
    plateau(b, l + .12, .72, 1.05, rgb(c) * .75, .06, g=.5)
    b.bloc((0, .07, .01), (l + .03, .14, .58), "planche", rgb(c) * .6, sans=(2,))
    k = max(2, int(l / .6))
    for i in range(k):
        x = -l / 2 + l / k * (i + .5)
        b.bloc((x, .56, .285), (l / k - .09, .66, .02), "planche", rgb(c) * 1.25)
        b.bloc((x, .56, .298), (l / k - .22, .52, .016), "planche", rgb(c) * .85)


def accueil(b):
    comptoir(b)
    lampe_(b, (-.85, 1.05, -.06))
    b.bloc((.1, 1.062, -.02), (.50, .02, .34), "enduit", "efe6cf", (0, 3, 0))
    b.bloc((.1, 1.075, -.02), (.02, .006, .34), "enduit", "8a2f2a")
    b.rond((.75, 1.05, .1), .06, .05, .025, "metal", LAITON, 14, .8)
    b.boule((.75, 1.075, .1), .045, "metal", LAITON, .9, demi=True, n=14)
    pot_(b, (1.0, 1.05, -.05), .07, .11)
    b.verdure((1.0, 1.24, -.05), (.12, .12, .12), FEUILLES, 30, .11, 3)


def banc_public(b, l=1.5):
    for x in (-l / 2 + .15, l / 2 - .15):
        b.bloc((x, .22, 0), (.06, .44, .44), "metal", FONTE, g=.5, sans=(2,))
        b.barre((x, .44, -.18), (x, .88, -.25), .05, .05, "metal", FONTE, g=.5)
    for i in range(4):
        b.bloc((0, .46, -.15 + i * .11), (l, .035, .095), "planche", CHENE)
    for i in range(3):
        b.bloc((0, .58 + i * .12, -.20 - i * .02), (l, .095, .03), "planche", CHENE)


def bac_arbre(b, graine=1, h=2.6):
    b.bloc((0, .28, 0), (1.05, .56, 1.05), "planche", "a07a52", sans=(2,))
    for x in (-.53, .53):
        for z in (-.53, .53):
            b.bloc((x, .30, z), (.07, .62, .07), "planche", NOYER)
    b.bloc((0, .565, 0), (.95, .02, .95), "terre", "3a2a1e")
    b.rond((0, .5, 0), .07, .045, h - 1.1, "planche", "6b4f36", 8)
    for i in range(5):
        a = i * 1.26
        b.barre((0, h - 1.1, 0), (np.cos(a) * .4, h - .55 + .1 * (i % 2), np.sin(a) * .4), .03, .03, "planche", "6b4f36")
        b.verdure((np.cos(a) * .42, h - .55 + .18 * (i % 2), np.sin(a) * .42), (.42, .34, .42), FEUILLES, 60, .21, graine * 7 + i, "f_ovale")
    b.verdure((0, h - .15, 0), (.48, .32, .48), FEUILLES, 70, .21, graine, "f_ovale")
    b.verdure((0, .66, 0), (.48, .12, .48), FEUILLES, 60, .13, graine + 3)


def jardiniere(b, l=2.2, fleurs=("c8435a", "e0b43a", "d9d2e6")):
    b.bloc((0, .24, 0), (l, .48, .62), "planche", "a07a52", sans=(2,))
    b.bloc((0, .485, 0), (l - .08, .02, .54), "terre", "3a2a1e")
    k = int(l / .42)
    for i in range(k):
        x = -l / 2 + l / k * (i + .5)
        b.verdure((x, .62, 0), (.26, .22, .26), FEUILLES, 46, .15, i + 3)
        for j in range(5):
            b.boule((x + .17 * np.cos(j * 2.3 + i), .78 + .04 * (j % 3), .17 * np.sin(j * 2.3 + i)), .032, "enduit", fleurs[(i + j) % len(fleurs)], .2, n=7)


def potager(b, l=2.2):
    b.bloc((0, .16, 0), (l, .32, .95), "planche", "8f6a44", sans=(2,))
    b.bloc((0, .325, 0), (l - .08, .02, .87), "terre", "33241a")
    for j, z in enumerate((-.27, .05, .32)):
        for i in range(7):
            x = -l / 2 + .2 + i * (l - .4) / 6
            if j == 0:
                b.barre((x, .33, z), (x, 1.05, z), .018, .018, "planche", PIN)
                b.verdure((x, .75, z), (.15, .32, .13), FEUILLES, 26, .12, i + 1)
                for q in range(2):
                    b.boule((x + .09 * (1 - 2 * q), .60 + .22 * q, z + .11), .038, "enduit", "c23a2a", .5, n=8)
            else:
                b.verdure((x, .41, z), (.14, .09, .14), ("2c5a22", "5f9a38", "a8cc5a") if j == 1 else ("3a5a34", "5f8a52", "93b07a"), 24, .13, i * 3 + j)


def serre_ascenseur(b):
    ascenseur(b)


def ascenseur(b, c="8f9a9c"):
    """La cage d'ascenseur : deux battants, son cadre, l'aiguille des étages et ses boutons."""
    b.bloc((0, 1.25, -.30), (1.70, 2.50, .60), "enduit", "b9b2a2", sans=(2,))
    b.bloc((0, 1.10, .01), (1.30, 2.20, .05), "metal", "6a5a3a", g=.7, sans=(2,))
    for s in (-1, 1):
        b.bloc((s * .275, 1.02, .035), (.54, 2.02, .03), "metal", c, g=.85, sans=(2,))
        for y in (.55, 1.50):
            b.bloc((s * .275, y, .052), (.38, .74, .006), "metal", rgb(c) * 1.2, g=.9)
        b.bloc((s * .03, 1.05, .06), (.02, .30, .02), "metal", LAITON, g=.9)
    b.bloc((0, 2.30, .03), (.70, .20, .05), "metal", "2a2a2c", g=.6)
    b.bloc((0, 2.30, .058), (.60, .12, .006), "lumiere", "e0a050", g=.5)
    b.bloc((.75, 1.15, .03), (.10, .26, .04), "metal", LAITON, g=.8)
    for y in (1.20, 1.10):
        b.rond((.75, y, .05), .025, .025, .012, "lumiere", "ffd9a0", 10, .6, axe=(0, 0, 1))


def etal_boutique(b, graine=1):
    """Des rayons de boutique : pots, boîtes et paniers."""
    r = np.random.default_rng(graine)
    l, h = 1.5, 1.9
    b.bloc((0, h / 2, -.17), (l, h, .03), "planche", "c9b48c")
    for x in (-1, 1):
        b.bloc((x * (l / 2 - .02), h / 2, 0), (.04, h, .36), "planche", PIN, sans=(2,))
    for i in range(4):
        y = .12 + i * .46
        b.bloc((0, y, 0), (l, .035, .36), "planche", PIN)
        x = -l / 2 + .12
        while x < l / 2 - .12:
            c = (ROUGE, BLEU, VERT, OCRE, "d8ccb0", "7a4a6a")[r.integers(6)]
            if r.uniform() < .5:
                b.rond((x, y + .018, .02), .055, .055, r.uniform(.13, .24), "enduit", c, 10, .6, c_haut="d8d0c0")
                x += .14
            else:
                b.bloc((x + .03, y + .13, .02), (.16, .22, .20), "enduit", c, g=.3)
                x += .21


def caisse_magasin(b):
    comptoir(b, 1.5, CHENE)
    b.bloc((.25, 1.16, -.05), (.40, .22, .34), "metal", "6a4a2c", g=.6)
    b.bloc((.25, 1.34, -.12), (.36, .18, .12), "metal", LAITON, g=.8)
    for i in range(8):
        b.boule((.12 + (i % 4) * .085, 1.20 + .05 * (i // 4), .13), .016, "enduit", BLANC, .6, n=6)
    b.rond((-.40, 1.05, .05), .13, .13, .02, "metal", ACIER, 16, .9)


def table_cafe(b):
    b.rond((0, 0, 0), .22, .05, .05, "metal", FONTE, 14, .5)
    b.rond((0, 0, 0), .03, .03, .72, "metal", FONTE, 8, .5)
    b.rond((0, .71, 0), .36, .36, .03, "enduit", "dcd4c2", 22, .7)
    for s in (-1, 1):
        chaise_(b, 0, s * .56, 180 if s > 0 else 0, "5b4634", VERT)
        b.rond((.08 * s, .74, .14 * s), .035, .045, .06, "enduit", BLANC, 10, .7, c_haut="4a2c18")


# ---------------------------------------------------------------- télégraphe, bureaux, gare
def table_telegraphe(b):
    """Le poste : manipulateur, récepteur à bande de papier, sonnerie, lampe, et la chaise du télégraphiste."""
    s = Bat(b.L)
    pieds(s, 1.45, .74, .74, .07, NOYER)
    plateau(s, 1.55, .84, .78, NOYER)
    s.bloc((0, .68, .36), (1.35, .12, .03), "planche", rgb(NOYER) * 1.2)
    s.bloc((.38, .80, .16), (.34, .04, .17), "planche", CHENE, g=.5)                    # le manipulateur
    s.barre((.24, .845, .16), (.50, .865, .16), .022, .018, "metal", LAITON, g=.9)
    s.rond((.50, .865, .16), .028, .030, .025, "enduit", NOIR, 12, .7)
    for x in (.27, .36):
        s.rond((x, .82, .16), .014, .012, .05, "metal", LAITON, 8, .9)
    s.bloc((-.28, .84, -.05), (.42, .12, .26), "planche", "6b4428", g=.5)               # le récepteur et sa roue de papier
    s.bloc((-.28, .96, -.05), (.30, .14, .16), "metal", LAITON, g=.8)
    s.rond((-.28, 1.12, -.10), .13, .13, .03, "enduit", "efe6cf", 22, .1, axe=(0, 0, 1), bas=True)
    s.rond((-.28, 1.12, -.105), .03, .03, .05, "metal", LAITON, 10, .9, axe=(0, 0, 1), bas=True)
    for i in range(6):                                                                   # la bande qui coule de la table
        x = -.52 - i * .05
        s.bloc((x, .90 - .018 * i * i * .7, -.02), (.055, .004, .028), "enduit", "f4ecd6", (0, 0, 12 + i * 9))
    for x in (-.02, .06):
        s.rond((x, .78, -.20), .045, .045, .14, "metal", CUIVRE, 14, .7)
        s.rond((x, .92, -.20), .05, .05, .012, "metal", LAITON, 14, .8)
    s.boule((.14, .90, -.24), .05, "metal", LAITON, .9, demi=True, n=12)
    lampe_(s, (.60, .78, -.20), abat="2f6b4c")
    s.bloc((.08, .785, .22), (.20, .008, .26), "enduit", "f0e8d2", (0, -6, 0))
    coller(b, s, (0, 0, .30), 180)
    chaise_(b, -.15, -.42, 0, NOYER, "3a4a3c")


def guichet(b):
    """Le guichet de la poste : comptoir, grille de laiton à trois ouvertures, balance à lettres."""
    l = 3.6
    comptoir(b, l, NOYER)
    for x in (-l / 2, -l / 6, l / 6, l / 2):
        b.bloc((x, 1.58, -.05), (.09, 1.06, .09), "planche", NOYER)
    b.bloc((0, 2.14, -.05), (l + .16, .16, .15), "planche", NOYER)
    b.bloc((0, 2.14, .03), (1.2, .11, .012), "enduit", "1f3a2c")
    for i in range(7):
        b.bloc((-.42 + i * .14, 2.14, .04), (.07, .05, .006), "metal", LAITON, g=.8)
    for k in range(3):
        c = -l / 3 + k * l / 3
        for i in range(13):
            x = c - .50 + i * .084
            if abs(x - c) < .20:
                b.bloc((x, 1.74, -.05), (.014, .62, .014), "metal", LAITON, g=.85)
            else:
                b.bloc((x, 1.56, -.05), (.014, .98, .014), "metal", LAITON, g=.85)
        b.bloc((c, 1.42, -.05), (.44, .025, .025), "metal", LAITON, g=.85)
        b.bloc((c, 1.78, -.05), (1.06, .025, .025), "metal", LAITON, g=.85)
    b.bloc((-1.55, 1.10, .16), (.20, .05, .16), "metal", FONTE, g=.5)
    b.rond((-1.55, 1.12, .16), .012, .012, .16, "metal", LAITON, 6, .8)
    b.rond((-1.55, 1.27, .16), .09, .09, .012, "metal", LAITON, 16, .9)
    b.bloc((.12, 1.06, .18), (.24, .006, .15), "enduit", "f0e8d2", (0, 8, 0))


def casier_courrier(b):
    l, h = 1.9, 2.0
    b.bloc((0, h / 2, -.14), (l, h, .03), "planche", "3a2618")
    for i in range(9):
        b.bloc((-l / 2 + .02 + i * (l - .04) / 8, 1.32, 0), (.022, 1.34, .30), "planche", CHENE)
    r = np.random.default_rng(3)
    for j in range(7):
        y = .66 + j * .222
        b.bloc((0, y, 0), (l, .022, .30), "planche", CHENE)
        for i in range(8):
            if j < 6 and r.uniform() < .8:
                n = r.uniform(.03, .13)
                b.bloc((-l / 2 + .14 + i * (l - .04) / 8, y + .012 + n / 2, .01), (.17, n, .22), "enduit", ("efe6cf", "e0d0a8", "d8c8b4", "c9b78c")[r.integers(4)], (0, r.uniform(-5, 5), 0))
    b.bloc((0, .32, .02), (l, .62, .36), "planche", CHENE, sans=(2,))
    for x in (-.47, .47):
        b.bloc((x, .32, .205), (.86, .50, .015), "planche", rgb(CHENE) * 1.2)
        b.boule((x * .25, .34, .225), .02, "metal", LAITON, .8, n=8)
    b.bloc((0, h + .03, .01), (l + .08, .08, .36), "planche", CHENE)


def piles_daniell(b):
    """Les piles qui nourrissent la ligne : des bocaux de verre, cuivre et zinc, reliés par des fils."""
    l = 1.6
    for y in (.10, .55, 1.0):
        b.bloc((0, y, 0), (l, .04, .40), "planche", CHENE)
    for x in (-1, 1):
        for z in (-.17, .17):
            b.bloc((x * (l / 2 - .03), .58, z), (.05, 1.16, .05), "planche", CHENE)
    for y in (.12, .57, 1.02):
        for i in range(6):
            x = -.64 + i * .256
            b.rond((x, y, 0), .085, .085, .22, "metal", "3f7fae" if i % 2 else "5a93b8", 14, .95)
            b.rond((x, y + .22, 0), .09, .09, .012, "metal", "cfe0e6", 14, .95, haut=False)
            b.bloc((x - .035, y + .25, 0), (.014, .12, .06), "metal", CUIVRE, g=.8)
            b.bloc((x + .035, y + .25, 0), (.014, .12, .06), "metal", ACIER, g=.7)
            if i < 5:
                for u in range(4):
                    a0, a1 = u / 4, (u + 1) / 4
                    P = lambda t: (x + .035 + .186 * t, y + .31 + .05 * np.sin(np.pi * t), 0)
                    b.barre(P(a0), P(a1), .010, .010, "metal", CUIVRE, g=.7)


def sacs_courrier(b):
    for x, z, r, h, rot in ((-.28, 0, .25, .62, 0), (.25, -.08, .27, .70, 0), (.05, .28, .22, .46, 0)):
        b.rond((x, 0, z), r, r * .5, h, "toile", "a8966c", 14, .05, galbe=[(0, r * .9), (.3, r), (.75, r * .75), (.88, r * .25), (1, r * .5)], c_haut="3a2e1c", matiere_haut="enduit")
        b.rond((x, h * .86, z), r * .30, r * .30, .04, "enduit", ROUGE, 10)


def poele(b):
    b.rond((0, .12, 0), .26, .24, .74, "metal", FONTE, 18, .5)
    for y in (.14, .50, .84):
        b.rond((0, y, 0), .29, .29, .04, "metal", "3a3b3f", 18, .6)
    for i in range(3):
        a = i * 2.09 + .5
        b.barre((np.cos(a) * .2, .14, np.sin(a) * .2), (np.cos(a) * .28, 0, np.sin(a) * .28), .05, .05, "metal", FONTE, g=.5)
    b.bloc((0, .34, .25), (.22, .18, .03), "metal", "3a3b3f", g=.6)
    b.bloc((0, .34, .268), (.14, .09, .01), "lumiere", "ff8a3a", g=.4)
    b.rond((0, .88, -.06), .075, .075, 2.4, "metal", FONTE, 12, .5)
    b.rond((.08, .90, .10), .08, .09, .12, "metal", CUIVRE, 14, .7)


def horloge_pied(b):
    b.bloc((0, .22, 0), (.50, .44, .30), "planche", NOYER, sans=(2,))
    b.bloc((0, .98, 0), (.36, 1.10, .24), "planche", NOYER)
    b.bloc((0, 1.00, .122), (.22, .88, .01), "metal", "2a2018", g=.9)
    b.rond((0, .75, .135), .07, .07, .012, "metal", LAITON, 16, .9, axe=(0, 0, 1))
    b.barre((0, .78, .135), (0, 1.38, .135), .014, .01, "metal", LAITON, g=.9)
    b.bloc((0, 1.76, 0), (.50, .50, .30), "planche", NOYER)
    b.horloge((0, 1.76, .145), .18)
    b.bloc((0, 2.04, 0), (.58, .07, .36), "planche", NOYER)


def chaise(b):
    chaise_(b)


def tabouret(b):
    for i in range(3):
        a = i * 2.09
        b.barre((np.cos(a) * .17, 0, np.sin(a) * .17), (np.cos(a) * .10, .46, np.sin(a) * .10), .04, .04, "planche", CHENE)
    b.rond((0, .45, 0), .18, .18, .05, "planche", CHENE, 16)


def banc_bois(b, l=1.8, c=CHENE):
    for x in (-l / 2 + .2, l / 2 - .2):
        b.bloc((x, .22, 0), (.07, .44, .34), "planche", c, sans=(2,))
    plateau(b, l, .40, .48, c)


def banc_dossier(b, l=2.0, c=CHENE):
    for x in (-l / 2 + .03, l / 2 - .03):
        b.bloc((x, .46, -.02), (.06, .92, .46), "planche", c, sans=(2,))
    plateau(b, l, .42, .48, c, x=0, z=.01)
    b.bloc((0, .72, -.21), (l, .46, .04), "planche", c, (-6, 0, 0))
    b.bloc((0, .97, -.24), (l + .04, .05, .09), "planche", rgb(c) * .8)
    b.bloc((0, .24, -.12), (l - .1, .36, .03), "planche", rgb(c) * .8)


def chariot_bagages(b):
    for z in (-.55, .55):
        for s in (-1, 1):
            b.roue((s * .40, .20, z), .20, (1, 0, 0), .06, FONTE, 6)
    b.bloc((0, .42, 0), (.84, .06, 1.6), "planche", CHENE)
    for z in (-.78, .78):
        b.barre((-.38, .44, z), (-.38, 1.0, z), .035, .035, "metal", FONTE)
        b.barre((.38, .44, z), (.38, 1.0, z), .035, .035, "metal", FONTE)
        b.barre((-.38, .98, z), (.38, .98, z), .035, .035, "metal", FONTE)
    for p, t, c in (((-.05, .62, -.35), (.66, .34, .44), "6b3a26"), ((.05, .59, .22), (.60, .28, .42), "8a6a3a"), ((.0, .87, .22), (.44, .24, .32), "3f4f3c"), ((-.05, .90, -.36), (.50, .20, .34), "a8814e")):
        b.bloc(p, t, "enduit", c, g=.3)
        for x in (-.3, .3):
            b.bloc((p[0] + x * t[0], p[1], p[2]), (.04, t[1] + .012, t[2] + .012), "enduit", rgb(c) * .5)


def panneau_departs(b):
    for x in (-1.0, 1.0):
        b.bloc((x, 1.15, 0), (.09, 2.3, .09), "metal", "2f4a3a", g=.5, sans=(2,))
        b.bloc((x, .04, 0), (.24, .08, .40), "metal", "2f4a3a", g=.5, sans=(2,))
    b.bloc((0, 1.72, 0), (2.0, 1.10, .10), "enduit", "1c2a24", g=.4)
    b.bloc((0, 2.16, .055), (1.5, .12, .01), "enduit", LAITON, g=.5)
    for j in range(6):
        for i, (x, w) in enumerate(((-.78, .24), (-.18, .78), (.68, .30))):
            b.bloc((x, 1.98 - j * .135, .056), (w, .07, .008), "enduit", "efe2bc" if (i + j) % 5 else "c9a24a")
    b.horloge((0, 2.50, .02), .20)


# ---------------------------------------------------------------- murs : à accrocher (profondeur nulle au sol)
def carte_lignes(b):
    """La carte des lignes du télégraphe : côtes, villes et fils rouges, dans son cadre."""
    b.bloc((0, 1.62, -.03), (1.9, 1.26, .05), "planche", NOYER)
    b.bloc((0, 1.62, .0), (1.76, 1.12, .012), "enduit", "d9c79a")
    z = .012
    for x, y, l, h, c in ((-.35, .12, .80, .58, "a9b27a"), (.05, .02, .74, .52, "b4b680"), (-.20, -.22, .66, .34, "a9b27a"), (.50, .25, .40, .28, "b4b680"), (.60, -.30, .24, .30, "a9b27a")):
        b.bloc((x, 1.62 + y, z), (l, h, .006), "enduit", c, (0, 0, x * 20))
    V = [(-.55, .25), (-.22, .33), (.10, .18), (.46, .28), (-.38, -.05), (.0, -.08), (.30, -.05), (-.20, -.32), (.62, -.25), (.12, -.34)]
    for i, j in ((0, 1), (1, 2), (2, 3), (0, 4), (4, 5), (5, 2), (5, 6), (6, 3), (4, 7), (7, 9), (9, 5), (6, 8), (9, 8)):
        b.barre((V[i][0], 1.62 + V[i][1], z + .010), (V[j][0], 1.62 + V[j][1], z + .010), .010, .004, "enduit", "a8281f")
    for x, y in V:
        b.rond((x, 1.62 + y, z + .006), .022, .022, .012, "metal", LAITON, 10, .8, axe=(0, 0, 1))


def horloge_murale(b):
    b.horloge((0, 2.15, -.03), .26)


def tableau(b, c=("7f9aa8", "5f7a4c", "c9a86a"), bord=LAITON):
    b.bloc((0, 1.65, -.03), (1.05, .76, .05), "metal", bord, g=.6)
    b.bloc((0, 1.79, .0), (.93, .36, .012), "enduit", c[0], g=.4)
    b.bloc((0, 1.50, .0), (.93, .30, .012), "enduit", c[1], g=.4)
    b.rond((.22, 1.76, .004), .06, .06, .006, "enduit", "efd9a0", 14, .4, axe=(0, 0, 1))
    b.bloc((-.18, 1.64, .006), (.30, .14, .006), "enduit", c[2], (0, 0, 6), .4)
    b.bloc((.25, 1.53, .006), (.24, .16, .006), "enduit", rgb(c[1]) * .6, (0, 0, -8), .4)


def tableau2(b):
    tableau(b, ("c98a5a", "6a4a5a", "e0c080"), NOYER)


def tapisserie(b, c=ROUGE, c2=LAITON):
    b.barre((-.80, 2.62, .02), (.80, 2.62, .02), .04, .04, "metal", LAITON, g=.6)
    b.bloc((0, 1.72, -.01), (1.45, 1.78, .03), "enduit", c)
    for t in (.92, .84):
        b.bloc((0, 1.72, .004), (1.45 * t, 1.78 * t + .02, .024), "enduit", c2 if t > .9 else rgb(c) * .8)
    b.bloc((0, 1.75, .02), (.08, 1.05, .01), "metal", c2, g=.4)                          # un arbre d'or et ses bêtes
    for i in range(4):
        for s in (-1, 1):
            b.barre((0, 1.50 + i * .20, .022), (s * (.42 - i * .07), 1.68 + i * .20, .022), .045, .008, "metal", c2, g=.4)
            b.rond((s * (.44 - i * .07), 1.70 + i * .20, .016), .06, .06, .01, "metal", c2, 10, .4, axe=(0, 0, 1))
    for i in range(9):
        b.bloc((-.64 + i * .16, .80, 0), (.05, .10, .02), "enduit", c2)


def etagere_murale(b):
    b.bloc((0, 1.52, 0), (1.3, .04, .24), "planche", CHENE)
    for x in (-.5, .5):
        b.barre((x, 1.50, .08), (x, 1.32, -.10), .03, .03, "planche", CHENE)
    for i, c in enumerate((BLEU, "d8ccb0", ROUGE, "d8ccb0", VERT, OCRE)):
        b.rond((-.52 + i * .2, 1.54, 0), .05, .045, .12 + .05 * (i % 3), "enduit", c, 10, .5)


def tuyaux(b):
    for y, r, c in ((2.35, .07, CUIVRE), (2.15, .05, ACIER), (1.98, .035, ROUGE)):
        b.rond((-1.0, y, .06), r, r, 2.0, "metal", c, 12, .7, axe=(1, 0, 0), bas=True)
        for x in (-.7, .7):
            b.bloc((x, y, -.01), (.05, r * 2.6, .08), "metal", FER, g=.5)
    b.rond((.2, 1.2, .06), .05, .05, 1.1, "metal", ACIER, 10, .7)
    b.roue((.2, 1.45, .16), .12, (0, 0, 1), .025, ROUGE, 5)
    cadran(b, (-.35, 2.15, .11))


def applique(b, c="ffd9a0"):
    b.bloc((0, 2.05, -.02), (.10, .22, .04), "metal", LAITON, g=.8)
    b.barre((0, 2.0, 0), (0, 2.08, .16), .02, .02, "metal", LAITON, g=.8)
    b.rond((0, 2.08, .16), .05, .09, .15, "lumiere", c, 12, .4, haut=True, bas=True)


def torche_murale(b):
    b.barre((0, 1.70, .02), (0, 2.02, .18), .05, .05, "planche", NOYER)
    b.rond((0, 1.92, .14), .07, .08, .05, "metal", FER, 10, .4)
    b.rond((0, 2.0, .18), .055, .01, .26, "lumiere", "ffa24a", 8, .2, galbe=[(0, .03), (.3, .07), (.7, .035), (1, .004)])


def croix_murale(b):
    b.bloc((0, 2.0, .0), (.09, .95, .05), "planche", NOYER)
    b.bloc((0, 2.18, .0), (.56, .09, .05), "planche", NOYER)


def tableau_noir(b):
    b.bloc((0, 1.45, -.02), (2.4, 1.20, .05), "planche", CHENE)
    b.bloc((0, 1.45, .008), (2.26, 1.06, .01), "enduit", "20302a", g=.1)
    b.bloc((0, .86, .05), (2.3, .03, .12), "planche", CHENE)
    w = "dfe4da"
    b.rond((-.62, 1.52, .014), .30, .30, .003, "enduit", w, 30, axe=(0, 0, 1))
    b.rond((-.62, 1.52, .016), .285, .285, .003, "enduit", "20302a", 30, axe=(0, 0, 1))
    b.barre((-.62, 1.52, .02), (-.41, 1.73, .02), .012, .003, "enduit", w)
    b.barre((-.90, 1.52, .02), (-.34, 1.52, .02), .010, .003, "enduit", w)
    for j in range(5):
        for i in range(6):
            b.bloc((.10 + i * .15, 1.80 - j * .16, .015), (.06 + .05 * ((i * 3 + j) % 3), .018, .003), "enduit", w)


def ecran_mural(b):
    b.bloc((0, 1.72, -.03), (3.2, 1.50, .07), "metal", "24262a", g=.5)
    b.bloc((0, 1.72, .008), (3.06, 1.36, .008), "lumiere", "123246", g=.8)
    for i in range(24):
        x = -1.40 + i * .122
        y = 1.72 + .30 * np.sin(i * .52)
        b.bloc((x, y, .016), (.11, .022, .004), "lumiere", "7fe0c8")
    for i in range(7):
        b.bloc((0, 1.16 + i * .19, .013), (3.0, .005, .003), "lumiere", "2b6076")
    b.rond((-.9, 1.9, .015), .22, .22, .003, "lumiere", "e0a24a", 24, axe=(0, 0, 1))
    b.rond((-.9, 1.9, .017), .19, .19, .003, "lumiere", "123246", 24, axe=(0, 0, 1))


# ---------------------------------------------------------------- pierre, culte, château, savoir
def colonne(b, c="d5c9ad"):
    b.colonne((0, 0, 0), 3.3, .22, c)


def pilier(b, c="a59c89"):
    b.bloc((0, .14, 0), (.80, .28, .80), "taille", c, sans=(2,))
    b.rond((0, .28, 0), .28, .28, 3.1, "taille", c, 16, haut=False)
    for i in range(4):
        a = np.pi / 2 * i
        b.rond((np.cos(a) * .29, .28, np.sin(a) * .29), .10, .10, 3.1, "enduit", rgb(c) * 1.05, 10, haut=False)


def autel(b):
    b.bloc((0, .10, 0), (3.0, .20, 1.5), "taille", "a59c89", sans=(2,))
    b.bloc((0, .62, -.05), (2.0, .84, .74), "taille", "c9bfa8", sans=(2,))
    b.bloc((0, 1.07, -.05), (2.16, .08, .86), "enduit", "d9d0ba", g=.4)
    b.bloc((0, 1.118, -.05), (1.1, .012, .90), "enduit", "efe9dc")
    b.bloc((0, .84, .385), (1.1, .52, .012), "enduit", "efe9dc")
    b.bloc((0, .84, .394), (.06, .30, .006), "metal", LAITON, g=.7)
    b.bloc((0, .90, .394), (.22, .05, .006), "metal", LAITON, g=.7)
    b.bloc((0, 1.45, -.30), (.05, .62, .04), "metal", LAITON, g=.8)
    b.bloc((0, 1.58, -.30), (.34, .05, .04), "metal", LAITON, g=.8)
    for x in (-.75, -.50, .50, .75):
        b.rond((x, 1.12, -.15), .07, .03, .10, "metal", LAITON, 12, .8)
        b.rond((x, 1.20, -.15), .028, .026, .26, "enduit", "f2ead6", 10, .3)
        b.rond((x, 1.46, -.15), .018, .003, .07, "lumiere", "ffc060", 6)


def banc_eglise(b):
    banc_dossier(b, 2.4, NOYER)
    plateau(b, 2.3, .18, .84, NOYER, .03, z=-.36)


def chaire(b):
    b.rond((0, 0, 0), .30, .18, 1.1, "planche", NOYER, 8)
    b.rond((0, 1.05, 0), .62, .68, .95, "planche", NOYER, 8, haut=False)
    b.rond((0, 1.05, 0), .60, .66, .95, "planche", rgb(NOYER) * .7, 8, haut=False, dedans=True)
    b.rond((0, 1.05, 0), .62, .62, .05, "planche", NOYER, 8, bas=True)
    b.rond((0, 1.96, 0), .72, .72, .07, "planche", rgb(NOYER) * .8, 8, haut=False)
    b.bloc((0, 2.06, .58), (.44, .03, .34), "planche", CHENE, (24, 0, 0))
    b.bloc((0, 2.09, .58), (.36, .03, .26), "enduit", "efe6cf", (24, 0, 0))


def cierges(b):
    b.rond((0, 0, 0), .20, .05, .08, "metal", FER, 12, .5)
    b.rond((0, 0, 0), .025, .025, 1.1, "metal", FER, 8, .5)
    for j, (y, r, n) in enumerate(((.95, .34, 9), (1.15, .18, 6))):
        b.rond((0, y, 0), r, r, .02, "metal", FER, 18, .5, bas=True)
        for i in range(n):
            a = i / n * 2 * np.pi
            p = (np.cos(a) * (r - .04), y + .02, np.sin(a) * (r - .04))
            h = .08 + .05 * ((i * 7 + j) % 3)
            b.rond(p, .018, .018, h, "enduit", "f2ead6", 7, .3)
            b.rond((p[0], y + .02 + h, p[2]), .012, .002, .045, "lumiere", "ffbe58", 5)


def pupitre_copiste(b):
    """Le pupitre du scriptorium : plan incliné, grand livre enluminé, encre et plume."""
    s = Bat(b.L)
    pieds(s, .92, .54, .78, .06, CHENE)
    s.bloc((0, .92, .0), (.98, .04, .66), "planche", CHENE, (24, 0, 0), .3)
    for x in (-.17, .17):
        s.bloc((x, .965, .02), (.32, .035, .44), "enduit", "efe3c2", (24, 0, 0))
        for j in range(6):
            s.bloc((x + .03, 1.055 - j * .027, -.13 + j * .06), (.20, .004, .012), "enduit", "4a3624", (24, 0, 0))
    s.bloc((-.28, 1.045, -.11), (.07, .006, .08), "metal", LAITON, (24, 0, 0), .8)
    s.bloc((.42, 1.06, -.24), (.14, .04, .12), "planche", CHENE)
    s.rond((.42, 1.08, -.24), .025, .025, .05, "metal", "1b1a22", 8, .8)
    s.barre((.43, 1.10, -.24), (.52, 1.34, -.28), .03, .004, "enduit", "efe9dc")
    coller(b, s, (0, 0, .20), 180)
    chaise_(b, 0, -.42, 0, CHENE, CHENE, .62)


def lutrin(b):
    b.rond((0, 0, 0), .24, .08, .10, "planche", NOYER, 12)
    b.rond((0, 0, 0), .05, .05, 1.1, "planche", NOYER, 10)
    b.bloc((0, 1.22, .02), (.62, .04, .46), "planche", NOYER, (32, 0, 0))
    for x in (-.13, .13):
        b.bloc((x, 1.26, .03), (.25, .04, .34), "enduit", "efe3c2", (32, 0, 0))


def table_longue(b, l=3.2, c=CHENE, garnie=True):
    for x in (-l / 2 + .35, l / 2 - .35):
        b.bloc((x, .36, 0), (.09, .72, .62), "planche", c, sans=(2,))
    b.bloc((0, .22, 0), (l - .7, .08, .06), "planche", c)
    plateau(b, l, .90, .78, c, .06)
    for s in (-1, 1):
        t = Bat(b.L)
        banc_bois(t, l - .5, c)
        coller(b, t, (0, 0, s * .78))
    if garnie:
        for i in range(4):
            x = -l / 2 + .5 + i * (l - 1.0) / 3
            for s in (-1, 1):
                b.rond((x, .78, s * .27), .09, .12, .035, "planche", PIN, 14, .2)
                b.rond((x + .19, .78, s * .22), .035, .04, .10, "metal", "8a8d8f", 10, .7)
        b.rond((0, .78, 0), .10, .08, .26, "enduit", "8a4a2e", 14, .5, galbe=[(0, .07), (.4, .11), (.8, .05), (1, .06)])
        b.boule((.45, .85, 0), .10, "enduit", "b57a34", .2, aplati=.7, n=12)


def table_conseil(b):
    table_longue(b, 3.2, NOYER, False)
    for i in range(5):
        b.bloc((-1.2 + i * .6, .785, .2 * (-1) ** i), (.28, .008, .20), "enduit", "efe6cf", (0, 20 * (i - 2), 0))
    b.rond((.1, .78, 0), .05, .03, .05, "metal", LAITON, 10, .8)
    b.rond((.1, .83, 0), .02, .02, .18, "enduit", "f2ead6", 8, .3)
    b.rond((.1, 1.01, 0), .013, .002, .05, "lumiere", "ffbe58", 5)


def trone(b, c=ROUGE):
    b.bloc((0, .12, .15), (1.5, .24, 1.5), "taille", "a59c89", sans=(2,))
    b.bloc((0, .245, .15), (.9, .012, 1.52), "enduit", c)
    b.bloc((0, .50, -.05), (.80, .52, .66), "planche", NOYER)
    coussin(b, (0, .80, .0), (.66, .12, .60), c)
    b.bloc((0, 1.38, -.38), (.84, 1.60, .10), "planche", NOYER)
    b.bloc((0, 1.36, -.32), (.60, 1.0, .03), "enduit", c)
    b.fleche((0, 2.16, -.38), .30, .34, "planche", NOYER, n=4, deb=0)
    for s in (-1, 1):
        b.bloc((s * .40, 1.0, -.05), (.10, .08, .62), "planche", NOYER)
        b.bloc((s * .40, .88, .22), (.08, .20, .08), "planche", NOYER)
        b.boule((s * .42, 2.24, -.38), .07, "metal", LAITON, .9, n=12)


def cheminee_pierre(b, c="a59c89"):
    for s in (-1, 1):
        b.bloc((s * .95, .72, 0), (.34, 1.44, .70), "taille", c, sans=(2,))
    b.bloc((0, .72, -.28), (1.6, 1.44, .10), "taille", "3a332c", sans=(2,))
    b.bloc((0, 1.56, .03), (2.44, .24, .80), "taille", rgb(c) * 1.08)
    b.poly([(-1.10, 1.68, .34), (1.10, 1.68, .34), (.72, 3.3, -.05), (-.72, 3.3, -.05)], "taille", c)
    b.poly([(1.10, 1.68, .34), (1.10, 1.68, -.34), (.72, 3.3, -.34), (.72, 3.3, -.05)], "taille", c)
    b.poly([(-1.10, 1.68, -.34), (-1.10, 1.68, .34), (-.72, 3.3, -.05), (-.72, 3.3, -.34)], "taille", c)
    b.bloc((0, .03, .30), (2.3, .06, 1.1), "taille", rgb(c) * .8, sans=(2,))
    for i, (x, z, r) in enumerate(((-.25, .02, 20), (.20, .06, -25), (0, .14, 4))):
        q = tourner(0, r, 0) @ np.array([.42, 0, 0])
        b.barre((x - q[0], .14 + .08 * i, z - q[2]), (x + q[0], .14 + .08 * i, z + q[2]), .11, .11, "planche", "3f2c1e")
    for i in range(7):
        b.rond((-.36 + i * .12, .20, .04 + .05 * (i % 2)), .07, .004, .30 + .22 * ((i * 5) % 3) / 2, "lumiere", ("ff8a30", "ffb850", "ff7424")[i % 3], 7, galbe=[(0, .05), (.3, .075), (.7, .03), (1, .003)])


def ratelier_armes(b):
    b.bloc((0, .12, 0), (1.9, .10, .40), "planche", NOYER, sans=(2,))
    b.bloc((0, 1.15, -.10), (1.9, .10, .07), "planche", NOYER)
    for x in (-.92, .92):
        b.bloc((x, .75, -.10), (.08, 1.5, .08), "planche", NOYER, sans=(2,))
    for i in range(7):
        x = -.72 + i * .18
        b.barre((x, .16, .02), (x, 2.0, -.08), .032, .032, "planche", PIN)
        b.rond((x, 1.98, -.08), .04, .004, .26, "metal", ACIER, 4, .9)
    for x in (.62, .82):
        b.barre((x, .18, .05), (x, .98, .0), .05, .012, "metal", ACIER, g=.9)
        b.bloc((x, 1.0, .0), (.18, .03, .03), "metal", LAITON, g=.8)
        b.bloc((x, 1.08, .0), (.03, .14, .03), "planche", NOYER)


def mannequin_armure(b):
    b.rond((0, 0, 0), .22, .20, .06, "planche", NOYER, 14)
    b.rond((0, 0, 0), .035, .035, 1.0, "planche", NOYER, 8)
    b.rond((0, .80, 0), .17, .22, .58, "metal", ACIER, 16, .9, galbe=[(0, .20), (.25, .16), (.7, .23), (1, .12)])
    for s in (-1, 1):
        b.boule((s * .26, 1.28, 0), .11, "metal", ACIER, .9, n=12)
        b.barre((s * .28, 1.24, 0), (s * .31, .82, .05), .09, .09, "metal", ACIER, g=.85)
    b.rond((0, 1.42, 0), .12, .12, .22, "metal", ACIER, 14, .9, galbe=[(0, .11), (.5, .13), (1, .03)])
    b.bloc((0, 1.54, .115), (.17, .025, .02), "enduit", "141414")
    b.bloc((0, .98, .0), (.02, .36, .44), "metal", LAITON, g=.8)


def bouclier(b, c=ROUGE, c2=LAITON):
    b.rond((0, 1.65, 0), .36, .34, .05, "metal", c2, 24, .6, axe=(0, 0, 1))
    b.rond((0, 1.65, .045), .32, .30, .02, "enduit", c, 24, .3, axe=(0, 0, 1))
    b.boule((0, 1.65, .07), .08, "metal", c2, .8, n=12)
    for s in (-1, 1):
        b.barre((s * .55, 1.15, .02), (-s * .55, 2.15, .02), .05, .012, "metal", ACIER, g=.9)


def coffre(b):
    b.bloc((0, .26, 0), (1.0, .50, .56), "planche", NOYER, sans=(2,))
    b.rond((-.5, .50, 0), .28, .28, 1.0, "planche", NOYER, 16, axe=(1, 0, 0), bas=True)
    for x in (-.38, 0, .38):
        b.bloc((x, .27, 0), (.06, .52, .585), "metal", FER, g=.5)
    b.bloc((0, .48, .29), (.14, .16, .03), "metal", LAITON, g=.8)


def tonneaux(b):
    for x, z in ((-.33, -.1), (.33, -.1), (0, .32)):
        b.tonneau((x, 0, z), .29, .76)


def caisses(b):
    b.caisse((-.3, 0, -.05), .62, rot=6)
    b.caisse((.38, 0, .05), .55, "8f6a40", -9)
    b.caisse((-.2, .53, -.02), .46, "b58a58", 20)


def sacs_grain(b, c="b8a57a"):
    for x, y, z, r in ((-.36, 0, 0, 0), (.30, 0, -.05, 14), (-.02, .30, -.02, -8), (.02, 0, .42, 30)):
        b.rond((x, y, z), .22, .22, .48, "enduit", c, 12, .05, galbe=[(0, .24), (.3, .27), (.75, .22), (.88, .09), (1, .14)])
        b.rond((x, y + .41, z), .10, .10, .035, "enduit", "6b4a2c", 8)


def globe(b):
    for i in range(3):
        a = i * 2.09
        b.barre((np.cos(a) * .28, 0, np.sin(a) * .28), (np.cos(a) * .12, .58, np.sin(a) * .12), .045, .045, "planche", NOYER)
    b.rond((0, .56, 0), .34, .34, .05, "planche", NOYER, 20, bas=True)
    b.boule((0, .86, 0), .28, "enduit", "5f8ba0", .5, n=20)
    for i, (a, e, t) in enumerate(((.3, .3, .16), (1.5, .1, .13), (2.6, .5, .12), (3.8, -.2, .15), (5.0, .35, .14), (.9, -.4, .10))):
        p = np.array([np.cos(a) * np.cos(e), np.sin(e), np.sin(a) * np.cos(e)])
        b.rond(np.array([0, .86, 0]) + p * .268, t * .8, t * .5, .018, "enduit", "a3a064", 9, .3, axe=p)
    b.roue((0, .86, 0), .32, (.4, 0, .92), .02, LAITON, 0, "metal", .02)


def telescope(b):
    for i in range(3):
        a = i * 2.09 + .5
        b.barre((np.cos(a) * .55, 0, np.sin(a) * .55), (0, 1.15, 0), .07, .07, "planche", NOYER)
    b.rond((0, 1.08, 0), .12, .10, .16, "metal", LAITON, 14, .8)
    d = _u(np.array([0, .62, .78]))
    p = np.array([0, 1.34, 0]) - d * .85
    b.rond(p, .10, .10, 1.1, "metal", LAITON, 18, .85, axe=d, bas=True)
    b.rond(p + d * 1.1, .13, .14, 1.0, "metal", "efe6d2", 18, .6, axe=d, haut=True, c_haut="1b2a38")
    b.rond(p + d * 2.05, .155, .155, .08, "metal", LAITON, 18, .85, axe=d, haut=False)
    b.rond(p - d * .22, .035, .05, .24, "metal", LAITON, 12, .85, axe=d, bas=True)


def grand_telescope(b):
    b.rond((0, 0, 0), .95, .85, .24, "taille", "a59c89", 20)
    b.rond((0, .24, 0), .34, .26, 1.1, "metal", FONTE, 16, .5)
    for s in (-1, 1):
        b.bloc((s * .34, 1.55, 0), (.10, .80, .34), "metal", FONTE, g=.5)
    d = _u(np.array([0, .72, .70]))
    p = np.array([0, 1.75, 0]) - d * 1.35
    b.rond(p, .22, .26, 2.9, "metal", "d9cfb4", 22, .6, axe=d, bas=True, c_haut="16283a")
    for t in (.05, .9, 1.75, 2.75):
        b.rond(p + d * t, .285, .285, .07, "metal", LAITON, 22, .85, axe=d, haut=True, bas=True)
    b.rond(p - d * .34, .05, .08, .36, "metal", LAITON, 14, .85, axe=d, bas=True)
    engrenage_(b, (.46, 1.72, 0), .42, (1, 0, 0), .05, LAITON, 28, 6)


def astrolabe(b):
    b.rond((0, 0, 0), .26, .20, .06, "planche", NOYER, 16)
    b.rond((0, 0, 0), .035, .03, .85, "metal", LAITON, 10, .8)
    for k, axe in enumerate(((0, 0, 1), (1, .3, 0), (.3, 1, .2))):
        b.roue((0, 1.22, 0), .36 - k * .04, axe, .025, LAITON, 0, "metal", .02)
    b.boule((0, 1.22, 0), .10, "metal", "4f7f9a", .7, n=14)


# ---------------------------------------------------------------- bains, soins
def bassin(b, l=4.4, p=2.6, c="c9bfa4", eau="5fa0a6"):
    for s in (-1, 1):
        b.bloc((0, .24, s * (p / 2 - .16)), (l, .48, .32), "taille", c, sans=(2,))
        b.bloc((s * (l / 2 - .16), .24, 0), (.32, .48, p - .64), "taille", c, sans=(2,))
        b.bloc((0, .50, s * (p / 2 - .16)), (l + .08, .06, .40), "enduit", rgb(c) * 1.1, g=.4)
        b.bloc((s * (l / 2 - .16), .50, 0), (.40, .06, p - .64), "enduit", rgb(c) * 1.1, g=.4)
    X, Z = l / 2 - .32, p / 2 - .32
    b.poly([(-X, .36, Z), (X, .36, Z), (X, .36, -Z), (-X, .36, -Z)], "eau", eau, .9)
    for i in range(int(l / .34)):
        for s in (-1, 1):
            b.bloc((-l / 2 + .2 + i * .34, .36, s * (p / 2) + s * .004), (.16, .12, .008), "enduit", BLEU if i % 2 else ROUGE, g=.4)


def petit_bassin(b):
    bassin(b, 2.2, 1.8, "b9cbd0", "6fb0b8")


def vasque(b):
    b.rond((0, 0, 0), .26, .12, .16, "enduit", "d5c9ad", 16, .3)
    b.rond((0, .1, 0), .10, .10, .62, "enduit", "d5c9ad", 14, .3)
    b.rond((0, .68, 0), .14, .46, .20, "enduit", "d5c9ad", 24, .4, haut=False, galbe=[(0, .12), (.5, .36), (1, .46)])
    b.rond((0, .83, 0), .41, .41, .01, "eau", "6fb0b8", 24, .9)


def statue(b, c="d9d2c0"):
    b.bloc((0, .38, 0), (.62, .76, .62), "enduit", "b9ae96", sans=(2,))
    b.bloc((0, .78, 0), (.70, .06, .70), "enduit", "c9bfa8")
    b.rond((0, .81, 0), .20, .15, .90, "enduit", c, 14, .3, galbe=[(0, .19), (.15, .17), (.5, .15), (.62, .17), (.85, .20), (1, .09)])
    for i in range(8):
        a = i * .785
        b.barre((np.cos(a) * .17, .82, np.sin(a) * .17), (np.cos(a) * .14, 1.34, np.sin(a) * .14), .03, .03, "enduit", rgb(c) * .92)
    b.boule((0, 1.84, 0), .11, "enduit", c, .3, aplati=1.2, n=14)
    b.barre((.17, 1.56, 0), (.30, 1.28, .10), .07, .07, "enduit", c)
    b.barre((.30, 1.28, .10), (.22, 1.42, .28), .06, .06, "enduit", c)
    b.barre((-.18, 1.56, 0), (-.24, 1.16, .04), .07, .07, "enduit", c)


def banc_pierre(b, l=1.6, c="c9bfa8"):
    for x in (-l / 2 + .25, l / 2 - .25):
        b.bloc((x, .20, 0), (.18, .40, .36), "enduit", c, sans=(2,))
    b.bloc((0, .44, 0), (l, .09, .44), "enduit", rgb(c) * 1.05, g=.3)


def linges(b):
    pieds(b, .9, .40, .95, .05, CHENE)
    for y in (.25, .60, .93):
        b.bloc((0, y, 0), (.92, .035, .42), "planche", CHENE)
        if y < .9:
            for i in range(3):
                for k in range(3):
                    coussin(b, (-.29 + i * .29, y + .05 + k * .06, 0), (.26, .055, .34), ("efe9dc", "c9d6d4", "e0c9a8")[(i + k) % 3])
    b.rond((-.25, .95, 0), .05, .04, .18, "enduit", "a86a3c", 12, .4, galbe=[(0, .04), (.5, .06), (.85, .02), (1, .03)])


def lit_hopital(b, c="9fbcc6", bois=False):
    f, k = ("planche", CHENE) if bois else ("metal", "e0e0da")
    for z, h in ((-.96, 1.05), (.96, .80)):
        for x in (-.42, .42):
            b.bloc((x, h / 2, z), (.045, h, .045), f, k, g=.6)
        b.bloc((0, h - .03, z), (.84, .04, .04), f, k, g=.6)
        for i in range(5):
            b.bloc((-.28 + i * .14, h * .66, z), (.02, h * .60, .02), f, k, g=.6)
    b.bloc((0, .42, 0), (.84, .06, 1.90), f, k, g=.5)
    coussin(b, (0, .53, 0), (.84, .16, 1.84), "efece4")
    coussin(b, (0, .60, .28), (.90, .09, 1.24), c)
    b.bloc((0, .65, -.28), (.88, .02, .18), "enduit", "f6f4ee")
    coussin(b, (0, .68, -.70), (.62, .12, .36), "f6f4ee", rot=(14, 0, 0))


def lit_hotel_dieu(b):
    lit_hopital(b, "8b3f34", True)
    for x in (-.48, .48):
        for z in (-.98, .98):
            b.bloc((x, 1.05, z), (.05, 2.1, .05), "planche", CHENE)
    for z in (-.98, .98):
        b.bloc((0, 2.08, z), (1.0, .06, .06), "planche", CHENE)
    for x in (-.48, .48):
        b.bloc((x, 2.08, 0), (.06, .06, 2.0), "planche", CHENE)
    b.bloc((0, 2.13, 0), (1.04, .03, 2.04), "enduit", ROUGE)
    for x in (-.5, .5):
        b.bloc((x, 1.25, -.70), (.03, 1.66, .50), "enduit", rgb(ROUGE) * .9)
    b.bloc((0, 1.25, -.99), (.96, 1.66, .03), "enduit", rgb(ROUGE) * .7)


def paravent(b):
    for i, r in enumerate((24, -24, 24)):
        x = -.58 + i * .58
        m = tourner(0, r, 0)
        b.bloc((x, .92, 0), (.58, 1.60, .02), "enduit", "e4e9e4", (0, r, 0))
        for s in (-1, 1):
            q = m @ np.array([s * .29, 0, 0])
            b.bloc((x + q[0], .88, q[2]), (.035, 1.76, .035), "metal", "d0d2cc", g=.6)
        b.bloc((x, 1.74, 0), (.58, .035, .035), "metal", "d0d2cc", (0, r, 0), .6)


def table_soin(b):
    pieds(b, .70, .44, .84, .03, "d8dad6", "metal")
    for y in (.30, .86):
        b.bloc((0, y, 0), (.74, .025, .48), "metal", "dfe2de", g=.85)
    for i, (x, c, h) in enumerate(((-.25, "7a4a24", .16), (-.14, "3f6b52", .20), (-.03, "d8d4c4", .13))):
        b.rond((x, .87, -.10), .04, .04, h, "metal", c, 10, .9)
        b.rond((x, .87 + h, -.10), .018, .018, .04, "enduit", "efe6cf", 8)
    b.bloc((.20, .885, .02), (.24, .025, .30), "metal", ACIER, g=.9)
    for i in range(3):
        b.bloc((.13 + i * .06, .90, .02), (.012, .008, .22), "metal", "eef0f0", g=.95)
    b.rond((-.15, .31, 0), .13, .17, .09, "enduit", BLANC, 16, .7, c_haut="a8c4c8")


def armoire_pharmacie(b):
    l, h = 1.2, 1.95
    b.bloc((0, h / 2, -.14), (l, h, .03), "enduit", "c9d0c8")
    for x in (-1, 1):
        b.bloc((x * (l / 2 - .02), h / 2, 0), (.04, h, .32), "enduit", "dfe3da", g=.4, sans=(2,))
    b.bloc((0, .32, 0), (l, .62, .32), "enduit", "dfe3da", g=.4, sans=(2,))
    r = np.random.default_rng(6)
    for i in range(4):
        y = .66 + i * .33
        b.bloc((0, y, 0), (l, .03, .30), "enduit", "dfe3da", g=.4)
        for k in range(9):
            c = ("7a4a24", "3f6b52", "d8d4c4", "35507a", "b9a06a")[r.integers(5)]
            b.rond((-.50 + k * .125, y + .015, .0), .042, .042, r.uniform(.12, .22), "metal", c, 9, .85, c_haut="efe6cf")
    b.bloc((0, h, .01), (l + .06, .06, .36), "enduit", "dfe3da")
    b.bloc((0, h - .10, .165), (.10, .035, .01), "enduit", ROUGE)
    b.bloc((0, h - .10, .165), (.035, .10, .01), "enduit", ROUGE)


def table_operation(b):
    b.rond((0, 0, 0), .30, .26, .10, "metal", "c9ccc8", 16, .8)
    b.rond((0, .1, 0), .09, .09, .66, "metal", ACIER, 14, .9)
    b.bloc((0, .82, 0), (.66, .09, 1.95), "metal", "d8dbd6", g=.8)
    coussin(b, (0, .90, 0), (.60, .08, 1.86), "3f5a52")
    b.rond((.75, 0, -.5), .16, .14, .05, "metal", "c9ccc8", 14, .8)
    b.rond((.75, 0, -.5), .022, .022, 2.0, "metal", ACIER, 8, .9)
    b.barre((.75, 1.98, -.5), (.1, 2.1, -.1), .03, .03, "metal", ACIER, g=.9)
    b.rond((.1, 1.96, -.1), .30, .12, .14, "metal", "dfe2de", 20, .8, haut=True)
    b.rond((.1, 1.95, -.1), .25, .25, .02, "lumiere", "fff2d0", 18, .5, bas=True)


# ---------------------------------------------------------------- métiers d'avant la machine
def foyer_forge(b):
    b.bloc((0, .42, 0), (1.5, .84, 1.1), "moellon", "8f8577", sans=(2,))
    b.bloc((0, .87, 0), (1.6, .08, 1.2), "taille", "7a7063")
    b.tas((0, .90, .05), .42, .16, "191615", "3a2a22", 34, .3, .08)
    for i in range(6):
        a = i * 1.05
        b.boule((.16 * np.cos(a), 1.03, .05 + .16 * np.sin(a)), .05, "lumiere", ("ff7a2a", "ffae4a", "ff5a1c")[i % 3], n=7)
    b.rond((0, 1.05, .05), .10, .004, .32, "lumiere", "ffa040", 8, galbe=[(0, .07), (.3, .10), (.7, .04), (1, .003)])
    for s in (-1, 1):
        b.bloc((s * .68, 1.40, -.42), (.10, 1.0, .12), "brique", "7a3f2e")
    b.rond((0, 1.85, -.10), .82, .26, 1.0, "metal", "3a3532", 4, .3, haut=False)
    b.rond((0, 2.8, -.10), .24, .24, .6, "metal", "3a3532", 12, .3, haut=False)


def enclume(b):
    b.rond((0, 0, 0), .30, .27, .52, "planche", "6b4a30", 14)
    b.rond((0, .38, 0), .285, .285, .05, "metal", FER, 14, .4, haut=False)
    b.bloc((0, .60, 0), (.34, .14, .20), "metal", FONTE, g=.6)
    b.bloc((0, .72, 0), (.24, .12, .13), "metal", FONTE, g=.6)
    b.bloc((.02, .83, 0), (.50, .12, .20), "metal", "5f6468", g=.9)
    b.rond((-.23, .83, 0), .085, .012, .32, "metal", "5f6468", 12, .9, axe=(-1, .12, 0))
    b.barre((.0, .92, .02), (.34, .96, .14), .03, .03, "planche", PIN)
    b.bloc((-.02, .935, .01), (.09, .08, .15), "metal", FER, (0, 20, 0), .7)


def soufflet(b):
    b.bloc((0, .45, -.45), (.60, .90, .08), "planche", NOYER, sans=(2,))
    b.bloc((0, .45, .45), (.50, .90, .08), "planche", NOYER, sans=(2,))
    b.rond((0, .90, -.50), .34, .10, 1.05, "enduit", "7a4a2c", 12, .2, axe=(0, 0, 1), bas=True)
    for i in range(5):
        b.rond((0, .90, -.44 + i * .16), .345 - i * .035, .33 - i * .035, .05, "enduit", "4f2e1a", 12, .2, axe=(0, 0, 1), bas=True)
    b.rond((0, .90, .52), .05, .03, .30, "metal", FER, 10, .6, axe=(0, 0, 1))
    b.barre((0, 1.20, -.3), (0, 1.35, -.95), .05, .05, "planche", PIN)


def bac_trempe(b):
    b.tonneau((0, 0, 0), .34, .62, plein="2a3a3e")


def outils_mur(b):
    b.bloc((0, 1.55, -.03), (1.8, .90, .04), "planche", CHENE)
    for i in range(7):
        x = -.75 + i * .25
        b.barre((x, 1.25, .02), (x, 1.80, .02), .035, .025, "planche", PIN)
        if i % 3 == 0:
            b.bloc((x, 1.80, .03), (.20, .09, .07), "metal", FER, g=.7)
        elif i % 3 == 1:
            b.bloc((x + .05, 1.78, .03), (.16, .14, .02), "metal", ACIER, g=.8)
        else:
            b.rond((x, 1.80, .03), .07, .07, .02, "metal", FER, 10, .7, axe=(0, 0, 1))


def metier_tisser(b, c="a8423a", c2="e0cfa4"):
    for x in (-.85, .85):
        for z in (-.60, .55):
            b.bloc((x, .95, z), (.09, 1.90, .09), "planche", CHENE, sans=(2,))
        b.bloc((x, 1.86, -.02), (.08, .09, 1.30), "planche", CHENE)
        b.bloc((x, .55, -.02), (.08, .09, 1.30), "planche", CHENE)
    for y, z in ((1.86, -.60), (1.86, .55), (.30, -.60)):
        b.bloc((0, y, z), (1.78, .09, .08), "planche", CHENE)
    b.rond((-.85, .78, .55), .09, .09, 1.70, "enduit", c, 14, .1, axe=(1, 0, 0), bas=True)
    b.rond((-.85, .78, -.60), .10, .10, 1.70, "enduit", c2, 14, .1, axe=(1, 0, 0), bas=True)
    b.poly([(-.72, .88, .55), (.72, .88, .55), (.72, .90, .05), (-.72, .90, .05)], "toile", c)
    for i in range(36):
        x = -.72 + i * .0411
        b.barre((x, .90, .05), (x, .88, -.60), .007, .007, "enduit", c2 if i % 4 else c)
    for z in (-.10, -.22):
        b.bloc((0, 1.28, z), (1.56, .04, .03), "planche", PIN)
        b.bloc((0, .68, z), (1.56, .04, .03), "planche", PIN)
        for i in range(24):
            b.bloc((-.70 + i * .061, .98, z), (.006, .58, .006), "enduit", c2)
    b.bloc((0, .96, .10), (1.56, .10, .05), "planche", NOYER)
    for s in (-1, 1):
        b.barre((s * .78, .96, .10), (s * .78, 1.84, .02), .04, .04, "planche", NOYER)
    b.bloc((0, .40, .95), (1.3, .05, .30), "planche", CHENE)
    for x in (-.5, .5):
        b.bloc((x, .20, .95), (.06, .38, .26), "planche", CHENE, sans=(2,))


def rouleaux_drap(b):
    cs = (ROUGE, BLEU, OCRE, VERT, "7a4a6a", "d8c8a4")
    for x in (-.75, .75):
        b.bloc((x, .70, 0), (.06, 1.40, .55), "planche", CHENE, sans=(2,))
    for j, y in enumerate((.18, .62, 1.06)):
        b.bloc((0, y, 0), (1.5, .04, .55), "planche", CHENE)
        for i in range(3 if j % 2 else 4):
            z = -.18 + i * .13
            b.rond((-.66, y + .11 + .0 * i, -.18 + .17 * (i % 3)), .085, .085, 1.32, "enduit", cs[(i + j * 2) % 6], 12, .1, axe=(1, 0, 0), bas=True, c_haut="efe6cf") if i < 3 else None


def cuve_teinture(b, c="2c4f8a"):
    b.tonneau((0, 0, 0), .55, .85, plein=c)
    b.barre((-.2, .6, .1), (.45, 1.5, -.1), .05, .05, "planche", PIN)
    b.bloc((.30, .88, .30), (.34, .04, .30), "enduit", c, (0, 20, 14))


def meules(b):
    """La paire de meules du moulin, leur archure, la trémie et le coffre à farine."""
    b.rond((0, 0, 0), .95, .95, .50, "moellon", "9c9384", 24)
    b.rond((0, .50, 0), .80, .80, .22, "taille", "b3a891", 26)
    b.rond((0, .74, 0), .80, .80, .24, "taille", "c4baa4", 26)
    for i in range(10):
        a = i / 10 * 2 * np.pi
        b.barre((np.cos(a) * .2, .985, np.sin(a) * .2), (np.cos(a + .25) * .76, .985, np.sin(a + .25) * .76), .02, .006, "enduit", "7a7263", cote=(0, 1, 0))
    for x in (-.55, .55):
        for z in (-.55, .55):
            b.barre((x, 1.0, z), (x * .6, 1.55, z * .6), .05, .05, "planche", CHENE)
    b.rond((0, 1.35, 0), .18, .62, .62, "planche", CHENE, 4, haut=False)
    b.rond((0, 1.35, 0), .17, .60, .60, "planche", rgb(CHENE) * .7, 4, haut=False, dedans=True)
    b.rond((0, 1.82, 0), .42, .42, .02, "enduit", "d9bd7a", 4)
    b.rond((0, .9, 0), .05, .05, 1.0, "metal", FER, 8, .6)


def coffre_farine(b):
    b.bloc((0, .35, 0), (1.3, .70, .70), "planche", PIN, sans=(2, 3))
    for s in (-1, 1):
        b.bloc((0, .71, s * .33), (1.34, .05, .06), "planche", CHENE)
        b.bloc((s * .64, .71, 0), (.06, .05, .70), "planche", CHENE)
    b.rond((0, .52, 0), .44, .05, .22, "enduit", "efe8d8", 4, haut=False)
    b.poly([(-.6, .56, .3), (.6, .56, .3), (.6, .56, -.3), (-.6, .56, -.3)], "enduit", "efe8d8")
    b.barre((.2, .62, .05), (.55, .95, .1), .03, .03, "planche", PIN)


def rouet_bois(b):
    """Le grand rouet du moulin et sa lanterne : l'arbre vient du mur."""
    engrenage_(b, (0, 1.35, 0), 1.05, (0, 0, 1), .16, "8a6340", 30, 8)


def arbre_moulin(b):
    b.rond((0, 1.35, -.45), .16, .16, 1.3, "planche", NOYER, 10, axe=(0, 0, 1), bas=True)
    for s in (-1, 1):
        b.bloc((s * .26, .60, .62), (.14, 1.2, .18), "planche", CHENE, sans=(2,))
    b.bloc((0, 1.16, .62), (.66, .14, .20), "planche", CHENE)


def grand_engrenage(b):
    engrenage_(b, (0, 1.25, 0), .95, (0, 0, 1), .10, LAITON, 32, 6)


def petit_engrenage(b):
    engrenage_(b, (0, 1.95, 0), .42, (0, 0, 1), .10, "8f8a80", 16, 4)


def cage_horloge(b):
    """La cage de fer de l'horloge, ses poids et son balancier."""
    for x in (-1.1, 1.1):
        for z in (-.35, .35):
            b.bloc((x, 1.3, z), (.08, 2.6, .08), "metal", FER, g=.5, sans=(2,))
    for y in (.10, 1.25, 2.55):
        for z in (-.35, .35):
            b.bloc((0, y, z), (2.2, .07, .05), "metal", FER, g=.5)
        for x in (-1.1, 1.1):
            b.bloc((x, y, 0), (.05, .07, .7), "metal", FER, g=.5)
    b.rond((.75, 1.0, -.18), .12, .12, .36, "metal", "3a3b3f", 14, .5)
    b.rond((-.80, .6, -.18), .12, .12, .42, "metal", "3a3b3f", 14, .5)
    for x, y in ((.75, 1.36), (-.80, 1.02)):
        b.barre((x, y, -.18), (x, 2.5, -.18), .015, .015, "enduit", "b89a64")
    b.barre((.25, 2.5, .44), (.10, .62, .44), .03, .02, "metal", LAITON, g=.8)
    b.rond((.10, .55, .42), .16, .16, .04, "metal", LAITON, 20, .9, axe=(0, 0, 1))


def cloche(b):
    for s in (-1, 1):
        b.bloc((s * .95, 1.25, 0), (.16, 2.5, .20), "planche", CHENE, sans=(2,))
        b.barre((s * .95, .1, .7), (s * .95, 1.5, 0), .10, .10, "planche", CHENE)
    b.bloc((0, 2.45, 0), (2.1, .20, .24), "planche", CHENE)
    b.rond((0, 1.05, 0), .62, .18, 1.15, "metal", "8f6a34", 26, .8, galbe=[(0, .62), (.08, .58), (.3, .45), (.7, .34), (.92, .26), (1, .08)])
    b.rond((0, 1.05, 0), .58, .3, .6, "metal", "3a2a16", 26, .3, haut=False, dedans=True)
    b.boule((0, .98, 0), .10, "metal", FER, .6, n=10)
    b.barre((0, 2.2, 0), (0, 2.4, 0), .12, .06, "metal", FER)


def stalle(b, cheval=True):
    for s in (-1, 1):
        b.bloc((s * .95, .62, 0), (.06, 1.24, 2.6), "planche", CHENE, sans=(2,))
        b.bloc((s * .95, .70, 1.32), (.12, 1.40, .12), "planche", NOYER, sans=(2,))
        b.boule((s * .95, 1.44, 1.32), .08, "planche", NOYER, n=10)
    b.bloc((0, .012, 0), (1.84, .024, 2.5), "paille", "b0925c")
    b.bloc((0, .70, -1.10), (1.1, .34, .36), "planche", PIN)
    b.bloc((0, .86, -1.10), (1.0, .02, .28), "paille", "c9ad6a")
    for i in range(9):
        b.barre((-.55 + i * .14, 1.30, -1.28), (-.55 + i * .14, 1.85, -1.0), .025, .025, "planche", CHENE)
    b.verdure((0, 1.62, -1.20), (.58, .18, .10), ("8f7a3a", "b59a52", "d6bd7a"), 60, .18, 4)


def bottes_foin(b):
    for x, y, z, r in ((-.42, .22, 0, 0), (.42, .22, .03, 6), (0, .64, 0, -4)):
        b.bloc((x, y, z), (.80, .42, .50), "paille", "c4a662", (0, r, 0))
        for q in (-.22, .22):
            b.bloc((x + q, y, z), (.02, .43, .512), "enduit", "6b4a2c", (0, r, 0))


def selles(b):
    b.bloc((0, 1.0, 0), (1.5, .10, .14), "planche", CHENE)
    for x in (-.65, .65):
        b.barre((x, 0, .22), (x, 1.0, 0), .07, .07, "planche", CHENE)
        b.barre((x, 0, -.22), (x, 1.0, 0), .07, .07, "planche", CHENE)
    for x, c in ((-.35, "6b3a22"), (.35, "4a2c1c")):
        b.rond((x - .20, 1.05, 0), .17, .17, .42, "enduit", c, 14, .4, axe=(1, 0, 0), bas=True)
        b.bloc((x, .86, .17), (.34, .40, .03), "enduit", c, (6, 0, 0), .4)
        b.bloc((x - .16, 1.24, 0), (.08, .14, .22), "enduit", rgb(c) * 1.2, g=.4)
        b.barre((x, .70, .18), (x, .48, .20), .02, .02, "metal", ACIER, g=.9)


def etal(b, graine=1, c=ROUGE):
    """Un étal de la halle : tréteaux, auvent rayé, marchandises."""
    r = np.random.default_rng(graine)
    pieds(b, 1.9, .84, .78, .07, CHENE)
    plateau(b, 2.0, .94, .82, PIN)
    for x in (-.95, .95):
        b.bloc((x, 1.15, -.42), (.06, 2.3, .06), "planche", CHENE, sans=(2,))
        b.bloc((x, 1.00, .42), (.06, 2.0, .06), "planche", CHENE, sans=(2,))
    b.poly([(-1.08, 1.96, .60), (1.08, 1.96, .60), (1.08, 2.34, -.50), (-1.08, 2.34, -.50)], "toile", c, deux=True)
    b.poly([(-1.08, 1.78, .61), (1.08, 1.78, .61), (1.08, 1.96, .60), (-1.08, 1.96, .60)], "toile", c, deux=True)
    genres = [("b43a2c", "fruit"), ("c9a03a", "fruit"), ("5f8a38", "fruit"), ("d9a05a", "pain"), ("d8c08a", "fromage"), ("7a4a6a", "fruit")]
    for i in range(4):
        x = -.72 + i * .48
        q, g = genres[(graine + i) % 6]
        b.bloc((x, .88, .08), (.42, .12, .60), "clin", CHENE, sans=(3,))
        b.bloc((x, .92, .08), (.38, .02, .56), "enduit", rgb(q) * .5)
        if g == "fromage":
            for k in range(4):
                b.rond((x + .09 * (-1) ** k, .93, -.08 + .30 * (k // 2)), .085, .085, .08, "enduit", q, 12, .3)
        else:
            for k in range(14 if g == "fruit" else 6):
                b.boule((x - .13 + (k % 4) * .088, .96 + .05 * (k > 11), -.13 + (k // 4) * .13), .048 if g == "fruit" else .08, "enduit", rgb(q) * r.uniform(.8, 1.2), .4, n=8, aplati=.9 if g == "fruit" else .6)


def puits_cloitre(b):
    vasque(b)


def alambic(b):
    b.bloc((0, .30, 0), (.90, .60, .70), "brique", "8a4a34", sans=(2,))
    b.bloc((0, .28, .355), (.30, .24, .01), "lumiere", "ff8a3a")
    b.rond((0, .60, 0), .30, .12, .62, "metal", CUIVRE, 18, .85, galbe=[(0, .26), (.35, .34), (.7, .20), (1, .08)])
    q = [(0, 1.2, 0), (.12, 1.36, 0), (.40, 1.34, 0), (.72, 1.0, 0), (.82, .72, 0)]
    for u, v in zip(q[:-1], q[1:]):
        b.barre(u, v, .06, .06, "metal", CUIVRE, g=.85)
    b.tonneau((.86, 0, 0), .22, .66)


# ---------------------------------------------------------------- machines
def tour_metal(b):
    """Le tour à métaux : banc de fonte, poupée, mandrin, chariot et sa courroie."""
    for x in (-.85, .85):
        b.bloc((x, .36, 0), (.34, .72, .52), "metal", "3f5a52", g=.4, sans=(2,))
    b.bloc((0, .78, 0), (2.2, .14, .40), "metal", "4f6a62", g=.5)
    b.bloc((0, .86, 0), (2.1, .03, .30), "metal", ACIER, g=.9)
    b.bloc((-.80, 1.06, 0), (.46, .40, .40), "metal", "4f6a62", g=.5)
    b.rond((-.57, 1.10, 0), .16, .16, .10, "metal", ACIER, 18, .9, axe=(1, 0, 0))
    b.rond((-.47, 1.10, 0), .05, .05, .95, "metal", "c9cdd0", 14, .95, axe=(1, 0, 0))
    b.bloc((.62, 1.02, 0), (.24, .30, .24), "metal", "4f6a62", g=.5)
    b.rond((.50, 1.10, 0), .02, .05, .14, "metal", ACIER, 10, .9, axe=(1, 0, 0))
    b.bloc((.05, .94, .05), (.34, .12, .46), "metal", FER, g=.6)
    b.roue((.05, .86, .32), .12, (0, 0, 1), .03, ACIER, 5)
    b.rond((-1.02, 1.10, 0), .20, .20, .10, "metal", FER, 18, .6, axe=(1, 0, 0), bas=True)


def perceuse(b):
    b.bloc((0, .05, 0), (.60, .10, .70), "metal", FONTE, g=.5, sans=(2,))
    b.rond((0, .1, -.18), .08, .08, 1.9, "metal", "4f6a62", 12, .6)
    b.bloc((0, .88, .08), (.48, .06, .46), "metal", ACIER, g=.8)
    b.bloc((0, 1.82, .05), (.26, .30, .60), "metal", "4f6a62", g=.5)
    b.rond((0, 1.20, .22), .035, .05, .48, "metal", ACIER, 12, .9)
    b.rond((0, .96, .22), .008, .018, .26, "metal", "d6dadc", 8, .95)
    b.roue((.18, 1.70, .18), .16, (1, 0, 0), .025, ACIER, 4)


def etabli(b, l=2.0):
    pieds(b, l, .70, .82, .09, CHENE)
    plateau(b, l + .06, .76, .88, CHENE, .07)
    b.bloc((0, .25, 0), (l - .2, .04, .60), "planche", CHENE)
    b.bloc((-l / 2 + .35, .98, .22), (.22, .20, .22), "metal", BLEU, g=.6)
    b.bloc((-l / 2 + .35, 1.06, .36), (.24, .10, .05), "metal", ACIER, g=.9)
    b.barre((-l / 2 + .25, .95, .45), (-l / 2 + .45, .95, .45), .02, .02, "metal", ACIER, g=.9)
    for i in range(4):
        b.bloc((-.1 + i * .14, .895, .08 * (-1) ** i), (.05, .03, .26), "metal", (ACIER, FER)[i % 2], (0, 12 * i, 0), .8)
    engrenage_(b, (.62, .93, .0), .12, (0, 1, 0), .05, LAITON, 12, 4)
    b.caisse((-.5, .27, 0), .36)
    b.caisse((.4, .27, 0), .32, "8f6a40")


def metier_mecanique(b, c="d8c8a4"):
    for x in (-1.0, 1.0):
        b.bloc((x, .62, 0), (.10, 1.24, 1.10), "metal", "2f4a3c", g=.5, sans=(2,))
        b.roue((x * 1.10, .62, .1), .36, (1, 0, 0), .07, FONTE, 6)
    for y, z in ((1.20, -.40), (1.50, .0), (.34, .40)):
        b.bloc((0, y, z), (2.0, .09, .09), "metal", "2f4a3c", g=.5)
    for x in (-.96, .96):
        b.bloc((x, 1.38, 0), (.08, .32, .08), "metal", "2f4a3c", g=.5)
    b.rond((-.94, .80, .46), .14, .14, 1.88, "enduit", c, 16, .1, axe=(1, 0, 0), bas=True)
    b.rond((-.94, .66, -.48), .20, .20, 1.88, "enduit", "efe6cf", 16, .1, axe=(1, 0, 0), bas=True)
    b.poly([(-.88, .94, .46), (.88, .94, .46), (.88, .98, .05), (-.88, .98, .05)], "enduit", c)
    for i in range(44):
        x = -.88 + i * .041
        b.barre((x, .98, .05), (x, .86, -.48), .006, .006, "enduit", "efe6cf")
    for z in (-.08, -.18):
        b.bloc((0, 1.30, z), (1.80, .035, .02), "metal", ACIER, g=.8)
        b.bloc((0, .72, z), (1.80, .035, .02), "metal", ACIER, g=.8)
        for i in range(30):
            b.bloc((-.86 + i * .0593, 1.01, z), (.005, .56, .005), "metal", ACIER, g=.8)
    b.bloc((0, 1.02, .12), (1.90, .12, .05), "planche", CHENE)


def arbre_transmission(b):
    """L'arbre sous le plafond, ses poulies et une courroie qui descend."""
    b.rond((-1.5, 2.85, 0), .045, .045, 3.0, "metal", ACIER, 10, .9, axe=(1, 0, 0), bas=True)
    for x in (-1.2, 1.2):
        b.bloc((x, 3.05, 0), (.10, .46, .16), "metal", FONTE, g=.5)
    for x, r in ((-.6, .30), (.3, .22), (.9, .30)):
        b.rond((x - .07, 2.85, 0), r, r, .14, "metal", FONTE, 18, .6, axe=(1, 0, 0), bas=True)
    for s in (-1, 1):
        b.barre((-.6, 2.85, s * .29), (-.6, 1.15, s * .16), .10, .012, "enduit", "5a3a24", cote=(0, 0, 1))


def dynamo(b):
    b.bloc((0, .14, 0), (1.9, .28, 1.3), "taille", "8f877a", sans=(2,))
    b.bloc((0, .36, 0), (1.5, .16, .90), "metal", FONTE, g=.5)
    for s in (-1, 1):
        b.bloc((s * .42, 1.12, 0), (.20, 1.40, .30), "metal", "6b2f26", g=.5)
        for i in range(9):
            b.rond((s * .42, .58 + i * .115, 0), .20, .20, .07, "metal", CUIVRE, 16, .8)
    b.bloc((0, 1.88, 0), (1.20, .22, .36), "metal", "6b2f26", g=.5)
    b.rond((0, .70, -.48), .28, .28, .96, "metal", "4a4d50", 20, .6, axe=(0, 0, 1), bas=True)
    b.rond((0, .70, .48), .15, .15, .18, "metal", CUIVRE, 18, .85, axe=(0, 0, 1))
    for s in (-1, 1):
        b.bloc((s * .19, .70, .57), (.12, .06, .10), "metal", LAITON, g=.8)


def volant(b):
    """La roue qui tourne au bout d'une machine."""
    b.roue((0, 1.15, 0), 1.0, (1, 0, 0), .16, "6b2f26", 6, "metal", .16)


def machine_vapeur(b):
    b.bloc((0, .15, 0), (1.2, .30, 2.6), "taille", "8f877a", sans=(2,))
    b.rond((0, .95, -1.1), .32, .32, 1.0, "metal", "2f4a3c", 20, .6, axe=(0, 0, 1), bas=True)
    for z in (-1.1, -.2):
        b.rond((0, .95, z), .37, .37, .08, "metal", LAITON, 20, .85, axe=(0, 0, 1), bas=True)
    b.bloc((0, .50, -.6), (.50, .44, .80), "metal", FONTE, g=.5)
    b.rond((0, .95, -.1), .05, .05, .80, "metal", "d0d4d6", 12, .95, axe=(0, 0, 1))
    b.bloc((0, .95, .72), (.20, .20, .14), "metal", LAITON, g=.8)
    b.bloc((0, .60, .95), (.56, .60, .24), "metal", FONTE, g=.5)
    b.rond((.0, 1.30, -.65), .07, .07, .9, "metal", CUIVRE, 12, .8)
    cadran(b, (.0, 1.38, -.15), .09)


def turbine(b):
    b.bloc((0, .16, 0), (2.0, .32, 4.2), "beton", "9c9a92", sans=(2,))
    b.rond((0, 1.02, -1.9), .55, .88, 1.9, "metal", "7f9a9c", 26, .6, axe=(0, 0, 1), bas=True, galbe=[(0, .52), (.3, .62), (.7, .86), (1, .88)])
    b.rond((0, 1.02, .1), .62, .62, 1.6, "metal", "c98f3a", 26, .6, axe=(0, 0, 1), bas=True)
    for z in (-1.9, -1.1, 0, .15, 1.0, 1.7):
        b.rond((0, 1.02, z), .70 if z > .1 else (.93 if z > -.3 else .68), .70 if z > .1 else (.93 if z > -.3 else .68), .08, "metal", ACIER, 26, .8, axe=(0, 0, 1), bas=True)
    b.bloc((0, .55, .9), (1.3, .50, 1.5), "metal", "b07f34", g=.5)
    for s in (-1, 1):
        b.rond((s * .95, .3, -.5), .14, .14, 1.1, "metal", ACIER, 14, .8)
        b.barre((s * .95, 1.4, -.5), (s * .5, 1.6, -.5), .22, .22, "metal", ACIER, g=.8)
        b.bloc((s * 1.02, 1.95, .1), (.04, .05, 4.0), "metal", LAITON, g=.7) if False else None


def pupitre(b, c="6f8078"):
    """Un pupitre de commande : cadrans, voyants, manettes."""
    b.bloc((0, .40, -.08), (1.8, .80, .50), "metal", c, g=.4, sans=(2,))
    b.bloc((0, .90, .03), (1.86, .05, .66), "metal", rgb(c) * 1.2, (16, 0, 0), .5)
    b.bloc((0, 1.26, -.26), (1.86, .66, .12), "metal", rgb(c) * 1.1, (-8, 0, 0), .5)
    for i in range(6):
        cadran(b, (-.75 + i * .30, 1.36, -.185), .085, vers=(0, .14, 1))
    for i in range(12):
        b.rond((-.77 + i * .14, 1.15, -.175), .022, .022, .016, "lumiere", ("5fd07a", "e0a040", "d04a3a", "5fd07a")[i % 4], 8, axe=(0, .14, 1))
    for i in range(5):
        b.barre((-.6 + i * .30, .94, .10), (-.6 + i * .30, 1.06, .14), .02, .02, "metal", ACIER, g=.9)
        b.boule((-.6 + i * .30, 1.08, .145), .028, "enduit", (ROUGE, NOIR, NOIR, OCRE, NOIR)[i], .7, n=8)


def armoire_electrique(b):
    b.bloc((0, 1.0, 0), (1.3, 2.0, .45), "metal", "8f9a96", g=.4, sans=(2,))
    for x in (-.32, .32):
        b.bloc((x, 1.0, .235), (.60, 1.90, .02), "metal", "a3aea9", g=.5)
        b.bloc((x + .22, 1.0, .255), (.03, .18, .03), "metal", ACIER, g=.9)
        cadran(b, (x - .12, 1.60, .245), .07)
        cadran(b, (x + .10, 1.60, .245), .07)
        for i in range(3):
            b.rond((x - .16 + i * .14, 1.38, .245), .02, .02, .015, "lumiere", ("5fd07a", "e0a040", "d04a3a")[i], 8, axe=(0, 0, 1))
        for i in range(5):
            b.bloc((x, .30 + i * .05, .247), (.40, .015, .008), "enduit", "2a2e2c")
    b.poly([(-.10, .62, .25), (.10, .62, .25), (0, .80, .25)], "enduit", "e0b030", .3)


def accumulateurs(b, l=2.4):
    """Deux étagères de bois huilé, leurs bacs de verre à plaques de plomb, le pont de plomb d'un bac à l'autre."""
    for x in (-l / 2 + .05, 0, l / 2 - .05):
        for z in (-.20, .20):
            b.bloc((x, .62, z), (.07, 1.24, .07), "planche", "6b4a30", sans=(2,))
    for y in (.30, .92):
        b.bloc((0, y, 0), (l, .05, .50), "planche", CHENE)
        b.bloc((0, y + .035, .22), (l, .02, .03), "enduit", CREME)
        for i in range(8):
            x = -l / 2 + .15 + i * .30
            for z in (-.19, .19):                                                # le verre : l'arête du bas et du haut, et l'eau acidulée
                for v in (.04, .385):
                    b.bloc((x, y + v, z), (.25, .02, .014), "enduit", "d3ebec", g=.95)
            for s in (-1, 1):
                b.bloc((x + s * .122, y + .21, 0), (.012, .36, .37), "enduit", "d3ebec", g=.95)
            b.bloc((x, y + .17, 0), (.23, .27, .35), "enduit", "a6cfd4", g=.9)
            for k in range(5):
                b.bloc((x - .09 + k * .045, y + .24, .006), (.016, .28, .356), "metal", ("4a4f54", "6e5245")[k % 2], g=.3)
            b.bloc((x, y + .41, (-1) ** i * .11), (.24, .025, .04), "metal", "8d9397", g=.5)
            if i < 7:
                b.bloc((x + .15, y + .43, (-1) ** i * .11), (.20, .03, .05), "metal", "8d9397", g=.5)
        for s in (-1, 1):
            b.rond((s * (l / 2 - .13), y + .42, -.11 * s), .022, .022, .09, "metal", LAITON, 8, .8)
    b.barre((l / 2 - .13, 1.42, -.11), (l / 2 - .13, 1.42, -.26), .025, .025, "metal", CUIVRE, g=.8)


def cuve(b, c="b9bfc0"):
    b.rond((0, .25, 0), .75, .75, 2.1, "metal", c, 26, .8)
    b.boule((0, 2.35, 0), .75, "metal", c, .8, demi=True, aplati=.35, n=26)
    for y in (.45, 1.25, 2.1):
        b.rond((0, y, 0), .78, .78, .07, "metal", rgb(c) * .7, 26, .6, haut=True, bas=True)
    for i in range(4):
        a = i * np.pi / 2 + .78
        b.bloc((np.cos(a) * .6, .14, np.sin(a) * .6), (.12, .28, .12), "metal", FER, g=.5)
    cadran(b, (0, 1.6, .75), .12)
    b.roue((.45, .75, .66), .15, (.5, 0, .8), .03, ROUGE, 5)
    b.barre((-.55, .25, .58), (-.55, 2.35, .58), .03, .03, "metal", FER)
    b.barre((-.25, .25, .76), (-.25, 2.35, .76), .03, .03, "metal", FER)
    for i in range(8):
        b.barre((-.55, .45 + i * .25, .58), (-.25, .45 + i * .25, .76), .025, .025, "metal", FER)


def convertisseur(b):
    """Le convertisseur Bessemer basculant, sa gueule rougeoyante."""
    for s in (-1, 1):
        b.bloc((s * 1.15, .85, 0), (.34, 1.70, .80), "metal", FONTE, g=.4, sans=(2,))
        b.rond((s * 1.30, 1.45, 0), .16, .16, .30, "metal", ACIER, 14, .8, axe=(-s, 0, 0), bas=True)
    d = _u(np.array([0, 1., .34]))
    p = np.array([0, .55, -.20])
    b.rond(p, .55, .5, 2.1, "metal", "4a4442", 24, .4, axe=d, bas=True, haut=False, galbe=[(0, .50), (.12, .82), (.60, .88), (.82, .62), (1, .44)])
    b.rond(p + d * 1.95, .44, .44, .12, "metal", "2c2624", 24, .4, axe=d, haut=False)
    b.rond(p + d * 1.96, .40, .40, .02, "lumiere", "ff9a3c", 22, axe=d)
    b.rond(p + d * .95, .91, .91, .18, "metal", FER, 24, .6, axe=d, haut=True, bas=True)
    engrenage_(b, (1.55, 1.45, 0), .42, (1, 0, 0), .10, FER, 18, 5)


def poche_coulee(b):
    b.bloc((0, .12, 0), (1.6, .24, .7), "metal", FER, g=.4, sans=(2,))
    b.rond((0, .25, 0), .36, .48, .72, "metal", "3a3532", 20, .4, haut=False)
    b.rond((0, .90, 0), .43, .43, .02, "lumiere", "ffae4a", 20)
    for s in (-1, 1):
        b.barre((s * .5, .7, 0), (s * .5, 1.3, 0), .05, .05, "metal", FER)
    b.barre((-.5, 1.3, 0), (.5, 1.3, 0), .06, .06, "metal", FER)


def lingots(b, c=ACIER):
    for j in range(3):
        for i in range(4 - j):
            b.bloc((-.45 + i * .30 + j * .15, .09 + j * .16, 0), (.26, .15, .80), "metal", rgb(c) * (.9 + .05 * ((i + j) % 3)), g=.85)
    b.bloc((0, .0, 0), (1.3, .03, .9), "planche", CHENE)


def four_electrolyse(b):
    b.bloc((0, .40, 0), (2.2, .80, 1.2), "metal", "6a6f72", g=.4, sans=(2,))
    b.bloc((0, .82, 0), (2.0, .05, 1.0), "lumiere", "ff9a48")
    b.bloc((0, 1.45, 0), (2.3, .10, .16), "metal", CUIVRE, g=.8)
    for i in range(5):
        for z in (-.25, .25):
            b.bloc((-.8 + i * .4, .95, z), (.24, .34, .32), "enduit", "26262a")
            b.barre((-.8 + i * .4, 1.1, z), (-.8 + i * .4, 1.45, z * .3), .04, .04, "metal", CUIVRE, g=.8)
    for x in (-1.1, 1.1):
        b.bloc((x, .75, 0), (.10, 1.5, .14), "metal", FER, g=.4, sans=(2,))


def tuyauterie_haute(b):
    """La colonne de synthèse : haute, cerclée, couverte de boulons."""
    b.bloc((0, .15, 0), (1.3, .30, 1.3), "beton", "9c9a92", sans=(2,))
    b.rond((0, .3, 0), .40, .40, 2.9, "metal", "7a8a8c", 20, .7)
    for y in (.45, 1.3, 2.15, 3.0):
        b.rond((0, y, 0), .50, .50, .14, "metal", FER, 20, .6, haut=True, bas=True)
        for i in range(10):
            a = i * .628
            b.rond((np.cos(a) * .46, y + .13, np.sin(a) * .46), .03, .03, .05, "metal", ACIER, 6, .8)
    for s in (-1, 1):
        b.rond((s * .58, .3, .1), .07, .07, 2.3, "metal", OCRE, 12, .6)
        b.barre((s * .58, 2.58, .1), (s * .35, 2.7, 0), .12, .12, "metal", OCRE, g=.6)
    cadran(b, (0, 1.0, .41), .12)
    cadran(b, (0, 1.7, .41), .10)


def paillasse(b, graine=1):
    """La paillasse du laboratoire : microscope, ballons, bec, évier."""
    b.bloc((0, .44, 0), (2.4, .86, .64), "enduit", "c9d0cc", g=.4, sans=(2,))
    for i in range(4):
        b.bloc((-.9 + i * .6, .46, .325), (.54, .70, .015), "enduit", "dfe4e0", g=.5)
        b.bloc((-.9 + i * .6, .74, .34), (.16, .02, .02), "metal", ACIER, g=.9)
    b.bloc((0, .90, 0), (2.46, .06, .72), "enduit", "2c3234", g=.7)
    x = -.80                                                                             # le microscope
    b.bloc((x, .95, .05), (.18, .04, .24), "metal", NOIR, g=.7)
    b.barre((x, .96, -.04), (x, 1.22, -.07), .05, .05, "metal", NOIR, g=.7)
    b.bloc((x, 1.06, .05), (.15, .02, .15), "metal", NOIR, g=.7)
    b.rond((x, 1.12, .05), .025, .03, .26, "metal", LAITON, 12, .9, axe=(0, .92, -.25))
    for i, (x, r, c) in enumerate(((-.28, .07, "5fae8a"), (-.08, .055, "d0a040"), (.10, .08, "6a8fd0"))):
        b.boule((x, .93 + r, .02 * i), r, "metal", c, .95, n=14)
        b.rond((x, .93 + r * 1.8, .02 * i), .022, .026, .11, "metal", "cfe0e4", 10, .95)
    for i in range(5):
        b.rond((.34 + i * .05, .95, -.18), .014, .014, .16, "metal", ("c04a4a", "4a8ac0", "d0b040", "5fae6a", "9a5ab0")[i], 8, .9)
    b.bloc((.44, .97, -.18), (.30, .04, .07), "planche", PIN)
    b.bloc((.90, .934, .04), (.44, .006, .40), "metal", ACIER, g=.9)
    b.barre((.90, .93, -.22), (.90, 1.24, -.22), .022, .022, "metal", ACIER, g=.9)
    b.barre((.90, 1.23, -.23), (.90, 1.20, -.04), .018, .018, "metal", ACIER, g=.9)


def hotte(b):
    b.bloc((0, .44, 0), (1.6, .88, .74), "enduit", "c9d0cc", g=.4, sans=(2,))
    b.bloc((0, .91, 0), (1.64, .06, .78), "enduit", "2c3234", g=.7)
    b.bloc((0, 1.45, -.34), (1.6, 1.05, .04), "enduit", "dfe4e0", g=.4)
    for s in (-1, 1):
        b.bloc((s * .78, 1.45, 0), (.04, 1.05, .70), "enduit", "dfe4e0", g=.4)
    b.bloc((0, 2.06, 0), (1.64, .24, .76), "enduit", "c9d0cc", g=.4)
    b.bloc((0, 1.88, .05), (1.4, .02, .4), "lumiere", "e8f6ff")
    b.bloc((0, 1.74, .36), (1.52, .36, .012), "metal", "a8c8d0", g=.95)
    b.boule((-.3, 1.06, 0), .11, "metal", "5fae8a", .95, n=14)
    b.boule((.3, 1.04, -.05), .09, "metal", "d08a3a", .95, n=14)
    b.rond((-.3, 1.14, 0), .025, .03, .2, "metal", "cfe0e4", 10, .95)


def pile_volta(b):
    """La table du physicien : pile de Volta, bouteille de Leyde, boussole."""
    pieds(b, 1.7, .74, .76, .07, NOYER)
    plateau(b, 1.8, .84, .80, NOYER)
    b.rond((-.50, .80, 0), .13, .13, .04, "planche", CHENE, 16)
    for i in range(16):
        b.rond((-.50, .84 + i * .028, 0), .075, .075, .026, "metal", (CUIVRE, ACIER, "c9b48c")[i % 3], 16, .8)
    for i in range(3):
        a = i * 2.09
        b.barre((-.50 + np.cos(a) * .10, .84, np.sin(a) * .10), (-.50 + np.cos(a) * .10, 1.34, np.sin(a) * .10), .014, .014, "metal", "cfe0e4", g=.95)
    b.rond((-.50, 1.33, 0), .12, .12, .03, "planche", CHENE, 16)
    b.rond((.05, .80, -.12), .09, .09, .26, "metal", "9ab8c0", 16, .95)
    b.rond((.05, .80, -.12), .094, .094, .15, "metal", ACIER, 16, .9, haut=False)
    b.rond((.05, 1.05, -.12), .010, .010, .16, "metal", LAITON, 8, .9)
    b.boule((.05, 1.23, -.12), .03, "metal", LAITON, .95, n=10)
    b.rond((.52, .80, .02), .15, .15, .05, "metal", LAITON, 22, .85)
    b.rond((.52, .851, .02), .13, .13, .003, "enduit", "efe6cf", 22)
    b.barre((.43, .86, -.04), (.61, .86, .08), .022, .006, "metal", "a8281f", cote=(0, 1, 0))


def machine_electrostatique(b):
    b.bloc((0, .40, 0), (1.5, .80, .70), "planche", NOYER, sans=(2,))
    b.bloc((0, .82, 0), (1.58, .05, .78), "planche", CHENE)
    for s in (-1, 1):
        b.bloc((s * .40, 1.30, 0), (.06, .92, .10), "planche", NOYER)
        b.rond((s * .66, .84, 0), .03, .03, .58, "metal", "a8c4cc", 10, .95)
        b.boule((s * .66, 1.48, 0), .09, "metal", LAITON, .95, n=14)
    b.roue((-.52, 1.36, 0), .10, (1, 0, 0), .03, CHENE, 4, "planche")


def disque_verre(b):
    b.rond((0, 1.36, -.015), .44, .44, .03, "metal", "9fc4cc", 30, .95, axe=(0, 0, 1), bas=True)
    for i in range(12):
        a = i * .5236
        b.bloc((np.cos(a) * .33, 1.36 + np.sin(a) * .33, 0), (.05, .12, .04), "metal", ACIER, (0, 0, np.degrees(a) - 90), .9)
    b.rond((0, 1.36, -.04), .06, .06, .08, "planche", NOYER, 12, axe=(0, 0, 1), bas=True)


def baie_serveurs(b):
    b.bloc((0, 1.05, 0), (.70, 2.10, .90), "metal", "1d2024", g=.6, sans=(2,))
    for i in range(14):
        y = .18 + i * .138
        b.bloc((0, y, .455), (.60, .115, .012), "metal", "2e3338", g=.6)
        for k in range(4):
            b.bloc((-.24 + k * .05, y + .02, .464), (.02, .02, .006), "lumiere", ("4fd0e0", "5fe07a", "4fd0e0", "e0a040")[(i * 3 + k) % 4])
        b.bloc((.12, y, .464), (.26, .05, .006), "enduit", "121416")


def console_ecrans(b):
    b.bloc((0, .37, 0), (1.9, .72, .62), "enduit", "b9bec2", g=.4, sans=(2,))
    b.bloc((0, .75, .06), (2.0, .05, .80), "enduit", "dfe3e5", g=.5)
    for i, c in enumerate(("1f5a6a", "2a6a4a", "6a4a1f")):
        ecran_(b, (-.62 + i * .62, 1.08, -.18), .56, .40, c, (-6, (1 - i) * 14, 0))
    for i in range(3):
        b.bloc((-.62 + i * .62, .785, .20), (.44, .02, .16), "metal", "33383c", g=.4)


def poste_ecrans(b):
    s = Bat(b.L)
    console_ecrans(s)
    coller(b, s, (0, 0, .32), 180)
    for x in (-.45, .45):
        b.rond((x, 0, -.48), .22, .05, .05, "metal", "33383c", 5, .6)
        b.rond((x, 0, -.48), .03, .03, .44, "metal", ACIER, 8, .9)
        coussin(b, (x, .48, -.48), (.44, .08, .44), "33455a")
        coussin(b, (x, .80, -.70), (.42, .48, .07), "33455a", rot=(-8, 0, 0))


def reacteur(b):
    """La piscine du réacteur : margelle claire, eau qui luit de bleu, râteliers de combustible."""
    b.rond((0, 0, 0), 2.1, 2.1, .75, "beton", "c4c6c2", 32, .2, haut=False)
    b.rond((0, .75, 0), 2.1, 2.1, .01, "enduit", "d9dbd6", 32, .3) if False else None
    k = 32
    for i in range(k):
        a0, a1 = i / k * 2 * np.pi, (i + 1) / k * 2 * np.pi
        q = [(np.sin(a0) * 2.16, .76, np.cos(a0) * 2.16), (np.sin(a1) * 2.16, .76, np.cos(a1) * 2.16), (np.sin(a1) * 1.72, .76, np.cos(a1) * 1.72), (np.sin(a0) * 1.72, .76, np.cos(a0) * 1.72)]
        b.poly(q, "enduit", "e0b030" if i % 4 < 2 else "2a2a2a", .3)
        b.poly([(np.sin(a1) * 1.72, .76, np.cos(a1) * 1.72), (np.sin(a1) * 1.72, .5, np.cos(a1) * 1.72), (np.sin(a0) * 1.72, .5, np.cos(a0) * 1.72), (np.sin(a0) * 1.72, .76, np.cos(a0) * 1.72)], "carreau", "9ac4d6")
    b.rond((0, .58, 0), 1.73, 1.73, .01, "lumiere", "2a7ab8", 32, .9)
    for i in range(5):
        for j in range(5):
            if abs(i - 2) + abs(j - 2) < 4:
                b.bloc((-.64 + i * .32, .60, -.64 + j * .32), (.20, .03, .20), "lumiere", "9fe0ff")
    b.bloc((0, 1.05, -1.95), (.9, 1.1, .3), "metal", "c98f3a", g=.5)
    b.barre((0, 1.6, -1.95), (0, 2.5, -1.2), .14, .14, "metal", "c98f3a", g=.5)
    b.barre((0, 2.5, -1.2), (0, 2.5, .2), .14, .14, "metal", "c98f3a", g=.5)
    b.rond((0, 1.0, 0), .05, .05, 1.5, "metal", ACIER, 10, .9)


def tokamak(b):
    """Le tokamak : l'anneau où tourne le plasma, ses bobines et son coeur."""
    b.rond((0, 0, 0), 2.5, 2.4, .30, "beton", "a9adb0", 32)
    k = 40
    def anneau(r0, r1, y, c, mat, trou=None, g=.7, n2=12):
        for i in range(k):
            a0, a1 = i / k * 2 * np.pi, (i + 1) / k * 2 * np.pi
            if trou and trou[0] < (a0 + a1) / 2 < trou[1]:
                continue
            for j in range(n2):
                t0, t1 = j / n2 * 2 * np.pi, (j + 1) / n2 * 2 * np.pi
                P = lambda a, t: (np.sin(a) * (r0 + np.cos(t) * r1), y + np.sin(t) * r1 * 1.25, np.cos(a) * (r0 + np.cos(t) * r1))
                N = lambda a, t: (np.sin(a) * np.cos(t), np.sin(t), np.cos(a) * np.cos(t))
                b.brut([P(a0, t0), P(a1, t0), P(a1, t1), P(a0, t1)], [N(a0, t0), N(a1, t0), N(a1, t1), N(a0, t1)], [(0, 1, 2), (0, 2, 3)], mat, c, np.zeros((4, 2)) + .1, g)
    anneau(1.55, .55, 1.25, "b4bcc2", "metal", (5.75, 6.3))
    anneau(1.55, .55, 1.25, "b4bcc2", "metal", (0.5, 5.8)) if False else None
    anneau(1.55, .22, 1.25, "ff7ac0", "lumiere", None, .5, 8)
    for i in range(14):
        a = i / 14 * 2 * np.pi + .05
        if 5.6 < a % (2 * np.pi) < 6.3:
            continue
        c, s = np.cos(a), np.sin(a)
        q = [(s * .80, .40, c * .80), (s * 2.28, .40, c * 2.28), (s * 2.28, 2.12, c * 2.28), (s * .80, 2.12, c * .80)]
        for u, v in zip(q, q[1:] + q[:1]):
            b.barre(u, v, .16, .20, "metal", CUIVRE, cote=(c, 0, -s), g=.7)
    b.rond((0, .3, 0), .42, .42, 2.5, "metal", CUIVRE, 20, .8)
    b.rond((0, 2.8, 0), .52, .52, .14, "metal", FER, 20, .7)


def bacs_culture(b, graine=1):
    """Une tour de culture : quatre étages de salades sous leurs lampes."""
    l = 2.4
    for x in (-l / 2, l / 2):
        for z in (-.30, .30):
            b.bloc((x, 1.15, z), (.05, 2.3, .05), "metal", "d0d4d2", g=.6, sans=(2,))
    for j in range(4):
        y = .25 + j * .55
        b.bloc((0, y, 0), (l, .10, .66), "enduit", "e8ece8", g=.5)
        b.bloc((0, y + .055, 0), (l - .08, .012, .58), "eau", "6fa89a", g=.8)
        for i in range(8):
            for z in (-.15, .15):
                b.verdure((-l / 2 + .16 + i * .30, y + .13, z), (.12, .09, .12), (("2c5a22", "5fa03a", "b0d86a"), ("5a2a3a", "8a4a52", "a8c05a"))[(i + j + graine) % 3 == 0], 16, .14, i + j * 9 + graine * 50)
        b.bloc((0, y + .48, 0), (l - .1, .025, .10), "lumiere", "ffc0e8")


def bac_hydro(b):
    bacs_culture(b, 2)


def table_studio(b):
    """La table du studio : micros, casque, pupitre de mélange."""
    b.rond((0, 0, 0), .5, .4, .72, "planche", NOYER, 20)
    b.rond((0, .72, 0), 1.0, 1.0, .05, "enduit", "2f5a4a", 30, .4)
    for i in range(3):
        a = i * 2.09 + .5
        p = np.array([np.cos(a) * .55, .77, np.sin(a) * .55])
        b.rond(p, .08, .07, .025, "metal", NOIR, 14, .7)
        b.barre(p, p + (0, .26, 0), .016, .016, "metal", ACIER, g=.9)
        b.rond(p + (0, .25, 0), .055, .055, .15, "metal", ACIER, 14, .85)
        for y in (.28, .32, .36):
            b.rond(p + (0, y, 0), .058, .058, .012, "metal", NOIR, 14, .6)
        t = Bat(b.L)
        chaise_(t, 0, 0, 0, NOYER, ROUGE)
        coller(b, t, (np.cos(a) * 1.35, 0, np.sin(a) * 1.35), 270 - np.degrees(a))
    b.bloc((0, .79, 0), (.20, .02, .28), "enduit", "efe6cf")


def console_son(b):
    b.bloc((0, .40, 0), (1.9, .78, .60), "planche", NOYER, sans=(2,))
    b.bloc((0, .84, .02), (1.96, .06, .70), "metal", "3a3f42", (14, 0, 0), .5)
    for i in range(12):
        x = -.82 + i * .15
        b.bloc((x, .855, .14), (.012, .012, .26), "enduit", "101214", (14, 0, 0))
        b.bloc((x, .87 - .0, .08 + .05 * (i % 4)), (.06, .03, .035), "enduit", (BLANC, ROUGE)[i % 5 == 0], (14, 0, 0))
        b.rond((x, .92, -.20), .022, .02, .03, "metal", ACIER, 8, .9)
    for x in (-.5, .5):
        b.rond((x, 1.32, -.24), .24, .24, .05, "metal", ACIER, 24, .8, axe=(0, 0, 1))
        b.rond((x, 1.32, -.19), .07, .07, .02, "metal", NOIR, 14, .7, axe=(0, 0, 1))
    b.bloc((0, 1.30, -.28), (1.7, .66, .08), "metal", "5a6264", g=.5)


def piano(b):
    b.bloc((0, .62, -.12), (1.5, 1.24, .40), "planche", "2a1a14", g=.7, sans=(2,))
    b.bloc((0, .70, .18), (1.44, .12, .30), "planche", "2a1a14", g=.7)
    b.bloc((0, .765, .20), (1.30, .02, .20), "enduit", BLANC, g=.6)
    for i in range(25):
        if i % 7 not in (2, 6):
            b.bloc((-.61 + i * .0515, .78, .16), (.022, .02, .12), "enduit", NOIR, g=.7)
    b.bloc((0, 1.02, .09), (.60, .26, .02), "enduit", "efe6cf", (-12, 0, 0))
    for x in (-.66, .66):
        b.bloc((x, .32, .26), (.08, .64, .08), "planche", "2a1a14", g=.7, sans=(2,))
    b.rond((0, 0, .62), .04, .04, .46, "planche", "2a1a14", 8)
    b.rond((0, .46, .62), .19, .19, .06, "enduit", ROUGE, 16)


def voiture_garage(b, c="7a2f2a"):
    from cites import voiture
    s = Bat(b.L)
    voiture(s, (0, 0, 0), c)
    coller(b, s, (0, 0, 0), 0, 1.45)


def voiture_bleue(b):
    voiture_garage(b, "35567a")


def tracteur_hangar(b):
    from cites import tracteur
    s = Bat(b.L)
    tracteur(s, (0, 0, 0))
    coller(b, s, (0, 0, 0), 0, 1.5)


def pont_levage(b):
    for x in (-1.25, 1.25):
        b.bloc((x, 1.15, 0), (.24, 2.3, .30), "metal", "c98f3a", g=.5, sans=(2,))
        b.bloc((x, .03, 0), (.60, .06, 1.1), "metal", FER, g=.5)
    b.bloc((0, 2.30, 0), (2.7, .14, .24), "metal", "c98f3a", g=.5)
    for x in (-.60, .60):
        b.bloc((x, .10, 0), (.34, .10, 3.2), "metal", FER, g=.6)


def pneus(b):
    for x, n in ((-.36, 4), (.36, 3)):
        for i in range(n):
            b.rond((x, i * .19, 0), .32, .32, .17, "enduit", "1e1e20", 20, .3, galbe=[(0, .28), (.3, .33), (.7, .33), (1, .28)], c_haut="101012")


def bidons(b):
    for x, z, c in ((-.33, 0, "3f6b8a"), (.33, -.05, "a8432c"), (0, .45, "4f6a4a")):
        b.rond((x, 0, z), .28, .28, .86, "metal", c, 18, .5)
        for y in (.28, .56, .83):
            b.rond((x, y, z), .295, .295, .035, "metal", rgb(c) * .8, 18, .5, haut=True, bas=True)


def avion(b):
    """Le biplan, en entier, l'hélice vers +z."""
    b.rond((0, 1.15, -2.3), .14, .42, 3.6, "enduit", "c9a24a", 16, .3, axe=(0, .02, 1), bas=True)
    b.rond((0, 1.22, 1.30), .44, .30, .42, "metal", ACIER, 18, .8, axe=(0, 0, 1))
    for y, z in ((.86, .55), (2.05, .75)):
        b.bloc((0, y, z), (6.0, .07, 1.05), "enduit", "d8b45a", g=.2)
        for i in range(12):
            b.bloc((-2.75 + i * .5, y + .038, z), (.03, .012, 1.05), "enduit", "a8823a")
    for s in (-1, 1):
        for x in (1.1, 2.5):
            for z in (.25, .95):
                b.barre((s * x, .88, z), (s * x, 2.04, z + .18), .05, .03, "planche", CHENE)
        b.barre((s * 1.1, .88, .6), (s * 2.5, 2.04, .8), .012, .012, "metal", ACIER)
        b.barre((s * 2.5, .88, .6), (s * 1.1, 2.04, .8), .012, .012, "metal", ACIER)
        b.barre((s * .3, 1.45, .4), (s * .35, 2.04, .6), .04, .03, "planche", CHENE)
        b.barre((s * .25, .9, .8), (s * .75, .36, .9), .05, .05, "metal", FER)
        b.roue((s * .78, .36, .9), .35, (1, 0, 0), .10, "1d1c1c", 8, "enduit")
    b.bloc((0, 1.30, -2.25), (1.9, .05, .55), "enduit", "d8b45a")
    b.bloc((0, 1.62, -2.30), (.05, .70, .55), "enduit", ROUGE)
    b.bloc((0, 1.56, -.35), (.44, .12, .55), "enduit", "3a2418")


def helice(b):
    for s in (-1, 1):
        b.bloc((0, 1.22 + s * .55, 0), (.16, 1.05, .05), "planche", NOYER, (0, s * 18, 0), .5)
    b.rond((0, 1.22, -.04), .10, .04, .14, "metal", LAITON, 12, .8, axe=(0, 0, 1))


def pompe_balancier(b):
    """La machine de Newcomen : cylindre, piston et grand balancier sous la charpente."""
    b.bloc((0, 1.25, 0), (.60, 2.5, 1.1), "brique", "8a4632", sans=(2,))
    b.barre((-2.3, 2.95, 0), (2.3, 2.55, 0), .34, .26, "planche", NOYER)
    b.rond((-1.9, .25, 0), .62, .62, .5, "brique", "8a4632", 20)
    b.rond((-1.9, .75, 0), .46, .46, 1.25, "metal", LAITON, 22, .8)
    b.rond((-1.9, 2.0, 0), .50, .50, .07, "metal", FER, 22, .6)
    b.barre((-1.9, 2.0, 0), (-1.95, 2.9, 0), .06, .06, "metal", ACIER, g=.9)
    b.barre((2.0, 2.55, 0), (2.0, .2, 0), .09, .09, "metal", FER)
    b.rond((2.0, 0, 0), .55, .55, .35, "moellon", "8f8577", 18, matiere_haut="eau", c_haut="2a3a3e")
    b.bloc((-1.9, .35, .62), (.30, .26, .02), "lumiere", "ff8a3a")


def chaudiere(b):
    b.bloc((0, .45, 0), (1.7, .90, 2.2), "brique", "8a4632", sans=(2,))
    b.rond((0, 1.15, -1.0), .68, .68, 2.05, "metal", "3a3f42", 22, .5, axe=(0, 0, 1), bas=True)
    for z in (-.9, 0, .85):
        b.rond((0, 1.15, z), .71, .71, .09, "metal", FER, 22, .6, axe=(0, 0, 1), haut=True, bas=True)
    b.bloc((0, .42, 1.105), (.60, .44, .03), "metal", FONTE, g=.5)
    b.bloc((0, .42, 1.125), (.38, .22, .01), "lumiere", "ff8a3a")
    cadran(b, (-.25, 1.35, 1.05), .11)
    cadran(b, (.25, 1.35, 1.05), .11)
    b.rond((0, 1.8, -.4), .16, .16, .7, "metal", LAITON, 14, .8)


def tas_charbon(b):
    b.tas((0, 0, 0), .8, .62, "121112", "34322f", 60, .6, .15, 3)


def capsule(b):
    """Une capsule spatiale à l'exposition, sur son berceau."""
    b.rond((0, 0, 0), 1.25, 1.2, .20, "enduit", "c9ccd0", 28, .4)
    b.rond((0, .28, 0), 1.0, .38, 1.35, "metal", "8f8a80", 26, .6, galbe=[(0, .92), (.06, 1.0), (.9, .40), (1, .32)])
    b.rond((0, .22, 0), .94, 1.0, .14, "enduit", "4a3a30", 26)
    b.rond((0, 1.6, 0), .30, .26, .26, "metal", ACIER, 18, .8)
    for i in range(4):
        a = i * np.pi / 2 + .4
        d = np.array([np.sin(a), .48, np.cos(a)])
        b.rond(np.array([np.sin(a) * .70, .92, np.cos(a) * .70]), .14, .14, .05, "metal", "2c3a44", 14, .95, axe=d)
    for i in range(3):
        a = i * 2.09
        b.bloc((np.cos(a) * .9, .16, np.sin(a) * .9), (.14, .24, .14), "metal", FER)


def maquette_fusee(b):
    b.bloc((0, .40, 0), (.8, .80, .8), "enduit", "dfe3e5", sans=(2,))
    b.rond((0, .84, 0), .10, .10, 1.2, "metal", "efeeea", 18, .6)
    b.rond((0, 2.04, 0), .10, .005, .30, "metal", ROUGE, 18, .6)
    for y in (1.1, 1.5):
        b.rond((0, y, 0), .103, .103, .06, "metal", NOIR, 18, .5, haut=False)
    for i in range(4):
        a = i * np.pi / 2
        b.bloc((np.cos(a) * .15, .94, np.sin(a) * .15), (.14, .20, .02), "metal", ROUGE, (0, -np.degrees(a), 0))


def combinaison(b):
    b.rond((0, 0, 0), .30, .28, .08, "enduit", "c9ccd0", 18)
    for s in (-1, 1):
        b.rond((s * .11, .08, 0), .10, .11, .72, "enduit", "efeeea", 12, .2)
        b.bloc((s * .11, .13, .05), (.17, .12, .32), "enduit", "8f959a")
        b.barre((s * .26, 1.32, 0), (s * .34, .86, .06), .15, .15, "enduit", "efeeea")
        b.boule((s * .35, .80, .07), .08, "enduit", "8f959a", n=10)
    b.bloc((0, 1.08, 0), (.46, .62, .32), "enduit", "efeeea")
    b.bloc((0, 1.14, -.24), (.42, .60, .20), "enduit", "d9dad6")
    b.bloc((0, 1.06, .17), (.24, .18, .03), "metal", "8f959a", g=.5)
    for i in range(3):
        b.bloc((-.07 + i * .07, 1.08, .19), (.03, .03, .01), "lumiere", ("5fd07a", "e0a040", "d04a3a")[i])
    b.boule((0, 1.58, 0), .20, "enduit", "efeeea", .5, n=18)
    b.boule((0, 1.58, .05), .175, "metal", "c98f3a", .95, n=18)


def machine_puces(b):
    """La machine à graver, sous sa lumière jaune, et ses plaques irisées."""
    b.bloc((0, .95, 0), (2.2, 1.9, 1.2), "enduit", "e4e8ea", g=.6, sans=(2,))
    b.bloc((-.35, 1.15, .61), (1.1, .80, .02), "lumiere", "e0b030", g=.8)
    b.bloc((-.35, 1.15, .625), (1.0, .06, .01), "metal", "3a3f44")
    for i in range(3):
        b.rond((-.68 + i * .33, 1.0, .63), .13, .13, .012, "metal", ("7a5ad0", "4aa0c0", "c05a9a")[i], 20, .95, axe=(0, 0, 1))
    ecran_(b, (.70, 1.25, .62), .50, .40, "1f5a8a")
    b.bloc((.70, .88, .68), (.50, .03, .20), "metal", "3a3f44", (14, 0, 0))
    b.bloc((0, 1.94, 0), (2.26, .06, 1.26), "enduit", "b9c0c4", g=.5)
    b.rond((.85, 1.95, -.2), .04, .04, .34, "metal", ACIER, 8, .9)
    for i, c in enumerate(("d04a3a", "e0a040", "5fd07a")):
        b.rond((.85, 2.36 - i * .09, -.2), .055, .055, .08, "lumiere", c, 10)


def sas_air(b):
    for s in (-1, 1):
        b.bloc((s * .75, 1.15, 0), (.28, 2.3, 1.1), "enduit", "dfe5e8", g=.6, sans=(2,))
        for i in range(4):
            b.rond((s * .60, .5 + i * .42, .2), .05, .05, .02, "metal", ACIER, 10, .9, axe=(-s, 0, 0))
    b.bloc((0, 2.36, 0), (1.78, .14, 1.1), "enduit", "dfe5e8", g=.6)
    b.bloc((0, 2.285, 0), (1.0, .02, .8), "lumiere", "e8f6ff")


def presse_imprimer(b):
    for s in (-1, 1):
        b.bloc((s * .55, 1.05, 0), (.16, 2.1, .30), "planche", NOYER, sans=(2,))
    b.bloc((0, 2.02, 0), (1.3, .22, .34), "planche", NOYER)
    b.bloc((0, 1.45, 0), (1.0, .14, .30), "planche", NOYER)
    b.rond((0, 1.0, 0), .05, .05, .95, "metal", FER, 12, .8)
    b.barre((0, 1.25, 0), (.55, 1.28, .45), .045, .045, "planche", PIN)
    b.bloc((0, .98, 0), (.66, .08, .46), "planche", CHENE)
    b.bloc((0, .70, .25), (.72, .10, 1.5), "planche", CHENE)
    b.bloc((0, .765, .55), (.56, .03, .60), "metal", FER, g=.6)
    b.bloc((0, .785, .55), (.50, .01, .54), "enduit", "efe6cf")
    for z in (-.3, .85):
        b.bloc((0, .33, z), (.60, .66, .10), "planche", NOYER, sans=(2,))


def seche_feuilles(b):
    for x in (-.9, .9):
        b.bloc((x, 1.05, 0), (.07, 2.1, .07), "planche", CHENE, sans=(2,))
        b.bloc((x, .03, 0), (.10, .06, .6), "planche", CHENE, sans=(2,))
    for y, z in ((1.55, 0), (2.05, 0)):
        b.barre((-.9, y, z), (.9, y, z), .02, .02, "enduit", "b89a64")
        for i in range(4):
            x = -.66 + i * .44
            b.bloc((x, y - .22, z), (.34, .44, .012), "enduit", "efe6cf", (0, (-1) ** i * 6, 0))
            for k in range(6):
                b.bloc((x, y - .10 - k * .05, z + .012), (.24, .012, .006), "enduit", "4a3a2c", (0, (-1) ** i * 6, 0))


def corps_roue(b):
    """Le bloc d'une armoire à archives."""
    armoire_(b, 1.4, .45, 1.9, CHENE, 2)


def caveau_sel(b):
    """Un bac à salpêtre : terre blanchie sous son toit de planches."""
    b.bloc((0, .35, 0), (2.2, .70, 1.2), "moellon", "8f8577", sans=(2, 3))
    b.tas((0, .45, 0), .7, .5, "5a4632", "efeadf", 50, .4, .09, 2)
    b.poly([(-1.05, .55, .55), (1.05, .55, .55), (1.05, .55, -.55), (-1.05, .55, -.55)], "terre", "a8977c")


def chaudron(b):
    b.rond((0, .25, 0), .25, .46, .50, "metal", FONTE, 20, .5, haut=False, galbe=[(0, .2), (.35, .44), (.8, .48), (1, .46)])
    b.rond((0, .68, 0), .44, .44, .01, "eau", "b9c4c0", 20, .9)
    for i in range(3):
        a = i * 2.09
        b.barre((np.cos(a) * .62, 0, np.sin(a) * .62), (0, 1.7, 0), .05, .05, "planche", CHENE)
    b.barre((0, 1.6, 0), (0, .8, 0), .015, .015, "metal", FER)
    for i in range(5):
        b.rond((.16 * np.cos(i * 1.26), .02, .16 * np.sin(i * 1.26)), .06, .003, .24, "lumiere", ("ff8a30", "ffb850")[i % 2], 6, galbe=[(0, .04), (.3, .06), (.7, .025), (1, .002)])


def lustre(b):
    b.barre((0, 3.4, 0), (0, 2.75, 0), .02, .02, "metal", FER)
    b.roue((0, 2.72, 0), .62, (0, 1, 0), .05, NOYER, 4, "planche", .1)
    for i in range(8):
        a = i * .785
        p = np.array([np.cos(a) * .60, 2.75, np.sin(a) * .60])
        b.rond(p, .025, .022, .13, "enduit", "f2ead6", 7, .3)
        b.rond(p + (0, .13, 0), .014, .002, .05, "lumiere", "ffbe58", 5)


def suspension(b, c="ffe2b0", abat="2f5a4a"):
    b.barre((0, 3.4, 0), (0, 2.72, 0), .012, .012, "metal", NOIR)
    b.rond((0, 2.52, 0), .30, .08, .20, "metal", abat, 20, .6)
    b.rond((0, 2.50, 0), .22, .22, .03, "lumiere", c, 16, .3, bas=True)


def neon(b):
    b.bloc((0, 2.96, 0), (1.5, .05, .22), "metal", "d0d4d6", g=.5)
    for z in (-.05, .05):
        b.bloc((0, 2.92, z), (1.42, .035, .045), "lumiere", "e6f2ff")


# nom : (fonction, réglages, largeur, profondeur, hauteur, forme). forme : « rect », « rond », « plat » (on marche dessus),
# « mur » (accroché : n'arrête personne), « haut » (pend au plafond).
V = dict
MOBILIER = {
    "lit_double": (lit_double, {}, 1.56, 2.06, .7, "rect"), "lit_double2": (lit_double, V(c="a0503c", bois=CHENE), 1.56, 2.06, .7, "rect"), "lit_double3": (lit_double, V(c="6b7f5c", bois=PIN), 1.56, 2.06, .7, "rect"),
    "lit_simple": (lit_simple, {}, .94, 1.94, .7, "rect"), "lit_simple2": (lit_simple, V(c=OCRE, bois=PIN), .94, 1.94, .7, "rect"), "lit_superpose": (lit_superpose, {}, 1.0, 2.0, 1.75, "rect"),
    "armoire": (armoire, {}, 1.28, .58, 2.0, "rect"), "commode": (commode, {}, 1.1, .5, .9, "rect"),
    "canape": (canape, {}, 2.02, .86, .85, "rect"), "canape2": (canape, V(c="8b4a3a"), 2.02, .86, .85, "rect"), "canape3": (canape, V(c="4f6b82"), 2.02, .86, .85, "rect"), "fauteuil": (fauteuil, {}, .8, .76, .95, "rect"), "fauteuil2": (fauteuil, V(c="4f6b82"), .8, .76, .95, "rect"),
    "table_basse": (table_basse, {}, .98, .58, .45, "rect"), "table_manger": (table_manger, {}, 1.4, 1.7, .9, "rect"), "table_manger2": (table_manger, V(nap=ROUGE), 1.4, 1.7, .9, "rect"),
    "cuisine": (cuisine, {}, 2.44, .64, 1.5, "rect"), "cuisine2": (cuisine, V(c="c98f5a"), 2.44, .64, 1.5, "rect"), "cuisine3": (cuisine, V(c="8f9db0"), 2.44, .64, 1.5, "rect"), "frigo": (frigo, {}, .66, .66, 1.76, "rect"),
    "baignoire": (baignoire, {}, 1.64, .74, .6, "rect"), "lavabo": (lavabo, {}, .56, .44, 1.75, "rect"), "wc": (wc, {}, .44, .62, .8, "rect"),
    "etagere_livres": (etagere_livres, {}, 1.54, .36, 2.16, "rect"), "etagere_livres2": (etagere_livres, V(graine=5), 1.54, .36, 2.16, "rect"), "bibliotheque": (bibliotheque, {}, 1.14, .36, 1.9, "rect"),
    "bureau": (bureau, {}, 1.36, .7, 1.1, "rect"), "bureau_chaise": (bureau_chaise, {}, 1.36, 1.3, 1.1, "rect"), "television": (television, {}, 1.2, .42, 1.1, "rect"),
    "plante_pot": (plante_pot, {}, .48, .48, 1.3, "rond"), "plante_pot2": (plante_pot, V(graine=4), .48, .48, 1.3, "rond"), "plante_palme": (plante_palme, {}, .50, .50, 1.5, "rond"),
    "tapis": (tapis, {}, 2.1, 1.35, .02, "plat"), "tapis2": (tapis, V(c="35567a", c2="d9cfb4"), 2.1, 1.35, .02, "plat"), "tapis3": (tapis, V(c="4f6b4a", c2="d9c48a"), 2.1, 1.35, .02, "plat"), "lampadaire": (lampadaire, {}, .34, .34, 1.6, "rond"),
    "machine_laver": (machine_laver, {}, .64, .62, .9, "rect"), "velo": (velo, {}, .40, 1.66, 1.0, "rect"), "velo2": (velo, V(c="a8432c"), .40, 1.66, 1.0, "rect"), "boites_lettres": (boites_lettres, {}, 1.86, .30, 1.7, "rect"),
    "accueil": (accueil, {}, 2.5, .74, 1.3, "rect"), "banc_public": (banc_public, {}, 1.5, .52, .9, "rect"), "bac_arbre": (bac_arbre, {}, 1.12, 1.12, 2.9, "rect"), "bac_arbre2": (bac_arbre, V(graine=5, h=2.2), 1.12, 1.12, 2.5, "rect"),
    "jardiniere": (jardiniere, {}, 2.2, .66, .85, "rect"), "jardiniere2": (jardiniere, V(fleurs=("7a5ab0", "efe9dc", "e08a9a")), 2.2, .66, .85, "rect"), "potager": (potager, {}, 2.2, .97, 1.1, "rect"), "ascenseur": (ascenseur, {}, 1.7, .66, 2.5, "rect"),
    "etal_boutique": (etal_boutique, {}, 1.52, .38, 1.9, "rect"), "etal_boutique2": (etal_boutique, V(graine=6), 1.52, .38, 1.9, "rect"), "caisse_magasin": (caisse_magasin, {}, 1.62, .74, 1.45, "rect"), "table_cafe": (table_cafe, {}, .74, 1.56, .9, "rect"),
    "table_telegraphe": (table_telegraphe, {}, 1.56, 1.42, 1.2, "rect"), "guichet": (guichet, {}, 3.76, .74, 2.25, "rect"), "casier_courrier": (casier_courrier, {}, 1.94, .40, 2.1, "rect"), "piles_daniell": (piles_daniell, {}, 1.6, .42, 1.4, "rect"),
    "sacs_courrier": (sacs_courrier, {}, 1.0, .85, .7, "rect"), "poele": (poele, {}, .60, .60, 3.2, "rond"), "horloge_pied": (horloge_pied, {}, .54, .34, 2.1, "rect"), "chaise": (chaise, {}, .46, .46, .95, "rect"), "tabouret": (tabouret, {}, .38, .38, .5, "rond"),
    "banc_bois": (banc_bois, {}, 1.8, .42, .5, "rect"), "banc_dossier": (banc_dossier, {}, 2.04, .52, 1.0, "rect"), "chariot_bagages": (chariot_bagages, {}, .90, 1.64, 1.1, "rect"), "panneau_departs": (panneau_departs, {}, 2.2, .40, 2.75, "rect"),
    "carte_lignes": (carte_lignes, {}, 1.9, .1, 2.3, "mur"), "horloge_murale": (horloge_murale, {}, .6, .1, 2.4, "mur"), "tableau": (tableau, {}, 1.05, .1, 2.1, "mur"), "tableau2": (tableau2, {}, 1.05, .1, 2.1, "mur"), "tapisserie": (tapisserie, {}, 1.6, .1, 2.7, "mur"), "tapisserie2": (tapisserie, V(c=BLEU), 1.6, .1, 2.7, "mur"),
    "etagere_murale": (etagere_murale, {}, 1.3, .24, 1.8, "mur"), "tuyaux": (tuyaux, {}, 2.0, .2, 2.5, "mur"), "applique": (applique, {}, .2, .2, 2.3, "mur"), "torche_murale": (torche_murale, {}, .2, .2, 2.3, "mur"), "croix_murale": (croix_murale, {}, .6, .1, 2.5, "mur"), "tableau_noir": (tableau_noir, {}, 2.4, .1, 2.1, "mur"),
    "ecran_mural": (ecran_mural, {}, 3.2, .1, 2.5, "mur"), "bouclier": (bouclier, {}, 1.1, .1, 2.2, "mur"), "outils_mur": (outils_mur, {}, 1.8, .1, 2.1, "mur"),
    "colonne": (colonne, {}, .64, .64, 3.3, "rond"), "pilier": (pilier, {}, .80, .80, 3.4, "rond"), "autel": (autel, {}, 3.0, 1.5, 1.8, "rect"), "banc_eglise": (banc_eglise, {}, 2.44, .78, 1.0, "rect"), "chaire": (chaire, {}, 1.4, 1.4, 2.2, "rond"), "cierges": (cierges, {}, .68, .68, 1.4, "rond"),
    "pupitre_copiste": (pupitre_copiste, {}, .98, 1.3, 1.35, "rect"), "lutrin": (lutrin, {}, .60, .50, 1.4, "rect"), "table_longue": (table_longue, {}, 3.2, 1.98, 1.1, "rect"), "table_conseil": (table_conseil, {}, 3.2, 1.98, 1.1, "rect"), "trone": (trone, {}, 1.5, 1.5, 2.5, "rect"),
    "cheminee_pierre": (cheminee_pierre, {}, 2.46, .84, 3.3, "rect"), "ratelier_armes": (ratelier_armes, {}, 1.96, .42, 2.25, "rect"), "mannequin_armure": (mannequin_armure, {}, .70, .46, 1.65, "rond"), "coffre": (coffre, {}, 1.02, .60, .8, "rect"),
    "tonneaux": (tonneaux, {}, 1.26, 1.06, .8, "rect"), "caisses": (caisses, {}, 1.34, .70, 1.0, "rect"), "sacs_grain": (sacs_grain, {}, 1.2, .95, .8, "rect"), "globe": (globe, {}, .70, .70, 1.2, "rond"), "telescope": (telescope, {}, 1.1, 1.1, 2.3, "rond"), "grand_telescope": (grand_telescope, {}, 1.9, 1.9, 3.0, "rond"), "astrolabe": (astrolabe, {}, .6, .6, 1.6, "rond"),
    "bassin": (bassin, {}, 4.48, 2.68, .55, "rect"), "petit_bassin": (petit_bassin, {}, 2.28, 1.88, .55, "rect"), "vasque": (vasque, {}, .94, .94, .9, "rond"), "statue": (statue, {}, .70, .70, 2.0, "rect"), "banc_pierre": (banc_pierre, {}, 1.6, .46, .5, "rect"), "linges": (linges, {}, .94, .44, 1.1, "rect"),
    "lit_hopital": (lit_hopital, {}, .92, 1.98, 1.05, "rect"), "lit_hotel_dieu": (lit_hotel_dieu, {}, 1.04, 2.06, 2.15, "rect"), "paravent": (paravent, {}, 1.75, .34, 1.8, "rect"), "table_soin": (table_soin, {}, .76, .5, 1.1, "rect"), "armoire_pharmacie": (armoire_pharmacie, {}, 1.24, .36, 2.0, "rect"), "table_operation": (table_operation, {}, 1.5, 1.96, 2.2, "rect"),
    "foyer_forge": (foyer_forge, {}, 1.62, 1.64, 3.4, "rect"), "enclume": (enclume, {}, .64, .60, .95, "rond"), "soufflet": (soufflet, {}, .70, 1.5, 1.4, "rect"), "bac_trempe": (bac_trempe, {}, .68, .68, .65, "rond"), "metier_tisser": (metier_tisser, {}, 1.82, 1.8, 1.9, "rect"), "metier_tisser2": (metier_tisser, V(c=BLEU), 1.82, 1.8, 1.9, "rect"),
    "rouleaux_drap": (rouleaux_drap, {}, 1.56, .56, 1.4, "rect"), "cuve_teinture": (cuve_teinture, {}, 1.14, 1.14, 1.5, "rond"), "cuve_teinture2": (cuve_teinture, V(c="a02f2a"), 1.14, 1.14, 1.5, "rond"), "meules": (meules, {}, 1.9, 1.9, 2.0, "rond"), "coffre_farine": (coffre_farine, {}, 1.36, .76, .95, "rect"),
    "arbre_moulin": (arbre_moulin, {}, .70, 1.4, 1.5, "rect"), "rouet_bois": (rouet_bois, {}, 2.3, .2, 2.5, "haut"), "grand_engrenage": (grand_engrenage, {}, 2.1, .12, 2.3, "haut"), "petit_engrenage": (petit_engrenage, {}, .95, .12, 2.4, "haut"), "cage_horloge": (cage_horloge, {}, 2.3, .90, 2.6, "rect"), "cloche": (cloche, {}, 2.1, 1.3, 2.6, "rect"),
    "stalle": (stalle, {}, 2.0, 2.7, 1.5, "rect"), "bottes_foin": (bottes_foin, {}, 1.66, .56, .9, "rect"), "selles": (selles, {}, 1.5, .5, 1.3, "rect"), "etal": (etal, {}, 2.1, 1.0, 2.35, "rect"), "etal2": (etal, V(graine=3, c=BLEU), 2.1, 1.0, 2.35, "rect"), "etal3": (etal, V(graine=5, c=VERT), 2.1, 1.0, 2.35, "rect"), "alambic": (alambic, {}, 1.7, .74, 1.5, "rect"),
    "tour_metal": (tour_metal, {}, 2.3, .70, 1.35, "rect"), "perceuse": (perceuse, {}, .62, .74, 2.0, "rect"), "etabli": (etabli, {}, 2.06, .78, 1.15, "rect"), "metier_mecanique": (metier_mecanique, {}, 2.36, 1.3, 1.6, "rect"), "arbre_transmission": (arbre_transmission, {}, 3.0, .6, 3.2, "haut"), "dynamo": (dynamo, {}, 1.92, 1.32, 2.0, "rect"), "volant": (volant, {}, .2, 2.0, 2.2, "rect"),
    "machine_vapeur": (machine_vapeur, {}, 1.2, 2.6, 2.1, "rect"), "turbine": (turbine, {}, 2.1, 4.2, 2.0, "rect"), "pupitre": (pupitre, {}, 1.9, .74, 1.6, "rect"), "armoire_electrique": (armoire_electrique, {}, 1.32, .5, 2.0, "rect"), "accumulateurs": (accumulateurs, {}, 2.42, .54, 1.45, "rect"), "cuve": (cuve, {}, 1.58, 1.58, 2.6, "rond"), "cuve_cuivre": (cuve, V(c=CUIVRE), 1.58, 1.58, 2.6, "rond"), "convertisseur": (convertisseur, {}, 3.1, 1.8, 2.8, "rect"),
    "poche_coulee": (poche_coulee, {}, 1.6, .98, 1.35, "rect"), "lingots": (lingots, {}, 1.3, .9, .5, "rect"), "four_electrolyse": (four_electrolyse, {}, 2.34, 1.22, 1.5, "rect"), "colonne_synthese": (tuyauterie_haute, {}, 1.34, 1.34, 3.2, "rect"), "paillasse": (paillasse, {}, 2.48, .74, 1.35, "rect"), "hotte": (hotte, {}, 1.66, .8, 2.2, "rect"),
    "pile_volta": (pile_volta, {}, 1.8, .84, 1.4, "rect"), "machine_electrostatique": (machine_electrostatique, {}, 1.58, .78, 1.9, "rect"), "disque_verre": (disque_verre, {}, .9, .1, 1.9, "haut"), "baie_serveurs": (baie_serveurs, {}, .72, .94, 2.1, "rect"), "console_ecrans": (console_ecrans, {}, 2.0, .86, 1.3, "rect"), "poste_ecrans": (poste_ecrans, {}, 2.0, 1.5, 1.3, "rect"),
    "reacteur": (reacteur, {}, 4.4, 4.4, 2.6, "rond"), "tokamak": (tokamak, {}, 5.0, 5.0, 3.0, "rond"), "bacs_culture": (bacs_culture, {}, 2.46, .70, 2.3, "rect"), "bac_hydro": (bac_hydro, {}, 2.46, .70, 2.3, "rect"), "table_studio": (table_studio, {}, 2.9, 2.9, 1.2, "rond"), "console_son": (console_son, {}, 1.98, .74, 1.65, "rect"), "piano": (piano, {}, 1.5, 1.16, 1.25, "rect"),
    "voiture_garage": (voiture_garage, {}, 1.5, 3.0, 2.0, "rect"), "voiture_bleue": (voiture_bleue, {}, 1.5, 3.0, 2.0, "rect"), "tracteur_hangar": (tracteur_hangar, {}, 1.8, 2.9, 2.1, "rect"), "pont_levage": (pont_levage, {}, 2.9, 3.2, 2.4, "haut"), "pneus": (pneus, {}, 1.4, .68, .8, "rect"), "bidons": (bidons, {}, 1.26, 1.06, .9, "rect"),
    "avion": (avion, {}, 6.0, 4.3, 2.2, "rect"), "helice": (helice, {}, .2, .1, 2.4, "haut"), "pompe_balancier": (pompe_balancier, {}, 5.1, 1.3, 3.1, "rect"), "chaudiere": (chaudiere, {}, 1.72, 2.3, 2.5, "rect"), "tas_charbon": (tas_charbon, {}, 1.6, 1.6, .7, "rond"), "capsule": (capsule, {}, 2.5, 2.5, 1.9, "rond"), "maquette_fusee": (maquette_fusee, {}, .82, .82, 2.4, "rect"), "combinaison": (combinaison, {}, .84, .66, 1.8, "rond"),
    "machine_puces": (machine_puces, {}, 2.26, 1.4, 2.5, "rect"), "sas_air": (sas_air, {}, 1.78, 1.1, 2.45, "haut"), "presse_imprimer": (presse_imprimer, {}, 1.3, 1.5, 2.15, "rect"), "seche_feuilles": (seche_feuilles, {}, 1.9, .6, 2.15, "rect"), "armoire_archives": (corps_roue, {}, 1.46, .5, 1.95, "rect"), "bac_salpetre": (caveau_sel, {}, 2.2, 1.2, 1.0, "rect"), "chaudron": (chaudron, {}, 1.2, 1.2, 1.7, "rond"),
    "lustre": (lustre, {}, 1.3, 1.3, 3.4, "haut"), "suspension": (suspension, {}, .6, .6, 3.4, "haut"),
}
TOURNE = {"rouet_bois": [0, 0, 1, 1.35, 18], "grand_engrenage": [0, 0, 1, 1.25, 12], "petit_engrenage": [0, 0, 1, 1.95, -27], "disque_verre": [0, 0, 1, 1.36, 140], "volant": [1, 0, 0, 1.15, 110], "helice": [0, 0, 1, 1.22, 0]}

RECENTRE = {"alambic", "avion", "bidons", "sacs_grain", "piano", "soufflet", "metier_tisser", "metier_tisser2", "arbre_moulin", "convertisseur", "table_operation", "trone", "foyer_forge", "table_studio"}


def une(a):
    nom, d = a
    f, k = MOBILIER[nom][:2]
    b = Bat(0)
    f(b, **k)
    o = b.rendre()
    if nom in RECENTRE:                                  # son milieu est celui de sa boîte, rien ne dépasse d'un côté
        t = np.concatenate([m["v"] for m in o.values()])
        for m in o.values():
            m["v"] = m["v"] - (t.min(0) + t.max(0)) / 2 * (1, 0, 1)
    haut = MOBILIER[nom][4] > 1.35 and MOBILIER[nom][5] not in ("mur", "plat")
    s = {}
    for cle, m in o.items():
        v = m["v"]
        m["ao"] = np.clip(m["ao"] * np.clip(.55 + v[:, 1] * 1.3, .55, 1), 0, 1) if MOBILIER[nom][5] in ("rect", "rond") else np.clip(m["ao"], 0, 1)
        s[("bati_mur" if haut else "bati_dedans") if cle == "bati" else ("mur" if haut else "argile")] = m
    ecrire(f"{d}/mob_{nom}.glb", s)
    t = np.concatenate([m["v"] for m in o.values()])
    return nom, sum(len(m["f"]) for m in o.values()), t.min(0).round(2).tolist(), t.max(0).round(2).tolist()


if __name__ == "__main__":
    from multiprocessing import Pool
    d = sys.argv[1]
    os.makedirs(d, exist_ok=True)
    with Pool(4) as q:
        for nom, n, a, z in q.imap_unordered(une, [(n, d) for n in (sys.argv[2:] or MOBILIER)]):
            l, p, h, forme = MOBILIER[nom][2:]
            trop = max(z[0], -a[0]) > l / 2 + .12 or max(z[2], -a[2]) > p / 2 + .12 or z[1] > h + .15
            print(nom, n, a, z, ("DÉBORDE de %s x %s" % (l, p)) if trop and forme in ("rect", "rond") else "", flush=True)
