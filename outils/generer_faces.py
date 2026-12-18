#!/usr/bin/env python3
"""Feuilles « de face » et « de dos » du héros et de la tribu (outils/etres_face.py), et leur
déclaration dans les données : chaque déclaration de sprite qui utilise une feuille de profil de la
tribu reçoit un bloc « directions » (voir scripts/fabrique_sprites.gd).

  "directions": {
    "face": {"feuille": "sprites/humain_face.png", "animations": {...}, "equivalents": {...}},
    "dos":  {...}
  }

« equivalents » : geste de profil -> animation de la vue (abattre -> frapper…). Un geste absent de
la vue se joue de profil, tourné vers ce qu'on touche.

Usage : python3 outils/generer_faces.py   (depuis la racine ; rappelé par outils/generer_etres.py)
"""
import glob
import json
import os

import etres
import etres_face

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(RACINE, "assets")

with open(os.path.join(RACINE, "data", "palettes", "prehistoire.json"), encoding="utf-8") as f:
    _pal = json.load(f)["couleurs"]
P = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in _pal.items()}

# feuille de profil -> réglages du dessin de face et de dos (mêmes que outils/generer_etres.py)
TRIBU = {
    "humain_b": dict(sexe="femme", graine=2),
    "humain_c": dict(sexe="homme", cheveux=etres.CHEVEUX_ROUX, peau=etres.PEAU_CLAIRE, graine=3),
    "enfant": dict(sexe="homme", enfant=True, graine=4),
}
TENUES = (("pagne", "_pagne"), ("peaux", ""), ("leger", "_leger"))

# cadence de la marche et de la course : longueur parcourue (unités du monde) pendant un cycle
PAS_PX = {"marche": 23, "course": 26}
FPS = {"marche": 16, "course": 30}

EQUIVALENTS = {
    "abattre": "frapper", "miner": "frapper", "miner_percuteur": "frapper", "miner_pic_pierre": "frapper",
    "miner_pic_andouiller": "frapper", "tailler": "frapper", "chasser": "frapper", "lancer": "frapper",
    "pecher": "action",
}


def _animations():
    out = {}
    for ligne, (nom, n, fps) in enumerate(etres_face.LIGNES):
        a = {"ligne": ligne, "frames": n, "fps": FPS.get(nom, fps)}
        if nom in PAS_PX:
            a["pas_px"] = PAS_PX[nom]
        out[nom] = a
    return out


def dessiner():
    """Dessine toutes les feuilles ; renvoie {feuille de profil: bloc directions}."""
    blocs = {}
    feuilles = [("sprites/humain.png", "sprites/humain", dict(tenue="heros"))]
    for nom, kw in TRIBU.items():
        for tenue, suf in TENUES:
            feuilles.append(("sprites/%s%s.png" % (nom, suf), "sprites/%s%s" % (nom, suf), dict(kw, tenue=tenue)))
    for profil, base, kw in feuilles:
        bloc = {}
        for vue in ("face", "dos"):
            chemin = "%s_%s.png" % (base, vue)
            img = etres_face.humain(P, vue=vue, **kw)
            img.save(os.path.join(ASSETS, chemin))
            bloc[vue] = {"feuille": chemin, "animations": _animations(), "equivalents": dict(EQUIVALENTS)}
        blocs[profil] = bloc
    return blocs


def declarer(blocs):
    """Ajoute le bloc directions à chaque déclaration de sprite d'une feuille de la tribu."""
    n = 0

    def maj(o):
        nonlocal n
        if isinstance(o, dict):
            if isinstance(o.get("feuille"), str) and o["feuille"] in blocs and "animations" in o:
                o["directions"] = json.loads(json.dumps(blocs[o["feuille"]]))
                n += 1
            for v in o.values():
                maj(v)
        elif isinstance(o, list):
            for v in o:
                maj(v)
    fichiers = [os.path.join(RACINE, "data", "population.json")] + sorted(glob.glob(os.path.join(RACINE, "data", "objets", "*.json")))
    for chemin in fichiers:
        with open(chemin, encoding="utf-8") as f:
            texte = f.read()
        d = json.loads(texte)
        avant = n
        maj(d)
        if n != avant:
            with open(chemin, "w", encoding="utf-8") as f:
                f.write(json.dumps(d, ensure_ascii=False, indent=2) + ("\n" if texte.endswith("\n") else ""))
    return n


def main():
    blocs = dessiner()
    n = declarer(blocs)
    print("%d feuilles de face/dos dessinées, %d déclarations complétées" % (2 * len(blocs), n))


if __name__ == "__main__":
    main()
