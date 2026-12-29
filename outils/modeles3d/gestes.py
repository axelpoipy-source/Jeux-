"""Les gestes d'une personne : chaque instant dit où vont le bassin, les pieds et les mains ; les coudes et les genoux
se plient d'eux-mêmes. Les pieds posés ne glissent pas."""
import numpy as np
from scipy.spatial.transform import Rotation
from argile import tourner
from glb import quat
from humain import squelette, _u, APPOINT, PANS, pan, evase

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
                 mains=None, coudes=None, pieds=None, genoux=None, plante=None, poing=None, bras=None):
        self.__dict__.update(locals())

    def resout(self):
        G, P = {}, {}
        G["bassin"], P["bassin"] = tourner(*self.rot), POS["bassin"] + self.bassin
        for n in ("ventre", "torse", "cou", "tete"):
            p = PAR[n]
            G[n] = G[p] @ tourner(*getattr(self, n))
            P[n] = P[p] + G[p] @ (POS[n] - POS[p])
        for c, s in (("g", 1), ("d", -1)):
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
                P[b], P[m] = plie(P[a], but, L(a, b), L(b, m), ver)
            ch = lambda u, v: np.cross(u, v)
            pl0 = ch(POS[b] - POS[a], POS[m] - POS[b])
            pl = ch(P[b] - P[a], P[m] - P[b])
            if np.linalg.norm(pl) < 1e-5:
                pl = pl0
            G[a] = repere(P[b] - P[a], pl) @ repere(POS[b] - POS[a], pl0).T
            G[b] = repere(P[m] - P[b], pl) @ repere(POS[m] - POS[b], pl0).T
            G[m] = G[b] @ (tourner(*self.poing[c]) if self.poing else np.eye(3))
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
            libre = d.min(1) > .018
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


def pas(u, foulee, pose, leve, ecart=.085):
    """Un pied : posé il recule avec le sol, levé il revient. -> (x, y, z, inclinaison)."""
    u %= 1
    if u < pose:
        k = u / pose
        z = foulee * pose * (.5 - k)
        inc = -18 * max(0, 1 - k * 6) + 48 * max(0, (k - .68) / .32) ** 1.6
        y = Y + .115 * max(0, (k - .68) / .32) ** 1.6 + .02 * max(0, 1 - k * 6)
    else:
        k = (u - pose) / (1 - pose)
        e = k * k * (3 - 2 * k)
        z = foulee * pose * (-.5 + e)
        y = Y + .115 * (1 - k) ** 2 + leve * np.sin(np.pi * k) ** 1.2 + .02 * k ** 4
        inc = 48 * (1 - k) ** 1.5 - 18 * k ** 3 + 25 * np.sin(np.pi * k)
    return ecart, y, z - .02, inc


def allure(foulee, pose, leve, rebond, penche, bras, abaisse, balance, coude):
    def f(t):
        g, d = pas(t, foulee, pose, leve), pas(t + .5, foulee, pose, leve)
        dy = -abaisse + rebond * C(2 * (t - pose * .5) + (.5 if pose < .5 else 0))
        tw = 9 * C(t)
        m = {}
        for c, ph in (("g", 0), ("d", .5)):
            q = -C(t + ph - .03)                       # le bras va à l'opposé de la jambe du même côté
            m[c] = (4 + balance * q, 7 + 4 * bras, coude[0] + coude[1] * (.5 + .5 * -C(t + ph - .09)), 12 + 14 * bras)
        return Pose((S(t) * .018, dy, 0), (penche * .35, tw * .7, S(t) * 2.5), (penche * .35, -tw * .7, -S(t) * 2), (penche * .4, -tw * 1.1, -S(t) * 1),
                    (-penche * .4, tw * .5, 0), (-penche * .5 + 2 * C(2 * t), tw * .5, 0), None, None,
                    {"g": (*g, 6), "d": (-d[0], *d[1:], -6)}, bras=m)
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


ANIMS = {
    "repos": (repos, 4.0),
    "marche": (allure(1.45, .60, .07, .022, 4, .2, .03, 25, (10, 24)), 1.0),        # un tour = 1,45 m
    "course": (allure(2.9, .36, .20, .045, 13, 1.0, .055, 38, (72, 30)), .62),            # un tour = 2,9 m
    "assis": (assis, 5.0),
}


def tous():
    return {n: film(f, d) for n, (f, d) in ANIMS.items()}
