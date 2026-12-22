"""Lot 5 : foyers, ressources au sol, tas de feuilles, carcasses, ajouts du camp (liste « Visuels à
refaire avec PixelLab », rangs 1, 3 et 4). Flammes : effets PixelLab à part (vfx_feu.py)."""
import os
from PIL import Image

STYLE = ("prehistoric stone age survival game, object lying on the ground seen from a low top-down 3/4 angle, "
         "highly detailed pixel art, natural muted earthy colors, realistic, no shadow, transparent background, "
         "no text, no orange, no fire")

S = "sprites/pl"
OBJETS = {
    # rang 1 : foyers sans flammes (les flammes sont posées par le jeu), même canevas que l'ancien dessin
    "feu_camp": {"taille": 40, "n": 1, "dossier": "sprites/feu", "canevas": [64, 64],
                 "texte": "small travel campfire: ring of small grey stones around a few crossed charred branches and grey ashes, unlit, no flames"},
    "foyer_hutte": {"taille": 32, "n": 1, "dossier": "sprites/feu", "canevas": [32, 32],
                    "texte": "tiny indoor hearth: small circle of flat stones with grey ashes and two charred sticks, unlit, no flames"},
    "feu_tribu": {"taille": 84, "n": 1, "dossier": "sprites/feu", "canevas": [96, 64],
                  "texte": "large tribal hearth: wide ring of big rounded stones around a pile of crossed charred logs and ashes, unlit, no flames"},
    # rang 3 : ressources au sol
    "silex_sol": {"taille": 32, "n": 4, "dossier": S, "texte": "two or three grey-brown flint nodules with white chalky cortex lying on the ground"},
    "branches_sol": {"taille": 32, "n": 4, "dossier": S, "texte": "a few dry fallen branches and twigs lying on the ground"},
    "sable_sol": {"taille": 32, "n": 3, "dossier": S, "texte": "small low mound of pale yellow sand"},
    "argile_sol": {"taille": 32, "n": 3, "dossier": S, "texte": "small patch of wet grey-brown clay mud"},
    "ocre_sol": {"taille": 32, "n": 3, "dossier": S, "texte": "a few lumps of dull red ochre earth on the ground"},
    "andouiller_sol": {"taille": 32, "n": 3, "dossier": S, "texte": "a shed deer antler lying on the ground"},
    "os_blanchi": {"taille": 32, "n": 3, "dossier": S, "texte": "a few old bleached animal bones lying on the ground"},
    "moules": {"taille": 32, "n": 3, "dossier": S, "texte": "cluster of dark blue-black mussels on a wet rock"},
    "souche_amadouvier": {"taille": 32, "n": 3, "dossier": S, "texte": "old rotten tree stump with grey hoof-shaped tinder fungus brackets"},
    "litiere_herbes": {"taille": 32, "n": 3, "dossier": S, "texte": "thin flat bed of dry grass spread on the ground"},
    "ballot": {"taille": 32, "n": 3, "dossier": S, "texte": "bundle of belongings wrapped and tied in an animal hide"},
    "lit_feuilles": {"taille": 40, "n": 2, "dossier": S, "texte": "flat sleeping bed made of piled dry leaves and ferns"},
    # tas de feuilles : une espèce par objet, 5 dessins chacun
    "feuilles_chene": {"taille": 40, "n": 5, "dossier": "sprites/feuilles", "texte": "small flat pile of fallen brown and ochre oak leaves on the ground"},
    "feuilles_hetre": {"taille": 40, "n": 5, "dossier": "sprites/feuilles", "texte": "small flat pile of fallen copper-brown beech leaves on the ground"},
    "feuilles_bouleau": {"taille": 40, "n": 5, "dossier": "sprites/feuilles", "texte": "small flat pile of fallen small yellow birch leaves on the ground"},
    "feuilles_saule": {"taille": 40, "n": 5, "dossier": "sprites/feuilles", "texte": "small flat pile of fallen long narrow yellow-green willow leaves on the ground"},
    "feuilles_merisier": {"taille": 40, "n": 5, "dossier": "sprites/feuilles", "texte": "small flat pile of fallen dull red and brown wild cherry leaves on the ground"},
    "feuilles_savane": {"taille": 40, "n": 5, "dossier": "sprites/feuilles", "texte": "small flat pile of dry pale acacia leaves and seed pods on dusty ground"},
    # carcasses
    "carcasse_aurochs": {"taille": 84, "n": 2, "dossier": S, "texte": "old aurochs carcass: skeleton with large horned skull and ribs, scraps of dried hide"},
    "carcasse_cerf": {"taille": 84, "n": 2, "dossier": S, "texte": "old red deer carcass: skeleton with antlered skull and ribs, scraps of hide"},
    "carcasse_cheval": {"taille": 84, "n": 2, "dossier": S, "texte": "old wild horse carcass: long skull, ribs and leg bones, scraps of hide"},
    # ajouts du camp
    "champ_legumes": {"taille": 128, "n": 2, "dossier": "sprites/camp", "texte": "small vegetable garden plot: rows of young leafy plants, peas on sticks, bordered by stones"},
}


def apres():
    """Pierres de devant des foyers (posées sur les flammes) : bas du foyer ; tas de feuilles mêlés."""
    import json
    import palette_pl as pp
    for oid, nom in [("feu_camp", "feu_camp"), ("feu_tribu", "feu_tribu"), ("foyer_hutte", "foyer_hutte")]:
        f = os.path.join(pp.RACINE, "assets", "sprites/feu/%s_pl_1.png" % nom)
        if not os.path.exists(f):
            continue
        im = Image.open(f).convert("RGBA")
        x0, y0, x1, y1 = im.getbbox()
        coupe = y0 + int((y1 - y0) * 0.55)
        dv = im.copy()
        dv.paste((0, 0, 0, 0), (0, 0, im.width, coupe))
        dv.save(f.replace("_pl_1.png", "_pl_devant.png"))
        pp.declarer(["sprites/feu/%s_pl_devant.png" % nom])
    for fj in ["prehistoire.json", "batiments.json", "artisanat.json"]:
        p = os.path.join(pp.RACINE, "data", "objets", fj)
        d = json.load(open(p))
        ch = False
        for o in d["objets"]:
            if o["id"] in ("feu_camp", "feu_tribu", "foyer_hutte") and os.path.exists(
                    os.path.join(pp.RACINE, "assets", "sprites/feu/%s_pl_devant.png" % o["id"])):
                o["sprite_devant"] = "sprites/feu/%s_pl_devant.png" % o["id"]
                ch = True
            if o["id"] == "feuilles_mortes":
                tous = {x["id"]: x for x in d["objets"]}
                v = []
                for e in ["chene", "hetre", "bouleau", "saule", "merisier"]:
                    v += tous.get("feuilles_" + e, {}).get("sprite", {}).get("variantes", [])
                if v:
                    o["sprite"]["variantes"], o["sprite"]["feuille"] = v, v[0]
                    o["sprite"]["cadre"] = tous["feuilles_chene"]["sprite"]["cadre"]
                    ch = True
        if ch:
            open(p, "w").write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
