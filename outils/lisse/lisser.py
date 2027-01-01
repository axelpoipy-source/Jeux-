"""Rend lisse un dessin de l'interface fait au pixel : contours arrondis, dégradés fondus, deux fois plus fin.
Sert à la version 3D, qui ne montre aucun pixel (Donnees.texture prend assets/lisse/<chemin>.lisse, une image WebP, quand elle existe).
python outils/lisse/lisser.py [dossier ou image sous assets/…] ; sans rien : tout ce que déclare LISTE ; « objets » : ceux qui n'ont pas de modèle. Les rendus des
modèles (outils/lisse/rendus.gd) passent avant : une image qui a le sien n'est pas lissée."""
import os
import sys
import glob
import json
import numpy as np
from multiprocessing import Pool
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.signal import fftconvolve

ICI = os.path.dirname(os.path.abspath(__file__))
A = os.path.join(ICI, "../../assets")
LISTE = ["ui", "props/atelier", "sprites/interieurs/pendus"]
FEUX = [f["feuille"] for f in json.load(open(os.path.join(A, "../data/flammes.json")))["types"].values()]
LISTE += ["cinematique", "sprites/feu"] + FEUX
SAUF = ("ui/police", "cinematique/logo", "ui/espace/", "ui/marine/grand_", "ui/marine/barque", "ui/marine/triere", "ui/marine/marchand", "ui/marine/cogue", "ui/marine/nef", "ui/marine/caraque", "ui/marine/galion", "ui/marine/vapeur", "ui/marine/gens/", "ui/marine/tableau", "ui/transports/")          # peints ou photographiés à part (espace.py, marines.gd, vehicules.gd, transports.py)
TABLEAUX = tuple("cinematique/" + x for x in ("pl_", "camp_", "gerbe", "souffle", "panache", "bouffees", "fusee", "attelage", "moulin", "train"))


def epx(a):
    """Scale2x : un angle en escalier devient une pente, sans inventer de couleur."""
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), "edge")
    c, h, b, g, d = p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    eq = lambda x, y: (np.abs(x.astype(int) - y).max(-1) < 26)
    o = np.repeat(np.repeat(a, 2, 0), 2, 1)
    ok = ~eq(h, b) & ~eq(g, d)
    for (y, x, u, v) in ((0, 0, h, g), (0, 1, h, d), (1, 0, b, g), (1, 1, b, d)):
        m = ok & eq(u, v)
        q = o[y::2, x::2]
        q[m] = u[m]
    return o


def lisser(im, fort=1.0):
    a = np.asarray(im.convert("RGBA"))
    e = epx(epx(a)).astype(float)
    al = e[..., 3:] / 255
    p = e[..., :3] * al
    s = 1.75 * fort                               # un pixel du dessin en vaut quatre ici
    P = np.pad(np.concatenate([p, al], 2), ((8, 8), (8, 8), (0, 0)), "edge")
    f = gaussian_filter(P, (s, s, 0))
    g = gaussian_filter(P, (s * 2.1, s * 2.1, 0))
    f = f + (f - g) * .55                         # le net revient sur les contours, pas sur le grain
    f = f[8:-8, 8:-8]
    q = f.reshape(f.shape[0] // 2, 2, f.shape[1] // 2, 2, 4).mean((1, 3))
    al = np.clip(q[..., 3:], 0, 1)
    al2 = np.clip((al - .5) * 1.35 + .5, 0, 1) if (a[..., 3] % 255 == 0).mean() > .98 else al
    c = np.clip(q[..., :3] / np.maximum(al, .02), 0, 255)
    return Image.fromarray(np.concatenate([c, al2 * 255], 2).round().astype(np.uint8), "RGBA")


def touches(a, r, q):
    """Filtre de Kuwahara à huit secteurs : chaque point prend la couleur des secteurs voisins les plus unis. La trame
    se fond, les contours restent : une peinture à la gouache."""
    y, x = np.mgrid[-r:r + 1, -r:r + 1].astype(np.float32)
    d, an = np.hypot(x, y), np.arctan2(y, x)
    P = np.pad(a, ((r, r), (r, r), (0, 0)), "reflect")
    n = den = 0
    for k in range(8):
        t = (an - k * np.pi / 4 + np.pi) % (2 * np.pi) - np.pi
        w = np.exp(-(t / .55) ** 2) * np.exp(-(d / (r * .6)) ** 2) * (d <= r + .5)
        w[r, r] = 1
        w /= w.sum()
        m = np.stack([fftconvolve(P[..., c], w, "valid") for c in range(a.shape[2])], -1)
        s = np.stack([fftconvolve(P[..., c] ** 2, w, "valid") for c in range(a.shape[2])], -1) - m * m
        g = 1 / (1 + (np.sqrt(np.maximum(s.sum(-1), 0)) / 12) ** q) + 1e-6
        n, den = n + m * g[..., None], den + g[..., None]
    return n / den


def suivre(a, large, long, tours):
    """Le pinceau suit le dessin : chaque point se fond le long de la ligne qui passe par lui (jamais en travers), puis
    le bord se resserre. Les marches d'escalier deviennent des courbes, sans rien flouter."""
    y, x = np.mgrid[:a.shape[0], :a.shape[1]].astype(np.float32)
    for _ in range(tours):
        l = gaussian_filter(a, (1.2, 1.2, 0))
        gy, gx = np.gradient(l, axis=(0, 1))
        J = [gaussian_filter((u * v).sum(-1), large) for u, v in ((gx, gx), (gx, gy), (gy, gy))]
        an = .5 * np.arctan2(2 * J[1], J[0] - J[2]) + np.pi / 2            # le long de la ligne
        net = np.hypot(J[0] - J[2], 2 * J[1]) / (J[0] + J[2] + 1.0)         # 1 : un trait franc, 0 : pas de direction
        tx, ty = np.cos(an) * (.35 + .65 * net), np.sin(an) * (.35 + .65 * net)
        n, den = a.copy(), 1.0
        for sens in (1, -1):
            px, py, dx, dy = x.copy(), y.copy(), tx * sens, ty * sens
            for k in range(1, long + 1):
                px, py = px + dx, py + dy
                w = np.exp(-(k / (long * .55)) ** 2)
                n += w * np.stack([map_coordinates(a[..., c], (py, px), order=1, mode="nearest") for c in range(a.shape[2])], -1)
                den += w
                ndx, ndy = (map_coordinates(v, (py, px), order=1, mode="nearest") for v in (tx, ty))
                s = np.sign(ndx * dx + ndy * dy) + (ndx * dx + ndy * dy == 0)
                dx, dy = ndx * s, ndy * s
        a = n / den
        f = gaussian_filter(a, (1.8, 1.8, 0))
        a = np.clip(f + (a - f) * 1.5, 0, 255)
    return a


def peindre(im):
    """Un grand tableau : la trame de points d'abord fondue, puis les escaliers, puis un dernier passage de pinceau."""
    pre = lambda i: (lambda a: np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], 2))(np.asarray(i.convert("RGBA")).astype(np.float32))
    def rendre(p):
        al = np.clip(p[..., 3:], 0, 255)
        return Image.fromarray(np.concatenate([np.clip(p[..., :3] / np.maximum(al / 255, .02), 0, 255), al], 2).round().astype(np.uint8), "RGBA")
    b = lisser(rendre(touches(pre(im), 3, 6)), 1.35)
    d = suivre(touches(pre(b), 5, 5), 4.0, 9, 2)
    g = gaussian_filter(d, (1.6, 1.6, 0))
    return rendre(g + (d - g) * 1.6)


def disque(im):
    """Un médaillon rond : ses anneaux, lus du centre au bord, redessinés en vrais cercles, éclairés d'en haut à gauche."""
    a = np.asarray(im.convert("RGBA")).astype(float)
    n = im.width
    rang = a[n // 2 - 1, n // 2:]                                     # du centre au bord droit
    k = 8
    y, x = (np.mgrid[:n * k, :n * k] + .5) / k - n / 2
    r = np.hypot(x, y)
    i = np.clip(r, 0, n / 2 - .01).astype(int)
    o = rang[i]
    vif = (o[..., :3].sum(-1, keepdims=True) > 330)                  # l'anneau clair prend la lumière
    lum = 1 + (-(x + 1.3 * y) / np.maximum(r, 1))[..., None] * .10
    o[..., :3] = np.where(vif, o[..., :3] * lum, o[..., :3])
    o[..., 3] = np.where(r < n / 2, o[..., 3], 0)
    p = np.concatenate([o[..., :3] * o[..., 3:] / 255, o[..., 3:]], 2).reshape(n * 2, k // 2, n * 2, k // 2, 4).mean((1, 3))
    c = p[..., :3] / np.maximum(p[..., 3:] / 255, .01)
    return Image.fromarray(np.concatenate([np.clip(c, 0, 255), p[..., 3:]], 2).round().astype(np.uint8), "RGBA")


def un(ch):
    d = os.path.join(A, "lisse", ch[:-4] + ".lisse")
    os.makedirs(os.path.dirname(d), exist_ok=True)
    im = Image.open(os.path.join(A, ch))
    im = disque(im) if os.path.basename(ch).startswith("pastille") and im.width == im.height else peindre(im) if ch.startswith(TABLEAUX) else lisser(im)
    return poser(im, d, ch)


def poser(im, d, ch):
    # sous cette taille, la compression bave sur les couleurs : on garde l'image exacte
    petit = im.width * im.height < 70 * 70
    im.save(d, "WEBP", quality=100 if petit else 88, lossless=petit, alpha_quality=95, method=5)
    return ch, os.path.getsize(d)


def sans_modele():
    """Les objets qui n'ont pas encore de modèle 3D : la première image de leur dessin, sans marge, lissée."""
    photos = json.load(open(os.path.join(A, "../data/vue3d_photos.json")))
    objets = {}
    for f in glob.glob(os.path.join(A, "../data/objets/*.json")):
        d = json.load(open(f))
        for o in d.get("objets", []) if isinstance(d, dict) else d:
            objets[o["id"]] = o
    for i, o in objets.items():
        d = os.path.join(A, "lisse/objets", i + ".lisse")
        sp = o.get("sprite", {})
        if i in photos or not sp.get("feuille") or not sp.get("cadre"):
            continue
        im = Image.open(os.path.join(A, sp["feuille"])).convert("RGBA").crop((0, 0, int(sp["cadre"][0]) * 2, int(sp["cadre"][1]) * 2))
        if im.getbbox() is None:
            continue
        im = lisser(ImageOps.expand(im.crop(im.getbbox()), 2, (0, 0, 0, 0)))
        im = im.crop(im.getbbox())
        im.thumbnail((176, 176), Image.LANCZOS)
        yield im, d, i


if __name__ == "__main__":
    if sys.argv[1:] == ["objets"]:
        print(len([poser(*x) for x in sans_modele()]), "objets sans modèle")
        sys.exit()
    f = os.path.join(ICI, "rendus.json")
    rendus = set(json.load(open(f))["faits"]) if os.path.exists(f) else set()
    l = []
    for q in sys.argv[1:] or LISTE:
        q = q.removeprefix("assets/")
        if q.endswith(".png"):
            l.append(q)
        else:
            l += [os.path.relpath(os.path.join(r, x), A) for r, _, fs in os.walk(os.path.join(A, q)) for x in fs if x.endswith(".png")]
    l = [x for x in sorted(set(l)) if x not in rendus and not x.startswith(SAUF)]
    with Pool() as p:
        t = sum(n for _, n in p.imap_unordered(un, l, 8))
    print(len(l), "images,", t // 1024, "Ko")
