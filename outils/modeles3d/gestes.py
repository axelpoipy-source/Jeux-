"""Les gestes d'une personne : chaque instant dit où vont le bassin, les pieds et les mains ; les coudes et les genoux
se plient d'eux-mêmes. Les pieds posés ne glissent pas."""
import numpy as np
from scipy.spatial.transform import Rotation
from argile import tourner
from glb import quat
from humain import squelette, _u, APPOINT, PANS, pan, evase, MAIN_D, MAIN_L, PRISE

NOMS, PAR, POS, SEG = squelette()
FIN = {n: b for n, _, b in SEG}
L = lambda a, b: np.linalg.norm(POS[a] - POS[b])


def arc(a, b):
    """Plus courte rotation de la direction a vers b."""
    a, b = _u(a), _u(b)
    v, c = np.cross(a, b), a @ b
    if c < -.9999:
        return tourner(180, 0, 0)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def repere(axe, cote):
    """Repère dont l'axe est exact et le côté au plus près."""
    a = _u(axe)
    c = _u(np.asarray(cote) - a * (np.asarray(cote) @ a))
    return np.stack([c, a, np.cross(c, a)], 1)


def plie(o, but, l1, l2, vers):
    """Articulation du milieu d'un membre qui va de o à but, pliée du côté « vers »."""
    d = but - o
    n = min(np.linalg.norm(d), (l1 + l2) * .9985)
    d = _u(d)
    x = (l1 ** 2 - l2 ** 2 + n ** 2) / (2 * n)
    h = np.sqrt(max(l1 ** 2 - x ** 2, 0))
    c = _u(np.asarray(vers, float) - d * (np.asarray(vers, float) @ d))
    return o + d * x + c * h, o + d * n


class Pose:
    """bassin (décalage, angles), dos et tête (angles), mains et pieds (points du modèle)."""

    def __init__(self, bassin=(0, 0, 0), rot=(0, 0, 0), ventre=(0, 0, 0), torse=(0, 0, 0), cou=(0, 0, 0), tete=(0, 0, 0),
                 mains=None, coudes=None, pieds=None, genoux=None, plante=None, poing=None, bras=None, outil=None, deux=None, doigts=None, couche=None, ample=.018):
        self.__dict__.update(locals())

    def _serre(self, G, P, c, s):
        """La main tient son outil dans la direction voulue : l'avant-bras tourne de moitié, le poignet fait le reste."""
        b, m = f"avant.{c}", f"main.{c}"
        d0, l0 = MAIN_D * (s, 1, 1), MAIN_L * (s, 1, 1)
        D, f = _u(self.outil[c]), _u(P[m] - P[b])
        p, q = G[b] @ l0, D - f * (D @ f)
        p = p - f * (p @ f)
        if np.linalg.norm(q) > .08:
            tw = np.arctan2(np.cross(p, q) @ f, p @ q) * .5 * min(1, np.linalg.norm(q) / .4)
            G[b] = Rotation.from_rotvec(f * tw).as_matrix() @ G[b]
        G[m] = repere(D, f + np.array([0, -.35, -.10])) @ repere(l0, d0).T

    def resout(self):
        G, P = {}, {}
        G["bassin"], P["bassin"] = tourner(*self.rot), POS["bassin"] + self.bassin
        for n in ("ventre", "torse", "cou", "tete"):
            p = PAR[n]
            G[n] = G[p] @ tourner(*getattr(self, n))
            P[n] = P[p] + G[p] @ (POS[n] - POS[p])
        for c, s in (("d", -1), ("g", 1)):
            # bras
            a, b, m = f"bras.{c}", f"avant.{c}", f"main.{c}"
            P[a] = P["torse"] + G["torse"] @ (POS[a] - POS["torse"])
            if self.bras:                     # angles : vers l'avant, vers le dehors, pli du coude, avant-bras vers le dedans
                av, de, pl, tw = self.bras[c]
                r = G["torse"] @ tourner(0, 0, s * de) @ tourner(-av, 0, 0) @ tourner(0, -s * tw, 0)
                P[b] = P[a] + r @ (0, -L(a, b), 0)
                P[m] = P[b] + r @ tourner(-max(pl, 4), 0, 0) @ (0, -L(b, m), 0)
            else:
                but = np.array(self.mains[c], float)
                ver = self.coudes[c] if self.coudes else (s * .5, -.2, -1)
                if self.deux is not None and c == "g":        # la seconde main vient sur le même manche
                    t = P["main.d"] + G["main.d"] @ (PRISE * (-1, 1, 1)) + _u(self.outil["d"]) * self.deux
                    but = t - PRISE
                P[b], P[m] = plie(P[a], but, L(a, b), L(b, m), ver)
            ch = lambda u, v: np.cross(u, v)
            pl0 = ch(POS[b] - POS[a], POS[m] - POS[b])
            pl = ch(P[b] - P[a], P[m] - P[b])
            if np.linalg.norm(pl) < 1e-5:
                pl = pl0
            G[a] = repere(P[b] - P[a], pl) @ repere(POS[b] - POS[a], pl0).T
            G[b] = repere(P[m] - P[b], pl) @ repere(POS[m] - POS[b], pl0).T
            G[m] = G[b] @ (tourner(*self.poing[c]) if self.poing else np.eye(3))
            if self.outil and c in self.outil:
                self._serre(G, P, c, s)
                if self.deux is not None and c == "g":
                    for _ in range(4):
                        P[b], P[m] = plie(P[a], t - G[m] @ PRISE, L(a, b), L(b, m), ver)
                        pl = np.cross(P[b] - P[a], P[m] - P[b])
                        G[a] = repere(P[b] - P[a], pl) @ repere(POS[b] - POS[a], pl0).T
                        G[b] = repere(P[m] - P[b], pl) @ repere(POS[m] - POS[b], pl0).T
                        self._serre(G, P, c, s)
            # les doigts : 0 ouverts, 1 serrés autour d'un manche
            k = (self.doigts or {}).get(c, .16)
            ax = np.cross(MAIN_D * (s, 1, 1), (-.76 * s, -.65, 0))
            G[f"doigts.{c}"] = G[m] @ Rotation.from_rotvec(_u(ax) * np.radians(82 * k)).as_matrix()
            G[f"bouts.{c}"] = G[f"doigts.{c}"] @ Rotation.from_rotvec(_u(ax) * np.radians(95 * k)).as_matrix()
            # jambe
            a, b, m, o = f"cuisse.{c}", f"tibia.{c}", f"pied.{c}", f"orteils.{c}"
            P[a] = P["bassin"] + G["bassin"] @ (POS[a] - POS["bassin"])
            px, py, pz, inc, lac = self.pieds[c]                    # point de la cheville au sol, inclinaison, lacet
            che = np.array([px, py, pz], float)
            P[b], P[m] = plie(P[a], che, L(a, b), L(b, m), self.genoux[c] if self.genoux else (s * .12, 0, 1))
            cote = np.array([1., 0, 0])
            G[a] = repere(P[b] - P[a], cote) @ repere(POS[b] - POS[a], cote).T
            G[b] = repere(P[m] - P[b], cote) @ repere(POS[m] - POS[b], cote).T
            G[m] = tourner(inc, lac, 0)
            G[o] = G[m] @ tourner(-max(0, inc) * .8, 0, 0)
            for ap, (n, _) in APPOINT.items():
                q, o = f"{n}.{c}", PAR[f"{n}.{c}"]
                G[f"{ap}.{c}"] = G[o] @ Rotation.from_rotvec(Rotation.from_matrix(G[o].T @ G[q]).as_rotvec() * .5).as_matrix()
        self._pans(G, P)
        if self.couche:                       # le corps entier bascule sur le côté
            y, R = self.couche[0], tourner(0, 0, self.couche[1])
            G = {n: R @ g for n, g in G.items()}
            P["bassin"] = np.array([self.couche[2] if len(self.couche) > 2 else 0, y, self.couche[3] if len(self.couche) > 2 else 0])
        return {n: (G[PAR[n]].T @ G[n] if PAR[n] else G[n]) for n in NOMS}, P["bassin"]

    def _pans(self, G, P):
        """Chaque pan pend, et s'écarte juste assez pour que la jambe ne le touche jamais."""
        G0, bas = G["bassin"], G["bassin"].T @ np.array([0, -1., 0])
        jambes = [(G0.T @ (P[f"cuisse.{c}"] - P["bassin"]), G0.T @ (P[f"tibia.{c}"] - P["bassin"]), G0.T @ (P[f"pied.{c}"] - P["bassin"])) for c in "gd"]
        A = np.radians(np.arange(-6, 160, 2.))
        l = np.linspace(.15, .34, 7)
        for k in range(PANS):
            o, dehors = pan(k)
            o = o - POS["bassin"]
            pts = o + l[None, :, None] * (np.sin(A)[:, None, None] * dehors - np.cos(A)[:, None, None] * np.array([0, 1., 0]))
            d = np.full(pts.shape[:2], 9.)
            for h, g, p in jambes:
                for u, v, r0, r1 in ((h, g, .084, .060), (g, p, .058, .048)):
                    w = v - u
                    t = np.clip((pts - u) @ w / (w @ w), 0, 1)
                    d = np.minimum(d, np.linalg.norm(pts - u - t[..., None] * w, axis=-1) - (r0 + (r1 - r0) * t))
            libre = d.min(1) > self.ample
            # le plus petit angle à partir duquel le pan reste dégagé
            mauvais = np.where(~libre)[0]
            i = mauvais.max() + 1 if len(mauvais) else 0
            pend = np.degrees(np.arctan2(bas @ dehors, -bas[1]))      # penché, le pan pend droit vers le sol
            self.angles = getattr(self, "angles", {})
            self.angles[k] = max(np.degrees(A[min(i, len(A) - 1)]) - evase(k) if i else -4, min(pend, 40) * .6 - 3)
        for k in range(PANS):
            G[f"jupe.{k}"] = G0


def film(f, duree, ips=30):
    n = int(round(duree * ips)) + 1
    t = np.arange(n) / ips
    rots, pos, ang = {k: [] for k in NOMS}, [], []
    for i in range(n):
        p = f(t[i] / duree)
        r, b = p.resout()
        ang.append([p.angles[k] for k in range(PANS)])
        for k in NOMS:
            q = quat(r[k])
            if rots[k] and rots[k][-1] @ q < 0:
                q = -q
            rots[k].append(q)
        pos.append(b)
    # l'étoffe ne saute pas : chaque pan garde un peu de ce qu'il vient de faire, et ses voisins l'entraînent
    a = np.array(ang)
    v = np.maximum(a, .6 * a + .2 * np.roll(a, 1, 1) + .2 * np.roll(a, -1, 1))
    w = v[:-1].copy()
    m = max(1, int(round(.10 * ips)))
    haut = np.max([np.roll(w, d, 0) for d in range(-m // 2, m // 2 + 1)], axis=0)
    lent = np.mean([np.roll(haut, d, 0) for d in range(-m // 2, m // 2 + 1)], axis=0)
    v = np.vstack([lent, lent[:1]])
    for k in range(PANS):
        ax = np.cross(np.array([0, -1., 0]), pan(k)[1])
        rots[f"jupe.{k}"] = [quat(Rotation.from_rotvec(ax * np.radians(x)).as_matrix()) for x in v[:, k]]
    return t, {k: np.array(v) for k, v in rots.items()}, {"bassin": np.array(pos)}


S = lambda x: np.sin(2 * np.pi * x)
C = lambda x: np.cos(2 * np.pi * x)
Y = POS["pied.g"][1]


TALON, BOULE = .055, .125                 # distance de la cheville au talon et à la plante, sur la semelle


def doux(k):
    return k * k * k * (k * (6 * k - 15) + 10)


def roule(z, inc):
    """La cheville quand le pied, posé à plat en z, a roulé de inc degrés : sur le talon (inc < 0) ou sur la plante."""
    a = np.radians(inc)
    q = BOULE if inc > 0 else -TALON
    # la cheville tourne autour du point d'appui
    dy, dz = Y, -q
    return z + q + dz * np.cos(a) + dy * np.sin(a), dy * np.cos(a) - dz * np.sin(a)


def pas(u, foulee, pose, leve, talon, pousse, avance=.0):
    """Un pied : il attaque du talon, se pose à plat, roule sur la plante et pousse ; levé, il pend un peu, passe près du
    sol et se retend. -> (hauteur, avant, inclinaison)."""
    u %= 1
    def appui(k):
        inc = -talon * max(0, 1 - k / .16) ** 1.5 + pousse * max(0, (k - .52) / .48) ** 1.9
        z, y = roule(foulee * pose * (.5 - k) + avance, inc)
        return y, z, inc
    if u < pose:
        return appui(u / pose)
    k = (u - pose) / (1 - pose)
    (y0, z0, i0), (y1, z1, i1) = appui(1.), appui(0.)
    # il quitte le sol avec sa vitesse et revient avec celle du sol : ni à-coup, ni arrêt
    v = -foulee * (1 - pose)
    h = lambda a, b, c, d: (2 * k ** 3 - 3 * k ** 2 + 1) * a + (k ** 3 - 2 * k ** 2 + k) * c + (3 * k ** 2 - 2 * k ** 3) * b + (k ** 3 - k ** 2) * d
    z = h(z0, z1, v * .25, v * .55)
    y = h(y0, y1, .10, -.03) + leve * np.sin(np.pi * k ** .75) ** 1.5
    inc = i0 * (1 - doux(min(1, k / .75))) + i1 * doux(max(0, (k - .45) / .55)) + 14 * np.sin(np.pi * min(1, k / .7)) * (i0 > 30)
    return y, z, inc


def allure(v):
    """La démarche à v mètres par seconde, d'un seul tenant de la flânerie au sprint : à chaque vitesse sa longueur de pas,
    comme dans la vraie vie (un pas de marche ordinaire : 0,8 m). Un tour = deux pas, en une seconde du modèle ; le jeu
    joue ces tours au rythme vitesse / foulée et passe de l'un à l'autre au même instant du pas."""
    R = {k: float(np.interp(v, REGLE["v"], l)) for k, l in REGLE.items()}
    foulee, pose, haut = R["foulee"], R["pose"], R["rebond"]
    sens = haut / .03                         # à la marche, le corps est au plus haut sur la jambe d'appui ; à la course, au plus bas
    def f(t):
        a = (foulee, pose, R["leve"], R["talon"], R["pousse"], R["avance"])
        g, d = pas(t, *a), pas(t + .5, *a)
        s = pose / 2
        dy = -R["bas"] + haut * (C(2 * (t - s)) + .16 * C(4 * (t - s) + .1))
        appui = C(t - s - .02)                           # +1 : tout le poids sur la jambe gauche
        tw = -C(t + .02)                                 # le bassin avance avec la jambe qui se pose
        hanche, epaule, penche, cambre, c0, c1 = (R[k] for k in ("hanche", "epaule", "penche", "cambre", "coude", "plus"))
        bs = {}
        for c, ph, k in (("g", 0, 1.), ("d", .5, .93)):
            q = -C(t + ph - .05)                         # le bras suit la jambe opposée, un rien en retard
            e = -C(t + ph - .13)                         # l'avant-bras traîne derrière le bras
            bs[c] = (5 + (R["avant"] if q > 0 else R["arriere"]) * q * k, 8, c0 + c1 * (.5 + .5 * e) ** 1.4, 16 + c1 * .25 * (.5 + .5 * e))
        tete = 1.2 * sens * C(2 * (t - s) + .5)
        return Pose((appui * R["deport"], dy, R["devant"] + .012 * sens * S(2 * (t - s))), (penche * cambre, tw * hanche, appui * 3.6), (penche * (.7 - cambre) + 1.2 * sens * C(2 * (t - s) + .4), -tw * hanche * .8, -appui * 2.6),
                    (penche * .5, -tw * epaule, -appui * 1.8), (-penche * .4, tw * epaule * .5, appui * .4), (-penche * .45 + tete, tw * (epaule * .5 - hanche * .2), appui * .4), None, None,
                    {"g": (R["ecart"], *g, 7), "d": (-R["ecart"], *d, -7)}, bras=bs, poing={"g": (-6 - 5 * C(t - .2), 0, 0), "d": (-6 + 5 * C(t - .2), 0, 0)})
    f.R = R
    return f


def repos(t):
    r = S(t)
    return Pose((.018 * S(t), -.018 + .004 * r, 0), (0, 4, 1.2 * S(t)), (2 + .8 * r, 0, -1.2 * S(t)), (-1 + 1.2 * r, -3, 0), (3, 2, 0), (-1 - .8 * r, 7 * S(t) , 0),
                None, None,
                {"g": (.14, Y, .05, 0, 14), "d": (-.13, Y, -.05, 0, -16)}, {"g": (.35, 0, 1), "d": (-.3, 0, 1)}, bras={"g": (3 + r, 9, 13 + r, 14), "d": (5 + r, 9, 16 - r, 14)})


def assis(t):
    """Au bord du feu, à genoux, assis sur les talons, les mains vers la flamme."""
    r = S(t)
    return Pose((0, -.625 + .003 * r, -.12), (4, 0, 0), (9 + r, 0, 0), (8 + r, 0, 0), (-6, 0, 0), (-4 + 3 * C(t), 9 * S(t), 0),
                {"g": (.12 + .012 * S(2 * t), .74 + .012 * C(t), .38), "d": (-.12 + .012 * S(2 * t + .2), .74 - .012 * C(t), .38)}, {"g": (.7, -1, -.1), "d": (-.7, -1, -.1)},
                {"g": (.10, .075, -.235, 78, 6), "d": (-.10, .075, -.235, 78, -6)}, {"g": (.28, -.25, 1), "d": (-.28, -.25, 1)})


# Les réglages de la démarche selon la vitesse (m/s). foulee : deux pas, en mètres. pose : part du tour où le pied est à terre.
REGLE = {
    "v":       (.35, .80, 1.25, 1.70, 2.05, 2.50, 3.40, 5.70),
    "foulee":  (.72, 1.12, 1.42, 1.66, 1.80, 1.92, 2.48, 3.68),
    "pose":    (.72, .67, .63, .595, .55, .42, .33, .24),
    "leve":    (.022, .028, .032, .036, .05, .10, .17, .30),
    "talon":   (8, 14, 18, 20, 16, 7, 4, 0),
    "pousse":  (30, 44, 54, 60, 60, 58, 62, 68),
    "bas":     (.026, .050, .076, .096, .094, .066, .058, .076),
    "rebond":  (.008, .014, .020, .025, .014, -.020, -.030, -.038),
    "penche":  (3, 4.5, 6, 7.5, 9.5, 12, 15, 20),
    "ecart":   (.078, .073, .070, .068, .066, .062, .058, .046),
    "hanche":  (4, 6, 8, 9, 10, 10, 11, 13),
    "epaule":  (5, 8, 11, 13, 13, 14, 15, 18),
    "arriere": (9, 17, 24, 30, 32, 34, 38, 56),
    "avant":   (10, 19, 26, 32, 30, 27, 27, 38),
    "coude":   (13, 15, 17, 20, 33, 56, 76, 90),
    "plus":    (6, 13, 20, 26, 26, 24, 22, 24),
    "deport":  (.034, .032, .029, .026, .022, .016, .012, .008),
    "avance":  (0, .008, .01, .008, -.02, -.09, -.12, -.145),
    "cambre":  (.36, .36, .36, .36, .32, .27, .24, .22),
    "devant":  (0, 0, 0, 0, .008, .02, .03, .05),
}
VITESSES = (.35, .80, 1.25, 1.70, 2.05, 2.28, 2.50, 2.95, 3.40, 4.40, 5.70)
va = lambda v: "va_%d" % round(v * 100)
ANIMS = {
    "repos": (repos, 4.0),
    "assis": (assis, 5.0),
    **{va(v): (allure(v), 1.0) for v in VITESSES},
}


def allures():
    """Pour le jeu (data/vue3d_allures.json) : les vitesses et la longueur de deux pas à chacune."""
    return {"tours": [va(v) for v in VITESSES], "vitesses": list(VITESSES), "foulees": [round(float(np.interp(v, REGLE["v"], REGLE["foulee"])), 3) for v in VITESSES]}


def controle():
    """Le pied à terre va-t-il juste à la vitesse du sol ? L'écart le plus grand (mm) par allure, et la jambe trop courte."""
    for v in VITESSES:
        f = allure(v)
        pire = trop = 0.
        for t in np.linspace(0, 1, 60, endpoint=False):
            p = f(t)
            G, P = {}, {}
            hx = {}
            G0 = tourner(*p.rot); b0 = POS["bassin"] + p.bassin
            for c in "gd":
                h = b0 + G0 @ (POS[f"cuisse.{c}"] - POS["bassin"])
                l = L(f"cuisse.{c}", f"tibia.{c}") + L(f"tibia.{c}", f"pied.{c}")
                q = np.array(p.pieds[c][:3])
                m = (np.linalg.norm(q - h) - l * .9985) * 1000
                u = (t + (.5 if c == "d" else 0)) % 1
                if u < f.R["pose"]:
                    pire = max(pire, m)
                trop = max(trop, m)
        print(f"{v:.2f} m/s : pas {f.R['foulee'] / 2:.2f} m, {v / f.R['foulee'] * 120:.0f} pas/min, glisse {pire:.0f} mm, jambe {trop:.0f} mm")


def tous():
    from gestes_travail import TRAVAIL
    return {n: film(f, d) for n, (f, d) in {**ANIMS, **TRAVAIL}.items()}
