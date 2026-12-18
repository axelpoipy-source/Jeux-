"""Planches des petits détails du sol dessinés par PixelLab (bruts : bruts/details/<lot>/NN.png,
demandés par details_demandes.py) -> assets/tiles/carte/details/pl_<terrain>.png.

Chaque détail (24 px) est posé dans une case de 32 px, décalé selon son rang pour que les détails ne
s'alignent pas sur la grille ; couleurs ramenées aux couleurs permises (palette de l'âge + famille
PixelLab). Les détails qui ressemblent à une ressource ramassable (baies, champignons, coquillages,
os, bois de cervidé, silex, argile) sont écartés : le joueur ne doit pas les confondre avec un objet
qu'il peut prendre. Les planches sont déclarées dans data/carte/generation.json « details ».
Usage : python3 outils/pixellab/details_pixellab.py
"""
import os, sys
from PIL import Image

ICI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(ICI))
import palette_pl as pp  # noqa: E402

SORTIE = os.path.join(pp.RACINE, "assets", "tiles", "carte", "details")
CASE = 32

# terrain -> (lot, rangs gardés)
_ECARTES = {
    "tempere": {15, 22, 23, 29, 34, 36, 40, 41, 46, 47, 55, 56, 58, 59},
    "chaud_humide": {0, 1, 5, 7, 9, 17, 23, 35, 36, 52, 63},
    "froid": {5, 7, 10, 12, 13, 16, 20, 24, 25, 34, 51, 54, 63},
}
_PLAGES = {
    "herbe": ("tempere", list(range(0, 22))),
    "foret": ("tempere", list(range(22, 43)) + [57, 60, 62]),
    "steppe": ("tempere", list(range(43, 54)) + [61, 63]),
    "sable": ("chaud_humide", list(range(0, 21))),
    "rive": ("chaud_humide", list(range(21, 42))),
    "marais": ("chaud_humide", list(range(42, 63))),
    "toundra": ("froid", list(range(0, 21))),
    "roche": ("froid", list(range(21, 42))),
    "neige": ("froid", list(range(42, 63))),
}


def rangs(terrain):
    lot, plage = _PLAGES[terrain]
    return lot, [n for n in plage if n not in _ECARTES[lot]]


def generer():
    os.makedirs(SORTIE, exist_ok=True)
    faites = []
    for terrain in _PLAGES:
        lot, garde = rangs(terrain)
        planche = Image.new("RGBA", (CASE * len(garde), CASE), (0, 0, 0, 0))
        for i, n in enumerate(garde):
            im = pp.quantifier(Image.open(os.path.join(ICI, "bruts", "details", lot, "%02d.png" % n)))
            boite = im.getbbox()
            im = im.crop(boite)
            jeu_x, jeu_y = CASE - im.width, CASE - im.height
            dx = (n * 5 + 3) % (jeu_x + 1) if jeu_x > 0 else 0
            dy = (n * 3 + 1) % (jeu_y + 1) if jeu_y > 0 else 0
            planche.alpha_composite(im, (i * CASE + dx, dy))
        dest = os.path.join(SORTIE, "pl_%s.png" % terrain)
        planche.save(dest)
        faites.append(os.path.relpath(dest, os.path.join(pp.RACINE, "assets")))
        print(terrain, len(garde), "détails")
    pp.declarer(faites)


if __name__ == "__main__":
    generer()
