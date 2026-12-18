"""Éléments de nature PixelLab (bruts/biblio_pro/<espece>_<k>.png, demandés par biblio_pro.py)
-> assets/bibliotheque/<categorie>/<espece>_<k>_pl_3q.png, que outils/bibliotheque.py prend à la place du
dessin procédural (et ajoute en nouveaux éléments quand k dépasse le nombre de variantes procédurales).

Détourage serré (multiple de 4 px, pied en bas au centre), couleurs permises (palette de l'âge + famille
PixelLab, jamais l'orange du feu). Cueillettes : 2e rangée = aspect cueilli. Baies et fruitiers : la même plante
sans ses fruits (cueilli_pixen.py ; à défaut, fruits effacés par leur couleur) ; champignons, céréales, légumes : les
restes génériques de la famille (_reste_<cat>_<k>), posés au même pied.
Usage : python3 outils/pixellab/biblio_pixellab.py [puis python3 outils/bibliotheque.py]
"""
import colorsys, glob, os, sys
import numpy as np
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(ICI))
import palette_pl as pp  # noqa: E402
import biblio_pro as bp  # noqa: E402

CUEILLETTES = {"baies", "fruitier", "champignon", "grain", "legume"}
PAR_COULEUR = {"baies", "fruitier"}


def _detourer(im):
    im = pp.quantifier(im)
    return im.crop(im.getbbox())


def sans_fruits(im):
    """Efface les fruits : pixels rouges, bleus, violets, noirs bleutés ou jaunes vifs, recouverts par la
    couleur d'un voisin qui n'en est pas (de proche en proche)."""
    a = np.array(im)
    h, w = a.shape[:2]
    fruit = np.zeros((h, w), bool)
    for y in range(h):
        for x in range(w):
            if a[y, x, 3] == 0:
                continue
            hh, s, v = colorsys.rgb_to_hsv(*(a[y, x, :3] / 255.0))
            deg = hh * 360
            if (deg >= 338 or deg <= 14) and s > 0.33 and v > 0.2:          # rouges
                fruit[y, x] = True
            elif 14 < deg <= 32 and s > 0.62 and v > 0.45:                  # orangés vifs (pas l'écorce)
                fruit[y, x] = True
            elif 205 <= deg < 338 and s > 0.14 and v > 0.08:                # bleus, violets, noirs bleutés
                fruit[y, x] = True
            elif 38 <= deg <= 58 and s > 0.5 and v > 0.55:                  # jaunes vifs
                fruit[y, x] = True
    for _ in range(40):
        if not fruit.any():
            break
        suite = fruit.copy()
        for y, x in zip(*np.nonzero(fruit)):
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                yy, xx = y + dy, x + dx
                if 0 <= yy < h and 0 <= xx < w and a[yy, xx, 3] and not fruit[yy, xx]:
                    a[y, x] = a[yy, xx]
                    suite[y, x] = False
                    break
        fruit = suite
    return Image.fromarray(a)


def _cadre(ims):
    w = -(-max(i.width for i in ims) // 4) * 4
    h = -(-max(i.height for i in ims) // 4) * 4
    planche = Image.new("RGBA", (w, h * len(ims)), (0, 0, 0, 0))
    for r, i in enumerate(ims):
        planche.alpha_composite(i, ((w - i.width) // 2, r * h + h - i.height))
    return planche


def integrer():
    es = bp._especes()
    restes = {}
    for f in glob.glob(os.path.join(bp.DOSSIER, "_reste_*.png")):
        cat = os.path.basename(f)[len("_reste_"):].rsplit("_", 1)[0]
        restes.setdefault(cat, []).append(_detourer(Image.open(f)))
    faits = []
    for f in sorted(glob.glob(os.path.join(bp.DOSSIER, "*.png"))):
        cle = os.path.basename(f)[:-4]
        if cle.startswith("_reste_"):
            continue
        esp, k = cle.rsplit("_", 1)
        cat = es[esp]["cat"]
        im = _detourer(Image.open(f))
        cueilli = os.path.join(ICI, "bruts", "biblio_cueilli", cle + ".png")
        if cat in PAR_COULEUR and os.path.exists(cueilli):     # même plante sans ses fruits (cueilli_pixen.py)
            ims = [im, _detourer(Image.open(cueilli))]
        elif cat in PAR_COULEUR:
            ims = [im, pp.quantifier(sans_fruits(im))]
        elif cat == "grain":           # tiges coupées : le bas de la plante
            bas = im.crop((0, im.height * 2 // 3, im.width, im.height))
            ims = [im, bas.crop(bas.getbbox())]
        elif cat in CUEILLETTES and restes.get(cat):
            ims = [im, restes[cat][int(k) % len(restes[cat])]]
        else:
            ims = [im]
        dest = os.path.join(pp.RACINE, "assets", "bibliotheque", cat, cle + "_pl_3q.png")
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        _cadre(ims).save(dest)
        faits.append(os.path.relpath(dest, os.path.join(pp.RACINE, "assets")))
    pp.declarer(faits)
    print(len(faits), "éléments")


if __name__ == "__main__":
    integrer()
