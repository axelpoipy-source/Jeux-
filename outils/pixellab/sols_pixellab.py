"""Planches de sol de la carte à partir des tuiles de Wang PixelLab (outils/pixellab/sols/).

Pour chaque terrain qui a ses tuiles PixelLab : les couleurs sont accordées à l'âge (appariement
d'histogramme de clarté sur la texture procédurale du même terrain, qui suit la palette), puis la planche 16 x 16 est montée comme celle de outils/carte_tuiles.py :
colonne = masque des coins couverts par le terrain (bords organiques, tranche, arête, écume
inchangés), après effacement du trait que PixelLab trace entre ses deux variantes ; rangée = code de Wang de la tuile PixelLab (le jeu le tire de la graine, voir
GenerateurCarte.variante_sol et « variantes »: "wang" dans data/carte/generation.json).
Usage : python3 outils/pixellab/sols_pixellab.py"""
import colorsys, os, sys
from collections import Counter
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(ICI))
import carte_tuiles as ct  # noqa: E402
import integrer_pixellab as ip  # noqa: E402
import palette_pl as pp  # noqa: E402
import matiere as ma  # noqa: E402

T = ct.T


def _hsv_median(px):
    hsv = np.array([colorsys.rgb_to_hsv(*(c / 255.0)) for c in px[:: max(1, len(px) // 4000)]])
    # teinte : moyenne circulaire
    a = hsv[:, 0] * 2 * np.pi
    h = (np.arctan2(np.sin(a).mean(), np.cos(a).mean()) / (2 * np.pi)) % 1.0
    return h, float(np.median(hsv[:, 1])), float(np.median(hsv[:, 2]))


def sans_bord(a: np.ndarray, seuil=3) -> np.ndarray:
    """Efface le trait que PixelLab (standard) dessine entre les deux variantes : dans les 14 tuiles
    mixtes, toute couleur absente des deux tuiles pures (codes 0 et 15) prend la couleur d'un voisin."""
    a = a.copy()
    pur = Counter()
    for code in (0, 15):
        pur.update(map(tuple, a[:, code * T:(code + 1) * T, :3].reshape(-1, 3)))
    ok = {c for c, n in pur.items() if n >= seuil}
    for code in range(1, 15):
        t = a[:, code * T:(code + 1) * T]
        mauvais = np.array([[tuple(t[y, x, :3]) not in ok for x in range(T)] for y in range(T)])
        for _ in range(12):
            if not mauvais.any():
                break
            suite = mauvais.copy()
            for y, x in zip(*np.nonzero(mauvais)):
                for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < T and 0 <= xx < T and not mauvais[yy, xx]:
                        t[y, x] = t[yy, xx]
                        suite[y, x] = False
                        break
            mauvais = suite
    return a


def _lum(px):
    return px[:, 0] * 0.299 + px[:, 1] * 0.587 + px[:, 2] * 0.114


def accorder(img: np.ndarray, cible: np.ndarray) -> np.ndarray:
    """Accorde img (RGBA) à la texture procédurale du terrain (qui suit la palette de l'âge) par
    appariement d'histogramme sur la luminosité : un pixel au quantile q de clarté prend la couleur
    de la rampe continue tirée des couleurs de cible (placées à leur quantile). Les détails de PixelLab restent (l'ordre des
    clartés est gardé), les teintes deviennent celles du terrain dans la palette."""
    tp = cible[cible[..., 3] > 0][:, :3]
    couleurs, nb = np.unique(tp, axis=0, return_counts=True)
    ordre = np.argsort(_lum(couleurs.astype(float)))
    couleurs, nb = couleurs[ordre].astype(float), nb[ordre]
    milieux = (np.cumsum(nb) - nb / 2) / nb.sum()
    # rampe continue entre les couleurs de la palette du terrain, placées à leur quantile de clarté
    qs = (np.arange(256) + 0.5) / 256
    rampe = np.stack([np.interp(qs, milieux, couleurs[:, c]) for c in range(3)], 1)
    # chaque variante (tuile pure 0 = « lower », 15 = « upper ») est accordée sur sa propre
    # répartition de clarté : les deux prennent les mêmes tons et ne font plus de taches contrastées
    def cdf(tuile):
        px = tuile[tuile[..., 3] > 0][:, :3].astype(float)
        return np.sort(_lum(px)), {tuple(c) for c in px.astype(int)}
    bas, cbas = cdf(img[:, 0:T])
    haut, chaut = cdf(img[:, 15 * T:16 * T])
    vis = img[..., 3] > 0
    out = img.copy()
    for c in np.unique(img[vis][:, :3], axis=0):
        l = float(_lum(c[None].astype(float))[0])
        qb = np.searchsorted(bas, l, side="right") / len(bas)
        qh = np.searchsorted(haut, l, side="right") / len(haut)
        t = tuple(int(v) for v in c)
        q = qb if (t in cbas and t not in chaut) else qh if (t in chaut and t not in cbas) else (qb + qh) / 2
        m = vis & np.all(img[..., :3] == c, axis=-1)
        rgb = tuple(int(v) for v in np.round(rampe[int(np.clip(q * 255, 0, 255))]))
        out[m, :3] = rgb
    # puis la couleur permise la plus proche (palette de l'âge + famille PixelLab, jamais le feu)
    return np.array(pp.quantifier(Image.fromarray(out, "RGBA")))


# Sols posés aussi en franges dans un sol voisin (generation.json « nappes », « comme ») : la même
# matière, sans tranche ni écume, aux bords effrangés comme ceux d'une nappe.
# Terrains dont les deux matières font un damier, ou dont un détail revient à chaque case : recousus
# sans grille (matiere.py) dans les tuiles pures données (codes de Wang 0 et 15) ; pas de « variantes »
# dans generation.json. La matière laissée de côté devient une nappe (AUTRE_MATIERE), que le jeu sème.
SANS_GRILLE = {"marais": (0,), "foret": (15,), "steppe": (15,), "herbe": (0, 15), "rive": (15,),
               "neige": (0,), "roche": (0,), "sable": (0, 15), "toundra": (0, 15)}
AUTRE_MATIERE = {"marais": ("tourbe", 15), "foret": ("clairiere", 0), "steppe": ("terre_claire", 0), "roche": ("dalles", 15)}
CASES = 8         # période des terrains recousus, en cases
CASES_NAPPE = 6
FRANGES = ("sable", "steppe", "herbe", "toundra")


def _enregistrer(planche, *chemin):
    dest = os.path.join(ct.SORTIE, *chemin)
    Image.fromarray(planche, "RGBA").save(dest)
    pp.declarer([os.path.relpath(dest, os.path.join(pp.RACINE, "assets"))])


def _recoudre(terrain, wang):
    def pures(codes):
        return [wang[:, c * T:(c + 1) * T] for c in codes]
    tex = ma.recoudre(pures(SANS_GRILLE[terrain]), CASES, np.random.default_rng(ct._graine(terrain, "couture")))
    _enregistrer(ma.planche(terrain, tex), terrain + ".png")
    if terrain in FRANGES:
        _enregistrer(ma.planche("frange_" + terrain, tex), "nappes", "frange_" + terrain + ".png")
    if terrain in AUTRE_MATIERE:
        nom, code = AUTRE_MATIERE[terrain]
        tex = ma.recoudre(pures([code]), CASES_NAPPE, np.random.default_rng(ct._graine(nom, "couture")))
        _enregistrer(ma.planche(nom, tex), "nappes", nom + ".png")


def generer():
    ct.periode(ct.PERIODE)
    faits = []
    for terrain in ct.TERRAINS:
        src = os.path.join(ICI, "sols", terrain + ".png")
        if not os.path.exists(src):
            continue
        brut = np.array(Image.open(src).convert("RGBA"))
        cible = ct.TERRAINS[terrain][0](np.random.default_rng(ct._graine(terrain, "texture")))
        wang = accorder(sans_bord(brut), cible)
        if terrain in SANS_GRILLE:
            _recoudre(terrain, wang)
            faits.append(terrain)
            continue
        planche = np.zeros((T * 16, T * 16, 4), np.uint8)
        for code in range(16):
            tex = wang[:, code * T:(code + 1) * T]
            for m in range(16):
                planche[code * T:(code + 1) * T, m * T:(m + 1) * T] = ct.tuile(terrain, m, code, tex=tex)
        Image.fromarray(planche, "RGBA").save(os.path.join(ct.SORTIE, terrain + ".png"))
        pp.declarer([os.path.relpath(os.path.join(ct.SORTIE, terrain + ".png"), os.path.join(pp.RACINE, "assets"))])
        faits.append(terrain)
        if terrain in FRANGES:
            for code in range(16):
                for m in range(16):
                    planche[code * T:(code + 1) * T, m * T:(m + 1) * T] = ct.tuile(
                        "frange_" + terrain, m, code, tex=wang[:, code * T:(code + 1) * T])
            _enregistrer(planche, "nappes", "frange_" + terrain + ".png")
    print("sols PixelLab :", ", ".join(faits))


if __name__ == "__main__":
    generer()
