"""Tenues du héros PixelLab (heros_tenues_pl.py) : cape de fourrure, vêtement chaud, vêtement léger.

Entrée : bruts/heros/<tenue>/animations/<geste>/<direction>/ (export ZIP du personnage du héros).
Sortie : assets/sprites/heros_pl_<tenue>[_face|_dos].png, même mise en page que heros_pl.png
(integrer_heros.py : cadres de 80 px, pieds calés, une rangée par geste), puis la variante 0 de
data/population.json (le fondateur) : une déclaration par tenue, "" = la tenue de départ (pagne),
copiée de data/objets/prehistoire.json « personnage.sprite ».
La cape de fourrure de la tribu passe par integrer_tribu.py (TENUES).
Usage : python3 outils/pixellab/integrer_tenues.py
"""
import copy, glob, json, os
from PIL import Image

import integrer_heros as ih
import palette_pl as pp

TENUES = ["cape_fourrure", "vetement_chaud", "vetement_leger"]
# un geste que PixelLab n'a pas dessiné dans une tenue prend une rangée voisine : jamais de rangée vide,
# le personnage disparaîtrait le temps du geste
REPLI = {"marche": "course", "cueillir_haut": "cueillir", "boire": "action"}
VUE_NOM = {"": None, "_face": "face", "_dos": "dos"}


def _images(tenue, anim, d):
    fs = sorted(glob.glob(os.path.join(ih.BRUT, tenue, "animations", anim, d, "*.png")))
    return [Image.open(f).convert("RGBA") for f in fs]


def feuilles(tenue):
    """Écrit les trois feuilles de la tenue ; rend {suffixe: (chemin sous assets, {geste: nb d'images})}."""
    rendu = {}
    for suffixe, d in ih.VUES.items():
        ref = _images(tenue, "idle", d)[0]
        pieds = ref.getbbox()[3]
        planche = Image.new("RGBA", (ih.CADRE * 9, ih.CADRE * len(ih.RANGEES)))
        nb = {}
        for r, anim in enumerate(ih.RANGEES):
            ims = _images(tenue, anim, d)[:9]
            if ims:
                nb[anim] = len(ims)
            for i, im in enumerate(ims):
                im = pp.quantifier(ih.en_silex(im) if anim in ih.SILEX else im)
                bas = pieds + (im.height - ref.height) // 2 if im.size != ref.size else pieds
                x = (ih.CADRE - im.width) // 2
                src = im if x >= 0 else im.crop((-x, 0, im.width + x, im.height))
                planche.alpha_composite(src, (i * ih.CADRE + max(x, 0), r * ih.CADRE + ih.PIEDS - bas))
        chemin = os.path.join("sprites", "heros_pl_" + tenue + suffixe + ".png")
        planche.save(os.path.join(ih.RACINE, "assets", chemin))
        pp.declarer([chemin])
        rendu[suffixe] = (chemin, nb)
    return rendu


def declaration(base, rendu):
    """La déclaration du héros (feuilles, gestes, projectile de la lance), feuilles de la tenue."""
    decl = copy.deepcopy(base)
    decl.pop("_doc", None)

    def regler(anims, nb):
        for nom, a in anims.items():
            rangee = ih.RANGEES[a["ligne"]]
            if rangee not in nb and REPLI.get(rangee) in nb:
                rangee = REPLI[rangee]
                a["ligne"] = ih.RANGEES.index(rangee)
            if rangee in nb:
                a["frames"] = min(a["frames"], nb[rangee]) if nom == "ramer_repos" else nb[rangee] - a.get("debut", 0)

    decl["feuille"], nb = rendu[""]
    regler(decl["animations"], nb)
    for suffixe, vue in VUE_NOM.items():
        if vue:
            decl["directions"][vue]["feuille"], nb = rendu[suffixe]
            regler(decl["directions"][vue]["animations"], nb)
    return decl


def generer():
    pop_f = os.path.join(ih.RACINE, "data", "population.json")
    obj_f = os.path.join(ih.RACINE, "data", "objets", "prehistoire.json")
    pop = json.load(open(pop_f))
    base = json.load(open(obj_f))["personnage"]["sprite"]
    tenues = {"": copy.deepcopy(base)}
    tenues[""].pop("_doc", None)
    for t in TENUES:
        tenues[t] = declaration(base, feuilles(t))
        print("héros", t, "ok")
    pop["variantes"][0] = {"_doc": "Héros PixelLab, une feuille par tenue (outils/pixellab/integrer_tenues.py).",
                           "tenues": tenues}
    with open(pop_f, "w") as h:
        h.write(json.dumps(pop, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    generer()
