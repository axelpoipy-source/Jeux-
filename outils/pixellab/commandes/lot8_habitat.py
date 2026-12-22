"""Lot 8 : habitat (abri de branches, tente de peaux, maison de torchis) vu de dessus en 3/4, avec son
intérieur (le même, toit ôté, par edit-image-pixen) ; campements abandonnés (intacts puis fouillés)."""
import json, os
from PIL import Image

STYLE = ("prehistoric stone age survival game, seen from a low top-down 3/4 angle, highly detailed pixel art, "
         "natural muted earthy colors, realistic, no shadow, transparent background, no text, no orange, no fire")

OBJETS = {
    "abri_branches": {"taille": 128, "manuel": True, "textes": [
        "small lean-to shelter of leaning branches and leafy boughs over a pole frame, dark low entrance at the front"]},
    "tente_peaux": {"taille": 128, "manuel": True, "textes": [
        "conical tent of sewn brown animal hides on long wooden poles tied at the top, open entrance flap at the front"]},
    "campement_abandonne_1": {"taille": 128, "manuel": True, "textes": [
        "abandoned nomad camp: cold ring of hearth stones with old ashes, a collapsed hide windbreak on poles, scattered bones and flint flakes"]},
    "campement_abandonne_2": {"taille": 128, "manuel": True, "textes": [
        "abandoned nomad camp: fallen frame of a branch hut, old cold hearth, a torn hide, a pile of firewood and animal bones"]},
    "campement_abandonne_3": {"taille": 128, "manuel": True, "textes": [
        "abandoned nomad camp: three leaning poles with a rotten hide, small stone hearth with ashes, broken tools and a rolled cord on the ground"]},
    "maison_torchis": {"taille": 168, "manuel": True, "textes": [
        "neolithic round house: wattle and daub clay walls, thick conical thatched roof, low wooden doorway at the front"]},
}
B = "bruts/lot8_habitat/"
INT = ("cutaway view: remove the roof and the upper part of the walls so we see inside from above: beaten earth floor, "
       "a small stone hearth with ashes in the middle, bedding of furs, a few baskets; keep the same footprint and the base of the walls")
ETATS = [
    (B + "abri_branches_1.png", "cutaway view: remove the leafy roof so we see inside from above: a bed of dry leaves and a fur on the earth floor, the pole frame stays", B + "etats/abri_branches_interieur.png"),
    (B + "tente_peaux_1.png", INT, B + "etats/tente_peaux_interieur.png"),
    (B + "maison_torchis_1.png", INT, B + "etats/maison_torchis_interieur.png"),
] + [(B + "campement_abandonne_%d_1.png" % k, "remove all the loose objects lying on the ground (hides, bones, tools, firewood, cord): they have been taken; keep only the hearth stones, the poles and the frame, with ashes scattered around", B + "etats/campement_abandonne_%d_fouille.png" % k) for k in (1, 2, 3)]


def apres():
    import palette_pl as pp
    R = pp.RACINE
    br = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bruts", "lot8_habitat")
    E = os.path.join(br, "etats")
    faits = []

    def deux(a, b):
        ims = [pp.quantifier(Image.open(x).convert("RGBA")) for x in (a, b)]
        ims = [i.crop(i.getbbox()) for i in ims]
        w = -(-max(i.width for i in ims) // 4) * 4
        h = -(-(max(i.height for i in ims) + 2) // 4) * 4
        return ims, w, h

    for fj in ("batiments.json", "prehistoire.json"):
        p = os.path.join(R, "data/objets", fj)
        d = json.load(open(p))
        for o in d["objets"]:
            oid = o["id"]
            if oid in ("abri_branches", "tente_peaux", "maison_torchis"):
                ims, w, h = deux(os.path.join(br, oid + "_1.png"), os.path.join(E, oid + "_interieur.png"))
                for i, nom in zip(ims, ("sprites/%s_pl.png" % oid, "sprites/%s_interieur_pl.png" % oid)):
                    c = Image.new("RGBA", (w, h))
                    c.alpha_composite(i, ((w - i.width) // 2, h - 2 - i.height))
                    c.save(os.path.join(R, "assets", nom))
                    faits.append(nom)
                o["sprite"]["feuille"] = "sprites/%s_pl.png" % oid
                o["sprite"]["cadre"] = [w // 2, h // 2]
                o["batiment"]["interieur"]["feuille"] = "sprites/%s_interieur_pl.png" % oid
                o["batiment"]["interieur"]["cadre"] = [w // 2, h // 2]
            elif oid.startswith("campement_abandonne_"):
                ims, w, h = deux(os.path.join(br, oid + "_1.png"), os.path.join(E, oid + "_fouille.png"))
                f = Image.new("RGBA", (w, 2 * h))
                for r, i in enumerate(ims):
                    f.alpha_composite(i, ((w - i.width) // 2, r * h + h - 2 - i.height))
                nom = "sprites/%s_pl.png" % oid
                f.save(os.path.join(R, "assets", nom))
                faits.append(nom)
                o["sprite"]["feuille"] = nom
                o["sprite"]["cadre"] = [w // 2, h // 2]
        open(p, "w").write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    pp.declarer(faits)
