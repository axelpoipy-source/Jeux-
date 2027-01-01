"""La pierre cassée (Axel, 1er janvier : « il leur faut des arêtes, comme s'il avait été cassé ») : un bloc taillé par des
plans francs, aux arêtes vives à peine émoussées, aux coins ébréchés. Chaque pan garde sa lumière à lui.
casse(t, graine, …) rend un maillage comme les autres ; aretes(m) redonne ses arêtes à une forme modelée en volume."""
import numpy as np
from argile import nuage, bruit, rgb


def _u(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def _faces(n, d):
    """Les pans du bloc que laissent les plans n·p ≤ d (l'origine est dedans) -> [(rang du plan, contour)]."""
    from scipy.spatial import HalfspaceIntersection
    s = HalfspaceIntersection(np.c_[n, -d], np.zeros(3)).intersections
    s = s[np.isfinite(s).all(1)]
    s = s[np.unique(np.round(s, 6), axis=0, return_index=True)[1]]
    o = []
    for i in range(len(n)):
        p = s[np.abs(s @ n[i] - d[i]) < 1e-5]
        if len(p) < 3:
            continue
        a = _u(np.cross(n[i], [.3, .9, .2] if abs(n[i][1]) < .9 else [1., 0, 0]))
        b = np.cross(n[i], a)
        q = p - p.mean(0)
        o.append((i, p[np.argsort(np.arctan2(q @ b, q @ a))]))
    return o


def _voisins(F):
    """Les arêtes : [(plan i, plan j, bout, bout)]."""
    vu, o = {}, []
    for i, p in F:
        k = [tuple(np.round(x, 5)) for x in p]
        for a in range(len(k)):
            e = tuple(sorted((k[a], k[(a + 1) % len(k)])))
            if e in vu:
                o.append((vu[e], i, p[a], p[(a + 1) % len(k)]))
            vu[e] = i
    return o


def _affine(v, f, g, h):
    """Coupe les côtés plus longs que h ; deux pans voisins coupent leur arête au même endroit."""
    for _ in range(6):
        e = np.stack([f, np.roll(f, -1, 1)], -1)
        long_ = np.linalg.norm(v[e[..., 0]] - v[e[..., 1]], axis=-1) > h
        if not long_.any():
            break
        v, nf, ng, mil = list(v), [], [], {}

        def m(a, b):
            k = (min(a, b), max(a, b))
            if k not in mil:
                mil[k] = len(v)
                v.append((v[a] + v[b]) / 2)
            return mil[k]
        for t, l, z in zip(f.tolist(), long_, g):
            s = int(l.sum())
            if s == 0:
                r = [t]
            elif s == 3:
                x, y, w = m(t[0], t[1]), m(t[1], t[2]), m(t[2], t[0])
                r = [[t[0], x, w], [x, t[1], y], [w, y, t[2]], [x, y, w]]
            elif s == 1:
                k = int(np.argmax(l))
                a, b, c = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
                x = m(a, b)
                r = [[a, x, c], [x, b, c]]
            else:
                k = int(np.argmin(l))
                a, b, c = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
                x, y = m(b, c), m(c, a)
                r = [[a, b, x], [a, x, y], [y, x, c]]
            nf += r
            ng += [z] * len(r)
        v, f, g = np.array(v), np.array(nf), np.array(ng)
    return v, f, g


def plans(graine, joints=.55, coupes=8, aplat=.8):
    """Une roche se casse d'abord le long de ses diaclases, presque d'équerre, puis n'importe comment."""
    r = np.random.default_rng(graine)
    R = np.linalg.qr(r.normal(0, 1, (3, 3)) * .28 + np.eye(3))[0]
    n = [s * R[k] + r.normal(0, .16, 3) for k in range(3) for s in (1, -1)]
    d = list(r.uniform(.66, .92, 6))
    for _ in range(coupes):
        q = r.normal(0, 1, 3) * (1, aplat, 1)
        n.append(q)
        d.append(r.uniform(.70, .96))
    return _u(np.array(n)), np.array(d)


def casse(t, graine=1, teintes=("6f6d67", "a6a298"), L=0, coupes=11, eclats=9, use=.022, creux=.045, grain=1., bas=None, haut=None, pas=None, lustre=.22, fraiche=.5):
    """Un bloc de demi-tailles t centré à l'origine. eclats : coins sautés ; use : largeur des arêtes émoussées ; bas, haut :
    il est tranché là (un banc entre deux strates)."""
    t = np.asarray(t, float)
    r = np.random.default_rng(graine * 7 + 3)
    n, d = plans(graine, coupes=coupes if L < 2 else max(3, coupes // 2))
    # du bloc unité au bloc vrai : le plan n·(p/t) ≤ d devient (n/t)·p ≤ d
    nt = n / t
    k = np.linalg.norm(nt, axis=1)
    n, d = nt / k[:, None], d / k
    if bas is not None:
        n, d = np.r_[n, [[.03, -1, .02], [-.02, 1, .03]]], np.r_[d, -bas, haut]
        k = np.linalg.norm(n, axis=1)
        n, d = n / k[:, None], d / k
    e = t.min() if bas is None else min(t[0], t[2], (haut - bas) * 1.6)
    F = _faces(n, d)
    if eclats and L < 2:                            # des coins et des arêtes sautés
        s = np.concatenate([p for _, p in F])
        for i in range(eclats if L == 0 else eclats // 2):
            p = s[r.integers(len(s))]
            q = _u(p / t ** 2 + r.normal(0, .35, 3) / e)
            if q @ p < .35 * np.linalg.norm(p):
                continue
            n, d = np.r_[n, [q]], np.r_[d, max(q @ p * .6, q @ p - e * r.uniform(.05, .17))]
        F = _faces(n, d)
    franc = len(n)
    if use and L < 2:
        A = _voisins(F)
        N, D = [], []
        for i, j, a, b in A:
            if n[i] @ n[j] > .93 or np.linalg.norm(a - b) < e * .05:
                continue
            q = _u(n[i] + n[j])
            N.append(q)
            D.append(q @ a - e * use * r.uniform(.4, 1.5) * np.sqrt(max(0, 1 - n[i] @ n[j])))
        if N:
            n, d = np.r_[n, N], np.r_[d, D]
            F = _faces(n, d)
    V, T, G, rang = [], [], [], {}

    def point(p):
        k = tuple(np.round(p, 5))
        if k not in rang:
            rang[k] = len(V)
            V.append(p)
        return rang[k]
    for i, p in F:
        c = [point(x) for x in p]
        if len(c) > 4 and L < 2:
            m = point(p.mean(0))
            T += [[m, c[a], c[(a + 1) % len(c)]] for a in range(len(c))]
            G += [i] * len(c)
        else:
            T += [[c[0], c[a], c[a + 1]] for a in range(1, len(c) - 1)]
            G += [i] * (len(c) - 2)
    v, f, g = np.array(V), np.array(T), np.array(G)
    if L < 2:
        v, f, g = _affine(v, f, g, pas or e * (.62 if L == 0 else 1.5))
    # une cassure n'est jamais plane : elle ondule, et les arêtes avec elle
    w = np.stack([nuage(v / e, 1.1, graine + k * 11) * .8 + nuage(v / e, 3.1, graine + 40 + k * 7) * .3 for k in range(3)], 1)
    v0 = v
    v = v + w * creux * e * grain
    # chaque pan a ses propres points : sa lumière s'arrête net à l'arête
    k, inv = np.unique(f.reshape(-1) + np.repeat(g, 3) * len(v), return_inverse=True)
    f = inv.reshape(-1, 3)
    gp, ip = k // len(v), k % len(v)
    v, v0 = v[ip], v0[ip]
    a = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    nn = np.zeros_like(v)
    for z in range(3):
        np.add.at(nn, f[:, z], a)
    nn = _u(nn)
    teinte = r.uniform(-.17, .17, len(n))
    m = np.clip(.45 + .55 * nuage(v, 1.5 / e, graine) + .22 * nuage(v, 7 / e, graine + 2) + teinte[gp], 0, 1)
    c = rgb(teintes[0]) + (rgb(teintes[1]) - rgb(teintes[0])) * m[:, None]
    vive = gp >= franc                              # l'arête usée est plus claire
    c = np.where(vive[:, None], c * .55 + rgb(teintes[1]) * 1.12 * .45, c)
    sautes = (gp >= franc - (eclats if L == 0 else 0)) & ~vive     # une cassure fraîche aussi
    c = np.where(sautes[:, None], c + (rgb(teintes[1]) * 1.05 - c) * fraiche, c)
    fis = np.clip(np.abs(bruit(v0, 1.9 / e, graine + 9)) * 11, 0, 1)
    c = c * (.66 + .34 * fis)[:, None]
    return {"v": v, "n": nn, "f": f, "c": c, "g": np.full(len(v), lustre) + .10 * sautes, "ao": np.ones(len(v)), "s": np.zeros(len(v)), "_p": [(n, d - .01 * e, np.zeros(3))]}


def deplace(m, o):
    o = np.asarray(o, float)
    return dict(m, v=m["v"] + o, _p=[(n, d, c + o) for n, d, c in m["_p"]])


def bancs(t, graine, teintes, L=0, n=4, pas=.62, eclats=4, **k):
    """Un bloc de grès ou de calcaire : des bancs l'un sur l'autre, chacun cassé à sa façon."""
    t = np.asarray(t, float)
    r = np.random.default_rng(graine + 70)
    n = n if L < 2 else 2
    y = np.cumsum(np.r_[0, r.uniform(.6, 1.5, n)])
    y = (y / y[-1] * 2 - 1) * t[1] * .88
    o = []
    for i in range(n):
        q = 1 - .10 * max(0, i - 1) + r.uniform(-.07, .05)
        ep = (y[i + 1] - y[i]) / 2
        m = casse((t[0] * q, t[1] * 5, t[2] * q), graine * 3 + i % 2, tuple(teintes) if i % 2 else tuple(_fonce(x) for x in teintes), L, bas=-ep - .004, haut=ep - t[1] * r.uniform(.01, .035), eclats=eclats if L == 0 else 0, pas=[t.min() * pas, t.min() * 1.6, None][L], **k)
        o.append(deplace(m, (r.uniform(-.04, .04) * t[0], y[i] + ep, r.uniform(-.04, .04) * t[2])))
    return joindre(*o)


def _fonce(x):
    return "".join("%02x" % int(int(x[i:i + 2], 16) * .88) for i in (0, 2, 4))


def joindre(*l):
    o, n = {}, 0
    cles = set.intersection(*[set(m) for m in l]) - {"f", "_p"}
    f = []
    P = None
    if all("_p" in m for m in l):                   # ce qui est tout entier dans un autre bloc ne se voit jamais
        q = []
        for i, m in enumerate(l):
            cache = np.zeros(len(m["v"]), int)
            for j, a in enumerate(l):
                if i == j:
                    continue
                for n, d, c in a["_p"]:
                    dd = ((m["v"] - c) @ n.T <= d).all(1)
                    cache |= dd.astype(int) << (j % 60)
            t = m["f"]
            vu = (cache[t[:, 0]] & cache[t[:, 1]] & cache[t[:, 2]]) == 0
            t = t[vu]
            if not len(t):
                continue
            g, inv = np.unique(t, return_inverse=True)
            q.append({**{k: m[k][g] for k in cles}, "f": inv.reshape(-1, 3)})
        P = [p for m in l for p in m["_p"]]
        l, n = q, 0
    for m in l:
        f.append(m["f"] + n)
        n += len(m["v"])
    o = {k: np.concatenate([m[k] for m in l]) for k in cles}
    o["f"] = np.concatenate(f)
    if P:
        o["_p"] = P
    return o


def prismes(t, graine, teintes, L=0, s=.20):
    """Le basalte : des orgues à six pans, cassées à des hauteurs différentes."""
    r = np.random.default_rng(graine)
    o = []
    for i in range(-7, 8):
        for j in range(-7, 8):
            a, b = (i + .5 * (j % 2)) * s * 1.76, j * s * 1.53
            q = (a / t[0]) ** 2 + (b / t[2]) ** 2
            if q > 1:
                continue
            h = t[1] * np.clip((1.10 - q * .7) * r.uniform(.70, 1.1), .18, 1.2)
            an = np.arange(6) / 6 * 2 * np.pi
            n = np.r_[np.stack([np.cos(an), np.zeros(6) + .01, np.sin(an)], 1), [_u(np.array([r.normal(0, .14), 1, r.normal(0, .14)])), [0, -1., 0]]]
            n = _u(n)
            d = np.r_[np.full(6, s * .87), h / 2, h / 2 + .2]
            if L < 2:
                N, D = [], []
                for i_, j_, p, z in _voisins(_faces(n, d)):
                    if p[1] + z[1] < -h * .9:
                        continue
                    u = _u(n[i_] + n[j_])
                    N.append(u)
                    D.append(u @ p - s * .05 * r.uniform(.5, 1.6))
                fr = len(n)
                n, d = np.r_[n, N], np.r_[d, D]
            else:
                fr = 99
            V, T, C, NN = [], [], [], []
            te = r.uniform(.1, .6)
            for k, p in _faces(n, d):
                if n[k][1] < -.9:
                    continue
                z = len(V)
                V += list(p)
                NN += [n[k]] * len(p)
                T += [[z, z + x, z + x + 1] for x in range(1, len(p) - 1)]
                C += [min(1, te + (.38 if k >= fr else .25 if k == 6 else .10 * np.sin(k * 2.3)))] * len(p)
            v = np.array(V) + (a, h / 2, b)
            c = rgb(teintes[0]) + (rgb(teintes[1]) - rgb(teintes[0])) * np.array(C)[:, None]
            c = c * (.85 + .25 * nuage(v, 3, graine))[:, None]
            o.append({"v": v, "n": np.array(NN), "f": np.array(T), "c": c, "g": np.full(len(v), .28), "ao": np.ones(len(v)), "s": np.zeros(len(v))})
    return joindre(*o)


def aretes(m, angle=32.):
    """Une forme modelée en volume, puis allégée : là où deux pans se rencontrent franchement, chacun garde sa lumière."""
    v, f = m["v"], m["f"]
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    aire = np.linalg.norm(fn, axis=1)
    u = fn / np.maximum(aire, 1e-12)[:, None]
    par = [[] for _ in range(len(v))]
    for i, t in enumerate(f):
        for s in t:
            par[s].append(i)
    seuil = np.cos(np.radians(angle))
    nf = np.zeros_like(f)
    idx, N = [], []
    for s, l in enumerate(par):
        reste = sorted(l, key=lambda i: -aire[i])
        while reste:
            q = [i for i in reste if i == reste[0] or u[i] @ u[reste[0]] > seuil]
            k = len(idx)
            idx.append(s)
            N.append((fn[q]).sum(0))
            for i in q:
                nf[i, np.flatnonzero(f[i] == s)[0]] = k
            reste = [i for i in reste if i not in q]
    idx = np.array(idx)
    o = {k: x[idx] for k, x in m.items() if k != "f" and len(x) == len(v)}
    o["f"], o["n"] = nf, _u(np.array(N))
    return o
