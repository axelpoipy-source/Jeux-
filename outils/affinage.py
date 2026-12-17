"""Affinage des assets : passage de la taille logique à la résolution d'art (ECHELLE = 2).

Le jeu tourne en 960x540 avec une caméra zoomée x2 : une unité du monde vaut 2 pixels d'écran,
et chaque texture est dessinée en 2x (Donnees.texture lui donne sa taille logique). Un asset
dessiné en taille logique passe ici avant d'être enregistré :

1. agrandissement Scale2x (EPX) : les diagonales et les courbes s'adoucissent au lieu de
   faire des marches de 2 pixels ;
2. contours affinés : le contour sombre reste d'un seul pixel fin ;
3. modelé : arête haute éclairée, arête basse ombrée, d'un pixel fin ;
4. grain de matière : petits points d'un ton voisin dans les grandes surfaces unies (feuillage,
   écorce, pierre, terre), tirés d'un hachage de la position (déterministe, sans aléatoire).

Toutes les couleurs produites viennent des rampes de la palette de l'âge (jamais d'autre couleur,
jamais de semi-transparence) ; les couleurs du feu ne sont pas retouchées.
"""
import numpy as np

ECHELLE = 2

# Rampes de la palette, du plus sombre au plus clair. Le grain et le modelé passent d'un ton à
# son voisin dans la même rampe.
RAMPES = (
    ("nuit_1", "nuit_2"),
    ("ciel_1", "ciel_2", "ciel_3", "ciel_4"),
    ("terre_1", "terre_2", "terre_3", "terre_4"),
    ("sable_1", "sable_2", "sable_3"),
    ("vegetation_0", "vegetation_1", "vegetation_2", "vegetation_3", "vegetation_4", "vegetation_5"),
    ("aiguille_1", "aiguille_2"),
    ("eau_1", "eau_2"),
    ("pierre_1", "pierre_2"),
    ("fruit_1", "fruit_2"),
    ("peau_1", "peau_2", "peau_3", "peau_4", "peau_5"),
    ("roux_1", "roux_2", "roux_3", "roux_4", "roux_5"),
    ("gris_1", "gris_2", "gris_3", "gris_4", "gris_5"),
    ("brun_1", "brun_2"),
)
# Pas de grain dans le ciel ni dans l'eau (surfaces lisses), ni dans le contour.
SANS_GRAIN = {"ciel_1", "ciel_2", "ciel_3", "ciel_4", "eau_1", "eau_2", "nuit_1"}


def _code(c):
    return (int(c[0]) << 16) | (int(c[1]) << 8) | int(c[2])


class _Palette:
    def __init__(self, P):
        self.clair, self.sombre, self.grain = {}, {}, set()
        for rampe in RAMPES:
            for i, nom in enumerate(rampe):
                if nom not in P:
                    continue
                k = _code(P[nom])
                if i + 1 < len(rampe) and rampe[i + 1] in P:
                    self.clair[k] = _code(P[rampe[i + 1]])
                if i > 0 and rampe[i - 1] in P:
                    self.sombre[k] = _code(P[rampe[i - 1]])
                if nom not in SANS_GRAIN:
                    self.grain.add(k)
        self.contour = _code(P["nuit_1"])


def _vers_codes(img):
    a = np.asarray(img.convert("RGBA"), dtype=np.uint32)
    code = (a[..., 0] << 16) | (a[..., 1] << 8) | a[..., 2]
    code = np.where(a[..., 3] > 0, code, 0xFFFFFFFF)  # transparent = valeur hors couleurs
    return code.astype(np.int64)


def _vers_image(code, Image):
    h, w = code.shape
    out = np.zeros((h, w, 4), dtype=np.uint8)
    plein = code != 0xFFFFFFFF
    out[..., 0] = np.where(plein, (code >> 16) & 255, 0)
    out[..., 1] = np.where(plein, (code >> 8) & 255, 0)
    out[..., 2] = np.where(plein, code & 255, 0)
    out[..., 3] = np.where(plein, 255, 0)
    return Image.fromarray(out, "RGBA")


def _voisins(a, vide):
    """Voisins haut, bas, gauche, droite (hors image = vide)."""
    p = np.pad(a, 1, constant_values=vide)
    return p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]


def _scale2x(a):
    VIDE = 0xFFFFFFFF
    p = np.pad(a, 1, mode="edge")
    A, D, C, B = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]  # haut, bas, gauche, droite
    e0 = np.where((C == A) & (C != D) & (A != B), A, a)
    e1 = np.where((A == B) & (A != C) & (B != D), B, a)
    e2 = np.where((D == C) & (D != B) & (C != A), C, a)
    e3 = np.where((B == D) & (B != A) & (D != C), D, a)
    h, w = a.shape
    out = np.empty((h * 2, w * 2), dtype=a.dtype)
    out[0::2, 0::2] = e0
    out[0::2, 1::2] = e1
    out[1::2, 0::2] = e2
    out[1::2, 1::2] = e3
    del VIDE
    return out


def _hachage(h, w, graine):
    y, x = np.mgrid[0:h, 0:w].astype(np.uint64)
    v = (x * np.uint64(73856093)) ^ (y * np.uint64(19349663)) ^ np.uint64(graine * 83492791 & 0xFFFFFFFF)
    v = (v ^ (v >> np.uint64(13))) * np.uint64(0x5BD1E995)
    return (v ^ (v >> np.uint64(15))) & np.uint64(0xFFFF)


def _remplacer(a, masque, table):
    """Remplace les couleurs de a là où masque est vrai, selon la table {code: code}."""
    out = a.copy()
    for src, dst in table.items():
        m = masque & (a == src)
        out[m] = dst
    return out


def affiner(img, P, graine=0, grain=True, modele=True):
    """Image en taille logique -> image en résolution d'art (x2), plus fine et plus détaillée."""
    from PIL import Image
    pal = _Palette(P)
    VIDE = 0xFFFFFFFF
    a = _vers_codes(img)
    vide1 = a == VIDE
    h_, b_, g_, d_ = _voisins(vide1, True)
    # contour d'origine : pixel sombre touchant le vide
    contour1 = (a == pal.contour) & (h_ | b_ | g_ | d_)
    b = _scale2x(a)
    contour2 = np.repeat(np.repeat(contour1, 2, axis=0), 2, axis=1)
    vide2 = b == VIDE
    # 2. contour d'un pixel : la moitié intérieure du contour doublé prend la couleur de la matière
    for _ in range(1):
        h2, b2, g2, d2 = _voisins(vide2, True)
        touche_vide = h2 | b2 | g2 | d2
        interieur = contour2 & (b == pal.contour) & ~touche_vide
        if interieur.any():
            p = np.pad(b, 1, constant_values=VIDE)
            cand = [p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:], p[:-2, :-2], p[:-2, 2:], p[2:, :-2], p[2:, 2:]]
            rempl = np.full(b.shape, VIDE, dtype=b.dtype)
            for c in cand:
                ok = (rempl == VIDE) & (c != VIDE) & (c != pal.contour)
                rempl = np.where(ok, c, rempl)
            m = interieur & (rempl != VIDE)
            b = np.where(m, rempl, b)
    if modele:
        # 3. modelé : sous un bord haut (vide ou contour au-dessus), un pixel plus clair ;
        # au-dessus d'un bord bas, un pixel plus sombre.
        bord = (b == VIDE) | (b == pal.contour)
        h2, b2, _, _ = _voisins(bord, False)
        plein = ~bord
        b = _remplacer(b, plein & h2 & ~b2, pal.clair)
        b = _remplacer(b, plein & b2 & ~h2, pal.sombre)
    if grain:
        # 4. grain : dans les zones unies (le pixel et ses 4 voisins de même couleur), quelques
        # points d'un ton voisin. Plus clairs en haut des masses, plus sombres en bas.
        hh, ww = b.shape
        n = _hachage(hh, ww, graine)
        p = np.pad(b, 1, mode="edge")
        uni = (p[:-2, 1:-1] == b) & (p[2:, 1:-1] == b) & (p[1:-1, :-2] == b) & (p[1:-1, 2:] == b)
        est_grain = np.isin(b, np.array(sorted(pal.grain), dtype=b.dtype))
        cible = uni & est_grain
        r = n % np.uint64(29)
        b = _remplacer(b, cible & (r == 0), pal.clair)
        b = _remplacer(b, cible & ((r == 1) | (r == 2)), pal.sombre)
    return _vers_image(b, Image)
