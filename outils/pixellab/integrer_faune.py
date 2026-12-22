"""Feuilles de la faune PixelLab (lot 3, faune_pl.py) et leurs déclarations dans data/objets/prehistoire.json.
Profil vers l'est (l'ouest en miroir) et, quand PixelLab les a faites, vues de face et de dos, rangées repos / marche / fuite ; cadre carré à la taille
des animations, pieds calés sur une même ligne. Couleurs permises (palette + famille PixelLab).
Usage : python3 outils/pixellab/integrer_faune.py [bête…]   (toutes sans argument)
"""
import glob, json, os, sys
from PIL import Image

import palette_pl as pp

ICI = os.path.dirname(os.path.abspath(__file__))
BRUT = os.path.join(ICI, "bruts", "faune")
RANGEES = ["idle", "marche", "fuite"]
FPS = {"idle": 4, "marche": 10, "fuite": 14}
# Hauteur debout de profil, en unités du monde, cornes, bois et oreilles compris (l'homme en fait 30,
# soit environ 17 unités par mètre ; docs/direction-artistique.md « Échelle de référence »). PixelLab
# dessine les petites bêtes trop grandes : elles sont réduites ici. Les plus petites restent un peu
# grossies pour se voir et se toucher sur un téléphone. Absente de la liste : taille d'origine.
HAUTEUR = {"lapin": 9, "marmotte": 9, "lievre_desert": 11, "loup": 18, "sanglier": 18, "hyene": 19,
           "gazelle": 20, "bouquetin": 24, "lion_cavernes": 26, "ours": 30, "renne": 32, "buffle": 32, "cheval": 34}


def _images(b, anim):
    fs = sorted(glob.glob(os.path.join(BRUT, b, "*", "animations", anim, "east", "*.png")))
    return [Image.open(f).convert("RGBA") for f in fs]


VUES = {"face": "south", "dos": "north"}


def _vue(b, anim, d):
    if anim == "idle":     # repos de face/dos : l'image de rotation, immobile
        fs = glob.glob(os.path.join(BRUT, b, "*", "rotations", d + ".png"))
    else:
        fs = []
        # PixelLab range une seconde animation de même nom dans « nom-<id> »
        for dos in sorted(glob.glob(os.path.join(BRUT, b, "*", "animations", anim)) +
                          glob.glob(os.path.join(BRUT, b, "*", "animations", anim + "-*"))):
            fs = fs or sorted(glob.glob(os.path.join(dos, d, "*.png")))
    return [Image.open(f).convert("RGBA") for f in fs]


def generer(seules=None):
    obj_f = os.path.join(pp.RACINE, "data", "objets", "prehistoire.json")
    obj = json.load(open(obj_f))
    par_id = {o["id"]: o for o in obj["objets"]}
    faits = []
    for d in sorted(glob.glob(os.path.join(BRUT, "*"))):
        b = os.path.basename(d)
        if seules and b not in seules:
            continue
        rangs = {a: _images(b, a) for a in RANGEES}
        if not all(rangs.values()) or b not in par_id:
            print(b, "incomplet, ignoré")
            continue
        vues = {v: {a: _vue(b, a, d) for a in RANGEES} for v, d in VUES.items()}
        vues = {v: r for v, r in vues.items() if all(r.values())}
        debout = max(bb[3] - bb[1] for bb in (i.getbbox() for i in rangs["idle"]) if bb)
        k = min(1.0, HAUTEUR[b] * 2 / debout) if b in HAUTEUR else 1.0      # 2 px par unité
        rangs = {a: [pp.quantifier(pp.reduire(i, k)) for i in l] for a, l in rangs.items()}
        vues = {v: {a: [pp.quantifier(pp.reduire(i, k)) for i in l] for a, l in r.items()} for v, r in vues.items()}
        tous = [i for l in rangs.values() for i in l] + [i for r in vues.values() for l in r.values() for i in l]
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
        directions = {}
        for v, r in vues.items():
            pv = Image.new("RGBA", (w * max(len(l) for l in r.values()), h * len(RANGEES)))
            for k, a in enumerate(RANGEES):
                bas = max((im.getbbox() or (0, 0, 0, im.height))[3] for im in r[a])
                for i, im in enumerate(r[a]):
                    pv.alpha_composite(im, (i * w + (w - im.width) // 2, k * h + (h - 2) - bas))
            cv = "sprites/%s_pl_%s.png" % (b, v)
            pv.save(os.path.join(pp.RACINE, "assets", cv))
            faits.append(cv)
            directions[v] = {"feuille": cv, "animations": {a: {"ligne": k, "frames": len(r[a]), "fps": FPS[a]} for k, a in enumerate(RANGEES)}}
        par_id[b]["sprite"] = {"_doc": "Bête PixelLab (outils/pixellab/integrer_faune.py), profil vers l'est.",
                               "feuille": chemin, "cadre": [w // 2, h // 2],
                               "animations": {a: {"ligne": r, "frames": len(rangs[a]), "fps": FPS[a]} for r, a in enumerate(RANGEES)}}
        if directions:
            par_id[b]["sprite"]["directions"] = directions
        print(b, planche.size)
    pp.declarer(faits)
    with open(obj_f, "w") as f:
        f.write(json.dumps(obj, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    generer(sys.argv[1:])
