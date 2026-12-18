#!/usr/bin/env python3
"""Génère les feuilles détaillées de la faune et de la tribu (outils/faune.py, outils/etres.py)
et met à jour leurs déclarations (cadre, animations) dans data/objets/prehistoire.json.

Les sprites produits avec PixelLab (héros, aurochs, cerf, biche, loup) ne sont pas touchés.
Usage : python3 outils/generer_etres.py   (depuis la racine du projet)
"""
import json
import os

import etres
import faune

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(RACINE, "assets")
OBJETS = os.path.join(RACINE, "data", "objets", "prehistoire.json")
POPULATION = os.path.join(RACINE, "data", "population.json")

with open(os.path.join(RACINE, "data", "palettes", "prehistoire.json"), encoding="utf-8") as f:
    _pal = json.load(f)["couleurs"]
P = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in _pal.items()}

PIXELLAB = {"sprites/humain.png", "sprites/aurochs.png", "sprites/cerf.png", "sprites/biche.png", "sprites/loup.png"}

QUADRUPEDE = {"idle": (0, 8, 4), "marche": (1, 8, 10), "fuite": (2, 6, 12)}
PETIT = {"idle": (0, 6, 4), "marche": (1, 6, 10), "fuite": (2, 6, 14)}
OISEAU = {"idle": (0, 4, 3), "marche": (1, 4, 8), "vol": (2, 6, 12)}
RAPACE = {"vol": (0, 8, 10), "plane": (1, 4, 4)}
HUMAIN = {"idle": (0, 6, 4), "marche": (1, 8, 14), "action": (2, 6, 10)}
TRIBU = {
    "humain_b": dict(sexe="femme", graine=2),
    "humain_c": dict(sexe="homme", cheveux=etres.CHEVEUX_ROUX, peau=etres.PEAU_CLAIRE, graine=3),
    "enfant": dict(sexe="homme", enfant=True, graine=4),
}
TENUES = {"": "_pagne", "vetement_chaud": "", "vetement_leger": "_leger"}


def feuilles():
    """(chemin, image, animations) pour chaque être vivant dessiné par le moteur."""
    out = []
    for nom in faune.ESPECES:
        out.append(("sprites/%s.png" % nom, lambda n=nom: faune.quadrupede(P, n), QUADRUPEDE, faune.ESPECES[nom]))
    for nom in faune.PETITS:
        out.append(("sprites/%s.png" % nom, lambda n=nom: faune.petit(P, n), PETIT, faune.PETITS[nom]))
    for nom, s in faune.OISEAUX.items():
        out.append(("sprites/%s.png" % nom, lambda n=nom: faune.oiseau(P, n), RAPACE if s.get("rapace") else OISEAU, s))
    out.append(("sprites/hibou.png", lambda: faune.hibou(P), {"guet": (0, 6, 3)}, dict(W=32, H=40)))
    out.append(("sprites/chauve_souris.png", lambda: faune.chauve_souris(P), {"vol": (0, 6, 14)}, dict(W=32, H=24)))
    for nom in faune.POISSONS:
        out.append(("sprites/poissons/%s.png" % nom, lambda n=nom: faune.poisson(P, n), {"nage": (0, 4, 6)}, dict(W=48, H=24)))
    # la tribu (le héros vient de PixelLab) : une feuille par tenue, sans vêtement (pagne),
    # vêtement chaud (peaux), vêtement léger
    for nom, kw in TRIBU.items():
        for tenue, suffixe in (("pagne", "_pagne"), ("peaux", ""), ("leger", "_leger")):
            out.append(("sprites/%s%s.png" % (nom, suffixe),
                        lambda kw=kw, t=tenue: etres.humain(P, tenue=t, **kw), HUMAIN, dict(W=64, H=64)))
    # l'inconnu rencontré en exploration : chasseur grisonnant en peaux, une lance à la main
    out.append(("sprites/etranger.png", lambda: etres.humain(P, tenue="peaux", sexe="homme", cheveux=etres.CHEVEUX_GRIS, graine=5),
                {"boucle": (0, 6, 4)}, dict(W=64, H=64)))
    return out


def _decl(chemin, anims, s):
    return {"feuille": chemin, "cadre": [s["W"] // 2, s["H"] // 2],
            "animations": {k: {"ligne": l, "frames": n, "fps": fps} for k, (l, n, fps) in anims.items()}}


def main():
    decls = {}
    for chemin, faire, anims, s in feuilles():
        if chemin in PIXELLAB:
            continue
        img = faire()
        dest = os.path.join(ASSETS, chemin)
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        img.save(dest)
        decls[chemin] = _decl(chemin, anims, s)
    with open(OBJETS, encoding="utf-8") as f:
        texte = f.read()
    d = json.loads(texte)
    n = 0

    def maj(o):
        nonlocal n
        if isinstance(o, dict):
            sp = o.get("sprite")
            if isinstance(sp, dict) and sp.get("feuille") in decls:
                nouv = decls[sp["feuille"]]
                sp["cadre"] = nouv["cadre"]
                anc = sp.get("animations", {})
                anims = {}
                for k, v in nouv["animations"].items():
                    v = dict(v)
                    if k in anc and "boucle" in anc[k]:
                        v["boucle"] = anc[k]["boucle"]
                    anims[k] = v
                sp["animations"] = anims
                n += 1
            for v in o.values():
                maj(v)
        elif isinstance(o, list):
            for v in o:
                maj(v)
    maj(d)
    with open(OBJETS, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=2))
    # la tribu : chaque variante porte sa propre déclaration (découpage différent du héros)
    with open(POPULATION, encoding="utf-8") as f:
        pop = json.load(f)
    def tenues(nom):
        return {"tenues": {cle: decls["sprites/%s%s.png" % (nom, suf)] for cle, suf in TENUES.items()}}
    pop["variantes"] = ["sprites/humain.png", tenues("humain_b"), tenues("humain_c")]
    pop["variante_enfant"] = tenues("enfant")
    with open(POPULATION, "w", encoding="utf-8") as f:
        f.write(json.dumps(pop, ensure_ascii=False, indent=2))
    print("%d feuilles dessinées, %d déclarations mises à jour" % (len(decls), n))
    # les vues de face et de dos (carte vue de dessus) se déclarent dans les mêmes déclarations
    import generer_faces
    generer_faces.main()


if __name__ == "__main__":
    main()
