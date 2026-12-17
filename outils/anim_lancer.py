#!/usr/bin/env python3
"""Animation « lancer » du héros (lancer de lance), retouchée à la main à partir de la ligne
« chasser » de sa feuille PixelLab (plus de génération PixelLab disponible en décembre).

Images :
  0      la lance tenue à l'horizontale (image 0 de « chasser ») ;
  1, 2   l'élan : le haut du corps et la lance reculent de 2 puis 4 pixels fins, le bassin
         suit à moitié, les jambes restent plantées ;
  3      le lâcher : bras tendu, la lance est partie (le jeu la fait voler, scripts/humain.gd) ;
  4 à 7  le retour au repos (images 4 à 7 de « chasser »).

La ligne est ajoutée (ou réécrite) en bas de la feuille : sa position est déclarée dans
data/objets/prehistoire.json (personnage.sprite.animations.lancer).

Usage : python3 outils/anim_lancer.py   (rappelé par outils/integrer_pixellab.py)
"""
import os

from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FEUILLE = os.path.join(RACINE, "assets", "sprites", "humain.png")
CADRE = 64
LIGNE_CHASSER = 7
LIGNE_LANCER = 12


def penche(case, recul):
    """Recule le haut du corps de `recul` pixels fins : tout au-dessus de la taille (ligne 24),
    en fondu jusqu'aux hanches (ligne 36) ; les jambes ne bougent pas."""
    src = case.load()
    out = Image.new("RGBA", case.size, (0, 0, 0, 0))
    o = out.load()
    for y in range(case.height):
        dx = 0 if y > 36 else (recul if y <= 24 else round(recul * (36 - y) / 12))
        for x in range(case.width):
            c = src[x, y]
            if c[3] and 0 <= x - dx < case.width:
                o[x - dx, y] = c
    return out


def ligne_lancer(chasser):
    """chasser : les 8 cases de la ligne « chasser » → les 8 cases de « lancer »."""
    return [chasser[0], penche(chasser[0], 2), penche(chasser[0], 4)] + chasser[3:8]


def main(chemin=FEUILLE):
    im = Image.open(chemin).convert("RGBA")
    cols = im.width // CADRE
    chasser = [im.crop((i * CADRE, LIGNE_CHASSER * CADRE, (i + 1) * CADRE, (LIGNE_CHASSER + 1) * CADRE)) for i in range(8)]
    sortie = Image.new("RGBA", (im.width, max(im.height, (LIGNE_LANCER + 1) * CADRE)), (0, 0, 0, 0))
    sortie.paste(im.crop((0, 0, im.width, min(im.height, LIGNE_LANCER * CADRE))), (0, 0))
    for i, case in enumerate(ligne_lancer(chasser)[:cols]):
        sortie.paste(case, (i * CADRE, LIGNE_LANCER * CADRE))
    sortie.save(chemin)
    print("%s : ligne « lancer » (%d) écrite, %dx%d" % (os.path.relpath(chemin, RACINE), LIGNE_LANCER, sortie.width, sortie.height))


if __name__ == "__main__":
    main()
