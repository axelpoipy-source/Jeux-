"""Arbres PixelLab (bruts/arbres_pro/<id>.png, demandés par arbres_pro.py) -> assets/bibliotheque/arbre/<id>_pl_3q.png.

Détourage serré (multiple de 4 px), alpha binaire, couleurs ramenées aux couleurs permises (palette de
l'âge + famille PixelLab, jamais l'orange du feu). outils/bibliotheque.py prend ce dessin à la place du
dessin procédural quand il existe (cadre = taille de l'image / ECHELLE_ART).
Usage : python3 outils/pixellab/arbres_pixellab.py
"""
import glob, os, sys
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(ICI))
import palette_pl as pp  # noqa: E402

SORTIE = os.path.join(pp.RACINE, "assets", "bibliotheque", "arbre")


def integrer():
    faits = []
    for brut in sorted(glob.glob(os.path.join(ICI, "bruts", "arbres_pro", "*.png"))):
        id_ = os.path.basename(brut)[:-4]
        if id_.rsplit("_", 1)[-1].startswith("c"):
            continue
        im = pp.quantifier(Image.open(brut))
        im = im.crop(im.getbbox())
        w, h = -(-im.width // 4) * 4, -(-im.height // 4) * 4
        cadre = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        cadre.alpha_composite(im, ((w - im.width) // 2, h - im.height))   # pied en bas, centré
        dest = os.path.join(SORTIE, id_ + "_pl_3q.png")
        cadre.save(dest)
        faits.append(os.path.relpath(dest, os.path.join(pp.RACINE, "assets")))
    pp.declarer(faits)
    print(len(faits), "arbres")


if __name__ == "__main__":
    integrer()
