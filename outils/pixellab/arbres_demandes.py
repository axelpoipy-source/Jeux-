"""Arbres de la bibliothèque redessinés par PixelLab (POST /v2/map-objects, ≈ 1 génération chacun),
à la taille d'art du jeu (cadre des données x ECHELLE_ART), vue 3/4 basse comme la carte.
Usage : python3 arbres_demandes.py <id> [<id>…] | tout
Bruts : bruts/arbres/<id>.png (+ .json : demande et réponse).
"""
import json, os, sys, time
import pl

RACINE = os.path.normpath(os.path.join(pl.ICI, "..", ".."))
STYLE = ("prehistoric wild nature, detailed pixel art, soft natural muted colors, subtle shading, "
         "trunk base standing on nothing, no grass, no ground, no shadow, transparent background, no orange")

ESPECES = {
    "chene": "large old oak tree, thick gnarled trunk with deep bark, broad rounded crown of small lobed leaves in clumps",
    "hetre": "tall beech tree, smooth grey trunk, dense layered crown of light green leaves",
    "frene": "ash tree, straight trunk with grey ridged bark, airy crown of feathery compound leaves",
    "bouleau": "slender silver birch tree, white bark with black marks, light drooping crown of small leaves",
    "saule": "weeping willow tree, curved trunk, long hanging curtains of thin silvery green leaves",
    "peuplier": "lombardy poplar, very tall narrow columnar tree, upright branches, small shimmering leaves",
    "pin": "scots pine, tall trunk with reddish brown bark on top, flat clumps of blue-green needles",
    "sapin": "fir tree, dense conical dark green tree with layered drooping branches",
    "acacia": "umbrella acacia tree of the savanna, twisted thin trunk, wide flat-topped crown",
    "palmier": "date palm tree, tall rough ringed trunk, crown of long arching fronds",
    "arbre_mort": "dead leafless tree, grey weathered wood, broken twisted branches",
    "baobab": "baobab tree, enormous swollen bottle trunk, short root-like bare branches with few leaves",
    "dragonnier": "dragon blood tree, thick trunk splitting into many branches, dense umbrella crown of stiff leaves",
    "cedre": "cedar of lebanon, massive trunk, wide horizontal flat tiers of dark blue-green needles",
    "meleze": "larch tree, slim conical tree with soft light green needle tufts, drooping branchlets",
    "if": "yew tree, short thick reddish fluted trunk, dense dark green rounded crown",
    "acacia_epineux": "thorny savanna acacia bush tree, many crooked thin trunks, sparse small leaves",
    "kigelia": "sausage tree, sturdy trunk, broad dense crown with hanging long grey fruits on cords",
    "saule_tetard": "pollarded willow, short thick knobbly trunk with a bushy head of thin upright shoots",
    "cypres_chauve": "bald cypress of the swamp, buttressed flared trunk base with knees, feathery green crown",
    "aulne_glutineux": "black alder tree, dark bark, oval crown of round dark green leaves and small cones",
    "epicea_nain": "small stunted tundra spruce, narrow, sparse dark needles, wind-bent",
    "meleze_dahurie": "dahurian larch of the taiga, thin trunk, sparse irregular tufts of needles",
    "bouleau_nain": "dwarf birch shrub of the tundra, low spreading twiggy bush with tiny round leaves",
}


def demander(oid, rng_variante=0):
    d = json.load(open(os.path.join(RACINE, "data", "objets", "bibliotheque.json")))
    o = next(x for x in d["objets"] if x["id"] == oid)
    w, h = (int(v) * 2 for v in o["sprite"]["cadre"])
    w, h = max(32, min(400, w)), max(32, min(400, h))
    texte = ESPECES[o["espece"]] + ", " + STYLE
    avant = pl.solde()
    r = pl.post("/map-objects", {"description": texte, "image_size": {"width": w, "height": h}, "view": "low top-down",
                                  "outline": "selective outline", "shading": "detailed shading", "detail": "high detail",
                                  "seed": 1000 + rng_variante})
    for _ in range(60):
        time.sleep(5)
        rep = pl.get(f"/map-objects/{r['object_id']}")
        if rep.get("status") == "completed":
            break
    dest = os.path.join(pl.ICI, "bruts", "arbres", oid + ".png")
    pl.telecharger(rep["download_url"], dest)
    json.dump({"demande": texte, "taille": [w, h], "reponse": rep}, open(dest[:-4] + ".json", "w"), indent=1, ensure_ascii=False)
    return avant


if __name__ == "__main__":
    ids = sys.argv[1:]
    if ids == ["tout"]:
        d = json.load(open(os.path.join(RACINE, "data", "objets", "bibliotheque.json")))
        ids = [x["id"] for x in d["objets"] if x.get("categorie") == "arbre" and x.get("espece") in ESPECES]
    a = pl.solde()
    for n, i in enumerate(ids):
        if not os.path.exists(os.path.join(pl.ICI, "bruts", "arbres", i + ".png")):
            demander(i, n)
            print(i, "ok", flush=True)
    pl.noter("arbres (map-objects) : " + ", ".join(ids), a, pl.solde())
