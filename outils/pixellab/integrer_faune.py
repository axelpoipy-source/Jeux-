"""Feuilles de la faune PixelLab (lot 3, faune_pl.py) et leurs déclarations dans data/objets/prehistoire.json.
Profil seulement (vers l'est, l'ouest en miroir), rangées repos / marche / fuite ; cadre carré à la taille
des animations, pieds calés sur une même ligne. Couleurs permises (palette + famille PixelLab).
Usage : python3 outils/pixellab/integrer_faune.py
"""
import glob, json, os
from PIL import Image

import palette_pl as pp

ICI = os.path.dirname(os.path.abspath(__file__))
BRUT = os.path.join(ICI, "bruts", "faune")
RANGEES = ["idle", "marche", "fuite"]
FPS = {"idle": 4, "marche": 10, "fuite": 14}


def _images(b, anim):
    fs = sorted(glob.glob(os.path.join(BRUT, b, "*", "animations", anim, "east", "*.png")))
    return [pp.quantifier(Image.open(f)) for f in fs]


def generer():
    obj_f = os.path.join(pp.RACINE, "data", "objets", "prehistoire.json")
    obj = json.load(open(obj_f))
    par_id = {o["id"]: o for o in obj["objets"]}
    faits = []
    for d in sorted(glob.glob(os.path.join(BRUT, "*"))):
        b = os.path.basename(d)
        rangs = {a: _images(b, a) for a in RANGEES}
        if not all(rangs.values()) or b not in par_id:
            print(b, "incomplet, ignoré")
            continue
        tous = [i for l in rangs.values() for i in l]
        w = -(-max(i.width for i in tous) // 4) * 4
        h = -(-max(i.height for i in tous) // 4) * 4
        planche = Image.new("RGBA", (w * max(len(l) for l in rangs.values()), h * len(RANGEES)))
        for r, a in enumerate(RANGEES):
            # pieds de l'animation (le plus bas de ses images) sur la ligne du bas du cadre, moins 2 px :
            # une même hauteur pour toute la rangée, le galop garde ses bonds
            bas = max((im.getbbox() or (0, 0, 0, im.height))[3] for im in rangs[a])
            for k, im in enumerate(rangs[a]):
                planche.alpha_composite(im, (k * w + (w - im.width) // 2, r * h + (h - 2) - bas))
        chemin = "sprites/%s_pl.png" % b
        planche.save(os.path.join(pp.RACINE, "assets", chemin))
        faits.append(chemin)
        par_id[b]["sprite"] = {"_doc": "Bête PixelLab (outils/pixellab/integrer_faune.py), profil vers l'est.",
                               "feuille": chemin, "cadre": [w // 2, h // 2],
                               "animations": {a: {"ligne": r, "frames": len(rangs[a]), "fps": FPS[a]} for r, a in enumerate(RANGEES)}}
        print(b, planche.size)
    pp.declarer(faits)
    with open(obj_f, "w") as f:
        f.write(json.dumps(obj, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    generer()
