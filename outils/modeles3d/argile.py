"""Modeler comme de l'argile : des volumes simples (boules, fuseaux, blocs) fondus les uns dans les autres, puis un maillage
lisse, sa couleur peinte point par point, ses creux assombris et ses os. Sert aux personnages, aux bêtes, aux rochers.

Repère : mètres, y vers le haut, on regarde vers +z ; 1 m = 16 unités du monde du jeu / 0,93 (voir docs/passage-3d.md).
"""
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification


def rgb(h):
    """Couleur « rrggbb » en lumière linéaire (ce que le moteur attend dans les sommets)."""
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def _v(p):
    return np.asarray(p, float)


def tourner(ax, ay, az):
    """Matrice de rotation (degrés), dans l'ordre x, y, z."""
    a, b, c = np.radians([ax, ay, az])
    rx = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    ry = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    rz = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return rz @ ry @ rx


# ------------------------------------------------------------- volumes : p (n,3) -> distance signée
def boule(c, r):
    c = _v(c)
    return (lambda p: np.linalg.norm(p - c, axis=1) - r), c - r, c + r


def oeuf(c, r, rot=(0, 0, 0)):
    c, r, m = _v(c), _v(r), tourner(*rot)

    def f(p):
        q = (p - c) @ m
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / (r * r), axis=1)
        return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -r.min())
    return f, c - r.max(), c + r.max()


def fuseau(a, b, ra, rb):
    """Un membre : du point a (rayon ra) au point b (rayon rb)."""
    a, b = _v(a), _v(b)
    ab = b - a
    l2 = max(ab @ ab, 1e-12)

    def f(p):
        t = np.clip((p - a) @ ab / l2, 0, 1)
        return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)
    m = max(ra, rb)
    return f, np.minimum(a, b) - m, np.maximum(a, b) + m


def meche(pts, r0, r1, gonfle=.0):
    """Une mèche, une corne, une queue : ligne brisée qui s'affine de r0 à r1."""
    pts = [_v(p) for p in pts]
    n = len(pts) - 1
    fs = []
    for i in range(n):
        ta, tb = i / n, (i + 1) / n
        ra = r0 + (r1 - r0) * ta + gonfle * np.sin(np.pi * ta)
        rb = r0 + (r1 - r0) * tb + gonfle * np.sin(np.pi * tb)
        fs.append(fuseau(pts[i], pts[i + 1], ra, rb)[0])
    m = max(r0, r1) + gonfle
    return (lambda p: np.min([f(p) for f in fs], axis=0)), np.min(pts, axis=0) - m, np.max(pts, axis=0) + m


def bloc(c, t, arrondi, rot=(0, 0, 0)):
    c, t, m = _v(c), _v(t) - arrondi, tourner(*rot)

    def f(p):
        q = np.abs((p - c) @ m) - t
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - arrondi
    r = np.linalg.norm(_v(t) + arrondi)
    return f, c - r, c + r


# ------------------------------------------------------------- bruit lisse
_rng = np.random.default_rng(7)
_PERM = _rng.permutation(256)
_VAL = _rng.uniform(-1, 1, 256)


def bruit(p, ech=1.0, graine=0):
    q = np.asarray(p) * ech + graine * 17.31
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)

    def h(a, b, c):
        return _VAL[_PERM[(_PERM[(_PERM[(i[:, 0] + a) & 255] + i[:, 1] + b) & 255] + i[:, 2] + c) & 255]]
    x = lambda b, c: h(0, b, c) * (1 - f[:, 0]) + h(1, b, c) * f[:, 0]
    y = lambda c: x(0, c) * (1 - f[:, 1]) + x(1, c) * f[:, 1]
    return y(0) * (1 - f[:, 2]) + y(1) * f[:, 2]


def nuage(p, ech=1.0, graine=0, n=3):
    s, a, t = 0, 1, 0
    for k in range(n):
        s = s + a * bruit(p, ech * 2 ** k, graine + k)
        t += a
        a *= .5
    return s / t


class Forme:
    """Une suite de volumes fondus. Chaque ajout porte sa couleur, son lustre (0 mat, 1 brillant) et ses os."""

    def __init__(self):
        self.l = []

    def ajoute(self, vol, couleur, k=.02, os=None, lustre=.15, mode="+"):
        f, a, b = vol
        c = rgb(couleur) if isinstance(couleur, str) else _v(couleur)
        self.l.append((f, a, b, c, k, os, lustre, mode))
        return self

    def creuse(self, vol, couleur, k=.01):
        return self.ajoute(vol, couleur, k, mode="-")

    def evalue(self, p, tout=False):
        d = np.full(len(p), 1e3)
        col = np.zeros((len(p), 3))
        lus = np.zeros(len(p))
        for f, a, b, c, k, _, lu, mode in self.l:
            marge = max(k * 2, .0) + (.06 if tout else .03)
            pres = np.all((p > a - marge) & (p < b + marge), axis=1)
            if not pres.any():
                continue
            q = p[pres]
            e = f(q)
            dp = d[pres]
            if mode == "+":
                h = np.clip(.5 + .5 * (dp - e) / max(k, 1e-6), 0, 1)
                d[pres] = dp + (e - dp) * h - k * h * (1 - h)
            else:
                h = np.clip(.5 - .5 * (dp + e) / max(k, 1e-6), 0, 1)
                d[pres] = dp + (-e - dp) * h + k * h * (1 - h)
            if tout:
                g = np.clip((h - .5) * 2.2 + .5, 0, 1)      # couleurs plus franches que les volumes
                col[pres] += (c - col[pres]) * g[:, None]
                lus[pres] += (lu - lus[pres]) * g
        return (d, col, lus) if tout else d

    def bornes(self):
        plus = [x for x in self.l if x[7] == "+"]
        return np.min([x[1] for x in plus], axis=0), np.max([x[2] for x in plus], axis=0)

    def maille(self, pas, triangles=None, relief=None):
        """-> dict v, n, f, c (couleurs), g (lustre), ao. relief : fonction p -> déplacement (m) de la surface."""
        a, b = self.bornes()
        a, b = a - pas * 3 - .01, b + pas * 3 + .01
        n = np.ceil((b - a) / pas).astype(int)
        gx = [a[i] + pas * np.arange(n[i]) for i in range(3)]
        # grossier d'abord, puis fin là où passe la surface
        vol = np.full(n, 1.0)
        bl = 8
        cs = [np.arange(0, n[i], bl) for i in range(3)]
        cc = np.stack(np.meshgrid(*[a[i] + pas * (cs[i] + bl / 2) for i in range(3)], indexing="ij"), -1).reshape(-1, 3)
        dc = np.full(len(cc), 1e3)
        for f, _, _, _, k, _, _, mode in self.l:
            if mode == "+":
                dc = np.minimum(dc, f(cc) - k)
        r = pas * bl * .9 + pas * 2 + .03
        proches = np.argwhere(np.abs(dc) < r)[:, 0]
        ids = np.stack(np.meshgrid(*[np.arange(len(c)) for c in cs], indexing="ij"), -1).reshape(-1, 3)
        dedans = dc < -r
        for q in np.argwhere(dedans)[:, 0]:
            i = ids[q] * bl
            vol[i[0]:i[0] + bl, i[1]:i[1] + bl, i[2]:i[2] + bl] = -1
        pts, places = [], []
        for q in proches:
            i = ids[q] * bl
            j = np.minimum(i + bl, n)
            g = np.stack(np.meshgrid(*[np.arange(i[t], j[t]) for t in range(3)], indexing="ij"), -1).reshape(-1, 3)
            places.append(g)
        places = np.concatenate(places)
        pts = a + places * pas
        d = np.concatenate([self.evalue(pts[s:s + 400000]) for s in range(0, len(pts), 400000)])
        if relief is not None:
            m = np.abs(d) < .08
            d[m] -= relief(pts[m])
        vol[places[:, 0], places[:, 1], places[:, 2]] = np.clip(d, -1, 1)
        v, f, _, _ = marching_cubes(vol, 0)
        v = a + v * pas
        f = f[:, ::-1]
        if triangles and len(f) > triangles:
            for agg in (3, 6, 9, 10):              # de plus en plus fort, jusqu'au compte voulu
                v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), 1 - triangles / len(f), agg=agg)
                if len(f) <= triangles * 1.15:
                    break
            v = v.astype(float)
        return self.habille(v, f, relief)

    def habille(self, v, f, relief=None):
        ev = self.evalue
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        n = np.zeros_like(v)
        for i in range(3):
            np.add.at(n, f[:, i], fn)
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
        # sens des faces : vers l'extérieur
        t = np.linspace(0, len(v) - 1, min(len(v), 500)).astype(int)
        if np.mean(ev(v[t] + n[t] * .004) > ev(v[t] - n[t] * .004)) < .5:
            f, n = f[:, ::-1], -n
        _, c, g = ev(v, True)
        ao = np.zeros(len(v))
        for s, w in ((.012, .9), (.03, .7), (.07, .5), (.14, .35)):
            ao += w * np.clip(s - ev(v + n * s), 0, s) / s
        ao = np.clip(1 - ao * .75, .25, 1)
        return {"v": v, "n": n, "f": f.astype(np.int64), "c": c, "g": g, "ao": ao}


def assemble(*ms):
    o, out = 0, {k: [] for k in ("v", "n", "f", "c", "g", "ao")}
    extra = [k for k in ("j", "w", "s") if all(k in m for m in ms)]
    if any("uv2" in m for m in ms):              # les feuilles peintes ; ailleurs (0, 0) : rien n'est peint
        extra = extra + ["uv2"]
        ms = [m if "uv2" in m else {**m, "uv2": np.zeros((len(m["v"]), 2))} for m in ms]
    for k in extra:
        out[k] = []
    for m in ms:
        for k in out:
            out[k].append(m[k] + o if k == "f" else m[k])
        o += len(m["v"])
    return {k: np.concatenate(x) for k, x in out.items()}


def poids(m, os, permis=None, sigma=.045):
    """Attache chaque point aux os les plus proches. os : [(nom, a, b)] ; permis : rangs autorisés."""
    v = m["v"]
    d = np.full((len(v), len(os)), 1e3)
    for i, (_, a, b) in enumerate(os):
        if permis is not None and i not in permis:
            continue
        d[:, i] = fuseau(a, b, 0, 0)[0](v)
    dm = d.min(axis=1, keepdims=True)
    w = np.exp(-((d - dm) / sigma) ** 2 * 1.5) * (d < 900)
    k = np.argsort(-w, axis=1)[:, :4]
    w = np.take_along_axis(w, k, 1)
    m["j"], m["w"] = k, w / w.sum(axis=1, keepdims=True)
    return m


def attache(m, rang):
    m["j"] = np.tile([rang, 0, 0, 0], (len(m["v"]), 1))
    m["w"] = np.tile([1., 0, 0, 0], (len(m["v"]), 1))
    return m
