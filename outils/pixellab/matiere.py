"""Sols PixelLab sans quadrillage (retour du critique du 22/12 : « le sol montre des carrés répétés »).

Une planche de Wang tire au sort, case par case, l'une de deux matières : quand elles contrastent
(marais, roselière, forêt…), le tirage dessine un damier, et un détail voyant (flaque, fleur) revient
au même endroit de chaque case. Ici on garde la matière dessinée par PixelLab mais pas sa grille : une
tuile pure se raccorde à elle-même, on en recoud donc des morceaux aux contours irréguliers, pris à des
décalages tirés au sort (celui qui se fond le mieux avec ce qui est déjà posé), en une grande texture
périodique. Les deux matières ne sont plus mêlées dans la planche : la seconde devient une nappe, dont
le jeu tire la forme d'un bruit lent (data/carte/generation.json « nappes »).
"""
import os
import sys

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(ICI))
import carte_tuiles as ct  # noqa: E402

T = ct.T


def _contour(rng, r):
    """Tache irrégulière de rayon moyen r (tableau booléen carré)."""
    c = r + 5
    y, x = np.mgrid[-c:c + 1, -c:c + 1]
    a = np.arctan2(y, x)
    bord = r * (1 + sum(rng.uniform(0.05, 0.16) * np.sin(k * a + rng.uniform(0, 6.3)) for k in (2, 3, 5, 8)))
    return np.hypot(x, y) + rng.uniform(-0.8, 0.8, x.shape) < bord


def recoudre(tuiles, k, rng, rayon=(7, 12), essais=24):
    """Texture périodique de k x k cases cousue dans les tuiles pures données (carrés RGBA, chacun
    se raccordant à elle-même)."""
    p = T * k
    src = [t[..., :3].astype(np.int32) for t in tuiles]
    out = np.tile(src[0], (k * T // len(src[0]) + 1,) * 2 + (1,))[:p, :p].copy()
    for _ in range(int(5.0 * p * p / (np.pi * np.mean(rayon) ** 2))):
        forme = _contour(rng, int(rng.integers(rayon[0], rayon[1] + 1)))
        dedans = forme & np.roll(forme, 1, 0) & np.roll(forme, -1, 0) & np.roll(forme, 1, 1) & np.roll(forme, -1, 1)
        yy, xx = np.nonzero(forme)
        by, bx = np.nonzero(forme & ~dedans)
        y0, x0 = rng.integers(0, p, 2)
        autour = out[(y0 + by) % p, (x0 + bx) % p]
        mieux = None
        for _e in range(essais):
            s = src[rng.integers(len(src))]
            c = len(s)
            dy, dx = rng.integers(0, c, 2)
            e = np.abs(s[(by + dy) % c, (bx + dx) % c] - autour).sum()
            if mieux is None or e < mieux[0]:
                mieux = (e, s, dy, dx)
        _e, s, dy, dx = mieux
        out[(y0 + yy) % p, (x0 + xx) % p] = s[(yy + dy) % len(s), (xx + dx) % len(s)]
    img = np.full((p, p, 4), 255, np.uint8)
    img[..., :3] = out
    return img


def planche(nom, tex):
    """Planche de 16 masques x k*k cases pour la texture tex (k déduit de sa taille)."""
    k = tex.shape[0] // T
    res = np.zeros((T * k * k, T * 16, 4), np.uint8)
    for var in range(k * k):
        vx, vy = var % k, var // k
        t = tex[vy * T:(vy + 1) * T, vx * T:(vx + 1) * T]
        for m in range(16):
            res[var * T:(var + 1) * T, m * T:(m + 1) * T] = ct.tuile(nom, m, var, tex=t)
    return res
