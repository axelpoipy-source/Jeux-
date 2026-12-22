"""Famille de couleurs PixelLab de la préhistoire (data/palettes/prehistoire_pixellab.json).

Le retour d'Axel (18/12 : « plus de détail ») : ramener les dessins PixelLab aux 53 couleurs de la
palette aplatissait leur modelé (héros : 52 teintes par image réduites à 27). On garde la palette de
l'âge et on y ajoute une famille propre aux dessins PixelLab : les teintes les plus fréquentes des
dessins bruts (k-moyennes en Lab), sans aucune teinte proche de l'orange du feu. Seuls les assets
listés dans « assets » peuvent l'employer (tests/test_assets.gd), comme les familles des âges suivants.

couleurs_permises() : palette de l'âge (hors feu) + famille PixelLab, pour quantifier.
Usage : python3 palette_pl.py   (recalcule la famille à partir des bruts)
"""
import glob, json, os, colorsys
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.normpath(os.path.join(ICI, "..", ".."))
FICHIER = os.path.join(RACINE, "data", "palettes", "prehistoire_pixellab.json")
BASE = json.load(open(os.path.join(RACINE, "data", "palettes", "prehistoire.json")))
NB = 96


def _rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lab(a):
    """sRGB (…,3) 0-255 -> Lab (…,3)."""
    c = np.asarray(a, dtype=np.float64) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def est_feu(rgb):
    """Teinte de l'orange vif réservé au feu (comme les couleurs feu_1..3)."""
    h, s, v = colorsys.rgb_to_hsv(*[x / 255 for x in rgb])
    return 0.03 <= h <= 0.13 and s > 0.55 and v > 0.55


def _echantillons():
    px = []
    fichiers = glob.glob(os.path.join(ICI, "bruts", "heros", "**", "*.png"), recursive=True)
    fichiers += glob.glob(os.path.join(ICI, "bruts", "details", "**", "*.png"), recursive=True)
    fichiers += glob.glob(os.path.join(ICI, "sols", "*.png"))
    for f in fichiers:
        a = np.asarray(Image.open(f).convert("RGBA")).reshape(-1, 4)
        px.append(a[a[:, 3] > 128, :3])
    return np.concatenate(px)


def calculer():
    rng = np.random.default_rng(7)
    px = _echantillons()
    px = px[np.array([not est_feu(tuple(p)) for p in px])] if len(px) < 400000 else px
    uniq, nb = np.unique(px, axis=0, return_counts=True)
    L = lab(uniq)
    centres = L[rng.choice(len(L), NB, replace=False, p=nb / nb.sum())]
    for _ in range(30):
        d = ((L[:, None, :] - centres[None]) ** 2).sum(-1)
        k = d.argmin(1)
        for i in range(NB):
            m = k == i
            if m.any():
                centres[i] = (L[m] * nb[m, None]).sum(0) / nb[m].sum()
    # retour en RGB : la couleur brute la plus proche de chaque centre (une teinte réellement dessinée)
    d = ((L[:, None, :] - centres[None]) ** 2).sum(-1)
    couleurs = sorted({tuple(int(x) for x in uniq[d[:, i].argmin()]) for i in range(NB)})
    base = {_rgb(h) for h in BASE["couleurs"].values()}
    couleurs = [c for c in couleurs if c not in base and not est_feu(c)]
    ancien = json.load(open(FICHIER)) if os.path.exists(FICHIER) else {}
    donnees = {
        "age": "prehistoire",
        "famille": "pixellab",
        "note": __doc__.split("\n\n")[1].replace("\n", " "),
        "couleurs": {"pl_%02d" % i: "%02x%02x%02x" % c for i, c in enumerate(couleurs)},
        "assets": ancien.get("assets", []),
    }
    json.dump(donnees, open(FICHIER, "w"), indent=1, ensure_ascii=False)
    print(len(couleurs), "couleurs PixelLab")


def couleurs_permises():
    """[(rgb)] : palette de l'âge hors feu + famille PixelLab."""
    c = [_rgb(h) for n, h in BASE["couleurs"].items() if n not in BASE["reservees_feu"]]
    if os.path.exists(FICHIER):
        c += [_rgb(h) for h in json.load(open(FICHIER))["couleurs"].values()]
    return c


_TABLE = {}


def quantifier(im):
    """Image RGBA -> chaque pixel opaque ramené à la couleur permise la plus proche (Lab), alpha binaire."""
    if "lab" not in _TABLE:
        p = np.array(couleurs_permises())
        _TABLE["rgb"], _TABLE["lab"] = p, lab(p)
    a = np.asarray(im.convert("RGBA")).copy()
    op = a[..., 3] > 128
    src = a[op][:, :3]
    uniq, inv = np.unique(src, axis=0, return_inverse=True)
    d = ((lab(uniq)[:, None, :] - _TABLE["lab"][None]) ** 2).sum(-1)
    a[op, :3] = _TABLE["rgb"][d.argmin(1)][inv.reshape(-1)]
    a[..., 3] = np.where(op, 255, 0)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def reduire(im, k):
    """Réduction par moyenne de surface, couleurs pondérées par l'opacité (pas de liseré sombre ni clair)."""
    if k >= 1.0:
        return im
    t = (max(1, round(im.width * k)), max(1, round(im.height * k)))
    return im.convert("RGBa").resize(t, Image.BOX).convert("RGBA")


def declarer(chemins):
    """Ajoute des assets (chemins sous assets/) à la liste de ceux qui peuvent employer la famille."""
    d = json.load(open(FICHIER))
    d["assets"] = sorted(set(d["assets"]) | set(chemins))
    json.dump(d, open(FICHIER, "w"), indent=1, ensure_ascii=False)


if __name__ == "__main__":
    calculer()
