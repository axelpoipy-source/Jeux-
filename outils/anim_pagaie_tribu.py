#!/usr/bin/env python3
"""Animation « ramer » des membres de la tribu (18/12) : comme le héros (outils/anim_pagaie.py),
les recrues rament à genoux sur le radeau ou dans la pirogue au lieu de rester debout.

Le corps vient de l'image à genoux de la rangée « boire » des feuilles PixelLab de la tribu
(homme, femme, enfant, dans chaque tenue) ; la pagaie et les gestes sont ceux du héros, posés là où
se trouvent les mains de chaque personnage (trouvées dans l'image). La rangée est ajoutée en bas de
chaque feuille de profil et déclarée (« ramer », « ramer_repos ») dans data/population.json et
pour les nomades de data/objets/prehistoire.json.

Usage : python3 outils/anim_pagaie_tribu.py   (rappelé par outils/pixellab/integrer_tribu.py)
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import anim_pagaie as ap  # noqa: E402

RACINE = ap.RACINE
CADRE = 80
LIGNE_BOIRE = 7
IMAGE_A_GENOUX = 5


def _bbox(case):
    a = case.getchannel("A").point(lambda v: 255 if v else 0)
    return a.getbbox()


def _mains(case):
    """Les mains de la pose à genoux : le point opaque le plus en avant (à droite), à mi-hauteur
    du corps."""
    x0, y0, x1, y1 = _bbox(case)
    px = case.load()
    meilleur = None
    for y in range(y0 + (y1 - y0) * 2 // 5, y0 + (y1 - y0) * 4 // 5):
        for x in range(x1 - 1, x0, -1):
            if px[x, y][3]:
                if meilleur is None or x > meilleur[0]:
                    meilleur = (x, y)
                break
    return (meilleur[0] - 2, meilleur[1]) if meilleur else ((x0 + x1) // 2, (y0 + y1) // 2)


def _penche(case, dx, haut_genou):
    """Le buste avance ou recule, le genou à terre et le pied restent en place."""
    src = case.load()
    out = Image.new("RGBA", case.size, (0, 0, 0, 0))
    o = out.load()
    for y in range(case.height):
        d = 0 if y > haut_genou else (dx if y <= haut_genou - 10 else round(dx * (haut_genou - y) / 10))
        for x in range(case.width):
            c = src[x, y]
            if c[3] and 0 <= x + d < case.width:
                o[x + d, y] = c
    return out


def ajouter_ramer(chemin):
    """Ajoute (ou réécrit) la rangée « ramer » en bas d'une feuille de profil ; renvoie son rang."""
    f = os.path.join(RACINE, "assets", chemin)
    feuille = Image.open(f).convert("RGBA")
    ligne = LIGNE_BOIRE + 1
    hauteur = (ligne + 1) * CADRE
    if feuille.height != hauteur:
        nouvelle = Image.new("RGBA", (feuille.width, hauteur), (0, 0, 0, 0))
        nouvelle.paste(feuille.crop((0, 0, feuille.width, min(feuille.height, ligne * CADRE))), (0, 0))
        feuille = nouvelle
    x0, y0 = IMAGE_A_GENOUX * CADRE, LIGNE_BOIRE * CADRE
    corps = feuille.crop((x0, y0, x0 + CADRE, y0 + CADRE))
    mains = _mains(corps)
    bb = _bbox(corps)
    genou = bb[1] + (bb[3] - bb[1]) * 2 // 3
    # la pagaie du héros, à l'échelle de ces feuilles et calée sur les mains
    ap.CADRE, ap.MAINS = CADRE, mains
    # pagaie à la taille du corps (l'enfant a une petite pagaie) ; le manche dépasse peu au-dessus
    # des mains, pour ne pas passer devant le visage
    hc = bb[3] - bb[1]
    ap.HAUT = max(5, round(hc * 0.2))
    ap.BAS = min(round(hc * 0.55), CADRE - 2 - mains[1])
    ap.PALE_LONG = max(6, round(ap.BAS * 0.4))
    ap.PEAU = corps.getpixel((mains[0] - 1, mains[1]))[:3] if corps.getpixel((mains[0] - 1, mains[1]))[3] else ap.PEAU
    feuille.paste((0, 0, 0, 0), (0, ligne * CADRE, feuille.width, hauteur))
    for i, (angle, levee, dx, etat) in enumerate(ap.IMAGES):
        case = _penche(corps, dx, genou)
        calque, bout = ap.pagaie(angle, levee, dx)
        case.alpha_composite(calque)
        ap.eau(case, bout, etat)
        feuille.paste(case, (i * CADRE, ligne * CADRE))
    feuille.save(f)
    return ligne


def _declarer(decl, lignes):
    """Ajoute ramer et ramer_repos aux animations de profil d'une déclaration de tenues."""
    for t in decl.get("tenues", {}).values():
        lg = lignes.get(t["feuille"])
        if lg is None:
            continue
        t["animations"]["ramer"] = {"ligne": lg, "frames": len(ap.IMAGES), "fps": 9}
        t["animations"]["ramer_repos"] = {"ligne": lg, "frames": 1, "fps": 1}


def main():
    lignes = {}
    for nom in sorted(os.listdir(os.path.join(RACINE, "assets", "sprites"))):
        if nom.startswith("tribu_pl_") and nom.endswith(".png") and not nom.endswith(("_face.png", "_dos.png")):
            lignes["sprites/" + nom] = ajouter_ramer("sprites/" + nom)
            print("ramer :", nom)
    pop_f = os.path.join(RACINE, "data", "population.json")
    pop = json.load(open(pop_f))
    for v in pop["variantes"]:
        if isinstance(v, dict):
            _declarer(v, lignes)
    _declarer(pop["variante_enfant"], lignes)
    with open(pop_f, "w") as h:
        h.write(json.dumps(pop, indent=2, ensure_ascii=False) + "\n")
    obj_f = os.path.join(RACINE, "data", "objets", "prehistoire.json")
    obj = json.load(open(obj_f))
    for o in obj["objets"]:
        sp = o.get("sprite", {})
        lg = lignes.get(sp.get("feuille", ""))
        if lg is not None:
            sp["animations"]["ramer"] = {"ligne": lg, "frames": len(ap.IMAGES), "fps": 9}
            sp["animations"]["ramer_repos"] = {"ligne": lg, "frames": 1, "fps": 1}
    with open(obj_f, "w") as h:
        h.write(json.dumps(obj, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
