#!/usr/bin/env python3
"""Animation « ramer » du héros : à genoux sur le radeau ou dans la pirogue, il plonge une pagaie
d'un côté et tire (demande d'Axel du 18/12 : « il est représenté à genoux sur le radeau avec une
animation pour ramer »).

Le corps vient de l'image 7 de la ligne « boire » (à genoux, un genou à terre, buste droit, mains
devant la poitrine) ; la pagaie est dessinée ici, tenue par les deux mains, côté spectateur :
  0      attaque : la pale entre dans l'eau loin devant, le buste penché en avant ;
  1 à 4  la poussée : la pale passe sous les mains puis derrière, le buste se redresse et recule ;
  5 à 7  le retour : la pale sort de l'eau, s'égoutte et revient devant, au-dessus de l'eau.
L'image 0 seule sert de pose au repos (« ramer_repos ») quand l'embarcation est arrêtée.

La ligne est ajoutée (ou réécrite) en bas de la feuille : sa position est déclarée dans
data/objets/prehistoire.json (personnage.sprite.animations.ramer et ramer_repos).

Usage : python3 outils/anim_pagaie.py   (rappelé par outils/integrer_pixellab.py)
"""
import math
import os

from PIL import Image, ImageDraw

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FEUILLE = os.path.join(RACINE, "assets", "sprites", "humain.png")
CADRE = 64
LIGNE_BOIRE = 10
IMAGE_A_GENOUX = 7
LIGNE_RAMER = 15

# couleurs de la palette préhistorique (data/palettes/prehistoire.json)
NUIT = (27, 26, 36)
BOIS_CLAIR = (0xb8, 0x97, 0x70)     # terre_4
BOIS = (0x8f, 0x6e, 0x4c)           # terre_3
BOIS_SOMBRE = (0x6b, 0x4f, 0x36)    # terre_2
PALE = (0x9c, 0x7a, 0x4e)           # sable_1
PALE_CLAIRE = (0xc8, 0xa4, 0x68)    # sable_2
PEAU = (184, 151, 112)              # mains (couleur de peau de la feuille)
EAU = (0x7f, 0xa8, 0xad)            # eau_2
ECUME = (0xe8, 0xd8, 0xc0)          # ciel_4

MAINS = (39, 37)          # là où les mains tiennent le manche (image à genoux)
HAUT = 15                 # longueur du manche au-dessus des mains (pixels fins)
BAS = 25                  # longueur sous les mains, pale comprise
PALE_LONG = 10

# (angle de la pagaie depuis la verticale en degrés, + = pale vers l'avant ; levée de la pale ;
#  penché du buste, + = vers l'avant ; eau : « entre », « tire », « sort », « goutte » ou rien)
IMAGES = [
    (34, 0, 1, "entre"),
    (20, 0, 1, "tire"),
    (4, 0, 0, "tire"),
    (-14, 0, -1, "tire"),
    (-28, 0, -1, "sort"),
    (-20, 6, -1, "goutte"),
    (2, 7, 0, "goutte"),
    (24, 5, 1, ""),
]


def penche(case, dx):
    """Avance (dx > 0) ou recule le haut du corps : tout au-dessus de la ligne 40, en fondu jusqu'à
    la ligne 50 ; le genou à terre et le pied ne bougent pas."""
    src = case.load()
    out = Image.new("RGBA", case.size, (0, 0, 0, 0))
    o = out.load()
    for y in range(case.height):
        d = 0 if y > 50 else (dx if y <= 40 else round(dx * (50 - y) / 10))
        for x in range(case.width):
            c = src[x, y]
            if c[3] and 0 <= x + d < case.width:
                o[x + d, y] = c
    return out


def pagaie(angle, levee, penche_dx):
    """Calque de la pagaie (avec son contour) et position du bout de la pale."""
    a = math.radians(angle)
    ux, uy = math.sin(a), math.cos(a)            # vers la pale
    mx, my = MAINS[0] + penche_dx, MAINS[1] - levee
    haut = (mx - ux * HAUT, my - uy * HAUT)
    bout = (mx + ux * BAS, my + uy * BAS)
    debut_pale = (mx + ux * (BAS - PALE_LONG), my + uy * (BAS - PALE_LONG))
    calque = Image.new("RGBA", (CADRE, CADRE), (0, 0, 0, 0))
    d = ImageDraw.Draw(calque)
    # manche : un trait sombre doublé d'un trait clair côté lumière
    d.line([haut, debut_pale], fill=BOIS + (255,), width=1)
    # pommeau
    d.point([(round(haut[0]), round(haut[1]))], fill=BOIS_CLAIR + (255,))
    # pale : un losange allongé, plus large au bout
    px, py = -uy, ux                              # perpendiculaire
    pts = [
        (debut_pale[0] + px * 1.0, debut_pale[1] + py * 1.0),
        (bout[0] + px * 3.0 - ux, bout[1] + py * 3.0 - uy),
        (bout[0], bout[1]),
        (bout[0] - px * 3.0 - ux, bout[1] - py * 3.0 - uy),
        (debut_pale[0] - px * 1.0, debut_pale[1] - py * 1.0),
    ]
    d.polygon(pts, fill=PALE + (255,))
    d.line([debut_pale, (bout[0] - ux, bout[1] - uy)], fill=PALE_CLAIRE + (255,), width=1)
    # contour d'un pixel, comme le reste de la feuille
    src = calque.load()
    contour = Image.new("RGBA", (CADRE, CADRE), (0, 0, 0, 0))
    c = contour.load()
    for y in range(CADRE):
        for x in range(CADRE):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if 0 <= q[0] < CADRE and 0 <= q[1] < CADRE and src[q][3]:
                    c[x, y] = NUIT + (255,)
                    break
    contour.alpha_composite(calque)
    # les deux mains serrées sur le manche
    m = contour.load()
    for t, (ox, oy) in ((0.0, (0, 0)), (-0.6, (0, 0))):
        hx, hy = round(mx + ux * HAUT * t), round(my + uy * HAUT * t)
        for x, y in ((hx, hy), (hx + 1, hy), (hx, hy + 1), (hx + 1, hy + 1)):
            if 0 <= x < CADRE and 0 <= y < CADRE:
                m[x, y] = PEAU + (255,)
        for x, y in ((hx - 1, hy), (hx - 1, hy + 1), (hx + 2, hy), (hx, hy + 2), (hx + 1, hy + 2), (hx, hy - 1), (hx + 1, hy - 1)):
            if 0 <= x < CADRE and 0 <= y < CADRE and m[x, y][:3] not in (PEAU,):
                if m[x, y][3] == 0 or m[x, y][:3] in (NUIT,):
                    m[x, y] = NUIT + (255,)
    return contour, (round(bout[0]), round(bout[1]))


def eau(case, bout, etat):
    """Éclaboussures et gouttes autour du bout de la pale."""
    px = case.load()
    x, y = bout
    points = []
    if etat == "entre":
        points = [(x - 2, y - 2, ECUME), (x + 2, y - 3, ECUME), (x + 3, y - 1, EAU), (x - 3, y - 1, EAU), (x, y - 4, EAU)]
    elif etat == "tire":
        points = [(x + 2, y - 1, EAU), (x + 3, y - 1, ECUME), (x - 2, y, EAU)]
    elif etat == "sort":
        points = [(x - 3, y - 2, ECUME), (x - 4, y - 4, EAU), (x + 1, y - 3, EAU), (x - 1, y - 5, ECUME)]
    elif etat == "goutte":
        points = [(x, y + 2, EAU), (x - 1, y + 4, EAU), (x + 1, y + 6, ECUME)]
    for a, b, c in points:
        if 0 <= a < CADRE and 0 <= b < CADRE and px[a, b][3] == 0:
            px[a, b] = c + (255,)


def main():
    feuille = Image.open(FEUILLE).convert("RGBA")
    hauteur = max(feuille.height, (LIGNE_RAMER + 1) * CADRE)
    if hauteur != feuille.height:
        nouvelle = Image.new("RGBA", (feuille.width, hauteur), (0, 0, 0, 0))
        nouvelle.paste(feuille, (0, 0))
        feuille = nouvelle
    x0, y0 = IMAGE_A_GENOUX * CADRE, LIGNE_BOIRE * CADRE
    corps = feuille.crop((x0, y0, x0 + CADRE, y0 + CADRE))
    feuille.paste((0, 0, 0, 0), (0, LIGNE_RAMER * CADRE, feuille.width, (LIGNE_RAMER + 1) * CADRE))
    for i, (angle, levee, dx, etat) in enumerate(IMAGES):
        case = penche(corps, dx)
        calque, bout = pagaie(angle, levee, dx)
        case.alpha_composite(calque)
        eau(case, bout, etat)
        feuille.paste(case, (i * CADRE, LIGNE_RAMER * CADRE))
    feuille.save(FEUILLE)
    print("ramer : ligne", LIGNE_RAMER, "de", FEUILLE)


if __name__ == "__main__":
    main()
