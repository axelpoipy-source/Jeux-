"""Sauter, nager, se coucher (Axel, 1/1/2027) : de vrais mouvements entiers, avec ce qui mène de l'un à l'autre.
Dans l'eau, la surface passe à 1,02 m au-dessus des pieds du modèle : la hauteur du ventre, là où l'on se met à nager."""
import gestes_travail as g
from gestes import Y
geste, DEBOUT = g.geste, g.DEBOUT


def deux(k, a):
    """Le même réglage des deux côtés : (x, y, z…) donné pour la gauche."""
    a = tuple(a)
    m = (-a[0], *a[1:4], -a[4]) if k == "p" else (-a[0], *a[1:])
    return {k + "g": a, k + "d": m}


def tous(**k):
    r = {}
    for n, v in k.items():
        r.update(deux(n, v) if n in "pmcgo" and len(n) == 1 else {n: v})
    return r


CORPS = {}

# ---- sauter sur place : il se ramasse, se détend, groupe les jambes, amortit. En l'air de .13 à .73 s (le jeu porte le corps)
CORPS["saut"] = geste(.95, dict(DEBOUT, am=(.03,)), [
    (0, {}),
    (.12, tous(bassin=(0, -.25, -.07), rot=(22, 0, 0), ventre=(12, 0, 0), torse=(10, 0, 0), tete=(-16, 0, 0), m=(.30, .84, -.28), c=(.6, .2, -1), p=(.15, Y, .02, 6, 12))),
    (.20, tous(bassin=(0, .03, .02), rot=(3, 0, 0), ventre=(-2, 0, 0), torse=(-5, 0, 0), tete=(-6, 0, 0), m=(.26, 1.50, .34), c=(.8, -.5, -.6), p=(.14, Y + .06, -.03, 46, 10))),
    (.42, tous(bassin=(0, .02, 0), rot=(10, 0, 0), ventre=(8, 0, 0), torse=(6, 0, 0), tete=(-8, 0, 0), m=(.42, 1.36, .26), c=(1, -.3, -.5), p=(.13, Y + .36, .04, 24, 10))),
    (.64, tous(bassin=(0, 0, 0), rot=(6, 0, 0), ventre=(4, 0, 0), torse=(4, 0, 0), tete=(6, 0, 0), m=(.46, 1.16, .12), c=(1, .1, -.6), p=(.16, Y + .05, .10, -6, 12))),
    (.77, tous(bassin=(0, -.27, -.08), rot=(25, 0, 0), ventre=(12, 0, 0), torse=(9, 0, 0), tete=(-16, 0, 0), m=(.36, .92, .26), c=(.9, .1, -.8), p=(.17, Y, .07, 0, 14))),
    (.95, {})])

# ---- sauter en courant : une jambe lance, l'autre part devant ; il retombe sur elle et repart. En l'air de .05 à .67 s
CORPS["saut_elan"] = geste(.80, dict(DEBOUT, am=(.05,), rot=(13, 0, 0), ventre=(7, 0, 0), torse=(5, 0, 0), tete=(-14, 0, 0)), [
    (0, dict(bassin=(0, -.06, .02), pg=(.07, Y + .05, -.36, 40, 2), pd=(-.08, Y + .34, .10, 20, -2), mg=(.24, 1.06, .36), md=(-.28, 1.00, -.22), cg=(.6, -.5, -.8), cd=(-.7, .1, -1))),
    (.12, dict(bassin=(0, .03, .03), rot=(8, 0, 0), pg=(.07, Y + .10, -.44, 66, 2), pd=(-.08, Y + .46, .30, 8, -2), mg=(.26, 1.34, .44), md=(-.34, 1.16, -.28))),
    (.36, dict(bassin=(0, .02, 0), rot=(12, 0, 0), torse=(7, -6, 0), pg=(.09, Y + .44, -.40, 62, 4), pd=(-.08, Y + .34, .50, -12, -2), mg=(.40, 1.38, .34), md=(-.50, 1.28, -.12))),
    (.60, dict(bassin=(0, 0, 0), rot=(15, 0, 0), torse=(6, 4, 0), pg=(.08, Y + .40, -.30, 54, 2), pd=(-.08, Y + .03, .28, -14, -2), mg=(.36, 1.16, .10), md=(-.40, 1.14, .16))),
    (.70, dict(bassin=(0, -.15, -.02), rot=(18, 0, 0), ventre=(9, 0, 0), pg=(.08, Y + .36, -.10, 40, 2), pd=(-.07, Y, .12, 0, -2), mg=(.30, 1.00, -.12), md=(-.28, 1.06, .30))),
    (.80, dict(bassin=(0, -.07, .02), rot=(14, 0, 0), pg=(.07, Y + .34, .12, 20, 2), pd=(-.07, Y + .02, -.16, 20, -2), mg=(.26, 1.00, -.22), md=(-.24, 1.08, .36)))])

# ---- la brasse : il glisse, écarte les bras, ramène les mains sous le menton en levant la tête, et ses jambes chassent l'eau
GLISSE = dict(DEBOUT, am=(.05,), **tous(bassin=(0, 0, 0), rot=(84, 0, 0), ventre=(-2, 0, 0), torse=(-5, 0, 0), cou=(-14, 0, 0), tete=(-26, 0, 0),
                                       m=(.09, .99, 1.02), c=(1, -.25, 0), p=(.09, .88, -.825, 150, 4), g=(.12, -1, 0)))
GLISSE = {**DEBOUT, **GLISSE}
CORPS["brasse"] = geste(1.7, GLISSE, [
    (0, {}),
    (.28, {}),
    (.60, tous(rot=(77, 0, 0), m=(.46, .88, .76), c=(1, .3, -.2), cou=(-18, 0, 0), tete=(-30, 0, 0), p=(.10, .86, -.80, 145, 6))),
    (.84, tous(rot=(66, 0, 0), bassin=(0, -.03, 0), torse=(-8, 0, 0), m=(.24, .74, .56), c=(1, .1, -.3), cou=(-20, 0, 0), tete=(-30, 0, 0), p=(.13, .84, -.56, 128, 14), g=(.6, -1, .1))),
    (1.02, tous(rot=(67, 0, 0), m=(.07, .90, .66), c=(.9, -.6, -.2), p=(.20, .90, -.30, 112, 34), g=(1, -.8, .2))),
    (1.20, tous(rot=(76, 0, 0), bassin=(0, -.01, 0), m=(.07, .97, .88), c=(1, -.5, 0), p=(.42, .80, -.40, 104, 48), g=(1, -.5, .3), tete=(-28, 0, 0))),
    (1.42, tous(rot=(83, 0, 0), bassin=(0, 0, 0), torse=(-5, 0, 0), m=(.08, .99, 1.00), p=(.20, .82, -.72, 140, 18), g=(.5, -1, 0))),
    (1.7, {})])


def crawl():
    """Le crawl, quand il se presse : un bras tire sous l'eau pendant que l'autre revient au-dessus ; les pieds battent."""
    import numpy as np
    from gestes import Pose, S, C
    tour = np.array([(0, .15, 1.00, 1.01), (.16, .20, .72, .86), (.32, .16, .58, .48), (.48, .22, .78, .10), (.58, .30, 1.00, -.02), (.74, .44, 1.24, .32), (.90, .28, 1.20, .78), (1, .15, 1.00, 1.01)])
    def main(u, s):
        u %= 1
        return (s * np.interp(u, tour[:, 0], tour[:, 1]), np.interp(u, tour[:, 0], tour[:, 2]), np.interp(u, tour[:, 0], tour[:, 3]))
    lisse = lambda t, s: tuple(np.mean([main(t + d, s) for d in np.linspace(-.05, .05, 7)], 0))
    def f(t):
        r = S(t + .04)                                    # le corps roule d'un bras sur l'autre
        bat = lambda k: .10 * S(3 * t + k)
        haut = lambda u: .9 if .5 < u % 1 < .98 else -.1
        return Pose((0, .01, 0), (84, 0, 0), (-2, 8 * r, 0), (-5, 20 * r, 0), (-10, -6 * r, 0), (-20, -12 * r, 0), {"g": lisse(t, 1), "d": lisse(t + .5, -1)},
                    {"g": (1, haut(t), -.2), "d": (-1, haut(t + .5), -.2)}, {"g": (.08, .86 + bat(0), -.79, 150 - 90 * bat(.15), 2), "d": (-.08, .86 + bat(.5), -.79, 150 - 90 * bat(.65), -2)},
                    {"g": (.05, -1, 0), "d": (-.05, -1, 0)}, doigts={"g": .08, "d": .08}, ample=.05)
    return f, 1.3


CORPS["crawl"] = crawl()

# ---- il se tient dans l'eau sans avancer : les mains godillent, les jambes pédalent, le menton hors de l'eau
B = -.36
FLOTTE = {**DEBOUT, **dict(am=(.05,), bassin=(0, B, 0), rot=(14, 0, 0), ventre=(3, 0, 0), torse=(0, 0, 0), cou=(-4, 0, 0), tete=(-8, 0, 0)), **tous(c=(1, .2, -.6), g=(.5, 0, 1))}
CORPS["surplace"] = geste(2.2, FLOTTE, [
    (0, dict(mg=(.52, B + 1.24, .26), md=(-.34, B + 1.22, .40), pg=(.20, B + .32, .06, 30, 14), pd=(-.16, B + .12, -.10, 50, -10))),
    (.55, dict(mg=(.42, B + 1.28, .38), md=(-.46, B + 1.28, .32), pg=(.24, B + .16, .10, 24, 18), pd=(-.20, B + .30, -.06, 50, -14), bassin=(.01, B + .02, 0), tete=(-8, 6, 0))),
    (1.1, dict(mg=(.34, B + 1.22, .40), md=(-.52, B + 1.24, .26), pg=(.16, B + .12, -.10, 50, 10), pd=(-.20, B + .32, .06, 30, -14), bassin=(0, B, 0))),
    (1.65, dict(mg=(.46, B + 1.28, .32), md=(-.42, B + 1.28, .38), pg=(.20, B + .30, -.06, 50, 14), pd=(-.24, B + .16, .10, 24, -18), bassin=(-.01, B + .02, 0), tete=(-8, -6, 0))),
    (2.2, {})])

# ---- il entre dans l'eau : elle lui arrive au ventre, il ouvre les bras, se penche, pousse du pied et s'allonge
fin = lambda d, k: {n: v for n, v in {**d, **k}.items()}
CORPS["entre_eau"] = geste(1.1, {**DEBOUT, "am": (.05,)}, [
    (0, tous(rot=(6, 0, 0), m=(.42, 1.12, .24), c=(.9, -.2, -.7))),
    (.28, tous(rot=(22, 0, 0), bassin=(0, -.14, .02), ventre=(8, 0, 0), m=(.28, 1.08, .46), p=(.14, Y, .0, 8, 10), tete=(-12, 0, 0), cou=(-4, 0, 0))),
    (.52, tous(rot=(46, 0, 0), bassin=(0, -.06, .12), ventre=(4, 0, 0), torse=(0, 0, 0), m=(.16, 1.04, .80), p=(.12, Y + .12, -.28, 64, 8), g=(.3, -.4, 1), tete=(-22, 0, 0), cou=(-10, 0, 0))),
    (.80, tous(rot=(74, 0, 0), bassin=(0, -.01, .06), ventre=(-2, 0, 0), torse=(-5, 0, 0), m=(.10, .98, 1.02), c=(1, -.25, 0), p=(.10, .62, -.68, 124, 6), g=(.15, -1, .2), tete=(-26, 0, 0), cou=(-14, 0, 0))),
    (1.09, {k: GLISSE[k] for k in DEBOUT})])

# ---- il en sort : les jambes redescendent, le pied trouve le fond, il se redresse en écartant l'eau
CORPS["sort_eau"] = geste(1.0, {**GLISSE}, [
    (0, {}),
    (.28, tous(rot=(58, 0, 0), bassin=(0, -.04, -.02), m=(.34, .84, .62), c=(1, .1, -.3), p=(.13, .50, -.44, 84, 8), g=(.25, -.6, .8), tete=(-24, 0, 0))),
    (.56, tous(rot=(30, 0, 0), bassin=(0, -.14, -.04), ventre=(6, 0, 0), torse=(4, 0, 0), m=(.42, .94, .34), c=(.9, .1, -.7), p=(.15, Y + .02, .04, 6, 10), g=(.3, 0, 1), cou=(-4, 0, 0), tete=(-10, 0, 0))),
    (.99, {k: DEBOUT[k] for k in DEBOUT})])

# ---- il se couche : il regarde où, plie les genoux, pose la main, s'assoit sur la hanche et s'allonge sur le côté.
# Le même à l'envers quand il se lève. Le dernier instant est le sommeil (« couche »).
H = .93
CORPS["coucher"] = geste(2.0, {**DEBOUT, "am": (.05,), "co": (H - .03, 0, 0, 0)}, [
    (0, {}),
    (.40, dict(co=(H - .20, 0, 0, 0), bassin=(0, -.20, 0), rot=(20, 0, 0), ventre=(10, 4, 0), torse=(10, 6, 0), tete=(6, 10, 0), mg=(.30, .78, .30), md=(-.26, .74, .28), pg=(.16, Y, .12, 0, 12), pd=(-.15, Y + .01, -.14, 14, -12))),
    (.85, dict(co=(H - .56, 0, 0, 0), bassin=(0, -.56, 0), rot=(18, 0, -4), ventre=(14, 4, -4), torse=(12, 8, -6), tete=(2, 12, 0), mg=(.44, .16, .30), md=(-.20, .52, .36), cg=(.8, .3, -.6), pg=(.17, Y, .24, 0, 14), pd=(-.15, .17, -.22, 54, -8), gg=(.35, 0, 1), gd=(-.25, -.2, 1))),
    (1.20, dict(co=(H - .74, -24, .04, -.02), bassin=(0, -.70, 0), rot=(14, 0, 0), ventre=(14, 2, -4), torse=(12, 4, -8), tete=(4, 6, 6), mg=(.46, .30, .30), md=(-.10, .55, .40), pg=(.16, .16, .34, 10, 10), pd=(-.13, .24, .10, 40, -6), gg=(.2, .4, 1), gd=(-.1, .4, 1))),
    (1.62, dict(co=(.235, -66, .06, 0), bassin=(0, -.36, 0), rot=(14, 0, 0), ventre=(13, 0, 0), torse=(11, 0, -4), cou=(6, 0, 0), tete=(10, 0, 6), mg=(.20, .96, .34), md=(-.06, .96, .36), cg=(.5, -1, 0), pg=(.11, .26, .16, 36, 2), pd=(-.11, .22, .08, 42, -2), gg=(.05, .2, 1), gd=(-.05, .2, 1))),
    (1.98, dict(co=(.165, -88, 0, 0), bassin=(0, 0, 0), rot=(14, 0, 0), ventre=(12, 0, 0), torse=(10, 0, 0), cou=(8, 0, 0), tete=(12, 0, 3), mg=(.13, 1.33, .48), md=(-.12, 1.47, .36), cg=(.1, -.7, .7), cd=(-.1, -.7, .7),
                pg=(.10, .42, -.06, 48, 0), pd=(-.10, .34, -.12, 48, 0), dg=(.4,), dd=(.4,)))])

# ---- assis sur un vrai siège (dessus à .485 m : chaises, bancs, canapés) : cuisses à plat, pieds devant, dos près du dossier.
# « chaise » : les mains sur les cuisses. « table » : les avant-bras au bord d'une table ou d'un bureau, les mains s'affairent.
SIEGE = {**DEBOUT, **dict(am=(.02,), bassin=(0, -.33, -.06), rot=(-3, 0, 0), ventre=(4, 0, 0), torse=(4, 0, 0), cou=(2, 0, 0), tete=(3, 0, 0),
                          pg=(.14, Y, .32, 0, 10), pd=(-.13, Y, .29, 0, -8), gg=(.15, .5, 1), gd=(-.12, .5, 1))}
CORPS["chaise"] = geste(5.0, {**SIEGE, **tous(m=(.13, .68, .21), c=(.9, -.3, -.7))}, [
    (0, {}),
    (1.4, dict(ventre=(5, 0, 0), torse=(3, 2, 0), tete=(1, 12, 0))),
    (2.6, dict(ventre=(4, 0, 0), torse=(5, 0, 0), tete=(6, 4, 1), mg=(.14, .685, .23))),
    (3.9, dict(ventre=(5, 0, 0), torse=(3, -2, 0), tete=(2, -10, 0), mg=(.13, .68, .21))),
    (5.0, {})])
CORPS["table"] = geste(3.2, {**SIEGE, **dict(ventre=(7, 0, 0), torse=(8, 0, 0), tete=(12, 0, 0), mg=(.16, .83, .30), md=(-.16, .83, .30), cg=(.9, -.5, -.5), cd=(-.9, -.5, -.5))}, [
    (0, {}),
    (.5, dict(md=(-.14, .845, .33))),
    (.9, dict(md=(-.17, .83, .31), tete=(12, -6, 0))),
    (1.5, dict(mg=(.14, .845, .33), torse=(9, 1, 0))),
    (2.0, dict(mg=(.17, .83, .30), md=(-.15, .84, .32), tete=(9, 7, 0))),
    (2.6, dict(md=(-.17, .83, .30), torse=(8, 0, 0))),
    (3.2, {})])
