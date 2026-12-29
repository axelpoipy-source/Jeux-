"""Les gestes d'une personne : chaque instant dit où vont le bassin, les pieds et les mains ; les coudes et les genoux
se plient d'eux-mêmes. Les pieds posés ne glissent pas."""
import numpy as np
from scipy.spatial.transform import Rotation
from argile import tourner
from glb import quat
from humain import squelette, _u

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
                 mains=None, coudes=None, pieds=None, genoux=None, plante=None, poing=None):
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
            G[f"pli.{c}"] = G["bassin"] @ Rotation.from_rotvec(Rotation.from_matrix(G["bassin"].T @ G[f"cuisse.{c}"]).as_rotvec() * .5).as_matrix()
        return {n: (G[PAR[n]].T @ G[n] if PAR[n] else G[n]) for n in NOMS}, P["bassin"]


def film(f, duree, ips=30):
    n = int(round(duree * ips)) + 1
    t = np.arange(n) / ips
    rots, pos = {k: [] for k in NOMS}, []
    for i in range(n):
        r, b = f(t[i] / duree).resout()
        for k in NOMS:
            q = quat(r[k])
            if rots[k] and rots[k][-1] @ q < 0:
                q = -q
            rots[k].append(q)
        pos.append(b)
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


def allure(foulee, pose, leve, rebond, penche, bras, abaisse):
    def f(t):
        g, d = pas(t, foulee, pose, leve), pas(t + .5, foulee, pose, leve)
        dy = -abaisse + rebond * C(2 * (t - pose * .5) + (.5 if pose < .5 else 0))
        tw = 9 * C(t)
        m = {}
        for c, s, ph in (("g", 1, 0), ("d", -1, .5)):
            q = C(t + ph)                       # le bras va à l'opposé de la jambe du même côté
            m[c] = (s * (.27 - .05 * bras * max(0, -q)), 1.02 + .20 * bras * (.45 - .55 * q) + dy, -.02 - q * .30 * bras + .10 * bras)
        return Pose((S(t) * .018, dy, 0), (penche * .35, tw * .7, S(t) * 2.5), (penche * .35, -tw * .7, -S(t) * 2), (penche * .4, -tw * 1.1, -S(t) * 1),
                    (-penche * .4, tw * .5, 0), (-penche * .5 + 2 * C(2 * t), tw * .5, 0), m, None,
                    {"g": (*g, 6), "d": (-d[0], *d[1:], -6)})
    return f


def repos(t):
    r = S(t)
    return Pose((.018 * S(t), -.018 + .004 * r, 0), (0, 4, 1.2 * S(t)), (2 + .8 * r, 0, -1.2 * S(t)), (-1 + 1.2 * r, -3, 0), (3, 2, 0), (-1 - .8 * r, 7 * S(t) , 0),
                {"g": (.285, .885 + .006 * r, .045), "d": (-.285, .885 + .006 * r, .055)}, None,
                {"g": (.14, Y, .05, 0, 14), "d": (-.13, Y, -.05, 0, -16)}, {"g": (.35, 0, 1), "d": (-.3, 0, 1)})


def assis(t):
    """Au bord du feu, accroupi, les mains vers la flamme."""
    r = S(t)
    return Pose((0, -.60 + .004 * r, -.10), (14, 0, 0), (16 + r, 0, 0), (12 + r, 0, 0), (-12, 0, 0), (-14 + 3 * C(t), 9 * S(t), 0),
                {"g": (.13 + .015 * S(2 * t), .70 + .012 * C(t), .50), "d": (-.13 + .015 * S(2 * t + .2), .70 - .012 * C(t), .50)}, {"g": (.8, -.6, -.2), "d": (-.8, -.6, -.2)},
                {"g": (.19, Y + .03, .10, 8, 22), "d": (-.19, Y + .03, .10, 8, -22)}, {"g": (.45, .4, 1), "d": (-.45, .4, 1)})


ANIMS = {
    "repos": (repos, 4.0),
    "marche": (allure(1.45, .60, .07, .022, 5, .55, .03), 1.0),        # un tour = 1,45 m
    "course": (allure(2.9, .36, .20, .045, 13, 1.0, .055), .62),            # un tour = 2,9 m
    "assis": (assis, 5.0),
}


def tous():
    return {n: film(f, d) for n, (f, d) in ANIMS.items()}
