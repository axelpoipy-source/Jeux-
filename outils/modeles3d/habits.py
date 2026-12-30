"""Les habits, chacun à part, sur le même squelette que les gens : le jeu les pose sur le corps et retire ce qu'ils cachent
(scripts/vue3d/garde_robe_3d.gd, data/vue3d.json « habits »). python habits.py dossier [habit…]
-> habit_<id>_<homme|femme|enfant>.glb. Chaque habit épouse le corps (même volume, un peu plus gros) et ses mêmes os :
il plie avec lui ; ce qui pend sous la ceinture suit les pans de la jupe."""
import os
import sys
import numpy as np
from multiprocessing import Pool
from argile import *
from humain import *
from humain import _u, _lisse, _membres, _nuances, _mel, _garde, _dehors
from glb import ecrire

X = np.array([1., 1, 1])
AXE_B = _u(np.array(J["avant.g"]) - np.array(J["bras.g"]))


def long_bras(p):
    """Distance parcourue depuis l'épaule le long du bras, et écart à son axe."""
    q = np.abs(p) * (1, 0, 0) + p * (0, 1, 1)
    a, b, c = (np.array(J[n]) for n in ("bras.g", "avant.g", "main.g"))
    l1 = np.linalg.norm(b - a)
    t1 = (q - a) @ _u(b - a)
    t2 = l1 + (q - b) @ _u(c - b)
    d = np.minimum(fuseau(a, b, 0, 0)[0](q), fuseau(b, c, 0, 0)[0](q))
    return np.where(t1 < l1, t1, np.maximum(t2, l1)), d


def est_bras(p):
    return (np.abs(p[:, 0]) > .15) & (np.abs(p[:, 0]) * 1.12 + p[:, 1] > 1.17)


class Patron:
    """Un habit en train de se coudre : son étoffe (volume autour du corps), puis ses ornements."""

    def __init__(self, t):
        self.t, self.fem = t, t["femme"]
        c = corps(dict(t, muscle=.85))
        self.ev = c.evalue
        self.r = np.random.default_rng(7)

    def etoffe(self, ep=.016, manche=.0, haut=1.44, bas=.95, col=None, jupe_bas=None, ampleur=1., ouvert=None, plis=.010, plat=0.):
        """manche : longueur de manche (m depuis l'épaule) ; jupe_bas : hauteur de l'ourlet ; col : fonction p -> > 0 là où
        l'on coupe ; ouvert : idem, pour un habit ouvert devant."""
        ev, fem = self.ev, self.fem

        def f(p):
            y = p[:, 1]
            l, d = long_bras(p)
            br = np.where(est_bras(p), 1., 0)
            e = ep + .010 * _lisse((l - .10) / .3) * br * ampleur
            a = np.arctan2(p[:, 0], p[:, 2])
            pl = nuage(p, 9, 3) * plis * .55 + np.sin(p[:, 1] * 95 + nuage(p, 6, 8) * 5) * plis * .16 * br
            h = ev(p) - e - pl
            # le buste est couvert d'un tissu tendu : il ne suit pas chaque muscle
            r = np.sqrt((p[:, 0] / (.150 - .006 * fem)) ** 2 + ((p[:, 2] + .010) / .112) ** 2 + (np.maximum(np.abs(y - 1.16) - .16, 0) / .16) ** 2)
            h = np.minimum(h, np.where(np.abs(p[:, 0]) < .2, (r - 1) * .11 - ep * .4 - pl, 9))
            h = np.maximum(h, np.where(br > 0, l - manche - .006 * np.sin(np.arctan2(p[:, 2], p[:, 1] - 1.2) * 5), y - haut))
            h = np.maximum(h, np.where(br > 0, -9, bas - y))
            h = np.maximum(h, np.where((br == 0) & (np.abs(p[:, 0]) > .215), 1., -9))
            if jupe_bas is not None:
                k = np.clip((.95 - y) / .33, 0, 1.4)
                rx, rz = .152 + .060 * ampleur * k ** .7, .120 + .072 * ampleur * k ** .7
                q = (np.sin(a * 9 + np.sin(a * 3) * 1.4) * .009 + np.sin(a * 17 + 1) * .0035) * np.minimum(k, 1)
                g = np.sqrt((p[:, 0] / (rx + q)) ** 2 + ((p[:, 2] + .004) / (rz + q)) ** 2)
                g = np.abs((g - 1) * np.minimum(rx, rz) + .006) - .0075
                g = np.maximum(np.maximum(g, y - 1.0), jupe_bas + .010 * np.sin(a * 5 + 1) + .005 * np.sin(a * 13) - y)
                s = np.clip(.5 + .5 * (h - g) / .03, 0, 1)
                h = h + (g - h) * s - .03 * s * (1 - s)
            if col is not None:
                h = np.maximum(h, col(p))
            if ouvert is not None:
                h = np.maximum(h, ouvert(p))
            return h
        b = min(bas, jupe_bas or 9) - .06
        lx = .25 + max(manche - .02, 0) * .78
        return (f, np.array((-lx, b, -.26)), np.array((lx, 1.53, .26)))

    def jambes(self, haut, bas, ep=.012, plis=.008, pied=False):
        ev = self.ev

        def f(p):
            y = p[:, 1]
            h = ev(p) - ep - nuage(p, 10, 5) * plis * .5 - np.sin(y * 80 + nuage(p, 7, 2) * 6) * plis * .22 * (y < .75)
            h = np.maximum(h, np.maximum(y - haut, bas - y))
            return np.maximum(h, np.abs(p[:, 0]) - .26)
        return (f, np.array((-.25, bas - .03, -.2)), np.array((.25, haut + .03, .26 if pied else .2)))

    def surface(self, f, q):
        """Pose le point q sur la surface f ; -> point, normale."""
        for _ in range(4):
            e = np.eye(3) * .004
            h = f(np.vstack([q[None], q + e]))
            g = (h[1:] - h[0]) / .004
            q = q - g * h[0] / max(g @ g, .3)
        return q, _u(g)

    def bordure(self, F, f, pts, c1, c2, n=90, l=(.022, .042), ep=.010, sens=None):
        """De la fourrure le long d'une ligne (col, poignet, ourlet)."""
        pts = np.asarray(pts, float)
        k = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        F.ajoute(meche(list(pts), ep * 1.25, ep * 1.25), _mel(c1, c2, .35), .006, lustre=.05)
        for i in range(n):
            u = self.r.uniform(0, k[-1])
            q = np.array([np.interp(u, k, pts[:, j]) for j in range(3)])
            d = _u(self.r.normal(0, 1, 3) + (0, -.35, 0) + (0 if sens is None else np.asarray(sens(q)) * 2))
            L = self.r.uniform(*l)
            F.ajoute(meche([q, q + d * L * .55, q + d * L + (0, -L * .3, 0)], ep * .95, .0018), _mel(c1, c2, self.r.uniform(-.1, 1)), .006, lustre=.05)

    def tour(self, f, centre, axe, rayon=.2, n=26, plus=.0):
        """Le tour d'une manche, d'une jambe ou d'une taille : là où un plan coupe la surface f."""
        axe = _u(axe)
        u = _u(np.cross(axe, (0, .3, 1)))
        v = np.cross(axe, u)
        out = []
        for a in np.linspace(0, 2 * np.pi, n):
            d = u * np.cos(a) + v * np.sin(a)
            t = np.linspace(.005, rayon, 90)
            h = f(np.asarray(centre) + t[:, None] * d)
            dedans = np.where(h < 0)[0]
            k = t[dedans[0]:][np.argmax(h[dedans[0]:] > 0)] if len(dedans) and (h[dedans[0]:] > 0).any() else rayon * .5
            out.append(np.asarray(centre) + d * (k + plus))
        return out

    def ceinture(self, F, c, ep=.0085, y=.975, plus=0., noeud=True):
        for k in range(2):
            F.ajoute(meche([np.array([np.sin(a) * (.163 + plus), y + k * .015 + .004 * np.sin(a * 14 + k * 3.1), np.cos(a) * (.133 + plus) - .004]) for a in np.linspace(0, 2 * np.pi, 41)], ep, ep), c, .003, lustre=.25)
        if noeud:
            z = .137 + plus
            F.ajoute(oeuf((.012, y + .008, z), (.017, .015, .011)), c, .004, lustre=.25)
            for x, l in ((.0, .10), (.028, .125)):
                F.ajoute(meche([(x, y, z), (x * 1.3 + .004, y - l * .5, z + .012), (x * 1.6 + .002, y - l, z + .018)], .0062, .0042), c, .004)


def fini(F, rang, pos, pas, tri, graine, tag=-.3, nu=.13, mode="corps"):
    m = F.maille(pas, tri)
    if mode == "corps":
        _membres(m, rang, pos)
    elif mode == "jupe":
        _membres(m, rang, pos)
        jupe(m, rang)
    else:
        attache(m, rang[mode])
    _nuances(m, graine, nu)
    m["uv2"] = np.tile([tag, 0.], (len(m["v"]), 1))
    return m


def poil_peint(m, ou=None):
    v = m["v"]
    u = np.stack([-v[:, 1] * 1.5 - 40, np.arctan2(v[:, 2], np.abs(v[:, 0]) + 1e-6) * .26 * 1.5], 1)
    m["uv2"] = u if ou is None else np.where(ou[:, None], u, m["uv2"])
    return m


# ------------------------------------------------------------------ la préhistoire
def vetement_leger(t, rang, pos):
    """Une tunique de cuir fin blanchi, ample, col fendu lacé, manches courtes, ceinture de corde."""
    P, c, c2, cu = Patron(t), "c2a878", "9c8053", "6b4a2c"
    fente = lambda p: np.where((p[:, 2] > 0) & (p[:, 1] > 1.27), .030 - np.abs(p[:, 0]) - np.maximum(1.42 - p[:, 1], 0) * .22, -9)
    col = lambda p: np.maximum(fente(p), .072 - np.hypot(p[:, 0], (p[:, 2] + .012) * 1.0) - np.maximum(1.425 - p[:, 1], 0) * 3)
    f = P.etoffe(.015, manche=.17, jupe_bas=.60, col=col, ampleur=1.05, plis=.013)
    F = Forme().ajoute(f, c, 0, lustre=.08)
    for s in (-1, 1):                                                     # ourlets cousus d'un lien
        o = P.tour(f[0], np.array((s * (J["bras.g"][0] + AXE_B[0] * .155), J["bras.g"][1] + AXE_B[1] * .155, -.02)), AXE_B * (s, 1, 1), .13)
        F.ajoute(meche(o, .0052, .0052), c2, .004)
    for k in range(4):                                                    # le lacet de l'encolure
        y = 1.325 + k * .024
        w = .010 + k * .006
        z = [P.surface(f[0], np.array((s * w, y + s * .010, .13)))[0] for s in (-1, 1)]
        F.ajoute(meche([z[0] + (0, 0, .003), (z[0] + z[1]) / 2 + (0, 0, .006), z[1] + (0, 0, .003)], .0030, .0030), cu, .002)
    for i in range(70):                                                   # franges du bas
        a = P.r.uniform(-np.pi, np.pi)
        q = np.array([np.sin(a) * .212, .612, np.cos(a) * .192 - .004])
        F.ajoute(meche([q, q + (0, -.022, 0), q + (P.r.uniform(-.006, .006), -P.r.uniform(.035, .055), 0)], .0055, .0022), _mel(c, c2, P.r.uniform(0, 1)), .003)
    P.ceinture(F, cu)
    return [fini(F, rang, pos, .0058, 13000, 21, mode="jupe")]


def vetement_chaud(t, rang, pos):
    """Un manteau de peau cousu, poil en dedans : col et capuche roulée, poignets et ourlet de fourrure, chausses et bottes."""
    P, c, cl, f1, cu = Patron(t), "80532f", "6b4326", "c9b48e", "4a2f1d"
    f2 = "9c8460"
    f = P.etoffe(.024, manche=.445, jupe_bas=.575, haut=1.455, ampleur=1.0, plis=.012,
                 col=lambda p: .066 - np.hypot(p[:, 0], p[:, 2] + .012) - np.maximum(1.43 - p[:, 1], 0) * 3)
    F = Forme().ajoute(f, c, 0, lustre=.12)
    S = lambda x, y, z: P.surface(f[0], np.array((x, y, z), float))[0]
    bord = [S(.012 + .010 * np.sin(k), y, .22 if y < .9 else .16) + (0, 0, .004) for k, y in enumerate(np.linspace(1.37, .60, 14))]
    P.bordure(F, f[0], bord, f1, f2, 150, (.018, .034), .0105)            # le bord qui croise, du col à l'ourlet
    P.bordure(F, f[0], [np.array([np.sin(a) * .222, .588, np.cos(a) * .200 - .004]) for a in np.linspace(0, 2 * np.pi, 33)], f1, f2, 230, (.020, .038), .0115)
    # la capuche roulée derrière le cou, le col devant
    P.bordure(F, f[0], [np.array([np.sin(a) * (.112 + .012 * np.cos(a)), 1.452 - .052 * np.cos(a) - .012 * np.sin(a) ** 2, np.cos(a) * .108 - .012]) for a in np.linspace(.12, 2 * np.pi - .12, 25)], f1, f2, 230, (.024, .046), .018)
    F.ajoute(oeuf((0, 1.40, -.115), (.105, .070, .040), (18, 0, 0)), cl, .03, lustre=.12)
    for s in (-1, 1):
        w = np.array(J["avant.g"]) + (np.array(J["main.g"]) - np.array(J["avant.g"])) * .74
        d = _u(np.array(J["main.g"]) - np.array(J["avant.g"])) * (s, 1, 1)
        P.bordure(F, f[0], P.tour(f[0], w * (s, 1, 1), d, .09), f1, f2, 85, (.016, .030), .0100)
        # coutures : un lien qui court sur l'épaule et le long de la manche
        for k in range(9):
            a = np.array(J["bras.g"]) + AXE_B * (.02 + k * .028)
            q, n = P.surface(f[0], (a + (0, .02, .06)) * (s, 1, 1))
            F.ajoute(meche([q + n * .001 + (0, .009, 0), q + n * .005, q + n * .001 - (0, .009, 0)], .0028, .0028), cu, .002)
    P.ceinture(F, cu, .0098, plus=.012)
    haut = fini(F, rang, pos, .0060, 17000, 22, mode="jupe", nu=.16)
    # chausses lacées et bottes de fourrure
    G = Forme().ajoute(P.jambes(.86, .20, .011), "8a6844", 0, lustre=.1)
    b = P.jambes(.33, -.02, .013, .003, True)
    G.ajoute(b, "5a3a22", .004, lustre=.16)
    for s in (-1, 1):
        c0 = np.array((s * .122, .335, -.022))
        P.bordure(G, b[0], P.tour(P.jambes(.5, .2, .017)[0], c0, (0, 1, 0), .1), f1, f2, 75, (.018, .032), .0105)
        for k in range(3):                                               # les liens croisés
            for q in (-1, 1):
                o = P.tour(b[0], (s * .123, .13 + k * .065, -.024), (q * .45, 1, .2), .1, plus=.0005)
                G.ajoute(meche(o, .0042, .0042), "b08a5a", .002)
        G.ajoute(oeuf((s * .131, .006, .035), (.050, .010, .112)), "3c2617", .006, lustre=.1)
    bas_ = fini(G, rang, pos, .0056, 11000, 23, nu=.16)
    return [haut, bas_]


def cape_fourrure(t, rang, pos):
    """Une grande peau à longs poils jetée sur les épaules, nouée au cou, qui pend jusqu'aux genoux."""
    P, f1, f2 = Patron(t), t["fourrure"], t["fourrure2"]
    ev = P.ev

    def cape(p):
        y, x, z = p[:, 1], p[:, 0], p[:, 2]
        a = np.arctan2(np.abs(x), -z - .0)                              # 0 : dans le dos
        k = np.clip((1.44 - y) / .85, 0, 1)
        rx, rz = .185 + .075 * k, .135 + .115 * k
        pl = np.sin(a * 11 + y * 2) * .010 * _lisse(k * 2.2)
        g = np.sqrt((x / (rx + pl)) ** 2 + ((z + .012) / (rz + pl)) ** 2)
        g = np.abs((g - 1) * np.minimum(rx, rz) + .008) - .0115
        g = np.maximum(g, y - 1.36)
        # sur les épaules : elle épouse le corps
        h = np.abs(ev(p) - .030) - .013
        l, _ = long_bras(p)
        h = np.maximum(h, np.where(est_bras(p), l - .115, 1.30 - y))
        h = np.maximum(h, y - 1.475)
        s = np.clip(.5 + .5 * (h - g) / .05, 0, 1)
        h = h + (g - h) * s - .05 * s * (1 - s)
        ourlet = .60 + .03 * np.sin(a * 4 + 1) + .015 * np.sin(a * 10)
        h = np.maximum(h, ourlet - y)
        # ouverte devant : elle s'écarte vers le bas, derrière les bras
        ouv = (z - (-.03 + .10 * _lisse((y - 1.22) / .2))) * .9
        devant = np.where(y > 1.33, .055 + (1.44 - y) * .9 - np.abs(x), 9)
        return np.maximum(h, np.where(z > -.05, np.minimum(ouv, devant), -9))
    F = Forme().ajoute((cape, np.array((-.33, .52, -.31)), np.array((.33, 1.52, .16))), f1, 0, lustre=.05)
    n = 0
    while n < 620:                                                        # de longues mèches couchées
        a = P.r.uniform(-1.7, 1.7)
        y = P.r.uniform(.60, 1.45)
        q, nor = P.surface(cape, np.array([np.sin(a) * .27, y, -np.cos(a) * .24]) * ((1, 1, 1) if y < 1.3 else (.8, 1, .7)))
        n += 1
        if abs(cape(q[None])[0]) > .004:
            continue
        L = P.r.uniform(.035, .070)
        b = _u(np.array([P.r.uniform(-.25, .25), -1, 0]) - nor * (np.array([0, -1, 0]) @ nor))
        F.ajoute(meche([q - nor * .004, q + nor * .008 + b * L * .5, q + nor * .003 + b * L], .0105, .002), _mel(f1, f2, P.r.uniform(-.3, .9)), .005, lustre=.05)
    col = [np.array([np.sin(a) * .118, 1.445 - .030 * np.cos(a), np.cos(a) * .100 - .015]) for a in np.linspace(.35, 2 * np.pi - .35, 21)]
    P.bordure(F, cape, col, f1, "a0805a", 190, (.028, .055), .015)
    for s in (-1, 1):                                                     # nouée d'un lien, deux bouts qui pendent
        F.ajoute(meche([(s * .05, 1.405, .083), (0, 1.392, .100), (-s * .010, 1.36, .104), (-s * .022, 1.30, .108)], .0052, .0035), "b08a5a", .003)
    F.ajoute(oeuf((0, 1.392, .102), (.014, .012, .010)), "b08a5a", .003)
    m = fini(F, rang, pos, .0066, 17000, 24, mode="corps", nu=.16)
    # elle pend de la nuque : le haut suit le dos, le bas suit les pans, jamais les bras
    v = m["v"]
    w = np.zeros((len(v), len(rang)))
    w[np.arange(len(v))[:, None], m["j"]] = m["w"]
    k = _lisse((1.345 - v[:, 1]) / .07)[:, None]
    dos = np.zeros_like(w)
    q = _lisse((v[:, 1] - 1.02) / .16)
    dos[:, rang["torse"]], dos[:, rang["bassin"]] = q, 1 - q
    w = w * (1 - k) + dos * k
    a = (np.arctan2(v[:, 0], v[:, 2] + .004) / (2 * np.pi) * PANS) % PANS
    i = a.astype(int) % PANS
    b = _lisse((.93 - v[:, 1]) / .10)
    p2 = np.zeros_like(w)
    for j in range(PANS):
        p2[:, rang[f"jupe.{j}"]] += np.where(i == j, 1 - (a - np.floor(a)), 0) + np.where((i + 1) % PANS == j, a - np.floor(a), 0)
    _garde(m, w * (1 - b)[:, None] + p2 * b[:, None])
    return [poil_peint(m)]


def bonnet_fourrure(t, rang, pos):
    F, r = Forme(), np.random.default_rng(3)
    c = lambda x, y, z: TETE + (x, y, z)
    f, a, b = oeuf(c(0, .058, -.026), (.126, .124, .136))
    F.ajoute((lambda p: np.maximum(f(p), .040 - (p[:, 1] - TETE[1]) + (p[:, 2] - .0) * -.10), a, b), "7a5030", 0, lustre=.08)
    for k in range(5):                                                    # coutures en quartiers
        an = k * np.pi / 5
        F.ajoute(meche([c(np.sin(an) * .127 * np.cos(e) , .058 + .125 * np.sin(e), -.026 + np.cos(an) * .137 * np.cos(e)) for e in np.linspace(.1, np.pi - .1, 13)], .0032, .0032), "4f321d", .003)
    P = Patron.__new__(Patron)
    P.r = r
    P.bordure(F, None, [c(np.sin(a) * .128, .040 + .008 * np.cos(a), np.cos(a) * .140 - .026) for a in np.linspace(0, 2 * np.pi, 29)], "b9b0a2", "7d766c", 330, (.020, .040), .019, lambda q: (q - TETE) * (6, -4, 6))
    for s in (-1, 1):                                                     # rabattu sur les oreilles
        F.ajoute(oeuf(c(s * .114, -.022, -.018), (.017, .060, .046), (0, 0, s * 6)), "8f867a", .014, lustre=.05)
        P.bordure(F, None, [c(s * .122, y, -.018 + .02 * np.sin(y * 60)) for y in np.linspace(.02, -.07, 6)], "b9b0a2", "7d766c", 60, (.018, .034), .012, lambda q: (q - TETE) * (6, -4, 1))
        F.ajoute(meche([c(s * .118, -.078, -.012), c(s * .112, -.13, .0), c(s * .108, -.165, .006)], .0042, .003), "5a3a22", .003)
    return [poil_peint(fini(F, rang, pos, .0042, 9000, 25, mode="tete"))]


def chapeau_tresse(t, rang, pos):
    F = Forme()
    c = lambda x, y, z: TETE + (x, y, z)
    pt = lambda a, r, y: c(np.sin(a) * r * .97, y + .004 * np.sin(a * 2 + 1), np.cos(a) * r * 1.05 - .024)
    # des tours de paille cousus l'un à l'autre : la calotte, puis le bord
    prof = [(.018, .166), (.036, .163), (.053, .157), (.069, .148), (.083, .136), (.0945, .121), (.1035, .104), (.1105, .086), (.115, .068),
            (.121, .054), (.134, .045), (.149, .041), (.164, .037), (.179, .032), (.194, .026), (.208, .019), (.221, .011)]
    r = np.random.default_rng(2)
    for k, (R, y) in enumerate(prof):
        n = 48
        F.ajoute(meche([pt(a, R, y) + (0, .0014 * (-1) ** i, 0) for i, a in enumerate(np.linspace(0, 2 * np.pi, n + 1))], .0098, .0098), _mel("d8b563", "b58d42", r.uniform(0, 1)), .003, lustre=.22)
    for a in np.linspace(0, 2 * np.pi, 34, endpoint=False):                 # les brins qui les traversent
        F.ajoute(meche([pt(a, R, y + .0062) for R, y in prof[1::2]], .0034, .0034), "ecd48c", .003, lustre=.25)
    F.ajoute(meche([pt(a, .1195, .070) for a in np.linspace(0, 2 * np.pi, 33)], .0105, .0105), "7a3f26", .003, lustre=.2)
    for i in range(46):
        a = r.uniform(0, 6.28)
        F.ajoute(meche([pt(a, .220, .011), pt(a + r.uniform(-.05, .05), .220 + r.uniform(.012, .028), .006)], .0034, .0014), "e2c678", .002)
    return [fini(F, rang, pos, .0036, 11000, 26, mode="tete", tag=0., nu=.10)]


def _sangle(P, F, c, ep=.0062, plus=.030, bout=(-.175, .93, .03)):
    """Une lanière de l'épaule gauche à la hanche droite."""
    dev = [(.105, 1.445, .02), (.085, 1.40, .10), (.03, 1.27, .16), (-.05, 1.12, .16), (-.12, 1.0, .13)]
    der = [(.105, 1.445, -.04), (.08, 1.38, -.14), (.02, 1.24, -.16), (-.06, 1.10, -.15), (-.13, 1.0, -.11)]
    f = lambda p: P.ev(p) - plus
    for l in (dev, der):
        F.ajoute(meche([P.surface(f, np.array(q))[0] if i else np.array(q) + (0, .035, 0) for i, q in enumerate(l)] + [np.array(bout) + (0, .07, 0)], ep, ep), c, .003, lustre=.2)


def _porte(F, G, rang, pos, tri):
    """La lanière suit le buste ; ce qu'elle porte bat à la hanche avec le pan de la jupe."""
    a = fini(F, rang, pos, .0040, 3500, 27, tag=0.)
    b = fini(G, rang, pos, .0040, tri, 28, tag=0., mode="jupe.9")
    return [a, b]


def gourde_peau(t, rang, pos):
    P, F, G = Patron(t), Forme(), Forme()
    _sangle(P, F, "5a3a22", bout=(-.235, .90, .02))
    o = np.array((-.262, .83, .02))
    G.ajoute(oeuf(o, (.046, .066, .058)), "94603a", .0, lustre=.35).ajoute(oeuf(o + (0, .062, 0), (.026, .040, .028)), "94603a", .03, lustre=.35)
    G.ajoute(fuseau(o + (0, .09, 0), o + (0, .118, 0), .014, .013), "6b4326", .008).ajoute(fuseau(o + (0, .115, 0), o + (0, .137, 0), .0105, .0115), "c9b48e", .002)
    G.ajoute(meche([o + (np.sin(a) * .0165, .092, np.cos(a) * .0165) for a in np.linspace(0, 6.28, 17)], .004, .004), "d2b98a", .002)
    for s in (-1, 1):
        G.ajoute(meche([o + (.0, .055, s * .040), o + (.004, .10, s * .036), (-.235, .965, s * .02 + .02)], .0045, .0045), "5a3a22", .003)
    for k in range(9):
        G.ajoute(meche([o + (-.044, .045 - k * .011, -.006), o + (-.049, .041 - k * .011, .001), o + (-.044, .037 - k * .011, .008)], .0022, .0022), "4f321d", .001)
    return _porte(F, G, rang, pos, 3500)


def gourde_terre(t, rang, pos):
    P, F, G = Patron(t), Forme(), Forme()
    _sangle(P, F, "8a6a45", bout=(-.235, .90, .02))
    o = np.array((-.262, .84, .02))
    G.ajoute(oeuf(o, (.036, .064, .064)), "b3603c", .0, lustre=.4).ajoute(fuseau(o + (0, .05, 0), o + (0, .092, 0), .015, .014), "b3603c", .012, lustre=.4)
    G.ajoute(fuseau(o + (0, .092, 0), o + (0, .098, 0), .019, .019), "9c4f30", .003).ajoute(fuseau(o + (0, .10, 0), o + (0, .115, 0), .011, .012), "c9b48e", .002)
    for R in (.020, .034, .046):
        G.ajoute(meche([o + (-.034 + R * R * 6.5, np.sin(a) * R, np.cos(a) * R) for a in np.linspace(0, 6.28, 25)], .0032, .0032), "e0b48a", .001)
    for s in (-1, 1):
        G.ajoute(meche([o + (0, .042, s * .046), o + (0, .066, s * .052), o + (0, .074, s * .018)], .0068, .0060), "b3603c", .003, lustre=.35)
        G.ajoute(meche([o + (0, .066, s * .050), o + (.01, .10, s * .040), (-.235, .965, s * .02 + .02)], .0045, .0045), "8a6a45", .003)
    return _porte(F, G, rang, pos, 3500)


def collier(t, rang, pos):
    P, F = Patron(t), Forme()
    f = lambda p: P.ev(p) - .006
    r = np.random.default_rng(4)
    q = [P.surface(f, np.array([np.sin(a) * .115, 1.405 - .055 * np.cos(a), np.cos(a) * .125 - .012]))[0] for a in np.linspace(0, 2 * np.pi, 41)]
    F.ajoute(meche(q, .0030, .0030), "5a3a22", .002)
    for i in list(range(0, 12)) + list(range(29, 40)):
        s = (1.45 if i == 0 else 1.) * r.uniform(.85, 1.1)
        F.ajoute(oeuf(q[i] + (0, -.012 * s, .004), (.0095 * s, .0145 * s, .0065 * s), (r.uniform(-20, 20), 0, r.uniform(-15, 15))), ("efe3cd", "d9b9a0", "c9a98c", "f4ece0")[i % 4], .0015, lustre=.55)
    return [fini(F, rang, pos, .0028, 5000, 29, tag=0., nu=.05)]


HABITS = {f.__name__: f for f in (vetement_leger, vetement_chaud, cape_fourrure, bonnet_fourrure, chapeau_tresse, gourde_peau, gourde_terre, collier)}


def un(a):
    nom, qui, d = a
    from gens import QUI, rapetisse
    t = QUI[qui]
    noms, par, pos, _ = squelette()
    rang = {n: i for i, n in enumerate(noms)}
    m = assemble(*HABITS[nom](t, rang, pos))
    os_ = [(n, par[n], pos[n] - (pos[par[n]] if par[n] else 0)) for n in noms]
    m = {"pres": m, "loin~": de_loin(m, .2)}
    if qui == "enfant":
        m, os_, _ = rapetisse(m, os_, {})
    ecrire(f"{d}/habit_{nom}_{qui}.glb", m, os_)
    return nom, qui, *[len(x["f"]) for x in m.values()]


if __name__ == "__main__":
    d, noms = sys.argv[1], sys.argv[2:] or list(HABITS)
    qui = os.environ.get("QUI", "homme,femme,enfant").split(",")
    os.makedirs(d, exist_ok=True)
    with Pool(int(os.environ.get("N", 4))) as p:
        for r in p.imap_unordered(un, [(n, q, d) for n in noms for q in qui], 1):
            print(*r, flush=True)
