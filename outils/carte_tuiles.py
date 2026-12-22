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
PERIODE = 8      # terrains : texture périodique de 8 x 8 cases (64 variantes, motif tous les 128 unités)
PERIODE_NAPPE = 4  # nappes (taches d'un autre sol dans un terrain) : 4 x 4 cases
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


# Bords effrangés (retour du critique du 22/12 : « bords droits », « carrés ») : force du bruit qui
# déchire le bord. Les nappes et les sols mous se mêlent par touffes et langues irrégulières ; la
# berge, la roche et la neige gardent un bord franc (tranche, écume).
BORD_FRANC = 0.32
BORD_MOU = {"marais": 0.75, "steppe": 0.75, "herbe": 0.6, "foret": 0.75, "toundra": 0.75}
BORD_NAPPE = 1.0
NAPPES_FRANCHES = ("sable_mouille", "galets", "vase_rive", "herbier", "eboulis", "lichen")   # au bord de l'eau, sur la roche


def _bruit_commun() -> np.ndarray:
    """Bruit périodique d'une tuile à l'autre, le même pour toutes : il déplace aussi le point où le
    bord passe d'une tuile à sa voisine, sans jamais rompre le raccord."""
    y, x = (np.mgrid[0:T, 0:T].astype(float) + 0.5) / T * 2 * math.pi
    return (np.sin(x + 1.1) * np.sin(y + 0.4) + 0.7 * np.sin(2 * x + 3 * y + 2.0) + 0.7 * np.sin(3 * x - 2 * y + 0.7)
            + 0.6 * np.sin(6 * x + y + 1.0) + 0.6 * np.sin(x - 7 * y + 2.6)) / 2.2


def masque(m: int, rng, force: float = BORD_FRANC) -> np.ndarray:
    """Vrai là où le terrain couvre la tuile, pour le masque de coins m."""
    if m == 15:
        return np.ones((T, T), bool)
    hg, hd, bg, bd = (1.0 if m & b else 0.0 for b in (1, 2, 4, 8))
    y, x = np.mgrid[0:T, 0:T].astype(float)
    u = _lisse((x + 0.5) / T)
    v = _lisse((y + 0.5) / T)
    champ = hg * (1 - u) * (1 - v) + hd * u * (1 - v) + bg * (1 - u) * v + bd * u * v
    enveloppe = np.sin(math.pi * (x + 0.5) / T) * np.sin(math.pi * (y + 0.5) / T)
    if force <= BORD_FRANC:
        return champ + force * _bruit(rng, 2.2, 3) * enveloppe > 0.5
    # le bruit s'éteint au plein et au vide : aucun trou loin du bord, aucun pixel perdu aux coins
    libre = np.clip(4 * champ * (1 - champ), 0, 1)
    env = np.minimum(1.0, 1.6 * np.sqrt(enveloppe))
    dessin = (_bruit(rng, 1.6, 3) + 0.7 * _bruit(rng, 4.5, 4)) * env + 0.28 * _bruit_commun()
    return champ + force * dessin * libre > 0.5


def masque_etendu(m: int, rng, force: float = BORD_FRANC) -> np.ndarray:
    """Masque avec 4 lignes de plus en bas et 1 pixel de marge : la ligne sous la tuile prolonge
    le bord bas (sert à savoir où commence la tranche et où tombe l'écume)."""
    base = masque(m, rng, force)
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
P = T * PERIODE
YY, XX = np.mgrid[0:P, 0:P].astype(float)


def periode(k):
    """Change la période des textures qui suivent (k x k cases)."""
    global P, YY, XX
    P = T * k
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
    b = _onde(rng, 2, 6)
    img[b > 2.0] = PAL["ciel_4"]
    img[b < -1.8] = PAL["vegetation_3"]
    _semis(img, rng, "vegetation_2", 160)
    _semis(img, rng, "vegetation_3", 120)
    _semis(img, rng, "pierre_1", 140)
    _semis(img, rng, "gris_4", 60)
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


def tuile(terrain: str, m: int, var: int, k: int = PERIODE, tex=None) -> np.ndarray:
    """tex : texture 32x32 imposée (tuile de Wang PixelLab, outils/pixellab/sols_pixellab.py) au lieu
    de la case var de la texture périodique."""
    tex_f, tranche, arete, ecume = TERRAINS[terrain] if terrain in TERRAINS else (None, [], None, False)
    if tex is None:
        tex = _TEX[terrain]
        vx, vy = var % k, var // k
        tex = tex[vy * T:(vy + 1) * T, vx * T:(vx + 1) * T]
    force = BORD_MOU.get(terrain, BORD_FRANC) if terrain in TERRAINS else BORD_FRANC if terrain in NAPPES_FRANCHES else BORD_NAPPE
    rng_m = np.random.default_rng(_graine(m, var % 4 if force == BORD_FRANC else var, "bord"))
    e = masque_etendu(m, rng_m, force)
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
                voisins = [e[y + 1 + dy, x + 1 + dx] for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-2, 0)) if y + 1 + dy >= 0]
                if any(voisins):
                    img[y, x] = PAL["eau_2"]
    return img


# ------------------------------------------------------------------ nappes
# Taches d'un autre sol posées dans un terrain, en grandes formes organiques que le jeu tire d'un
# bruit lent : herbe grasse, prairie fleurie, terre nue, litière de feuilles, mousse, herbe sèche,
# terre craquelée, sable mouillé, galets, lichen, éboulis, vase, roselière, neige tassée, herbiers.
# Elles cassent la répétition des grandes étendues. Ajouter une nappe : une fonction ici, une
# entrée dans NAPPES et une ligne dans data/carte/generation.json « nappes ».

def _fleurs(img, rng, n, couleurs):
    for _ in range(n):
        x, y = int(rng.integers(1, P - 1)), int(rng.integers(1, P - 1))
        c = PAL[couleurs[rng.integers(len(couleurs))]]
        img[y, x] = c
        if rng.random() < 0.5:
            img[y + 1, x] = PAL["vegetation_2"]


def _cailloux(img, rng, n, couleurs, taille=(1, 3)):
    for _ in range(n):
        x, y = int(rng.integers(0, P - 4)), int(rng.integers(0, P - 4))
        w = int(rng.integers(*taille))
        h = max(1, w - int(rng.integers(0, 2)))
        img[y:y + h, x:x + w] = PAL[couleurs[rng.integers(len(couleurs))]]
        img[y + h, x:x + w] = PAL["roche_ombre"]
        if w > 1:
            img[y, x] = PAL["pierre_2"]


def nappe_herbe_grasse(rng):
    img = _toile("vegetation_2")
    b = _onde(rng, 2, 6)
    img[b > 1.7] = PAL["vegetation_3"]
    img[b < -1.7] = PAL["vegetation_1"]
    _brins(img, rng, 260, ["vegetation_1", "vegetation_3", "vegetation_3"], (3, 6))
    return img


def nappe_prairie_fleurie(rng):
    img = _toile("vegetation_3")
    b = _onde(rng, 2, 6)
    img[b > 1.8] = PAL["vegetation_4"]
    _brins(img, rng, 140, ["vegetation_2", "vegetation_4"])
    _fleurs(img, rng, 70, ["ciel_4", "sable_3", "fruit_2", "ciel_2", "ciel_4"])
    return img


def nappe_terre_nue(rng):
    img = _toile("terre_3")
    b = _onde(rng, 2, 6)
    img[b > 1.6] = PAL["terre_4"]
    img[b < -1.6] = PAL["terre_2"]
    _semis(img, rng, "terre_2", 90)
    _semis(img, rng, "terre_4", 60)
    _cailloux(img, rng, 10, ["pierre_1", "pierre_2"])
    _brins(img, rng, 18, ["vegetation_3"], (2, 3))
    return img


def nappe_litiere(rng):
    img = _toile("vegetation_1")
    b = _onde(rng, 2, 6)
    img[b > 0.6] = PAL["terre_2"]
    img[b < -1.6] = PAL["vegetation_0"]
    for _ in range(320):
        x, y = int(rng.integers(0, P - 2)), int(rng.integers(0, P - 1))
        c = PAL[["roux_4", "roux_3", "sable_1", "roux_2", "brun_2"][rng.integers(5)]]
        img[y, x:x + 2] = c
        img[y + 1, x] = PAL["terre_1"]
    return img


def nappe_mousse(rng):
    img = _toile("vegetation_2")
    b = _onde(rng, 3, 7)
    img[b > 1.4] = PAL["vegetation_3"]
    img[b < -1.6] = PAL["vegetation_1"]
    _semis(img, rng, "vegetation_3", 220)
    _semis(img, rng, "vegetation_4", 70)
    return img


def nappe_herbe_seche(rng):
    img = _toile("vegetation_4")
    b = _onde(rng, 2, 6)
    img[b > 1.6] = PAL["sable_3"]
    img[b < -1.6] = PAL["sable_2"]
    _brins(img, rng, 240, ["sable_1", "vegetation_5", "terre_4", "sable_3"], (2, 6))
    return img


def nappe_terre_craquelee(rng):
    img = _toile("terre_4")
    b = _onde(rng, 2, 5)
    img[b > 1.3] = PAL["sable_2"]
    for _ in range(40):
        x, y = int(rng.integers(0, P)), int(rng.integers(0, P))
        for _k in range(int(rng.integers(4, 9))):
            img[y % P, x % P] = PAL["terre_2"]
            if rng.random() < 0.5:
                x += 1
            else:
                y += int(rng.choice([-1, 1]))
    _brins(img, rng, 20, ["sable_1"], (2, 4))
    return img


def nappe_sable_mouille(rng):
    img = _toile("sable_1")
    b = _onde(rng, 2, 5)
    img[b > 1.3] = PAL["sable_2"]
    img[b < -1.4] = PAL["terre_3"]
    _semis(img, rng, "sable_2", 50)
    for _ in range(12):
        x, y = int(rng.integers(0, P - 3)), int(rng.integers(0, P - 2))
        img[y, x:x + 2] = PAL["ciel_4"]
    return img


def nappe_galets(rng):
    img = _toile("sable_2")
    b = _onde(rng, 2, 5)
    img[b < -1.2] = PAL["sable_1"]
    _cailloux(img, rng, 130, ["pierre_1", "pierre_2", "gris_3", "sable_1"], (1, 4))
    return img


def nappe_lichen(rng):
    img = _toile("pierre_2")
    b = _onde(rng, 3, 7)
    img[b > 1.7] = PAL["vegetation_4"]
    img[b < -1.6] = PAL["pierre_1"]
    _semis(img, rng, "vegetation_4", 160)
    _semis(img, rng, "vegetation_5", 70)
    _semis(img, rng, "sable_3", 40)
    _semis(img, rng, "pierre_1", 60)
    return img


def nappe_eboulis(rng):
    img = _toile("pierre_1")
    b = _onde(rng, 2, 6)
    img[b > 1.7] = PAL["gris_3"]
    _cailloux(img, rng, 160, ["pierre_2", "gris_4", "pierre_1"], (1, 5))
    return img


def nappe_vase(rng):
    img = _toile("terre_1")
    b = _onde(rng, 2, 5)
    img[b > 0.9] = PAL["terre_2"]
    img[b < -1.0] = PAL["eau_1"]
    _vaguelettes(img, rng, 20, "eau_2", (1, 3))
    _semis(img, rng, "brun_1", 40)
    return img


def nappe_roseliere(rng):
    img = _toile("vegetation_1")
    b = _onde(rng, 2, 5)
    img[b < -1.0] = PAL["eau_1"]
    _brins(img, rng, 260, ["vegetation_3", "vegetation_4", "vegetation_2", "sable_1"], (4, 8))
    _semis(img, rng, "roux_3", 25)
    return img


def nappe_neige_tassee(rng):
    img = _toile("ciel_4")
    b = _onde(rng, 2, 6)
    img[b < -1.7] = PAL["neige_ombre"]
    _semis(img, rng, "neige_ombre", 50)
    for _ in range(10):
        x, y = int(rng.integers(0, P - 2)), int(rng.integers(0, P - 6))
        for k in range(5):
            img[y + k, x + (k % 2)] = PAL["neige_ombre"]
    return img


def nappe_herbier(rng):
    img = _toile("eau_1")
    b = _onde(rng, 3, 7)
    img[b > 1.3] = PAL["vegetation_1"]
    _vaguelettes(img, rng, 25, "eau_2", (2, 4))
    return img


def nappe_aiguilles(rng):
    img = _toile("vegetation_1")
    b = _onde(rng, 2, 6)
    img[b > 0.8] = PAL["terre_1"]
    for _ in range(360):
        x, y = int(rng.integers(0, P - 3)), int(rng.integers(0, P - 3))
        c = PAL[["aiguille_2", "roux_3", "terre_2"][rng.integers(3)]]
        if rng.random() < 0.5:
            img[y, x:x + 3] = c
        else:
            img[y:y + 3, x] = c
    return img


NAPPES = {
    "herbe_grasse": nappe_herbe_grasse, "prairie_fleurie": nappe_prairie_fleurie,
    "terre_nue": nappe_terre_nue, "litiere": nappe_litiere, "mousse": nappe_mousse,
    "aiguilles": nappe_aiguilles, "herbe_seche": nappe_herbe_seche,
    "terre_craquelee": nappe_terre_craquelee, "sable_mouille": nappe_sable_mouille,
    "galets": nappe_galets, "lichen": nappe_lichen, "eboulis": nappe_eboulis, "vase": nappe_vase,
    "roseliere": nappe_roseliere, "neige_tassee": nappe_neige_tassee, "herbier": nappe_herbier,
}


_TEX = {}


def _planche(nom, k):
    planche = np.zeros((T * k * k, T * 16, 4), np.uint8)
    for var in range(k * k):
        for m in range(16):
            planche[var * T:(var + 1) * T, m * T:(m + 1) * T] = tuile(nom, m, var, k)
    return planche


def generer():
    os.makedirs(SORTIE, exist_ok=True)
    periode(PERIODE)
    for terrain, (tex_f, *_r) in TERRAINS.items():
        _TEX[terrain] = tex_f(np.random.default_rng(_graine(terrain, "texture")))
        # terrains qui ont leurs tuiles PixelLab : planche faite par outils/pixellab/sols_pixellab.py
        if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixellab", "sols", terrain + ".png")):
            continue
        Image.fromarray(_planche(terrain, PERIODE), "RGBA").save(os.path.join(SORTIE, terrain + ".png"))
    print("tuiles :", ", ".join(TERRAINS))
    # nappes : taches d'un autre sol dans un terrain (data/carte/generation.json « nappes »)
    periode(PERIODE_NAPPE)
    os.makedirs(os.path.join(SORTIE, "nappes"), exist_ok=True)
    for nom, tex_f in NAPPES.items():
        _TEX[nom] = tex_f(np.random.default_rng(_graine(nom, "nappe")))
        Image.fromarray(_planche(nom, PERIODE_NAPPE), "RGBA").save(os.path.join(SORTIE, "nappes", nom + ".png"))
    print("nappes :", ", ".join(NAPPES))


if __name__ == "__main__":
    generer()
