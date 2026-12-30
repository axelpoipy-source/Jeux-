"""Les feuillages d'horizon : deux carrés de feuilles serrées, qui se répètent sans couture, peints sur les masses des arbres
lointains (feuillage.gdshader « houppe »). Rouge : clair ou sombre ; vert : la teinte de la feuille ; opacité : sa hauteur
(les creux s'ouvrent sur les bords, et la silhouette se découpe en feuilles).

    python masses_peintes.py ../../assets/shaders/relief/bruits
"""
import sys
import numpy as np
from PIL import Image

N = 512


def poser(im, h, x, y, a, l, w, haut, ton, pointe):
    """Une feuille : corps en fuseau, nervure claire, un côté dans l'ombre."""
    r = int(l) + 2
    j, i = np.mgrid[-r:r + 1, -r:r + 1].astype(float)
    u = (i * np.cos(a) + j * np.sin(a)) / l
    v = (-i * np.sin(a) + j * np.cos(a)) / w
    t = np.clip((u + 1) / 2, 0, 1)
    large = np.sin(np.pi * t ** pointe) ** .8
    d = large - np.abs(v)
    k = np.clip(d * w * .9 + .5, 0, 1) * (np.abs(u) < 1)
    if not k.any():
        return
    ton_ici = ton * (.86 + .22 * t) * np.where(v > 0, 1.07, .90) * (1 + .30 * np.exp(-(v * w / 1.1) ** 2)) * (1 - .35 * np.clip(1 - d * 4, 0, 1))
    J, I = (np.arange(-r, r + 1) + int(y)) % N, (np.arange(-r, r + 1) + int(x)) % N
    g = np.ix_(J, I)
    ombre = np.clip(1 - np.hypot(u * .8, v * .6), 0, 1) * .35
    im[g] = im[g] * (1 - ombre[..., None] * np.array([1, 0]))
    val = np.stack([ton_ici, np.full_like(t, h)], -1)
    im[g] = im[g] * (1 - k[..., None]) + val * k[..., None]
    HAUT[g] = HAUT[g] * (1 - k) + haut * k


def feuilles(sortie, nombre, l, w, pointe, graine, bouquets=0):
    global HAUT
    r = np.random.default_rng(graine)
    im = np.zeros((N, N, 2)) + (.16, .5)
    HAUT = np.zeros((N, N))
    for n in range(nombre):
        e = n / nombre
        x, y, a = r.uniform(0, N), r.uniform(0, N), r.uniform(0, 2 * np.pi)
        ton = .26 + .42 * e + r.normal(0, .045)
        if bouquets:                                   # des aiguilles, en plumes le long d'un rameau
            for q in range(bouquets):
                s = 1 if q % 2 else -1
                d = (q / bouquets - .5) * l * 3.2
                poser(im, r.uniform(0, 1), x + np.cos(a) * d, y + np.sin(a) * d, a + s * .75, l * (1.05 - .5 * q / bouquets), w, .15 + .85 * e, ton * r.uniform(.9, 1.1), pointe)
        else:
            poser(im, r.uniform(0, 1), x, y, a, l * r.uniform(.75, 1.2), w * r.uniform(.8, 1.15), .15 + .85 * e, ton, pointe)
    o = np.dstack([im[..., 0], im[..., 1], np.zeros((N, N)), HAUT])
    Image.fromarray((np.clip(o, 0, 1) * 255).astype(np.uint8), "RGBA").save(sortie)


feuilles(sys.argv[1] + "/masse_feuilles.png", 900, 27, 13, .85, 3)
feuilles(sys.argv[1] + "/masse_aiguilles.png", 260, 19, 2.6, .9, 5, 22)
