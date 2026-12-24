#!/usr/bin/env python3
"""Intérieur des grottes (demande d'Axel du 21/12 : entrer dans les grottes, nouvelle carte, galeries).

Tuiles (assets/tiles/carte/grotte/) :
- sol.png : le sol des galeries, même format que les autres terrains (outils/carte_tuiles.py) ;
- roche.png : le dessus de la roche, sombre, avec une lèvre éclairée au bord des galeries ;
- paroi_0.png, paroi_1.png, paroi_2.png : la paroi verticale qui pend sous le bord bas de la roche
  (vue 3/4). Une ligne par colonne de la texture périodique, une colonne par masque de coins de la
  case du bord ; paroi_k est le morceau qui tombe k cases plus bas ;
- nappes/ : argile, calcite, gravats (taches d'un autre sol).

Objets (assets/sprites/grotte/) : stalagmites, colonnes, ossements, chauves-souris, parois ornées,
parois lisses à peindre, sortie, puits de jour.

Couleurs de la palette de la préhistoire uniquement. Usage : python3 outils/assets_grotte.py
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import carte_tuiles as ct  # noqa: E402
from generer_assets import P, nouvelle_fine, px, sauver  # noqa: E402

T = ct.T
PAL = ct.PAL
HAUTEUR = 52            # paroi : 26 unités (data/carte/grottes.json « paroi_hauteur_px »)
PERIODE = 8
TUILES = os.path.join(ct.SORTIE, "grotte")


# ------------------------------------------------------------------ sols
def _nuancer(img, rng, b, clair, sombre, seuil=0.5, part=0.42):
    """Nuances fondues : le ton voisin gagne grain par grain là où le bruit monte ou descend. Des taches
    pleines faisaient un camouflage où l'on ne voyait plus ce qui est posé (critique du 24/12)."""
    grain = rng.random(b.shape)
    img[grain < np.clip((b - seuil) * 0.3, 0, part)] = PAL[clair]
    img[grain < np.clip((-b - seuil) * 0.3, 0, part)] = PAL[sombre]


def tex_sol(rng):
    img = ct._toile("gris_3")
    b = ct._onde(rng, 2, 6)
    _nuancer(img, rng, b, "pierre_1", "roche_ombre")
    for _ in range(26):                      # fissures
        x, y = rng.integers(0, ct.P, 2)
        for _k in range(int(rng.integers(5, 14))):
            img[y % ct.P, x % ct.P] = PAL["roche_ombre"]
            x += 1
            y += int(rng.integers(-1, 2))
    ct._cailloux(img, rng, 40, ["pierre_1"], (1, 3))
    ct._semis(img, rng, "roche_ombre", 200)
    return img


def tex_argile(rng):
    img = ct._toile("terre_2")
    b = ct._onde(rng, 2, 6)
    _nuancer(img, rng, b, "roche_ombre", "terre_1", 0.2)
    ct._semis(img, rng, "terre_1", 60)
    ct._cailloux(img, rng, 12, ["pierre_1"])
    return img


def tex_calcite(rng):
    """Gours : petits barrages de calcite en écailles."""
    img = ct._toile("pierre_1")
    _nuancer(img, rng, ct._onde(rng, 2, 5), "gris_4", "gris_3", 0.1, 0.5)
    r = np.sin(2 * math.pi * (4 * ct.YY) / ct.P + 2.2 * ct._onde(rng, 1, 3, 6))
    img[(r > 0.985) & (rng.random(r.shape) < 0.6)] = PAL["gris_4"]
    return img


def tex_gravats(rng):
    img = ct._toile("roche_ombre")
    ct._cailloux(img, rng, 150, ["pierre_1", "gris_3", "gris_3"], (1, 5))
    return img


def tex_roche(rng):
    img = ct._toile("nuit_1")
    b = ct._onde(rng, 2, 6)
    img[b > 1.5] = PAL["brun_1"]
    ct._semis(img, rng, "nuit_2", 110)
    return img


# ------------------------------------------------------------------ roche et parois
def champ(m, rng):
    """Champ lissé des coins (> 0,5 : roche), le même que carte_tuiles.masque, sur T + 1 lignes."""
    hg, hd, bg, bd = (1.0 if m & b else 0.0 for b in (1, 2, 4, 8))
    y, x = np.mgrid[0:T, 0:T].astype(float)
    u, v = ct._lisse((x + 0.5) / T), ct._lisse((y + 0.5) / T)
    c = hg * (1 - u) * (1 - v) + hd * u * (1 - v) + bg * (1 - u) * v + bd * u * v
    env = np.sin(math.pi * (x + 0.5) / T) * np.sin(math.pi * (y + 0.5) / T)
    c = c + 0.32 * ct._bruit(rng, 2.2, 3) * env
    bas = (bg * (1 - u[0]) + bd * u[0])[None, :]
    return np.vstack([c, bas])


def _champ(m, vx):
    return champ(m, np.random.default_rng(ct._graine(m, vx % 4, "bord")))


def tuile_roche(m, var, tex):
    vx, vy = var % PERIODE, var // PERIODE
    img = np.zeros((T, T, 4), np.uint8)
    c = _champ(m, vx)[:T]
    t = tex[vy * T:(vy + 1) * T, vx * T:(vx + 1) * T]
    dedans = c > 0.5
    img[dedans] = t[dedans]
    if m != 15:
        for seuil, coul in ((0.80, "gris_1"), (0.70, "gris_2"), (0.61, "roche_ombre"), (0.545, "gris_4")):
            img[dedans & (c < seuil)] = PAL[coul]
    return img


def tex_paroi(rng):
    """Paroi de calcaire, HAUTEUR lignes x P colonnes (périodique en x) : bancs, coulées, fissures."""
    p = T * PERIODE
    x = np.arange(p)[None, :].repeat(HAUTEUR, 0).astype(float)
    d = np.arange(HAUTEUR)[:, None].repeat(p, 1).astype(float)

    def onde(kmin, kmax, n, ky=0.0):
        b = np.zeros((HAUTEUR, p))
        for _ in range(n):
            k = int(rng.integers(kmin, kmax))
            b += np.sin(2 * math.pi * k * x / p + rng.uniform(-ky, ky) * d + rng.uniform(0, 6.28))
        return b / math.sqrt(n / 2)
    val = 0.62 - 0.40 * d / HAUTEUR                       # clair en haut, sombre au pied
    val += 0.10 * onde(4, 18, 7, 0.03) + 0.05 * onde(20, 60, 8, 0.05)
    lits = d + 2.2 * onde(1, 6, 4)
    for h0 in (13, 29, 42):                               # joints des bancs
        val[np.abs(lits - h0) < 0.9] -= 0.20
        val[np.abs(lits - h0 - 1.6) < 0.8] += 0.12
    rampe = ["gris_1", "gris_2", "roche_ombre", "gris_3", "pierre_1", "gris_4", "pierre_2", "gris_5"]
    idx = np.clip((val * 8.2).astype(int), 0, 7)
    img = np.zeros((HAUTEUR, p, 4), np.uint8)
    for k, c in enumerate(rampe):
        img[idx == k] = PAL[c]
    for _ in range(26):                                   # coulées de calcite
        x0, l = int(rng.integers(0, p)), int(rng.integers(8, 34))
        larg = int(rng.integers(1, 4))
        for k in range(l):
            w = larg if k < l * 0.6 else max(1, larg - 1)
            for q in range(w):
                img[k, (x0 + q) % p] = PAL["gris_5" if q == 0 else "pierre_2"]
            img[k, (x0 + w) % p] = PAL["gris_3"]
    for _ in range(22):                                   # fissures
        x0, y0 = int(rng.integers(0, p)), int(rng.integers(6, 30))
        for k in range(int(rng.integers(6, 20))):
            if y0 + k < HAUTEUR:
                img[y0 + k, x0 % p] = PAL["gris_1"]
            x0 += int(rng.choice([-1, 0, 0, 1]))
    img[:2] = PAL["gris_1"]                               # ombre sous la lèvre
    img[-3:] = PAL["gris_1"]
    img[-5:-3][idx[-5:-3] > 1] = PAL["gris_2"]
    return img


def bandes_paroi(m, vx, tex):
    """La paroi qui pend sous le bord bas de la roche de la case (3 cases de haut)."""
    out = np.zeros((T * 3, T, 4), np.uint8)
    if m in (0, 15):
        return out
    roche = _champ(m, vx) > 0.5
    for x in range(T):
        for y in range(T):
            if roche[y, x] and not roche[y + 1, x]:
                y1 = min(T * 3, y + 1 + HAUTEUR)
                out[y + 1:, x] = 0
                out[y + 1:y1, x] = tex[:y1 - y - 1, vx * T + x]
    return out


def tuiles():
    os.makedirs(os.path.join(TUILES, "nappes"), exist_ok=True)
    ct.periode(PERIODE)
    ct.TERRAINS["sol_grotte"] = (tex_sol, ["gris_2", "gris_1"], "gris_4", False)
    ct._TEX["sol_grotte"] = tex_sol(np.random.default_rng(ct._graine("sol_grotte")))
    Image.fromarray(ct._planche("sol_grotte", PERIODE), "RGBA").save(os.path.join(TUILES, "sol.png"))
    tr = tex_roche(np.random.default_rng(ct._graine("roche_grotte")))
    pl = np.zeros((T * PERIODE ** 2, T * 16, 4), np.uint8)
    for var in range(PERIODE ** 2):
        for m in range(1, 16):
            pl[var * T:(var + 1) * T, m * T:(m + 1) * T] = tuile_roche(m, var, tr)
    Image.fromarray(pl, "RGBA").save(os.path.join(TUILES, "roche.png"))
    tp = tex_paroi(np.random.default_rng(ct._graine("paroi_grotte")))
    ps = [np.zeros((T * PERIODE, T * 16, 4), np.uint8) for _ in range(3)]
    for vx in range(PERIODE):
        for m in range(16):
            b = bandes_paroi(m, vx, tp)
            for k in range(3):
                ps[k][vx * T:(vx + 1) * T, m * T:(m + 1) * T] = b[k * T:(k + 1) * T]
    for k in range(3):
        Image.fromarray(ps[k], "RGBA").save(os.path.join(TUILES, "paroi_%d.png" % k))
    ct.periode(ct.PERIODE_NAPPE)
    for nom, f in (("argile", tex_argile), ("calcite", tex_calcite), ("gravats", tex_gravats)):
        ct._TEX[nom] = f(np.random.default_rng(ct._graine(nom, "grotte")))
        Image.fromarray(ct._planche(nom, ct.PERIODE_NAPPE), "RGBA").save(os.path.join(TUILES, "nappes", nom + ".png"))


# ------------------------------------------------------------------ concrétions
CALC = ["gris_1", "gris_2", "roche_ombre", "gris_3", "pierre_1", "gris_4", "pierre_2", "gris_5", "ciel_4"]


def _cone(img, rng, cx, pied, h, r, colonne=False):
    """Stalagmite (ou colonne) : révolution bosselée, anneaux de croissance, lumière en haut à gauche."""
    ph = [rng.uniform(0, 6.28) for _ in range(4)]
    for k in range(h):
        t = k / max(1, h - 1)                              # 0 au pied, 1 en haut
        if colonne:
            f = 0.62 + 0.38 * abs(2 * t - 1) ** 1.6
        else:
            f = (1 - t) ** 0.72 * 0.86 + 0.14 * (1 - t ** 6)
        f *= 1 + 0.05 * math.sin(k * 0.43 + ph[0]) + 0.07 * math.sin(k * 0.17 + ph[1])
        w = max(0.8, r * f)
        dx = 0.8 * math.sin(k * 0.09 + ph[2])
        y = pied - k
        for x in range(math.floor(cx + dx - w), math.ceil(cx + dx + w) + 1):
            n = (x - cx - dx) / w
            if abs(n) > 1:
                continue
            # le pied s'arrondit (vue 3/4)
            if k < r * 0.35 and k < r * 0.35 * (1 - math.sqrt(max(0, 1 - n * n))):
                continue
            v = 0.70 - 0.48 * n - 0.35 * n * n + 0.10 * t
            v += 0.05 * math.sin(k * 0.62 + 2.2 * n * n + ph[3]) + 0.07 * math.sin(n * 9 + ph[1] + k * 0.03)
            v += rng.uniform(-0.05, 0.05)
            if colonne:                                    # elle monte se perdre dans le noir de la voûte
                v -= max(0.0, t - 0.55) * 1.5
            if abs(n) > 1 - 1.2 / w:
                v = min(v, 0.30 if n < 0 else 0.12)
            px(img, x, y, CALC[max(1, min(8, int(v * 9)))])
    if not colonne:
        px(img, round(cx + 0.8 * math.sin(h * 0.09 + ph[2])), pied - h, "ciel_4")


def stalagmites():
    for n in range(1, 7):                                  # petites, en bouquet
        rng = random.Random(100 + n)
        img = nouvelle_fine(20, 20)
        pts = sorted((rng.uniform(8, 32), rng.uniform(31, 38), rng.randint(9, 22), rng.uniform(3, 5)) for _ in range(rng.randint(2, 4)))
        for cx, pied, h, r in sorted(pts, key=lambda p: p[1]):
            _cone(img, rng, cx, int(pied), h, r)
        sauver(img, "sprites/grotte/stalagmite_petite_%d.png" % n)
    for n in range(1, 7):                                  # grandes, avec une ou deux petites au pied
        rng = random.Random(200 + n)
        img = nouvelle_fine(28, 48)
        _cone(img, rng, 28 + rng.uniform(-3, 3), 88, rng.randint(52, 80), rng.uniform(10, 14))
        for s in (-1, 1):
            if rng.random() < 0.75:
                _cone(img, rng, 28 + s * rng.uniform(13, 19), rng.randint(90, 94), rng.randint(14, 32), rng.uniform(4, 6))
        sauver(img, "sprites/grotte/stalagmite_grande_%d.png" % n)
    for n in range(1, 5):                                  # colonnes qui touchent la voûte
        rng = random.Random(300 + n)
        img = nouvelle_fine(28, 64)
        _cone(img, rng, 28, 120, 118, rng.uniform(13, 17), True)
        _cone(img, rng, 28 + rng.choice([-1, 1]) * 18, 124, rng.randint(16, 30), 5)
        sauver(img, "sprites/grotte/colonne_%d.png" % n)


# ------------------------------------------------------------------ formes peintes (art pariétal)
def _poly(pts, x, y):
    dedans = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            dedans = not dedans
        j = i
    return dedans


# silhouettes dans un carré 0..1 (x vers la droite, y vers le bas), tête à droite
BISON = [(.02, .42), (.08, .30), (.30, .26), (.46, .08), (.62, .05), (.74, .16), (.86, .22), (.97, .40), (.95, .56), (.86, .62),
         (.80, .56), (.74, .66), (.73, .97), (.67, .97), (.66, .72), (.50, .74), (.34, .68), (.27, .72), (.27, .97), (.20, .97),
         (.17, .66), (.08, .58), (.06, .48), (.03, .72), (.00, .70)]
CHEVAL = [(.02, .36), (.12, .30), (.34, .34), (.55, .30), (.70, .14), (.80, .04), (.85, .08), (.98, .24), (.95, .31), (.84, .25),
          (.76, .42), (.73, .58), (.76, .97), (.71, .97), (.65, .66), (.40, .66), (.28, .62), (.25, .97), (.19, .97), (.17, .60),
          (.08, .50), (.05, .72), (.00, .68)]
CERF = [(.04, .48), (.12, .42), (.40, .44), (.58, .40), (.70, .26), (.76, .22), (.92, .32), (.90, .38), (.78, .37), (.72, .56),
        (.70, .66), (.72, .98), (.68, .98), (.63, .70), (.36, .68), (.27, .66), (.25, .98), (.20, .98), (.18, .62), (.08, .58)]


def _bete(img, rng, pts, x0, y0, l, h, plein, trait):
    for y in range(h):
        for x in range(l):
            u, v = (x + .5) / l, (y + .5) / h
            if not _poly(pts, u, v):
                continue
            bord = not all(_poly(pts, u + dx / l, v + dy / h) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if bord:
                if rng.random() < 0.94:
                    px(img, x0 + x, y0 + y, trait)
            elif rng.random() < 0.90 - 0.45 * v:            # pigment usé vers le ventre
                px(img, x0 + x, y0 + y, plein)
    if pts is CERF:                                         # la ramure
        bx, by = x0 + int(.76 * l), y0 + int(.22 * h)
        for s in (-1, 1):
            x, y = bx, by
            for k in range(int(h * .42)):
                px(img, x, y, trait)
                if k % 4 == 3:
                    for q in range(1, 4):
                        px(img, x + s * q, y - q, trait)
                y -= 1
                x += s if k % 3 == 0 else 0


MAIN = ["..1.1.1...", "..1.1.1.1.", "1.1.1.1.1.", "1.1.1.1.1.", "1.1111111.", "11.111111.", ".11111111.", "..1111111.", "..111111..", "...1111..."]


def _main_negative(img, rng, x0, y0, coul, miroir):
    """Main négative : le pigment soufflé tout autour, la main reste en clair (la paroi)."""
    for y in range(-4, 14):
        for x in range(-4, 14):
            d = math.hypot((x - 4.5) / 8.4, (y - 5) / 8.6)
            if d > 1 or rng.random() < max(0, d - .62) * 2.2:
                continue
            c = 9 - x if miroir else x
            if 0 <= y < 10 and 0 <= c < 10 and MAIN[y][c] == "1":
                continue
            px(img, x0 + x, y0 + y, coul)


def _fresque(img, rng, l, h):
    """Peint une fresque, seulement là où il y a de la paroi (pixels déjà posés)."""
    calque = nouvelle_fine(l // 2, h // 2)
    _composer(calque, rng, l, h)
    for y in range(h):
        for x in range(l):
            if calque.getpixel((x, y))[3] and img.getpixel((x, y))[3]:
                img.putpixel((x, y), calque.getpixel((x, y)))


def _composer(img, rng, l, h):
    betes = [BISON, CHEVAL, CERF]
    tons = [("ocre_rouge_2", "ocre_rouge_1"), ("terre_3", "nuit_1"), ("nuit_2", "nuit_1"), ("ocre_rouge_1", "nuit_1")]
    theme = rng.randrange(4)
    if theme == 0:                                          # panneau des mains
        for k in range(3):
            _main_negative(img, rng, 7 + k * (l - 20) // 2, rng.randint(6, max(7, h - 20)), rng.choice(["ocre_rouge_2", "ocre_rouge_1", "nuit_1"]), rng.random() < .5)
    elif theme == 1:                                        # une grande bête et une main
        f, t = rng.choice(tons)
        _bete(img, rng, rng.choice(betes), 3, 7, int(l * .62), h - 12, f, t)
        _main_negative(img, rng, l - 17, rng.randint(6, h - 18), "ocre_rouge_2", False)
    else:                                                   # deux ou trois bêtes qui se suivent
        n = 2 if theme == 2 else 3
        for k in range(n):
            f, t = rng.choice(tons)
            w = (l - 6) // n
            _bete(img, rng, rng.choice(betes), 3 + k * w, rng.randint(6, 12), w - 1, int(min(h - 14, w * .8)), f, t)
    for k in range(rng.randint(4, 8)):                      # points d'ocre
        px(img, 6 + k * 4, h - 4 - (k % 2), "ocre_rouge_2")
        px(img, 7 + k * 4, h - 4 - (k % 2), "ocre_rouge_2")


def _plaque(img, rng, l, h, oy=0):
    """Pan de paroi lisse, blanchi de calcite."""
    ph = [rng.uniform(0, 6.28) for _ in range(4)]
    for y in range(h):
        for x in range(l):
            u, v = (x + .5) / l * 2 - 1, (y + .5) / h * 2 - 1
            a = math.atan2(v, u)
            r = (abs(u) ** 3 + abs(v) ** 3) ** (1 / 3)
            lim = .90 + .05 * math.sin(3 * a + ph[0]) + .04 * math.sin(7 * a + ph[1])
            if r > lim:
                continue
            c = "pierre_2" if math.sin(x * .13 + ph[2]) + math.sin(y * .3 + x * .05 + ph[3]) < .5 else "gris_5"
            if r > lim - .07:
                c = "gris_4" if v < .3 else "pierre_1"
            px(img, x, oy + y, c)


def parois():
    for n in range(1, 9):                                   # vieilles peintures d'inconnus
        rng = random.Random(500 + n * 7)
        img = nouvelle_fine(48, 24)
        _plaque(img, rng, 96, 48)
        _fresque(img, rng, 96, 48)
        sauver(img, "sprites/grotte/paroi_ornee_%d.png" % n)
    for n in range(1, 5):                                   # ligne 0 : lisse ; ligne 1 : peinte par la tribu
        rng = random.Random(700 + n * 11)
        img = nouvelle_fine(40, 48)
        etat = rng.getstate()
        _plaque(img, rng, 80, 48)
        rng.setstate(etat)
        bas = nouvelle_fine(40, 24)
        _plaque(bas, rng, 80, 48)
        _fresque(bas, rng, 80, 48)
        img.paste(bas, (0, 48))
        sauver(img, "sprites/grotte/paroi_lisse_%d.png" % n)


# ------------------------------------------------------------------ ossements, chauves-souris, lumière
def _os(img, x0, y0, x1, y1):
    n = max(abs(x1 - x0), abs(y1 - y0))
    for k in range(n + 1):
        x, y = round(x0 + (x1 - x0) * k / n), round(y0 + (y1 - y0) * k / n)
        px(img, x, y, "ciel_4")
        px(img, x, y + 1, "sable_2")
        px(img, x, y + 2, "gris_1")
    for x, y in ((x0, y0), (x1, y1)):
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            px(img, x + dx, y + dy, "sable_3")


def ossements():
    for n in range(1, 5):
        rng = random.Random(800 + n)
        img = nouvelle_fine(28, 16)
        for _ in range(4):
            x, y = rng.randint(4, 38), rng.randint(14, 26)
            _os(img, x, y, x + rng.randint(8, 14), y + rng.randint(-5, 3))
        for k in range(5):                                  # côtes
            for q in range(9):
                px(img, 6 + k * 4 + int(3 * math.sin(q * .35)), 18 - q, "sable_3" if q > 2 else "sable_2")
        cx, cy = rng.randint(34, 40), 17                    # crâne d'ours, museau à droite
        for y in range(-8, 9):
            for x in range(-9, 15):
                crane = (x / 7.0) ** 2 + (y / 5.6) ** 2 <= 1
                museau = 4 <= x <= 11 and -1 <= y <= 4 - (x > 9)
                if crane or museau:
                    c = "ciel_4" if y < -2 else ("sable_3" if y < 2 else "sable_2")
                    if y > 3 or (museau and y >= 3):
                        c = "sable_1"
                    px(img, cx + x, cy + y, c)
        for dx, dy in ((2, -1), (3, -1), (2, 0), (3, 0), (10, 1), (10, 0)):
            px(img, cx + dx, cy + dy, "nuit_1")
        for dx in (6, 8):
            px(img, cx + dx, cy + 4, "nuit_1")
        sauver(img, "sprites/grotte/ossements_%d.png" % n)


def chauves_souris():
    """Ligne 0 : grappe pendue à la paroi ; ligne 1 : l'envol (dessins de chauve_souris.png)."""
    vol = Image.open(os.path.join(ct.RACINE, "assets", "sprites", "chauve_souris.png")).convert("RGBA")
    for n in range(1, 4):
        rng = random.Random(900 + n)
        img = nouvelle_fine(16 * 6, 32 * 2)
        for f in range(6):
            r2 = random.Random(n)
            for k in range(3 + n % 2):
                x, y = 6 + k * 6 + r2.randint(-1, 1) + f * 32, 8 + r2.randint(0, 9)
                remue = 1 if (f == 3 and k == n % 3) else 0
                for q in range(11):
                    w = [1, 2, 2, 3, 3, 3, 3, 2, 2, 1, 1][q]
                    for dx in range(-w, w + 1):
                        c = "brun_2" if dx <= 0 else "brun_1"
                        if abs(dx) == w:
                            c = "nuit_1"
                        if q in (3, 4, 5) and dx == -1:
                            c = "terre_1"
                        px(img, x + dx + remue, y + q, c)
                px(img, x - 1 + remue, y + 11, "brun_2")
                px(img, x + 1 + remue, y + 11, "brun_2")
            v = vol.crop((f * 32, 0, f * 32 + 32, 24))
            img.paste(v, (f * 32, 64 + 14), v)
        sauver(img, "sprites/grotte/chauves_souris_%d.png" % n)


def _tache(img, rng, cx, cy, rx, ry, couleurs):
    """Tache de lumière au sol, en paliers francs aux bords irréguliers."""
    ph = [rng.uniform(0, 6.28) for _ in range(3)]
    for y in range(img.height):
        for x in range(img.width):
            u, v = (x - cx) / rx, (y - cy) / ry
            a = math.atan2(v, u)
            r = math.hypot(u, v) * (1 + .07 * math.sin(3 * a + ph[0]) + .05 * math.sin(7 * a + ph[1]) + .03 * math.sin(13 * a + ph[2]))
            for lim, c in couleurs:
                if r < lim:
                    px(img, x, y, c)
                    break


def _fougere(img, rng, x, y, h):
    for s in (-1, -0.45, 0.1, 0.55, 1):
        for k in range(h):
            fx, fy = x + s * k * .8, y - k + (k * k) / (h * 1.6)
            px(img, round(fx), round(fy), "vegetation_3")
            if k % 2:
                px(img, round(fx), round(fy) + 1, "vegetation_2")
                px(img, round(fx) + 1, round(fy) - 1, "vegetation_4")


def _pierre(img, rng, cx, cy, r):
    for y in range(-r, r + 1):
        for x in range(-r - 2, r + 3):
            n = (x / (r + 1.5)) ** 2 + (y / r) ** 2
            if n <= 1:
                v = .62 - .3 * x / r - .45 * y / r
                px(img, cx + x, cy + y, CALC[max(1, min(7, int(v * 7)))] if n < .78 else "gris_1")


def sortie():
    """La sortie sur la carte de la grotte : une brèche de jour. En jeu, il n'y a pas de dessin,
    seulement de la lumière (scripts/clarte.gd)."""
    img = nouvelle_fine(16, 16)
    for y in range(32):
        demi = 5 + 9 * min(1, math.sin(min(y, 24) / 24 * math.pi / 2))
        for x in range(32):
            d = abs(x - 15.5)
            if y > 1 and d < demi:
                px(img, x, y, "ciel_4" if d < demi - 4 and y > 6 else "sable_3")
    sauver(img, "sprites/grotte/sortie.png")


def lumieres():
    sortie()
    for n in range(1, 4):                                   # puits de jour : éboulis, fougères, feuilles tombées
        rng = random.Random(50 + n)
        img = nouvelle_fine(56, 40)
        _tache(img, rng, 56, 46, 48, 28, [(.45, "sable_3"), (.70, "pierre_2"), (.90, "pierre_1"), (1.0, "gris_3")])
        for _ in range(7):
            a = rng.uniform(0, 6.28)
            _pierre(img, rng, int(56 + 38 * math.cos(a)), int(46 + 20 * math.sin(a)), rng.randint(3, 6))
        for _ in range(6):
            a = rng.uniform(0, 6.28)
            _fougere(img, rng, 56 + 32 * math.cos(a), 48 + 17 * math.sin(a), rng.randint(8, 14))
        for _ in range(22):
            x, y = rng.randint(26, 84), rng.randint(32, 62)
            c = rng.choice(["roux_4", "roux_3", "terre_4"])
            px(img, x, y, c)
            px(img, x + 1, y, c)
        sauver(img, "sprites/grotte/puits_de_jour_%d.png" % n)


if __name__ == "__main__":
    tuiles()
    stalagmites()
    parois()
    ossements()
    chauves_souris()
    lumieres()
    print("grotte : tuiles et objets dessinés")
