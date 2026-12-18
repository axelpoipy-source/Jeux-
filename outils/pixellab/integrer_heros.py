"""Feuilles du héros PixelLab (personnage 8 directions + animations) pour la carte vue de dessus.

Entrée : l'export ZIP du personnage (GET /v2/characters/{id}/zip), rangé dans
outils/pixellab/bruts/heros/ (Idle/rotations, Idle/animations/<nom>/<direction>/frame_NNN.png).
Sortie : assets/sprites/heros_pl.png (profil, vers l'est ; l'ouest est le miroir),
heros_pl_face.png (south) et heros_pl_dos.png (north) : une rangée par animation, cadres de
CADRE x CADRE pixels d'art, pieds calés sur la même ligne dans toutes les animations d'une vue.
Couleurs ramenées à la palette de l'âge (sans celles du feu), alpha binaire.
Usage : python3 outils/pixellab/integrer_heros.py"""
import glob, os
import numpy as np
from PIL import Image

import sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import integrer_pixellab as ip  # noqa: E402

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(os.path.dirname(ICI))
BRUT = os.path.join(ICI, "bruts", "heros")
CADRE = 80
PIEDS = CADRE - 3          # ligne des pieds dans le cadre
RANGEES = ["idle", "marche", "course", "action", "cueillir", "cueillir_haut", "frapper", "boire", "lancer", "pecher", "ramer"]
SOURCE = {"frapper": ["frapper2", "frapper"]}     # premier dossier présent (frapper3, au galet, ratée)
SILEX = {"frapper"}   # PixelLab y dessine une hache d'allure métallique : la lame repeinte en silex brun
VUES = {"": "east", "_face": "south", "_dos": "north"}


def images(anim, d):
    for nom in SOURCE.get(anim, [anim]):
        fs = sorted(glob.glob(os.path.join(BRUT, "Idle", "animations", nom, d, "*.png")))
        if fs:
            return [Image.open(f).convert("RGBA") for f in fs]
    return []


def sans_orange(im):
    """Alpha binaire et couleurs ramenées à la plus proche de la palette de l'âge (espace Lab, jamais
    les couleurs du feu), comme outils/integrer_pixellab.py : tests/test_assets.gd l'exige."""
    a = np.array(im)
    out = np.zeros_like(a)
    vis = a[..., 3] >= 128
    for c in np.unique(a[vis][:, :3], axis=0):
        m = vis & np.all(a[..., :3] == c, axis=-1)
        out[m, :3] = ip._COULEURS[ip._proche(tuple(int(v) for v in c))]
        out[m, 3] = 255
    return Image.fromarray(out)


def en_silex(im):
    """Repeint en silex brun les pixels gris-bleu clairs (lame métallique dessinée par PixelLab)."""
    a = np.array(im).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    lame = (a[..., 3] > 0) & (b >= r - 6) & (lum > 85)
    t = np.clip((lum - 85) / 150.0, 0, 1)
    a[lame, 0] = (95 + 95 * t[lame]).astype(int)
    a[lame, 1] = (70 + 75 * t[lame]).astype(int)
    a[lame, 2] = (50 + 55 * t[lame]).astype(int)
    return Image.fromarray(a.astype(np.uint8))


def generer():
    for suffixe, d in VUES.items():
        repos = images("idle", d)
        ref = repos[0]
        pieds = ref.getbbox()[3]
        planche = Image.new("RGBA", (CADRE * 9, CADRE * len(RANGEES)))
        for r, anim in enumerate(RANGEES):
            for i, im in enumerate(images(anim, d)[:9]):
                im = en_silex(im) if anim in SILEX else im
                if im.size != ref.size:
                    raise SystemExit(f"{anim} {d} : taille {im.size} différente de {ref.size}")
                x = (CADRE - im.width) // 2
                y = PIEDS - pieds
                planche.alpha_composite(sans_orange(im), (i * CADRE + x, r * CADRE + y)) if x >= 0 else \
                    planche.alpha_composite(sans_orange(im).crop((-x, 0, im.width + x, im.height)), (i * CADRE, r * CADRE + y))
        dest = os.path.join(RACINE, "assets", "sprites", f"heros_pl{suffixe}.png")
        planche.save(dest)
        print(dest, planche.size)


if __name__ == "__main__":
    generer()
