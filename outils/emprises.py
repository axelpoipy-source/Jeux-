"""Place au sol des éléments du décor (data/carte/emprises.json), mesurée sur leurs dessins.

Pour chaque objet de data/objets/ : la boîte de ses pixels visibles, relative au pied (origine en bas au
centre), en unités du monde, et la largeur de sa base (ce qui touche le sol : tronc d'un arbre, bloc
entier d'un rocher). scripts/generateur_carte.gd s'en sert pour que deux éléments ne se chevauchent pas
(data/carte/generation.json « chevauchement »). À relancer après un nouveau dessin ; un objet absent du
fichier prend le cadre de son sprite.
Usage : python3 outils/emprises.py"""
import glob
import json
import os

import numpy as np
from PIL import Image

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SORTIE = os.path.join(RACINE, "data", "carte", "emprises.json")
ECHELLE = 2       # Donnees.ECHELLE_ART


def mesurer(sprite):
    """[gauche, haut, droite, bas, base gauche, base droite] autour du pied, ou None."""
    cadre = sprite.get("cadre")
    anims = sprite.get("animations", {})
    boites = []
    for f in (sprite.get("variantes") or [sprite.get("feuille")])[:4]:
        chemin = os.path.join(RACINE, "assets", f or "")
        if not cadre or not anims or not os.path.isfile(chemin):
            continue
        img = np.asarray(Image.open(chemin).convert("RGBA"))[..., 3] > 96
        w, h = int(cadre[0] * ECHELLE), int(cadre[1] * ECHELLE)
        y0 = int(next(iter(anims.values())).get("ligne", 0)) * h
        a = img[y0:y0 + h, :w]
        if not a.any():
            continue
        ys, xs = np.nonzero(a)
        haut, bas = ys.min(), ys.max() + 1
        # la base : ce qui est plein dans le bas du dessin
        bx = np.nonzero(a[max(haut, bas - max(4, int((bas - haut) * 0.16))):bas].any(0))[0]
        c = w / 2
        boites.append([(xs.min() - c), haut - h, (xs.max() + 1 - c), bas - h, bx.min() - c, bx.max() + 1 - c])
    if not boites:
        return None
    b = np.array(boites) / ECHELLE
    r = [b[:, 0].min(), b[:, 1].min(), b[:, 2].max(), b[:, 3].max(), b[:, 4].min(), b[:, 5].max()]
    return [round(float(v), 1) for v in r]


def generer():
    apparence = json.load(open(os.path.join(RACINE, "data", "carte", "generation.json")))["apparence_carte"]
    res = {}
    for f in sorted(glob.glob(os.path.join(RACINE, "data", "objets", "*.json"))):
        for o in json.load(open(f)).get("objets", []):
            # « emprise » : un dessin remplacé garde la place de l'ancien, pour ne pas décaler les mondes commencés
            m = o.get("emprise") or mesurer(apparence.get(o["id"]) if isinstance(apparence.get(o["id"]), dict) else o.get("sprite") or {})
            if m:
                res[o["id"]] = m
    with open(SORTIE, "w") as f:
        f.write('{\n  "note": "Généré par outils/emprises.py : boîte visible de chaque dessin autour de son pied [gauche, haut, droite, bas, base gauche, base droite], en unités.",\n  "objets": {\n')
        f.write(",\n".join('    "%s": %s' % (k, json.dumps(v)) for k, v in res.items()))
        f.write("\n  }\n}\n")
    print(len(res), "emprises")


if __name__ == "__main__":
    generer()
