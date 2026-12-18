"""Tuiles de sol de la carte vue de dessus (vue 3/4).

Chaque terrain (eau profonde, eau, sable, herbe, forêt…) a une planche de 16 colonnes x 4 lignes
de tuiles de 32x32 pixels d'art (16 unités du monde) :
- la colonne est le masque des quatre coins couverts par le terrain (bit 1 = haut gauche,
  2 = haut droit, 4 = bas gauche, 8 = bas droit) ; 15 = tuile pleine ;
- la ligne est la case de la texture périodique (4 x 4 tuiles) : le jeu la choisit selon la
  position de la case, (x mod 4) + 4 (y mod 4), pour un sol sans couture.

Les bords sont organiques : un champ lissé entre les coins, perturbé par un bruit qui s'annule
au bord de la tuile, de sorte que deux tuiles voisines se raccordent toujours au milieu de leur
arête commune. Le jeu empile un calque par terrain, du plus bas (eau profonde) au plus haut
(neige) : chaque terrain recouvre ceux d'en dessous selon son masque.

Vue 3/4 : le bord bas d'un terrain surélevé montre sa tranche (berge, falaise, congère) et son
bord haut une arête éclairée ; le sable dessine l'écume sur l'eau tout autour de lui.

Toutes les couleurs viennent de la palette de l'âge (data/palettes/prehistoire.json), sans
semi-transparence. Usage : python3 outils/carte_tuiles.py
"""
import json
import math
import os

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = 32            # côté d'une tuile en pixels d'art
VARIANTES = 16   # 4 x 4 cases de la texture périodique
SORTIE = os.path.join(RACINE, "assets", "tiles", "carte")

with open(os.path.join(RACINE, "data", "palettes", "prehistoire.json"), encoding="utf-8") as f:
    PAL = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in json.load(f)["couleurs"].items()}
VIDE = (0, 0, 0, 0)


def _graine(*cles) -> int:
    h = 2166136261
    for c in str(cles).encode():
        h = ((h ^ c) * 16777619) & 0xFFFFFFFF
    return h


def _bruit(rng, freq=3, n_ondes=4):
    """Bruit lisse dans [-1, 1] sur la tuile (somme d'ondes de phases tirées)."""
    y, x = np.mgrid[0:T, 0:T].astype(float) / T
    b = np.zeros((T, T))
    for _ in range(n_ondes):
        a = rng.uniform(0, 2 * math.pi)
        k = rng.uniform(freq * 0.6, freq * 1.4) * 2 * math.pi
        b += np.sin(k * (x * math.cos(a) + y * math.sin(a)) + rng.uniform(0, 2 * math.pi))
    return b / n_ondes


def _lisse(t):
    return t * t * (3 - 2 * t)


def masque(m: int, rng) -> np.ndarray:
    """Vrai là où le terrain couvre la tuile, pour le masque de coins m."""
    hg, hd, bg, bd = (1.0 if m & b else 0.0 for b in (1, 2, 4, 8))
    y, x = np.mgrid[0:T, 0:T].astype(float)
    u = _lisse((x + 0.5) / T)
    v = _lisse((y + 0.5) / T)
    champ = hg * (1 - u) * (1 - v) + hd * u * (1 - v) + bg * (1 - u) * v + bd * u * v
    enveloppe = np.sin(math.pi * (x + 0.5) / T) * np.sin(math.pi * (y + 0.5) / T)
    champ += 0.32 * _bruit(rng, 2.2, 3) * enveloppe
    return champ > 0.5


def masque_etendu(m: int, rng) -> np.ndarray:
    """Masque avec 4 lignes de plus en bas et 1 pixel de marge : la ligne sous la tuile prolonge
    le bord bas (sert à savoir où commence la tranche et où tombe l'écume)."""
    base = masque(m, rng)
    e = np.zeros((T + 6, T + 2), dtype=bool)
    e[1:T + 1, 1:T + 1] = base
    for k in range(5):
        e[T + 1 + k, 1:T + 1] = base[-1]
    # au-delà du bord, le champ continue comme sur le bord (il est continu d'une tuile à l'autre)
    e[1:T + 1, 0] = base[:, 0]
    e[1:T + 1, T + 1] = base[:, -1]
    e[0, 1:T + 1] = base[0]
    return e


# ------------------------------------------------------------------ textures pleines
# Chaque terrain a une texture périodique de P x P pixels (4 x 4 tuiles) : le jeu choisit la
# variante d'une case selon sa position (x mod 4, y mod 4), si bien que les tuiles voisines se
# raccordent sans couture et que le motif ne se répète qu'une fois tous les 128 pixels.
P = T * 4
YY, XX = np.mgrid[0:P, 0:P].astype(float)


def _onde(rng, kmin=1, kmax=4, n=12):
    """Bruit lisse périodique sur P x P, d'écart type 1 environ : beaucoup d'ondes de directions
    variées, pour des taches rondes et irrégulières plutôt que des bandes."""
    b = np.zeros((P, P))
    for _ in range(n):
        kx, ky = rng.integers(-kmax, kmax + 1, 2)
        if abs(kx) + abs(ky) < kmin:
            kx = kmin
        b += np.sin(2 * math.pi * (kx * XX + ky * YY) / P + rng.uniform(0, 2 * math.pi))
    return b / math.sqrt(n * 0.5)


def _toile(couleur):
    img = np.zeros((P, P, 4), np.uint8)
    img[:] = PAL[couleur]
    return img


def _semis(img, rng, couleur, n, taille=1):
    for _ in range(n):
        x, y = rng.integers(0, P - taille + 1, 2)
        img[y:y + taille, x:x + taille] = PAL[couleur]


def _brins(img, rng, n, couleurs, hauteur=(2, 4)):
    """Petites touffes en V (vue 3/4 : les brins montent vers le haut de l'écran)."""
    for _ in range(n):
        x, y = int(rng.integers(1, P - 2)), int(rng.integers(4, P))
        h = int(rng.integers(*hauteur))
        c = PAL[couleurs[rng.integers(len(couleurs))]]
        for k in range(h):
            img[(y - k) % P, x % P] = c
        img[(y - h + 1) % P, (x - 1) % P] = c
        img[(y - h + 2) % P, (x + 1) % P] = c


def _vaguelettes(img, rng, n, couleur, longueur=(2, 5)):
    for _ in range(n):
        x, y = int(rng.integers(0, P)), int(rng.integers(0, P))
        for k in range(int(rng.integers(*longueur))):
            img[y, (x + k) % P] = PAL[couleur]


def tex_eau_profonde(rng):
    img = _toile("ciel_1")
    _vaguelettes(img, rng, 26, "eau_1", (3, 7))
    return img


def tex_eau(rng):
    img = _toile("eau_1")
    b = _onde(rng, 2, 5)
    img[b < -1.6] = PAL["ciel_1"]
    _vaguelettes(img, rng, 30, "eau_2", (2, 5))
    return img


def tex_sable(rng):
    img = _toile("sable_2")
    b = _onde(rng, 2, 5)
    img[b > 1.7] = PAL["sable_3"]
    ride = np.sin(2 * math.pi * (3 * XX + 9 * YY) / P + 1.4 * _onde(rng, 1, 2, 3))
    img[(ride > 0.96) & (b <= 1.7)] = PAL["sable_3"]
    _semis(img, rng, "sable_1", 40)
    _semis(img, rng, "terre_4", 12)
    return img


def tex_rive(rng):
    img = _toile("terre_3")
    b = _onde(rng, 2, 5)
    img[b > 1.2] = PAL["terre_4"]
    img[b < -1.3] = PAL["terre_2"]
    _semis(img, rng, "pierre_2", 25)
    _brins(img, rng, 30, ["vegetation_3", "vegetation_2"])
    return img


def tex_herbe(rng):
    img = _toile("vegetation_3")
    b = _onde(rng, 2, 5)
    img[b > 1.35] = PAL["vegetation_4"]
    img[b < -1.3] = PAL["vegetation_2"]
    _brins(img, rng, 150, ["vegetation_2", "vegetation_2", "vegetation_4"])
    _semis(img, rng, "vegetation_5", 10)
    return img


def tex_steppe(rng):
    img = _toile("vegetation_4")
    b = _onde(rng, 2, 5)
    img[b > 1.2] = PAL["sable_3"]
    img[b < -1.3] = PAL["sable_2"]
    _brins(img, rng, 140, ["sable_1", "vegetation_5", "vegetation_3"], (2, 5))
    return img


def tex_foret(rng):
    img = _toile("vegetation_1")
    b = _onde(rng, 2, 5)
    img[b > 1.2] = PAL["vegetation_2"]
    img[b < -1.35] = PAL["terre_1"]
    _semis(img, rng, "terre_2", 50)
    _semis(img, rng, "vegetation_0", 60)
    _brins(img, rng, 50, ["vegetation_2", "aiguille_2"])
    return img


def tex_marais(rng):
    img = _toile("vegetation_2")
    b = _onde(rng, 2, 4)
    img[b > 1.1] = PAL["eau_1"]
    img[(b > 0.85) & (b <= 1.1)] = PAL["terre_1"]
    img[b < -0.9] = PAL["vegetation_1"]
    _brins(img, rng, 110, ["vegetation_3", "vegetation_1"], (3, 6))
    return img


def tex_toundra(rng):
    img = _toile("pierre_2")
    b = _onde(rng, 2, 5)
    img[b > 1.6] = PAL["ciel_4"]
    img[b < -1.3] = PAL["vegetation_3"]
    _semis(img, rng, "vegetation_2", 50)
    _semis(img, rng, "pierre_1", 40)
    return img


def tex_roche(rng):
    img = _toile("pierre_1")
    b = _onde(rng, 2, 5)
    img[b > 1.0] = PAL["pierre_2"]
    for _ in range(14):
        x, y = int(rng.integers(0, P)), int(rng.integers(0, P))
        for _k in range(int(rng.integers(4, 10))):
            img[y % P, x % P] = PAL["roche_ombre"]
            x += int(rng.choice([-1, 0, 1]))
            y += 1
    _semis(img, rng, "roche_ombre", 30)
    return img


def tex_neige(rng):
    img = _toile("ciel_4")
    b = _onde(rng, 2, 5)
    img[b < -1.4] = PAL["neige_ombre"]
    _semis(img, rng, "neige_ombre", 30)
    return img


# terrain -> (texture, tranche (couleurs de haut en bas), arête haute, écume)
TERRAINS = {
    "eau_profonde": (tex_eau_profonde, [], None, False),
    "eau": (tex_eau, [], None, False),
    "sable": (tex_sable, ["sable_1", "terre_3"], "sable_3", True),
    "rive": (tex_rive, ["terre_2", "terre_1"], "terre_4", True),
    "marais": (tex_marais, ["terre_1"], None, False),
    "steppe": (tex_steppe, ["sable_1"], "vegetation_5", False),
    "herbe": (tex_herbe, ["vegetation_2", "terre_2"], "vegetation_4", False),
    "foret": (tex_foret, ["vegetation_0"], None, False),
    "toundra": (tex_toundra, ["pierre_1"], "ciel_4", False),
    "roche": (tex_roche, ["roche_ombre", "roche_ombre", "nuit_2", "nuit_2"], "pierre_2", False),
    "neige": (tex_neige, ["neige_ombre", "neige_ombre", "pierre_1"], None, False),
}


def tuile(terrain: str, m: int, var: int, tex=None) -> np.ndarray:
    """Tuile du terrain pour le masque m et la variante var. tex : texture 32x32 imposée (tuile de
    Wang PixelLab, outils/pixellab/sols_pixellab.py) au lieu de la case var de la texture périodique."""
    tex_f, tranche, arete, ecume = TERRAINS[terrain]
    if tex is None:
        tex = _TEX[terrain]
        vx, vy = var % 4, var // 4
        tex = tex[vy * T:(vy + 1) * T, vx * T:(vx + 1) * T]
    rng_m = np.random.default_rng(_graine(m, var % 4, "bord"))
    e = masque_etendu(m, rng_m)
    dedans = e[1:T + 1, 1:T + 1]
    img = np.zeros((T, T, 4), np.uint8)
    img[dedans] = tex[dedans]
    if m == 15:
        return img
    # tranche : les pixels du terrain dont un des pixels du dessous (jusqu'à len(tranche)) est dehors
    for y in range(T):
        for x in range(T):
            if not dedans[y, x]:
                continue
            for k, c in enumerate(tranche):
                if not e[y + 2 + k, x + 1]:
                    img[y, x] = PAL[tranche[len(tranche) - 1 - k]] if k < len(tranche) else img[y, x]
                    break
            else:
                if arete and not e[y, x + 1]:
                    img[y, x] = PAL[arete]
    if ecume:
        for y in range(T):
            for x in range(T):
                if dedans[y, x]:
                    continue
                voisins = [e[y + 1 + dy, x + 1 + dx] for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-2, 0))]
                if any(voisins):
                    img[y, x] = PAL["eau_2"]
    return img


_TEX = {}


def generer():
    """Terrains encore procéduraux : ceux qui ont leur jeu de tuiles PixelLab
    (outils/pixellab/sols/<terrain>.json) sont faits par outils/pixellab/sols_pixellab.py."""
    os.makedirs(SORTIE, exist_ok=True)
    for terrain, (tex_f, *_r) in TERRAINS.items():
        _TEX[terrain] = tex_f(np.random.default_rng(_graine(terrain, "texture")))
    for terrain in TERRAINS:
        if os.path.exists(os.path.join(RACINE, "outils", "pixellab", "sols", terrain + ".json")):
            continue
        planche = np.zeros((T * VARIANTES, T * 16, 4), np.uint8)
        for var in range(VARIANTES):
            for m in range(16):
                planche[var * T:(var + 1) * T, m * T:(m + 1) * T] = tuile(terrain, m, var)
        Image.fromarray(planche, "RGBA").save(os.path.join(SORTIE, terrain + ".png"))
    print("tuiles :", ", ".join(TERRAINS))


if __name__ == "__main__":
    generer()
