"""Les habits de chaque époque (bronze, fer, Antiquité, Moyen Âge, industrie, moderne, futur), une coupe légère et une
chaude, cousus comme ceux de habits.py. python habits_epoques.py dossier [habit…] -> habit_<époque>_<leger|chaud>_<qui>.glb
Deux étoffes, que le jeu teint : la première et la seconde (data/tenues_epoque.json « teintures »). Leur tissage, leurs
carreaux et leurs rayures se dessinent dans argile.gdshader, d'après la place de chaque point sur le corps au repos."""
import sys
from habits import *
import habits
from humain import _u, _lisse, _membres, _nuances, _mel, _garde

E, S = "cbbfa0", "a9a294"                       # teintes neutres des deux étoffes : le jeu les remplace (vue3d.json « etoffes »)
UNI, CARREAUX, LAINE, RAYURES, LISSE, SERGE = range(6)


def est_bras(p):
    """Le bras, jamais le flanc d'une jupe ample."""
    return habits.est_bras(p) & ((p[:, 1] > 1.03) | (np.abs(p[:, 0]) > .28))


class Coupe(Patron):
    """Un tissu tombe droit : le buste est plus plein, les muscles ne s'y lisent pas, l'épaule va jusqu'au cou."""

    def __init__(self, t):
        super().__init__(t)
        c = corps(dict(t, muscle=.6)).evalue
        fem = t["femme"]

        k = 1 - .13 * fem
        B, A, W = (np.array(J[n]) for n in ("bras.g", "avant.g", "main.g"))
        B = B * (k, 1, 1)
        haut_, bas_ = fuseau(B + (B - A) * .06, A, .047 - .006 * fem, .040 - .005 * fem)[0], fuseau(A, W, .040 - .005 * fem, .031 - .004 * fem)[0]

        def ev(p):
            q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)          # une manche tombe droit, sans le muscle de l'épaule
            m = np.where(est_bras(p), _lisse((q[:, 0] - .150) / .05), 0)
            manche_ = np.minimum(haut_(q), bas_(q))
            r = np.sqrt((p[:, 0] / (.158 - .010 * fem)) ** 2 + ((p[:, 2] + .008) / (.118 + .004 * fem)) ** 2 + (np.maximum(np.abs(p[:, 1] - 1.14) - .20, 0) / .15) ** 2)
            a, b = c(p) * (1 - m) + manche_ * m, np.where(np.abs(p[:, 0]) < .2, (r - 1) * .115, 9)
            s = np.clip(.5 + .5 * (a - b) / .02, 0, 1)
            return a + (b - a) * s - .02 * s * (1 - s)
        self.nu, self.ev = c, ev

    def jambes(self, *a, **k):                      # les jambes suivent le corps, pas l'ampleur du buste
        ev, self.ev = self.ev, self.nu
        f = super().jambes(*a, **k)
        self.ev = ev
        return f

    def etoffe(self, ep=.016, haut=1.50, **k):
        return super().etoffe(ep, haut=haut, **k)


def etoffe(m, quoi, dessin=UNI):
    """Marque une étoffe (0 la première, 1 la seconde, 2 un liseré qui luit) et y grave sa place au repos."""
    v = m["v"]
    m["uv2"] = np.stack([-((10 + quoi * 10 + dessin) * 10 + 5 + np.clip(v[:, 0], -4, 4)), v[:, 1]], 1)
    m["s"] = np.clip(v[:, 2] * .5 + .5, 0, 1)
    return m


def aux_jambes(m, rang):
    """Le bas d'une jupe ou d'un manteau suit aussi la cuisse qu'il couvre : le genou le pousse, il ne le traverse pas."""
    v = m["v"]
    w = np.zeros((len(v), len(rang)))
    for k in range(m["j"].shape[1]):
        np.add.at(w, (np.arange(len(v)), m["j"][:, k]), m["w"][:, k])
    t = _lisse((.80 - v[:, 1]) / .22) * .65
    g = _lisse(v[:, 0] / .20 + .5)
    w *= (1 - t)[:, None]
    w[:, rang["cuisse.g"]] += t * g
    w[:, rang["cuisse.d"]] += t * (1 - g)
    _garde(m, w)
    return m


class Tailleur:
    def __init__(self, t, rang, pos):
        self.t, self.rang, self.pos, self.P, self.out = t, rang, pos, Coupe(t), []
        self.fem = t["femme"]

    def fini(self, F, tri, quoi=None, dessin=UNI, pas=.0060, mode="jupe", nu=.07):
        m = fini(F, self.rang, self.pos, pas, tri, 31 + len(self.out), mode=mode, nu=nu, tag=0.)
        if mode == "jupe":
            aux_jambes(m, self.rang)
        self.out.append(m if quoi is None else etoffe(m, quoi, dessin))

    def plaque(self, f, region, ep=.006, dehors=.0):
        """Une épaisseur posée sur la surface de f, là où region(p) < 0 : ourlet, revers, ceinture, tablier."""
        g, a, b = f
        return (lambda p: np.maximum(np.abs(g(p) - dehors) - ep, region(p)), a - .01, b + .01)

    def bande(self, f, y0, y1, ep=.0055):
        return self.plaque(f, lambda p: np.where(est_bras(p) & (p[:, 1] > .95), 1., np.maximum(y0 - p[:, 1], p[:, 1] - y1)), ep)

    def poignets(self, f, l0, l1, ep=.0055):
        def r(p):
            l, _ = long_bras(p)
            return np.where(est_bras(p), np.maximum(l0 - l, l - l1), 1.)
        return self.plaque(f, r, ep)

    def ligne(self, f, pts, r=.004, dehors=.002):
        """Un cordon qui suit la surface."""
        o = []
        for q in pts:
            a, n = self.P.surface(f[0], np.array(q, float))
            o.append(a + n * dehors)
        return meche(o, r, r)

    def bouton(self, F, f, q, c, r=.0095, lustre=.5):
        a, n = self.P.surface(f[0], np.array(q, float))
        F.ajoute(oeuf(a + n * .003, (r, r, r * .55)), c, .001, lustre=lustre)

    def ceinture(self, f, c, boucle, y=.965, h=.019, disque=False):
        F = Forme().ajoute(self.plaque(f, lambda p: np.where(est_bras(p), 1., np.abs(p[:, 1] - y - .003 * np.sin(p[:, 0] * 25)) - h), .0065), c, 0, lustre=.3)
        a, n = self.P.surface(f[0], np.array((0., y, .2)))
        if disque:
            F.ajoute(oeuf(a + n * .008, (.040, .040, .010)), boucle, .001, lustre=.7)
            for R in (.028, .017):
                F.ajoute(meche([a + n * .017 + (np.sin(x) * R, np.cos(x) * R, -.002) for x in np.linspace(0, 6.28, 25)], .0024, .0024), boucle, .001, lustre=.8)
            F.ajoute(oeuf(a + n * .017, (.008, .008, .007)), boucle, .001, lustre=.8)
        elif boucle:
            w, k = .024, h + .006
            F.ajoute(meche([a + n * .009 + q for q in ((-w, -k, 0), (w, -k, 0), (w, k, 0), (-w, k, 0), (-w, -k, 0))], .0042, .0042), boucle, .001, lustre=.75)
            F.ajoute(meche([a + n * .010 + (-w, 0, 0), a + n * .012 + (w, 0, 0)], .0030, .0030), boucle, .001, lustre=.75)
        self.fini(F, 2600, pas=.0052, nu=.10)

    def souliers(self, c, semelle, haut=.115, lacet=None, talon=0., lustre=.25, tri=3200):
        b = self.P.jambes(haut, -.02, .010, .002, True)
        F = Forme().ajoute(b, c, 0, lustre=lustre)
        for s in (-1, 1):
            F.ajoute(oeuf((s * .131, .004, .030), (.050, .011, .114)), semelle, .004, lustre=.12)
            if talon:
                F.ajoute(oeuf((s * .127, .004, -.052), (.038, .016, .034)), semelle, .004, lustre=.12)
            if lacet:
                for k in range(4 if haut > .2 else 2):
                    y = .085 + k * .030
                    q = [self.P.surface(b[0], np.array((s * .127 + e, y + .006 * i, .09 - .02 * k)))[0] for i, e in ((-1, -.020), (1, .020))]
                    F.ajoute(meche([q[0], (q[0] + q[1]) / 2 + (0, .003, .006), q[1]], .0030, .0030), lacet, .001)
            o = self.P.tour(b[0], (s * .123, haut - .006, -.024), (0, 1, 0), .1, plus=.0005)
            F.ajoute(meche(o, .0050, .0050), c, .002, lustre=lustre)
        self.fini(F, tri, pas=.0052, mode="corps", nu=.10)

    def sandales(self, c="7a4c2b"):
        F, f = Forme(), (lambda p: self.P.ev(p) - .002)
        for s in (-1, 1):
            F.ajoute(oeuf((s * .131, .003, .032), (.050, .010, .116)), "5a3820", 0, lustre=.15)
            for a, b in (((.085, .035, .10), (.180, .030, .075)), ((.150, .030, .125), (.088, .055, .045)), ((.088, .060, .040), (.170, .060, .010))):
                m = (np.array(a) + b) / 2 + (0, .05, .01)
                pts = [np.array(a) * (1 - u) ** 2 + 2 * u * (1 - u) * m + np.array(b) * u * u for u in np.linspace(0, 1, 7)]
                F.ajoute(meche([self.P.surface(f, q * (s, 1, 1))[0] for q in pts], .0052, .0052), c, .002, lustre=.25)
            for y in (.115, .155, .20):
                F.ajoute(meche(self.P.tour(f, (s * .124, y, -.022), (s * .25 * (1 if y != .155 else -1), 1, .1), .1, plus=.001), .0046, .0046), c, .002, lustre=.25)
        self.fini(F, 4200, pas=.0044, mode="corps", nu=.08)

    def col_rond(self, r=.074, y=1.425, creux=.0):
        """Encolure ronde ; creux : plus basse devant."""
        return lambda p: r + creux * np.clip(p[:, 2] * 9, 0, 1) - np.hypot(p[:, 0], p[:, 2] + .012) - np.maximum(y - creux * 1.3 * np.clip(p[:, 2] * 9, 0, 1) - p[:, 1], 0) * 3

    def bord_col(self, f, col, ep=.0055, l=.016):
        return self.plaque(f, lambda p: np.where(p[:, 1] > 1.30, np.maximum(col(p), -l - col(p)), 1.), ep)

    def drape(self, ep=.012, plis=.012, bas=.62, dehors=.026, tri=9000, quoi=1, dessin=LAINE):
        """L'himation : il passe sur l'épaule gauche, traverse la poitrine en biais et entoure les hanches."""
        ev = self.P.ev

        def f(p):
            x, y, z = p[:, 0], p[:, 1], p[:, 2]
            u = y - (1.20 + x * 1.15 * np.where(z > -.02, 1, .75))           # au-dessus de la diagonale : rien
            pl = np.sin((y - x * .9) * 62 + nuage(p, 5, 3) * 5) * plis * .42 + nuage(p, 8, 9) * plis * .4
            h = np.abs(ev(p) - dehors - pl) - ep
            r = np.sqrt((x / .158) ** 2 + ((z + .008) / .130) ** 2)
            h = np.where(np.abs(x) < .2, np.minimum(h, np.abs((r - 1) * .12 - .02 - pl) - ep), h)
            l, _ = long_bras(p)
            br = est_bras(p)
            h = np.maximum(h, np.where(br, np.where(x > 0, l - .10, 1.), -9))
            h = np.maximum(h, np.maximum(u * .62, .955 - y))
            h = np.maximum(h, np.where(~br & (np.abs(x) > .215), 1., -9))
            a = np.arctan2(x, z)
            k = np.clip((.98 - y) / .33, 0, 1.4)
            rx, rz = .176 + .062 * k ** .7, .146 + .074 * k ** .7
            q = (np.sin(a * 8 + y * 9 + 1) * .010 + np.sin(a * 15 - y * 7) * .005) * np.minimum(k * 1.5, 1)
            g = np.sqrt((x / (rx + q)) ** 2 + ((z + .004) / (rz + q)) ** 2)
            g = np.abs((g - 1) * np.minimum(rx, rz) + .004) - .010
            g = np.maximum(np.maximum(g, y - 1.02), bas + .06 * np.sin(a + .9) + .010 * np.sin(a * 6) - y)
            s = np.clip(.5 + .5 * (h - g) / .03, 0, 1)
            return h + (g - h) * s - .03 * s * (1 - s)
        F = Forme().ajoute((f, np.array((-.33, bas - .1, -.28)), np.array((.36, 1.52, .28))), S if quoi else E, 0, lustre=.06)
        for k in range(1):                                          # le pan qui retombe dans le dos, sur l'épaule gauche
            for e in (-.024, .0, .024):
                F.ajoute(meche([(.120 + e, 1.43, -.06), (.112 + e, 1.33, -.150), (.105 + e, 1.15, -.175), (.10 + e * 1.4, .97, -.180)], .017, .015), S if quoi else E, .012, lustre=.06)
        self.fini(F, tri, quoi, dessin, nu=.08)

    def manteau_ouvert(self, f, c, quoi, dessin, bord=.0, tri=0):
        pass


def _revers(T, f, y0=1.16, large=.058, col=True, ep=.0065):
    """Les revers d'une veste et son col rabattu."""
    def r(p):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        k = np.clip((y - y0) / (1.42 - y0), 0, 1)
        dedans = np.maximum(x - (.010 + k * (.050 + large * np.minimum(1, (1 - k) * 4 + .45))), (.004 + k * .046) - x)
        cran = np.where((np.abs(y - 1.345) < .008) & (x > .07), .01, -9)
        h = np.maximum(np.maximum(dedans, np.maximum(y0 - y, y - 1.47)), cran)
        d = np.maximum(np.abs(y - 1.435) - .026, .0)                     # derrière la nuque
        return np.where(est_bras(p) & (y < 1.36), 1., np.where(z > -.0, h, np.maximum(d - .002, x - .105) if col else 1.))
    return T.plaque(f, r, ep, .003)


def _ouverture(y0, haut=.050, base=.0):
    """Une veste ouverte en V jusqu'à y0."""
    return lambda p: np.where((p[:, 2] > 0) & (p[:, 1] > y0), base + (p[:, 1] - y0) / (1.42 - y0) * haut - np.abs(p[:, 0]), -9)


# ------------------------------------------------------------------ le bronze
def bronze_leger(t, rang, pos):
    """Tunique de laine et de lin tissés, bandes brodées, ceinture à disque de bronze."""
    T = Tailleur(t, rang, pos)
    col = T.col_rond(.078, creux=.022)
    b = .34 if T.fem else .56
    f = T.P.etoffe(.015, manche=.17, jupe_bas=b, col=col, ampleur=.95 + .1 * T.fem, plis=.011)
    T.fini(Forme().ajoute(f, E, 0, lustre=.06), 11000, 0, UNI)
    F = Forme().ajoute(T.bande(f, b - .02, b + .042), S, 0).ajoute(T.poignets(f, .148, .2), S, 0).ajoute(T.bord_col(f, col, l=.020), S, 0)
    T.fini(F, 4600, 1, LAINE)
    T.ceinture(f, "6b4327", "c08a3e", disque=True)
    T.souliers("8a5c38", "4a2f1d", .125, "4a2f1d")
    return T.out


def bronze_chaud(t, rang, pos):
    """Manteau de laine épaisse croisé, col châle, jambes bandées de laine."""
    T = Tailleur(t, rang, pos)
    f = T.P.etoffe(.026, manche=.43, jupe_bas=.46, col=T.col_rond(.066, 1.43), plis=.013)
    T.fini(Forme().ajoute(f, E, 0, lustre=.04), 12500, 0, LAINE)

    def chale(p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        k = np.clip((y - .98) / .44, 0, 1)
        dev = np.abs(np.abs(x) - (.010 + .072 * k)) - (.020 + .012 * k)
        dev = np.where(y < .985, np.abs(x - .03) - .017, dev)
        return np.where(est_bras(p) & (y < 1.35), 1., np.where(z > 0, dev, np.maximum(np.abs(y - 1.43) - .034, np.abs(x) - .105)))
    F = Forme().ajoute(T.plaque(f, chale, .0095, .003), S, 0).ajoute(T.bande(f, .43, .505, .0075), S, 0).ajoute(T.poignets(f, .395, .45, .0075), S, 0)
    T.fini(F, 6500, 1, LAINE)
    T.ceinture(f, "6b4327", "c08a3e", disque=True)
    G = Forme().ajoute(T.P.jambes(.74, .13, .008), S, 0)
    for s in (-1, 1):
        for k in range(9):
            G.ajoute(meche(T.P.tour(G.l[0][0], (s * .122, .13 + k * .040, -.026), (s * .20, 1, .12), .11, plus=.0), .0058, .0058), S, .004)
    T.fini(G, 6500, 1, LAINE, mode="corps")
    T.souliers("7a4f30", "432a1a", .16, "c9b48e")
    return T.out


# ------------------------------------------------------------------ le fer
def fer_leger(t, rang, pos):
    """Laine à carreaux, braies serrées à la cheville, torque."""
    T = Tailleur(t, rang, pos)
    col = T.col_rond(.080, creux=.012)
    b = .22 if T.fem else .60
    f = T.P.etoffe(.015, manche=.25 if T.fem else .42, jupe_bas=b, col=col, ampleur=1. + .1 * T.fem, plis=.010)
    T.fini(Forme().ajoute(f, E, 0, lustre=.05), 12500, 0, CARREAUX)
    F = Forme().ajoute(T.bande(f, b - .02, b + .026), S, 0).ajoute(T.bord_col(f, col, l=.014), S, 0)
    if not T.fem:
        F.ajoute(T.poignets(f, .398, .44), S, 0)
    T.fini(F, 3800, 1, UNI)
    if not T.fem:
        T.fini(Forme().ajoute(T.P.jambes(.74, .095, .011, .010), S, 0), 5500, 1, LAINE, mode="corps")
    T.ceinture(f, "5e3a22", "a07a3c")
    F = Forme()                                                      # le torque
    a = np.linspace(.45, 2 * np.pi - .45, 40)
    pts = [np.array([np.sin(x) * .088, 1.418 - .030 * np.cos(x), np.cos(x) * .092 - .010]) for x in a]
    F.ajoute(meche(pts, .0088, .0088), "c59a45", .001, lustre=.75)
    for i in range(0, 39, 1):
        F.ajoute(meche([pts[i] + (0, .008, 0), (pts[i] + pts[i + 1]) / 2 + (.004 * np.sin(a[i]), 0, .008 * np.cos(a[i])), pts[i + 1] - (0, .008, 0)], .0026, .0026), "dcb768", .001, lustre=.8)
    for q in (pts[0], pts[-1]):
        F.ajoute(boule(q, .0145), "d3a94f", .002, lustre=.8)
    m = fini(F, rang, pos, .0036, 3000, 41, tag=0., nu=.04)
    T.out.append(m)
    T.souliers("70482c", "402818", .12, "402818")
    return T.out


def fer_chaud(t, rang, pos):
    """Manteau à carreaux bordé de fourrure, braies de laine, broche."""
    T = Tailleur(t, rang, pos)
    b = .50
    f = T.P.etoffe(.026, manche=.435, jupe_bas=b, col=T.col_rond(.066, 1.43), plis=.012)
    T.fini(Forme().ajoute(f, E, 0, lustre=.04), 12500, 0, CARREAUX)
    F = Forme()
    T.P.bordure(F, f[0], [np.array([np.sin(a) * (.112 + .012 * np.cos(a)), 1.452 - .052 * np.cos(a) - .012 * np.sin(a) ** 2, np.cos(a) * .108 - .012]) for a in np.linspace(.12, 2 * np.pi - .12, 25)], "8d7355", "5c4630", 210, (.022, .042), .018)
    for s in (-1, 1):
        w = np.array(J["avant.g"]) + (np.array(J["main.g"]) - np.array(J["avant.g"])) * .72
        d = _u(np.array(J["main.g"]) - np.array(J["avant.g"])) * (s, 1, 1)
        T.P.bordure(F, f[0], T.P.tour(f[0], w * (s, 1, 1), d, .09), "8d7355", "5c4630", 80, (.014, .026), .0100)
    m = fini(F, rang, pos, .0060, 6500, 42, mode="jupe", tag=0.)
    T.out.append(aux_jambes(m, rang))
    F = Forme().ajoute(T.bande(f, b - .02, b + .04, .0065), S, 0)
    F.ajoute(T.plaque(f, lambda p: np.where((p[:, 2] > 0) & ~est_bras(p) & (p[:, 1] < 1.40), np.abs(p[:, 0] - .028 - .01 * np.sin(p[:, 1] * 6)) - .013, 1.), .0065), S, 0)
    T.fini(F, 3600, 1, UNI)
    T.ceinture(f, "5e3a22", "a07a3c")
    F = Forme()
    q, n = T.P.surface(f[0], np.array((.075, 1.335, .16)))
    F.ajoute(meche([q + n * .012 + (np.sin(x) * .024, np.cos(x) * .024, 0) for x in np.linspace(.3, 6, 22)], .0052, .0052), "c59a45", .001, lustre=.8)
    F.ajoute(meche([q + n * .016 + (-.030, -.018, 0), q + n * .018 + (.032, .024, 0)], .0036, .0026), "d3a94f", .001, lustre=.8)
    T.out.append(fini(F, rang, pos, .0034, 1200, 43, tag=0., nu=.04))
    T.fini(Forme().ajoute(T.P.jambes(.74, .175, .011, .010), S, 0), 5000, 1, LAINE, mode="corps")
    T.souliers("6b4429", "3c2617", .20, "c9b48e")
    return T.out


# ------------------------------------------------------------------ l'Antiquité
def classique_leger(t, rang, pos):
    """Chiton de lin aux plis fins et manteau drapé sur l'épaule, sandales."""
    T = Tailleur(t, rang, pos)
    col = T.col_rond(.088, creux=.018)
    b = .10 if T.fem else .50
    f = T.P.etoffe(.013, manche=.13, jupe_bas=b, col=col, ampleur=.9, plis=.014)
    g = (lambda p, h=f[0]: h(p) - np.sin(np.arctan2(p[:, 0], p[:, 2]) * 34) * .0022 * (p[:, 1] < 1.30), f[1], f[2])
    T.fini(Forme().ajoute(g, E, 0, lustre=.05), 13500, 0, UNI)
    T.fini(Forme().ajoute(T.bande(f, b - .02, b + .030), S, 0), 2200, 1, UNI)
    T.drape(bas=.42 if T.fem else .66)
    F = Forme()                                                      # la fibule sur l'épaule
    q, n = T.P.surface(lambda p: T.P.ev(p) - .044, np.array((.115, 1.44, .05)))
    F.ajoute(oeuf(q, (.016, .016, .012)), "d3a94f", 0, lustre=.8)
    T.out.append(fini(F, rang, pos, .0036, 500, 44, tag=0., nu=.04))
    T.sandales()
    return T.out


def classique_chaud(t, rang, pos):
    """Tunique à manches longues et lourd manteau de laine enroulé."""
    T = Tailleur(t, rang, pos)
    col = T.col_rond(.076, creux=.010)
    b = .10 if T.fem else .40
    f = T.P.etoffe(.016, manche=.43, jupe_bas=b, col=col, ampleur=.95, plis=.013)
    T.fini(Forme().ajoute(f, E, 0, lustre=.05), 12500, 0, UNI)
    T.fini(Forme().ajoute(T.bande(f, b - .02, b + .034), S, 0).ajoute(T.poignets(f, .405, .45), S, 0), 3200, 1, UNI)
    T.drape(ep=.017, plis=.015, bas=.30 if T.fem else .52, dehors=.036, tri=10500)
    G = Forme().ajoute(T.P.jambes(.74, .155, .008), "b8a98c", 0)
    T.fini(G, 3600, mode="corps")
    T.souliers("7a4c2b", "43291a", .18, "43291a")
    return T.out


# ------------------------------------------------------------------ le Moyen Âge
def moyen_age_leger(t, rang, pos):
    """Cotte de laine serrée à la taille, chausses ; robe longue pour les femmes, et sa guimpe de lin au cou."""
    T = Tailleur(t, rang, pos)
    col = T.col_rond(.072, creux=.016)
    b = .055 if T.fem else .52
    f = T.P.etoffe(.015, manche=.44, jupe_bas=b, col=col, ampleur=1.05, plis=.011)
    T.fini(Forme().ajoute(f, E, 0, lustre=.05), 13000, 0, SERGE)
    F = Forme().ajoute(T.bord_col(f, col, l=.014), "e4dcc8", 0).ajoute(T.poignets(f, .432, .452), "e4dcc8", 0)
    for k in range(4):
        T.bouton(F, f, (0, 1.375 - k * .030, .15), "8a6a3c", .0062)
    T.fini(F, 2600, nu=.05)
    if not T.fem:
        T.fini(Forme().ajoute(T.P.jambes(.74, .105, .009, .003), S, 0), 5000, 1, SERGE, mode="corps")
    T.ceinture(f, "43291c", "a8894c", h=.015)
    F = Forme()                                                      # le bout de la ceinture qui pend, l'escarcelle
    q, n = T.P.surface(f[0], np.array((.035, .955, .2)))
    F.ajoute(meche([q + n * .008, q + n * .012 + (.004, -.08, .012), q + n * .010 + (.006, -.17, .028)], .0085, .0085), "43291c", .002, lustre=.3)
    q, n = T.P.surface(f[0], np.array((-.13, .90, .1)))
    F.ajoute(oeuf(q + n * .022, (.040, .046, .020), (0, -50, 0)), "6f4628", .004, lustre=.25).ajoute(oeuf(q + n * .030 + (0, .018, 0), (.041, .026, .018), (0, -50, 0)), "5a371f", .002, lustre=.25)
    F.ajoute(oeuf(q + n * .047 + (0, .002, 0), (.007, .007, .005)), "a8894c", .001, lustre=.7)
    T.fini(F, 1800, pas=.0044, nu=.08)
    T.souliers("4f3220", "2c1c12", .13)
    return T.out


def moyen_age_chaud(t, rang, pos):
    """Surcot de laine doublé de fourrure, manches fendues, chausses et bottes souples."""
    T = Tailleur(t, rang, pos)
    b = .075 if T.fem else .40
    f = T.P.etoffe(.027, manche=.36, jupe_bas=b, col=T.col_rond(.068, 1.43), plis=.013, ampleur=1.1)
    T.fini(Forme().ajoute(f, E, 0, lustre=.05), 13000, 0, SERGE)
    F = Forme()
    c1, c2 = "b9b0a2", "7d766c"
    T.P.bordure(F, f[0], [np.array([np.sin(a) * (.112 + .012 * np.cos(a)), 1.450 - .050 * np.cos(a) - .012 * np.sin(a) ** 2, np.cos(a) * .108 - .012]) for a in np.linspace(0, 2 * np.pi, 25)], c1, c2, 200, (.018, .034), .017)
    for s in (-1, 1):
        A, M = np.array(J["avant.g"]), np.array(J["main.g"])
        T.P.bordure(F, f[0], T.P.tour(f[0], (A + (M - A) * .42) * (s, 1, 1), _u(M - A) * (s, 1, 1), .1), c1, c2, 80, (.014, .026), .0100)
    if not T.fem:
        T.P.bordure(F, f[0], [np.array([np.sin(a) * .240, b + .012, np.cos(a) * .216 - .004]) for a in np.linspace(0, 2 * np.pi, 33)], c1, c2, 190, (.016, .030), .0105)
    T.out.append(aux_jambes(fini(F, rang, pos, .0060, 8500, 45, mode="jupe", tag=0.), rang))
    g = T.P.etoffe(.012, manche=.445, haut=1.40, bas=1.0, plis=.006)
    T.fini(Forme().ajoute((lambda p: np.where(est_bras(p) & (long_bras(p)[0] > .30), g[0](p), 1.), g[1], g[2]), S, 0), 2400, 1, SERGE, mode="corps")
    if not T.fem:
        T.fini(Forme().ajoute(T.P.jambes(.74, .27, .008, .004), S, 0), 4000, 1, SERGE, mode="corps")
    T.ceinture(f, "43291c", "a8894c", h=.017)
    T.souliers("4a2e1d", "2a1a11", .12 if T.fem else .30)
    return T.out


# ------------------------------------------------------------------ l'industrie
def _pantalon(T, quoi, dessin=SERGE, tri=6500, ep=.017, haut=.985, bas=.055):
    f = T.P.jambes(haut, bas, ep, .010)
    F = Forme().ajoute(f, S if quoi else E, 0, lustre=.05)
    T.fini(F, tri, quoi, dessin, mode="corps")
    return f


def industriel_leger(t, rang, pos):
    """Chemise, gilet boutonné, pantalon ; robe et tablier blanc pour les femmes."""
    T = Tailleur(t, rang, pos)
    if T.fem:
        col = T.col_rond(.066)
        f = T.P.etoffe(.014, manche=.44, jupe_bas=.055, col=col, ampleur=1.15, plis=.010)
        T.fini(Forme().ajoute(f, E, 0, lustre=.05), 13000, 0, SERGE)

        def tablier(p):
            x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
            jupe_ = np.maximum(x - .115 - (.96 - y) * .10, .16 - y)
            haut = np.maximum(x - .072, y - 1.29)
            bret = np.where((y > 1.27), np.abs(x - .070) - .014, 1.)
            h = np.where(y < .96, jupe_, np.minimum(haut, bret))
            dos = np.where(y > .96, np.minimum(np.abs(np.abs(x) - .070 - .0) - .014, 1.), 1.)
            taille = np.abs(y - .965) - .016
            return np.where(est_bras(p) & (y < 1.40), 1., np.minimum(np.where(z > 0, h, dos), taille))
        T.fini(Forme().ajoute(T.plaque(f, tablier, .0055, .002), "ece6d8", 0, lustre=.06), 7000)
        F = Forme().ajoute(T.bord_col(f, col, l=.020), "ece6d8", 0).ajoute(T.poignets(f, .425, .452), "ece6d8", 0)
        for e in (-1, 1):                                            # le noeud du tablier dans le dos
            q, n = T.P.surface(f[0], np.array((0, .975, -.2)))
            F.ajoute(meche([q + n * .006, q + n * .022 + (e * .045, .030, 0), q + n * .018 + (e * .075, -.004, 0), q + n * .006], .010, .008), "ece6d8", .003)
            F.ajoute(meche([q + n * .006, q + n * .012 + (e * .030, -.10, -.01), q + n * .010 + (e * .045, -.21, -.035)], .010, .009), "ece6d8", .003)
        T.fini(F, 3400)
        T.souliers("33251d", "1c1410", .15, "191210", talon=1, lustre=.45)
        return T.out
    col = T.col_rond(.066, 1.44)
    ch = T.P.etoffe(.012, manche=.435, col=col, bas=.93, ampleur=1.2, plis=.014)
    F = Forme().ajoute(ch, "e6dfcf", 0, lustre=.06).ajoute(T.bord_col(ch, T.col_rond(.064, 1.445), .0065, .022), "f0eadc", 0).ajoute(T.poignets(ch, .412, .440), "f0eadc", 0)
    T.fini(F, 8000, mode="corps")
    g = T.P.etoffe(.021, manche=-.0, haut=1.47, bas=.915, plis=.004, ouvert=_ouverture(1.20, .072, .0), col=T.col_rond(.080, 1.42))
    G = Forme().ajoute((lambda p: np.where(est_bras(p) & (long_bras(p)[0] > .02), 1., g[0](p)), g[1], g[2]), E, 0, lustre=.10)
    T.fini(G, 6500, 0, RAYURES)
    F = Forme()
    for k in range(5):
        T.bouton(F, g, (.004, 1.17 - k * .052, .16), "b08a48", .0072, .7)
    q = [T.P.surface(g[0], np.array(x))[0] + (0, 0, .004) for x in ((.004, 1.065, .16), (.035, 1.040, .16), (.072, 1.058, .14), (.092, 1.075, .12))]
    F.ajoute(meche(q, .0026, .0026), "d3a94f", .001, lustre=.85)                # la chaîne de montre
    q, n = T.P.surface(ch[0], np.array((0, 1.425, .14)))                         # le foulard noué
    for e in (-1, 1):
        F.ajoute(oeuf(q + n * .010 + (e * .030, -.004, 0), (.030, .018, .012), (0, 0, e * 14)), "7d2f28", .003, lustre=.2)
    F.ajoute(oeuf(q + n * .014, (.010, .010, .009)), "7d2f28", .002, lustre=.2)
    T.fini(F, 2600, pas=.0040, mode="corps", nu=.04)
    _pantalon(T, 1)
    T.souliers("33251d", "1c1410", .15, "191210", talon=1, lustre=.45)
    return T.out


def industriel_chaud(t, rang, pos):
    """Redingote à deux rangs de boutons, revers sombres, pantalon ou longue jupe."""
    T = Tailleur(t, rang, pos)
    f = T.P.etoffe(.027, manche=.44, jupe_bas=.46, bas=.95, plis=.007, ampleur=.95, ouvert=_ouverture(1.22, .056), col=T.col_rond(.062, 1.445))
    T.fini(Forme().ajoute(f, E, 0, lustre=.10), 12500, 0, SERGE)
    T.fini(Forme().ajoute(_revers(T, f, 1.18), S, 0).ajoute(T.poignets(f, .385, .45, .0062), S, 0), 4200, 1, LISSE)
    c = T.P.etoffe(.013, manche=-.02, haut=1.47, bas=1.12, plis=.002, col=T.col_rond(.054, 1.46))
    F = Forme().ajoute((lambda p: np.where(est_bras(p), 1., c[0](p)), c[1], c[2]), "e9e2d2", 0)
    q, n = T.P.surface(c[0], np.array((0, 1.425, .14)))
    for y, r in ((0, .026), (-.030, .032), (-.066, .034)):
        F.ajoute(oeuf(q + n * .006 + (0, y, 0), (r, .022, .013)), "6d2a26", .006, lustre=.3)
    T.fini(F, 2600, mode="corps", nu=.04)
    F = Forme()
    for k in range(5):
        for s in (-1, 1):
            T.bouton(F, f, (s * .050, 1.165 - k * .048, .18), "b08a48", .0090, .75)
    for s in (-1, 1):
        T.bouton(F, f, (s * .05, .985, -.2), "b08a48", .0090, .75)
    T.fini(F, 1500, pas=.0036, nu=.02)
    if T.fem:
        g = T.P.etoffe(.010, manche=-.02, haut=1.02, bas=.95, jupe_bas=.055, ampleur=1.0, plis=.008)
        T.fini(Forme().ajoute((lambda p: np.where(est_bras(p) & (p[:, 1] > .95), 1., np.maximum(g[0](p) + .001, p[:, 1] - .95)), g[1], g[2]), S, 0), 6500, 1, SERGE)
    else:
        _pantalon(T, 1, tri=5000, haut=.68, ep=.010, bas=.145)
    T.souliers("2b201a", "17110d", .17, "17110d", talon=1, lustre=.5)
    return T.out


# ------------------------------------------------------------------ le moderne
def moderne_leger(t, rang, pos):
    """Costume et cravate ; robe au genou, ceinture fine."""
    T = Tailleur(t, rang, pos)
    if T.fem:
        col = T.col_rond(.078, creux=.026)
        f = T.P.etoffe(.013, manche=.15, jupe_bas=.52, col=col, ampleur=.95, plis=.006)
        T.fini(Forme().ajoute(f, E, 0, lustre=.10), 11000, 0, UNI)
        T.fini(Forme().ajoute(T.bord_col(f, col, l=.020), S, 0).ajoute(T.poignets(f, .130, .17), S, 0).ajoute(T.bande(f, .945, .978, .0065), S, 0), 3400, 1, LISSE)
        T.souliers("26201e", "171210", .085, talon=1, lustre=.6)
        return T.out
    f = T.P.etoffe(.021, manche=.435, jupe_bas=.80, bas=.95, plis=.005, ampleur=.75, ouvert=_ouverture(1.15, .070), col=T.col_rond(.064, 1.44))
    T.fini(Forme().ajoute(f, E, 0, lustre=.10).ajoute(_revers(T, f, 1.13, .050), E, .001, lustre=.14), 13000, 0, SERGE)
    c = T.P.etoffe(.011, manche=.452, haut=1.47, bas=1.0, plis=.002, col=T.col_rond(.054, 1.462))
    F = Forme().ajoute((lambda p: np.where(est_bras(p) & (long_bras(p)[0] < .40), 1., c[0](p)), c[1], c[2]), "eeebe4", 0, lustre=.08)
    F.ajoute(T.bord_col(c, T.col_rond(.054, 1.462), .0062, .026), "f5f3ee", 0)
    T.fini(F, 4200, mode="corps", nu=.03)
    F = Forme()                                                      # la cravate
    q = [T.P.surface(c[0], np.array((0, y, .16))) for y in (1.425, 1.36, 1.28, 1.20, 1.13)]
    for i, (a, w) in enumerate(zip(q, (.013, .015, .019, .023, .024))):
        if i:
            for u in np.linspace(0, 1, 5):
                b = q[i - 1][0] * (1 - u) + a[0] * u
                w0 = (.013, .015, .019, .023, .024)[i - 1] * (1 - u) + w * u
                F.ajoute(oeuf(b + a[1] * .010, (w0 * 1.25, .014, .009)), S, .003, lustre=.3)
    F.ajoute(oeuf(q[0][0] + q[0][1] * .014, (.021, .017, .012)), S, .002, lustre=.3)
    T.fini(F, 1300, 1, LISSE, pas=.0036, mode="corps", nu=.03)
    F = Forme()
    for y in (1.10, 1.03):
        T.bouton(F, f, (.008, y, .18), "1c1a1a", .0085, .5)
    T.fini(F, 300, pas=.0036, nu=.02)
    _pantalon(T, 0, tri=6000, ep=.015, haut=.93)
    T.souliers("241a15", "14100d", .10, "14100d", talon=1, lustre=.65)
    return T.out


def moderne_chaud(t, rang, pos):
    """Pardessus de laine, écharpe, pantalon."""
    T = Tailleur(t, rang, pos)
    f = T.P.etoffe(.030, manche=.44, jupe_bas=.44, bas=.95, plis=.007, ampleur=.95, ouvert=_ouverture(1.24, .050), col=T.col_rond(.062, 1.45))
    T.fini(Forme().ajoute(f, E, 0, lustre=.07).ajoute(_revers(T, f, 1.20, .062, ep=.0080), E, .001, lustre=.07), 13500, 0, LAINE)
    F = Forme()                                                      # l'écharpe, un tour et deux pans
    F.ajoute(meche([np.array([np.sin(a) * .088, 1.448 - .026 * np.cos(a), np.cos(a) * .092 - .012]) for a in np.linspace(0, 2 * np.pi, 29)], .024, .024), S, .006)
    F.ajoute(meche([np.array([np.sin(a) * .080, 1.476 - .022 * np.cos(a), np.cos(a) * .082 - .012]) for a in np.linspace(0, 2 * np.pi, 29)], .018, .018), S, .006)
    for x0, l in ((-.022, 1.13), (.020, 1.19)):
        y = np.linspace(1.42, l, 6)
        for e in (-.012, .012):
            F.ajoute(meche([T.P.surface(lambda p: f[0](np.where([[0, 1, 1]], p, p)) , np.array((x0 + e, v, .19)))[0] * (0, 1, 1) + (x0 + e, 0, .010) for v in y], .0125, .0125), S, .006)
    T.fini(F, 4200, 1, LAINE, pas=.0052, mode="corps", nu=.05)
    F = Forme()
    for k in range(4):
        T.bouton(F, f, (.012, 1.16 - k * .095, .2), "3a2c22", .0105, .4)
    T.fini(F, 700, pas=.0040, nu=.02)
    if T.fem:
        T.fini(Forme().ajoute(T.P.jambes(.74, .175, .005, .0), "3b3230", 0, lustre=.2), 3600, mode="corps", nu=.03)
    else:
        _pantalon(T, 1, tri=4800, ep=.010, haut=.68, bas=.125)
    T.souliers("2b1e17", "17110d", .20 if T.fem else .15, "17110d", talon=1, lustre=.55)
    return T.out


# ------------------------------------------------------------------ le futur
def _liseres(T, f, lignes, r=.0042):
    F = Forme()
    for l in lignes:
        F.ajoute(T.ligne(f, l, r, .002), "7fe6f2", .001, lustre=.4)
    m = fini(F, T.rang, T.pos, .0036, 2600, 46, tag=0., nu=0., mode="jupe")
    m["ao"][:] = 1.
    T.out.append(etoffe(m, 2, LISSE))


def futur_leger(t, rang, pos):
    """Combinaison ajustée, empiècements aux épaules et aux flancs, liseré qui luit."""
    T = Tailleur(t, rang, pos)
    f = T.P.etoffe(.012, manche=.450, haut=1.485, bas=.90, plis=.003, ampleur=.35, col=T.col_rond(.052, 1.478))
    T.fini(Forme().ajoute(f, E, 0, lustre=.22), 9500, 0, LISSE, mode="corps", nu=.03)
    j = T.P.jambes(.96, .215, .010, .003)
    T.fini(Forme().ajoute(j, E, 0, lustre=.22), 5500, 0, LISSE, mode="corps", nu=.03)

    def epaules(p):
        l, _ = long_bras(p)
        x, y = np.abs(p[:, 0]), p[:, 1]
        return np.where(est_bras(p), l - .15 - .02 * np.sin(np.arctan2(p[:, 2], p[:, 1] - 1.2) * 2), np.where(y > 1.0, np.minimum(np.maximum(1.335 - y + (x - .07) * -.5, .052 - x), np.where(y < 1.33, .128 - x, 1.)), 1.))
    F = Forme().ajoute(T.plaque(f, epaules, .0060, .001), S, 0, lustre=.25).ajoute(T.poignets(f, .40, .455, .0062), S, 0, lustre=.25)
    T.fini(F, 5200, 1, LISSE, mode="corps", nu=.03)
    T.fini(Forme().ajoute(T.plaque(j, lambda p: np.maximum(np.abs(np.abs(p[:, 0]) - .19) - .034, np.maximum(p[:, 1] - .90, .30 - p[:, 1])), .0050, .001), S, 0, lustre=.25), 1800, 1, LISSE, mode="corps", nu=.03)
    T.ceinture(f, "d9dde2", "9fb0bd", h=.017)
    _liseres(T, f, [[(0, y, .16) for y in np.linspace(1.42, 1.0, 14)]] + [[(s * (.055 + .06 * u), 1.405 - .07 * u - .0 * u, .14) for u in np.linspace(0, 1.05, 8)] for s in (-1, 1)])
    T.souliers("dfe3e8", "7d8894", .24, None, lustre=.45)
    return T.out


def futur_chaud(t, rang, pos):
    """Blouson gonflé à bourrelets, col montant, fermeture qui luit."""
    T = Tailleur(t, rang, pos)
    b = T.P.etoffe(.030, manche=.440, haut=1.50, bas=.90, plis=.003, ampleur=.8, jupe_bas=.84, col=T.col_rond(.064, 1.485))

    def f(p):
        l, _ = long_bras(p)
        k = np.where(est_bras(p), l / .068, (p[:, 1] - .86) / .070)
        return b[0](p) - np.abs(np.sin(k * np.pi)) ** .6 * .014 + .006
    g = (f, b[1] - .02, b[2] + .02)
    T.fini(Forme().ajoute(g, E, 0, lustre=.35), 14000, 0, LISSE, nu=.03)

    def pieces(p):
        x, y = np.abs(p[:, 0]), p[:, 1]
        return np.where(est_bras(p), 1., np.maximum(1.33 - y, .0) - .004)
    T.fini(Forme().ajoute(T.plaque(g, pieces, .0045, .001), S, 0, lustre=.35).ajoute(T.poignets(g, .408, .445, .0062), S, 0, lustre=.3), 4800, 1, LISSE, nu=.03)
    _liseres(T, g, [[(0, y, .20) for y in np.linspace(1.45, .87, 22)]], .0052)
    j = T.P.jambes(.90, .255, .013, .006)
    T.fini(Forme().ajoute(j, S, 0, lustre=.18), 4800, 1, SERGE, mode="corps", nu=.04)
    T.souliers("dfe3e8", "7d8894", .28, "9fb0bd", lustre=.4)
    return T.out


habits.HABITS = {f"{e}_{c}": globals()[f"{e}_{c}"] for e in ("bronze", "fer", "classique", "moyen_age", "industriel", "moderne", "futur") for c in ("leger", "chaud")}

if __name__ == "__main__":
    d, noms = sys.argv[1], sys.argv[2:] or list(habits.HABITS)
    qui = os.environ.get("QUI", "homme,femme,enfant").split(",")
    with Pool(int(os.environ.get("N", 4))) as p:
        for r in p.imap_unordered(habits.un, [(n, q, d) for n in noms for q in qui], 1):
            print(*r, flush=True)
