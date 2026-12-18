"""Feuilles de la tribu PixelLab (lot 2b, tribu_pl.py) et leurs déclarations.

Entrée : bruts/tribu/<personne>/<tenue>/ (export ZIP : rotations et animations par direction ;
tenue « Idle » = pagne, « vetement_chaud », « vetement_leger »).
Sortie : assets/sprites/tribu_pl_<personne>[_<tenue>][_face|_dos].png, même mise en page que le héros
(integrer_heros.py : cadres de 80 px, pieds calés, une rangée par geste) ; puis les déclarations de
data/population.json (variantes 1 et 2, variante_enfant, une par tenue) et des nomades de
data/objets/prehistoire.json (habillés de fourrure, comme avant).
Usage : python3 outils/pixellab/integrer_tribu.py
"""
import copy, glob, json, os, sys
from PIL import Image

import integrer_heros as ih
import palette_pl as pp

BRUT = os.path.join(ih.ICI, "bruts", "tribu")
RANGEES = ["idle", "marche", "course", "action", "cueillir", "cueillir_haut", "frapper", "boire"]
TENUES = {"": "Idle", "cape_fourrure": "cape_fourrure", "vetement_chaud": "vetement_chaud", "vetement_leger": "vetement_leger"}
PERSONNES = {"homme": ("variantes", 1), "femme": ("variantes", 2), "enfant": ("variante_enfant", None)}
NOMADES = {"nomade_homme": "homme", "nomade_femme": "femme", "nomade_enfant": "enfant"}
_GESTES_FRAPPER = ["abattre", "miner", "miner_percuteur", "miner_pic_pierre", "miner_pic_andouiller", "tailler",
                   "chasser", "lancer"]


# gestes non dessinés pour une tenue (la cape, par budget) : le plus proche qui l'est
REPLI = {"action": "cueillir", "cueillir_haut": "cueillir", "boire": "cueillir"}


def _images(dossier, anim, d):
    fs = sorted(glob.glob(os.path.join(dossier, "animations", anim, d, "*.png")))
    if not fs and anim in REPLI:
        return _images(dossier, REPLI[anim], d)
    return [Image.open(f).convert("RGBA") for f in fs]


def feuilles(personne, tenue):
    """Écrit les trois feuilles (profil, face, dos) ; rend {vue: (chemin sous assets, nb d'images par rangée)}."""
    dossier = os.path.join(BRUT, personne, TENUES[tenue])
    nom = "tribu_pl_" + personne + ("_" + tenue if tenue else "")
    rendu = {}
    for suffixe, d in ih.VUES.items():
        ref = _images(dossier, "idle", d)[0]
        pieds = ref.getbbox()[3]
        planche = Image.new("RGBA", (ih.CADRE * 9, ih.CADRE * len(RANGEES)))
        nb = {}
        for r, anim in enumerate(RANGEES):
            ims = _images(dossier, anim, d)[:9]
            nb[anim] = len(ims)
            for i, im in enumerate(ims):
                im = pp.quantifier(ih.en_silex(im) if anim == "frapper" else im)
                if im.size != ref.size:
                    # cadre d'animation plus grand que celui du repos : pieds recalés sur leur propre bas
                    bas = pieds + (im.height - ref.height) // 2
                else:
                    bas = pieds
                x = (ih.CADRE - im.width) // 2
                src = im if x >= 0 else im.crop((-x, 0, im.width + x, im.height))
                planche.alpha_composite(src, (i * ih.CADRE + max(x, 0), r * ih.CADRE + ih.PIEDS - bas))
        chemin = os.path.join("sprites", nom + suffixe + ".png")
        planche.save(os.path.join(ih.RACINE, "assets", chemin))
        pp.declarer([chemin])
        rendu[suffixe] = (chemin, nb)
    return rendu


def _anims(nb, profil):
    fps = {"idle": 6, "marche": 12, "course": 20, "action": 14, "cueillir": 10, "cueillir_haut": 10, "frapper": 12, "boire": 9}
    a = {}
    for r, anim in enumerate(RANGEES):
        a[anim] = {"ligne": r, "frames": nb[anim], "fps": fps[anim]}
        if anim in ("marche", "course"):
            a[anim]["pas_px"] = 23 if anim == "marche" else 30
    if profil:     # gestes sans rangée propre : ceux de la rangée la plus proche
        for g in _GESTES_FRAPPER:
            a[g] = dict(a["frapper"])
        a["pecher"] = dict(a["action"])
    return a


def declaration(rendu):
    chemin, nb = rendu[""]
    eq = {g: "frapper" for g in _GESTES_FRAPPER}
    eq["pecher"] = "action"
    return {"feuille": chemin, "cadre": [ih.CADRE // 2, ih.CADRE // 2], "animations": _anims(nb, True),
            "directions": {v: {"feuille": rendu[s][0], "animations": _anims(rendu[s][1], False), "equivalents": dict(eq)}
                           for s, v in (("_face", "face"), ("_dos", "dos"))}}


def generer():
    pop_f = os.path.join(ih.RACINE, "data", "population.json")
    obj_f = os.path.join(ih.RACINE, "data", "objets", "prehistoire.json")
    pop = json.load(open(pop_f))
    obj = json.load(open(obj_f))
    decl = {}
    for p, (cle, rang) in PERSONNES.items():
        tenues = {}
        for t in TENUES:
            tenues[t] = declaration(feuilles(p, t))
            print(p, t or "pagne", "ok")
        decl[p] = tenues
        v = {"_doc": "Tribu PixelLab (outils/pixellab/integrer_tribu.py) : une feuille par tenue.", "tenues": tenues}
        if rang is None:
            pop[cle] = v
        else:
            pop[cle][rang] = v
    for o in obj["objets"]:
        if o["id"] in NOMADES:
            o["sprite"] = copy.deepcopy(decl[NOMADES[o["id"]]]["vetement_chaud"])
    for f, d in ((pop_f, pop), (obj_f, obj)):
        with open(f, "w") as h:
            h.write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    generer()
    # rangée « ramer » (à genoux, la pagaie en main) ajoutée aux feuilles de profil
    sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    import anim_pagaie_tribu
    anim_pagaie_tribu.main()
