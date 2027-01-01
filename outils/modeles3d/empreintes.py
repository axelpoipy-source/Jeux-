"""Les formes de contact : ce que chaque modèle occupe vraiment au sol, à hauteur de corps. On coupe le modèle entre le
genou et la tête, et l'on garde le contour de chaque morceau : un tronc, quatre poteaux, le tour d'un rocher. Les feuilles
se traversent, sauf le coeur des buissons. À relancer dès qu'un modèle change : python empreintes.py
-> data/vue3d_empreintes.json : {modèle: {"r": rayon, "h": hauteur, "f": [[x, z, x, z, …], …]}} (mètres, repère du modèle)"""
import glob
import json
import os
import struct
import sys
import numpy as np
from scipy import ndimage
from skimage.measure import find_contours, approximate_polygon

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ICI)
from flore import MODELES, buisson

BAS, HAUT, PAS = .28, 1.55, .04
FEUILLES = ("feuillage", "aiguilles", "houppes", "houppes_vertes", "herbe")
BUISSONS = {n for n, (f, _) in MODELES.items() if f is buisson}


def lire(ch):
    b = open(ch, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    g, bin_ = json.loads(b[20:20 + n]), b[28 + n:]
    if "skins" in g:
        return None
    def acc(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]
        k = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        return np.frombuffer(bin_, t, a["count"] * k, v.get("byteOffset", 0)).reshape(-1, k)
    return [(g["materials"][p["material"]]["name"], acc(p["attributes"]["POSITION"]), acc(p["indices"]).reshape(-1, 3)) for p in g["meshes"][0]["primitives"]]


def grille(tris, o, forme):
    """Les cases touchées par des triangles, une fois coupés à la bonne hauteur (on y sème des points serrés)."""
    m = np.zeros(forme, bool)
    if not len(tris):
        return m
    a, b, c = tris[:, 0], tris[:, 1], tris[:, 2]
    cote = np.maximum(np.linalg.norm(b - a, axis=1), np.maximum(np.linalg.norm(c - a, axis=1), np.linalg.norm(c - b, axis=1)))
    n = np.clip(np.ceil(cote / (PAS * .6)).astype(int), 1, 160)
    for k in np.unique(n):
        s = n == k
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1))
        g = (i + j) <= k
        u, v = (i[g] / k)[None, :, None], (j[g] / k)[None, :, None]
        p = (a[s][:, None] * (1 - u - v) + b[s][:, None] * u + c[s][:, None] * v).reshape(-1, 3)
        p = p[(p[:, 1] > BAS) & (p[:, 1] < HAUT)]
        q = np.floor((p[:, [0, 2]] - o) / PAS).astype(int)
        m[q[:, 0], q[:, 1]] = True
    return m


def empreinte(nom, surf):
    pts = np.concatenate([v for _, v, _ in surf])
    if pts[:, 1].max() < BAS + .08:
        return None
    o = pts[:, [0, 2]].min(0) - 4 * PAS
    forme = tuple(np.ceil((pts[:, [0, 2]].max(0) - o) / PAS).astype(int) + 5)
    dur, mou = np.zeros(forme, bool), np.zeros(forme, bool)
    for mat, v, f in surf:
        g = grille(v[f], o, forme)
        if mat in FEUILLES:
            mou |= g
        else:
            dur |= g
    if nom in BUISSONS:
        # le coeur du buisson : on frôle les feuilles du bord, on ne passe pas au travers
        dur |= ndimage.binary_erosion(ndimage.binary_fill_holes(ndimage.binary_closing(mou, iterations=3)), iterations=int(.16 / PAS))
    dur = ndimage.binary_closing(np.pad(dur, 4), iterations=2)[4:-4, 4:-4]
    # un creux où personne ne tient est plein
    vide = ~ndimage.binary_dilation(dur, iterations=int(.22 / PAS))
    e, n = ndimage.label(vide)
    dehors = e == e[0, 0]
    dur = np.where(ndimage.binary_dilation(dehors, iterations=int(.22 / PAS) + 1) & ~dur, False, True) if n else np.ones_like(dur)
    if n > 1:                                   # une vraie pièce garde sa place
        dur &= ~ndimage.binary_dilation((e > 0) & ~dehors, iterations=int(.22 / PAS))
    e, n = ndimage.label(dur)
    fs = []
    for k in range(1, n + 1):
        t = ndimage.binary_fill_holes(np.pad(e == k, 2))
        if t.sum() < 3:
            continue
        for c in find_contours(t.astype(float), .5)[:1]:
            q = approximate_polygon(c, .7)[:-1]
            if len(q) >= 3:
                q = (q - 2 + .5) * PAS + o
                fs.append(q)
    trous = []
    if nom == "enclos":                         # on vit dedans : le vide du milieu reste libre
        e2, n2 = ndimage.label(ndimage.binary_fill_holes(dur) & ~dur)
        for k in range(1, n2 + 1):
            if (e2 == k).sum() * PAS ** 2 > 1.:
                trous.append((approximate_polygon(find_contours((e2 == k).astype(float), .5)[0], .7)[:-1] + .5) * PAS + o)
    if not fs:
        return None
    r = max(np.linalg.norm(q, axis=1).max() for q in fs)
    if r < .06:
        return None
    return {"r": round(float(r), 2), "h": round(float(pts[:, 1].max()), 2), "f": [[round(float(x), 2) for x in q.ravel()] for q in fs],
            **({"mou": 1} if nom in BUISSONS else {}),          # on le traverse, moins vite
            **({"trous": [[round(float(x), 2) for x in q.ravel()] for q in trous]} if trous else {})}


if __name__ == "__main__":
    M = os.path.join(ICI, "../../assets/modeles")
    noms = [n for n in sorted(os.path.basename(f)[:-4] for f in glob.glob(M + "/*.glb")) if not n.endswith(("_moyen", "_loin", "_f")) and not n.startswith(("piece_", "bras_", "porte_", "pont_", "touffe"))]
    res = {}
    for n in noms:
        ch = f"{M}/{n}_moyen.glb"
        s = lire(ch if os.path.exists(ch) else f"{M}/{n}.glb")
        if s:
            e = empreinte(n, s)
            if e:
                res[n] = e
    open(os.path.join(ICI, "../../data/vue3d_empreintes.json"), "w").write("{\n" + ",\n".join(f'"{n}": {json.dumps(e, separators=(",", ":"))}' for n, e in res.items()) + "\n}\n")
    print(len(res), "formes,", sum(len(f) // 2 for e in res.values() for f in e["f"]), "points")
    for n, e in res.items():
        print(n, "r", e["r"], "h", e["h"], "morceaux", len(e["f"]), "points", sum(len(f) // 2 for f in e["f"]))
