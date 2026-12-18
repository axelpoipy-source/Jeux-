#!/usr/bin/env python3
"""Gestes de minage du héros selon l'outil vraiment tenu (demande d'Axel du 18/12 : « pourquoi le
minage au percuteur est représenté par une pioche ? »).

La ligne « miner » de la feuille PixelLab montre une pioche à tête de métal, anachronique.
  - percuteur : le jeu joue la ligne « tailler » (accroupi, un galet dans la main qui frappe) ;
  - pic de pierre : ligne « miner » dont la tête perd ses reflets de métal (pierre mate, grise et
    brune) et dont le manche est ligaturé de fibres près de la tête ;
  - pic en bois de cerf : ligne « miner » dont la tête et le manche prennent la couleur de l'andouiller
    (bois de cerf poli, crème et brun clair).
Les lignes sont écrites en bas de la feuille ; leur position est déclarée dans
data/objets/prehistoire.json (personnage.sprite.animations) et l'outil choisit son geste dans
data/minage.json (« anim » de chaque outil).

Usage : python3 outils/anim_minage.py   (rappelé par outils/integrer_pixellab.py)
"""
import os

from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FEUILLE = os.path.join(RACINE, "assets", "sprites", "humain.png")
CADRE = 64
LIGNE_MINER = 6
LIGNE_PIERRE = 13
LIGNE_ANDOUILLER = 14

REFLETS = {(232, 216, 192), (184, 175, 162), (168, 163, 154)}   # métal brillant de la tête
GRIS = {(146, 138, 128), (74, 70, 68), (122, 118, 112)}           # tête (et bloc frappé au sol)
SOL_Y = 54                                                         # haut du bloc frappé au sol
MANCHE = {(156, 103, 64), (189, 140, 94), (122, 75, 47)}


def _composantes(case, couleurs):
    """Composantes 8-connexes des pixels de ces couleurs."""
    px = case.load()
    vus = set()
    comps = []
    for y in range(case.height):
        for x in range(case.width):
            if (x, y) in vus or px[x, y][3] == 0 or px[x, y][:3] not in couleurs:
                continue
            pile = [(x, y)]
            vus.add((x, y))
            comp = []
            while pile:
                a, b = pile.pop()
                comp.append((a, b))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        q = (a + dx, b + dy)
                        if 0 <= q[0] < case.width and 0 <= q[1] < case.height and q not in vus \
                                and px[q][3] and px[q][:3] in couleurs:
                            vus.add(q)
                            pile.append(q)
            comps.append(comp)
    return comps


def _tete(case):
    """Pixels de la tête de l'outil : les composantes (reflets + gris) qui contiennent un reflet ;
    le bloc frappé au sol, sans reflet, n'en fait pas partie."""
    px = case.load()
    tete = set()
    for comp in _composantes(case, REFLETS | GRIS):
        if any(px[p][:3] in REFLETS for p in comp):
            tete.update(comp)
    # la pointe touche le bloc frappé : les gris du bas de la case (sous SOL_Y) sont le bloc
    return {p for p in tete if px[p][:3] in REFLETS or p[1] < SOL_Y}


def recolorer(case, tete_couleurs, manche_couleurs, ligature=None):
    case = case.copy()
    px = case.load()
    tete = _tete(case)
    for p in tete:
        c = px[p][:3]
        if c in REFLETS:
            px[p] = tete_couleurs["clair"] + (255,)
        elif c == (74, 70, 68):
            px[p] = tete_couleurs["sombre"] + (255,)
        else:
            px[p] = tete_couleurs["moyen"] + (255,)
    manche = [(x, y) for y in range(case.height) for x in range(case.width)
              if px[x, y][3] and px[x, y][:3] in MANCHE]
    for (x, y) in manche:
        c = px[x, y][:3]
        px[x, y] = manche_couleurs.get(c, c) + (255,)
    if ligature and tete:
        # quelques tours de fibres là où la tête touche le manche
        for (x, y) in manche:
            if any((x + dx, y + dy) in tete for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                px[x, y] = ligature + (255,)
    return case


def main(chemin=FEUILLE):
    im = Image.open(chemin).convert("RGBA")
    miner = [im.crop((i * CADRE, LIGNE_MINER * CADRE, (i + 1) * CADRE, (LIGNE_MINER + 1) * CADRE)) for i in range(8)]
    pierre = [recolorer(c, {"clair": (168, 163, 154), "moyen": (122, 118, 112), "sombre": (86, 83, 79)}, {},
                        ligature=(200, 164, 104)) for c in miner]
    # couleurs de la palette de l'âge : sable_3, terre_4, terre_3
    bois_de_cerf = {(156, 103, 64): (184, 151, 112), (189, 140, 94): (226, 201, 147), (122, 75, 47): (143, 110, 76)}
    andouiller = [recolorer(c, {"clair": (226, 201, 147), "moyen": (184, 151, 112), "sombre": (143, 110, 76)},
                            bois_de_cerf) for c in miner]
    hauteur = max(im.height, (LIGNE_ANDOUILLER + 1) * CADRE)
    sortie = Image.new("RGBA", (im.width, hauteur), (0, 0, 0, 0))
    sortie.paste(im.crop((0, 0, im.width, min(im.height, LIGNE_PIERRE * CADRE))), (0, 0))
    for ligne, cases in ((LIGNE_PIERRE, pierre), (LIGNE_ANDOUILLER, andouiller)):
        for i, case in enumerate(cases):
            sortie.paste(case, (i * CADRE, ligne * CADRE))
    sortie.save(chemin)
    print("%s : lignes « miner_pic_pierre » (%d) et « miner_pic_andouiller » (%d) écrites" % (
        os.path.relpath(chemin, RACINE), LIGNE_PIERRE, LIGNE_ANDOUILLER))


if __name__ == "__main__":
    main()
