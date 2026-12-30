"""Le ciel, les planètes et les tableaux de l'espace pour la version 3D : mêmes places et mêmes mondes que ceux de
outils/assets_espace.py, sans trame ni pixels (assets/lisse/ui/espace/). Les engins sont des modèles (outils/modeles3d/espace.py),
photographiés par outils/lisse/rendus.gd (640 pixels) puis rangés dans outils/lisse/espace/.
python outils/lisse/espace.py"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

ICI = os.path.dirname(os.path.abspath(__file__))
SORTIE = os.path.join(ICI, "../../assets/lisse/ui/espace")
OBJETS = os.path.join(ICI, "espace")
L = np.array((-0.58, -0.52, 0.63))
SS = 3                                  # chaque pixel rendu en compte neuf


def h(c):
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def nappe(graine, echelles, H=512, W=1024):
    """Un relief qui boucle, rang de 0 à 1."""
    r = np.random.default_rng(graine)
    s = np.zeros((H, W))
    for e, p in echelles:
        b = gaussian_filter(r.random((H, W)), e, mode="wrap")
        s += p * (b - b.mean()) / b.std()
    return (np.argsort(np.argsort(s.ravel())) / s.size).reshape(H, W)


SOL = ((70, 1.0), (34, .6), (15, .36), (7, .2), (3, .11), (1.4, .05))
VENT = ((38, 1.0), (16, .7), (7, .42), (3, .24), (1.3, .12))


def lire(c, lon, lat):
    H, W = c.shape
    return map_coordinates(c, [(lat / np.pi + .5) * (H - 1), (lon / np.pi + .7) * (W - 1) * .5], order=1, mode="wrap")


def doux(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mel(a, b, k):
    return a + (b - a) * np.asarray(k)[..., None]


def rampe(noms, k):
    c = np.stack([h(x) for x in noms])
    k = np.clip(k, 0, 1) * (len(c) - 1)
    i = np.minimum(k.astype(int), len(c) - 2)
    return c[i] + (c[i + 1] - c[i]) * (k - i)[..., None]


def terre(lon, lat):
    s, v = lire(nappe(8, SOL), lon, lat), lire(nappe(15, VENT), lon * 1.1, lat * 1.8)
    mer = rampe(("0a2350", "0f3f78", "2f86a8"), doux(.30, .60, s))
    vert = rampe(("4f7a34", "2f5f2c", "6f7a42", "9a8a66"), (s - .58) / .42)
    sec = rampe(("c9a56a", "b0824a", "8a6a48"), (s - .58) / .42)
    im = mel(mer, mel(vert, sec, 1 - doux(.06, .17, np.abs(np.abs(lat) - .42))), doux(.575, .59, s))
    im = mel(im, h("f2f6fa"), doux(1.06, 1.18, np.abs(lat) + .18 * (s - .5)))
    return im, doux(.74, .93, v) * .92, 1 - doux(.575, .59, s), s


def mars(etape):
    def f(lon, lat):
        s, v = lire(nappe(47, SOL), lon, lat), lire(nappe(52, VENT), lon, lat * 1.7)
        im = rampe(("6e2f1c", "a24a2a", "c46a3c", "dd9a68", "c67a50"), s)
        d = np.abs(lat + .12 + .07 * np.sin(lon * 4) + .03 * np.sin(lon * 13))
        im = mel(im, h("4a1c12"), (1 - doux(.02, .06, d)) * doux(-.95, -.8, lon) * (1 - doux(.4, .55, lon)) * .8)
        seuil = (0, .05, .24, .42)[etape]
        if etape > 1:
            im = mel(im, rampe(("56763a", "2f5f2c", "7a8a4a"), s), doux(.0, .10, (0, 0, .42, .72)[etape] - v) * doux(seuil, seuil + .03, s) * (1 - doux(.9, 1.1, np.abs(lat))))
        eau = 1 - doux(seuil - .008, seuil + .008, s) if etape else np.zeros_like(s)
        im = mel(im, rampe(("0f3f78", "2f86a8"), s / max(seuil, .01)), eau)
        pole = (1.10, 1.22, 1.24, 1.20)[etape]
        im = mel(im, h("f4f2ee"), doux(pole - .05, pole + .05, np.abs(lat) + .12 * (s - .5)))
        n = (2, .93, .82, .76)[etape]
        return im, doux(n, n + .16, v) * .9, eau, s
    return f


def proxima(lon, lat):
    s, v = lire(nappe(71, SOL), lon, lat), lire(nappe(77, VENT), lon, lat * 2)
    im = mel(rampe(("241a52", "3c2f86", "5a54b4"), s * 2), rampe(("7a3a44", "a2503c", "c98a62"), (s - .5) * 2), doux(.49, .51, s))
    return im, doux(.80, .95, v) * .9, 1 - doux(.49, .51, s), s


def lune(lon, lat):
    s = lire(nappe(31, SOL), lon, lat)
    im = mel(rampe(("b8b4ac", "d2cec4", "e4e0d6"), s), h("7d7c7c"), doux(.58, .70, s) * .8)
    return im, np.zeros_like(s), np.zeros_like(s), s


def crateres(x, y, n, g):
    a = np.random.default_rng(g)
    r = np.zeros_like(x)
    for _ in range(n):
        u, v = a.uniform(-.85, .85, 2)
        t = a.uniform(.03, .17) * a.uniform(.4, 1)
        d = np.hypot(x - u, y - v) / t
        r += t * (np.exp(-((d - 1) / .22) ** 2) * .22 - .42 * np.clip(1 - d ** 2, 0, 1) ** .7)
    return r


def astre(r, c, peindre, air=None, nb=0, rel=.05):
    """Une sphère de rayon r dans un carré de côté c (pixels finaux)."""
    n = c * SS
    y, x = (np.mgrid[:n, :n] + .5 - n / 2) / (r * SS)
    d = np.hypot(x, y)
    q = np.maximum(d, 1)
    X, Y = x / q, y / q
    z = np.sqrt(np.clip(1 - X * X - Y * Y, 0, 1))
    a = -.35
    lat = np.arcsin(np.clip(Y * np.cos(a) - X * np.sin(a), -1, 1))
    lon = np.arctan2(X * np.cos(a) + Y * np.sin(a), z + 1e-6)
    im, nuage, eau, s = peindre(lon, lat)
    bosse = gaussian_filter(s, SS * .7) * rel * (1 - eau) + (crateres(X, Y, nb, 5) if nb else 0) + nuage * .03
    gy, gx = np.gradient(bosse, 1 / (r * SS))
    N = np.stack([X - gx * z, Y - gy * z, z], -1)
    N /= np.linalg.norm(N, axis=-1, keepdims=True)
    jour = np.clip(N @ L, 0, 1)
    plat = X * L[0] + Y * L[1] + z * L[2]
    im = mel(im, h("ffffff"), nuage)
    im = im ** 2.2 * (jour[..., None] * np.array((1.55, 1.48, 1.36)) + .018 * np.array((.7, .9, 1.5)))
    H = L + np.array((0, 0, 1))
    H = H / np.linalg.norm(H)
    im += (np.clip(N @ H, 0, 1) ** 70 * eau * (1 - nuage) * .6)[..., None] * np.array((1, .95, .85))
    if air is not None:
        bord = (1 - z) ** 2.6 * np.clip(plat + .35, 0, 1)
        im += bord[..., None] * h(air) ** 2.2 * 1.5
    alpha = np.clip((1 - d) * r * SS + .5, 0, 1)
    if air is not None:                                          # le halo de l'atmosphère, tout autour
        e = np.exp(-np.maximum(d - 1, 0) * r / (c - 2 * r) * 9) * np.clip(plat + .45, 0, 1) * .75 * np.clip((c / 2 / r - d) * 12, 0, 1)
        im = mel(np.broadcast_to(h(air) ** 2.2 * 1.3, im.shape), im, alpha)
        alpha = np.maximum(alpha, e)
    im = im / (1 + .28 * im)
    p = np.dstack([np.clip(im, 0, 1) * alpha[..., None], alpha]).reshape(c, SS, c, SS, 4).mean((1, 3))
    rgb = (p[..., :3] / np.maximum(p[..., 3:], 1e-4)) ** (1 / 2.2)
    return Image.fromarray((np.clip(np.dstack([rgb, p[..., 3]]), 0, 1) * 255 + .5).astype(np.uint8), "RGBA")


def ciel(w=1248, hh=432):
    y, x = np.mgrid[:hh, :w].astype(float)
    r = np.random.default_rng(3)
    k = zoom(nappe(21, ((60, 1.0), (24, .6), (10, .4), (4, .22), (2, .1)), 216, 624), 2, order=1)[:hh, :w]
    b = np.exp(-(((y - hh * .72) + (x - w * .5) * .34) / 104) ** 2)
    im = np.zeros((hh, w, 3)) + h("05060f") ** 2.2
    im += (b * (.25 + .9 * k ** 1.5))[..., None] * h("4a4f9a") ** 2.2 * .75
    im += (b ** 2 * doux(.45, 1, k))[..., None] * h("b487b8") ** 2.2 * .38
    im *= (1 - .75 * b * doux(.62, .8, 1 - k) * .8)[..., None]           # les poussières sombres au milieu
    et = np.zeros((hh, w, 3))
    for n, f0, t0 in ((2600, .22, .55), (420, .7, .7), (60, 1.8, 1.0)):
        for _ in range(n):
            a, c = r.uniform(2, w - 3), r.uniform(2, hh - 3)
            if n > 400 and r.random() > .35 + b[int(c), int(a)]:
                continue
            f = f0 * r.uniform(.4, 1.3)
            t = h(("dfe8ff", "fff3dc", "ffd9bc", "cfdcff")[r.integers(4)])
            R = 16 if n == 60 else 3
            X, Y = int(a), int(c)
            s = np.s_[max(0, Y - R):Y + R + 1, max(0, X - R):X + R + 1]
            d2 = (x[s] - a) ** 2 + (y[s] - c) ** 2
            g = np.exp(-d2 / (2 * t0 ** 2))
            if n == 60:
                g += .10 * np.exp(-np.sqrt(d2) / 2.4) + .16 * np.exp(-np.abs(x[s] - a) / 3 - (y[s] - c) ** 2 / .5) + .16 * np.exp(-np.abs(y[s] - c) / 3 - (x[s] - a) ** 2 / .5)
            et[s] += (g * f)[..., None] * t
    im += et
    d = np.hypot(x - 1192, y - 52)                                         # Proxima du Centaure, une naine rouge
    im += np.exp(-d / 15)[..., None] * h("ff4a22") ** 2.2 * .9 + np.exp(-(d / 7) ** 2)[..., None] * np.array((1.6, .85, .5))
    im = np.clip(im / (1 + .25 * im), 0, 1) ** (1 / 2.2) + r.normal(0, .004, (hh, w, 1))
    return Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)).convert("RGBA")


def objet(nom, cote, tourne=0):
    im = Image.open(os.path.join(OBJETS, nom + ".lisse")).convert("RGBA")
    if tourne:
        im = im.rotate(tourne, Image.BICUBIC, expand=True)
        im = im.crop(im.getbbox())
    k = cote / max(im.size)
    return im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)


def coller(f, im, x, y):
    t = Image.new("RGBA", f.size)
    t.paste(im, (x, y))
    f.alpha_composite(t)


BLEU = "7ab8ff"


def main():
    os.makedirs(SORTIE, exist_ok=True)
    c = ciel()
    images = {"ciel": c, "terre": astre(132, 296, terre, BLEU), "lune": astre(36, 88, lune, None, 34, .03), "proxima": astre(48, 128, proxima, "a78aff")}
    for i, air in enumerate(("e8a47a", "e8a47a", BLEU, BLEU)):
        images["mars_%d" % i] = astre(64, 160, mars(i), air, 14 if i < 2 else 0)
    for n in images:
        p = Image.open(os.path.join(ICI, "../../assets/ui/espace", n + ".png")).size
        assert images[n].size == (p[0] * 2, p[1] * 2), (n, images[n].size, p)
    # le passage au futur : la fusée revenue debout sur sa dalle, la Terre au loin
    t = c.crop((80, 80, 1120, 328)).copy()
    coller(t, astre(80, 192, terre, BLEU), 104, 12)
    a = np.asarray(t).astype(float)
    y = np.mgrid[:248, :1040][0]
    g = nappe(5, ((9, 1), (3, .6), (1.2, .4)), 248, 1040)
    dalle = (np.array((92, 96, 104)) * (.62 + .5 * g[..., None]) * (1.25 - .5 * np.clip((y - 206) / 42, 0, 1))[..., None])
    x = np.mgrid[:248, :1040][1]
    dalle += (np.exp(-(((x - 640) / 170) ** 2 + ((y - 214) / 16) ** 2)) * 95)[..., None] * np.array((1, .62, .30))
    k = np.clip((y - 205.5), 0, 1)[..., None]
    a[..., :3] = a[..., :3] * (1 - k) + np.clip(dalle, 0, 255) * k
    t = Image.fromarray(a.astype(np.uint8), "RGBA")
    f = objet("fusee_reutilisable", 200)
    coller(t, f, 640 - f.width // 2, 18)
    images["tableau_futur"] = t
    t = c.crop((208, 0, 1248, 248)).copy()
    coller(t, astre(148, 328, mars(3), BLEU), -56, 38)
    coller(t, astre(52, 120, proxima, "a78aff"), 844, 106)
    f = objet("espace_arche", 380, 12)
    coller(t, f, 580 - f.width // 2, 118 - f.height // 2)
    images["tableau_victoire"] = t
    for n, m in (("satellite", "espace_satellite"), ("telescope", "espace_telescope"), ("atterrisseur", "espace_atterrisseur"), ("robot", "espace_robot"), ("base_lunaire", "espace_base_lunaire"),
                 ("mine_lunaire", "espace_mine_lunaire"), ("base_martienne", "espace_base_martienne"), ("serre_martienne", "espace_serre_martienne"), ("arche", "espace_arche"),
                 ("sonde_stellaire", "espace_sonde"), ("fusion_mars", "centrale_fusion"), ("fusee", "fusee_etages"), ("constellation", None), ("terraformation", None)):
        o = Image.new("RGBA", (96, 96))
        if m:
            i = objet(m, 94)
            coller(o, i, 48 - i.width // 2, 48 - i.height // 2)
        elif n == "constellation":
            for x0, y0 in ((2, 46), (32, 2), (52, 50)):
                coller(o, objet("espace_satellite", 44), x0, y0)
        else:
            o = images["mars_3"].resize((96, 96), Image.LANCZOS)
        images["icone_" + n] = o
    for n, im in images.items():
        im.save(os.path.join(SORTIE, n + ".lisse"), "WEBP", quality=90)
    print(len(images), "images")


if __name__ == "__main__":
    main()
