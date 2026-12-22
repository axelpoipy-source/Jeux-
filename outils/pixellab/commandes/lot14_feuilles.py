"""Lot 14 : d'autres tas de feuilles, dix formes par espèce (le lot 5 bis n'en laissait que quatre : ses tas
en triangle étaient écartés). Ajoutés aux dessins en place par apres(), sans en retirer."""
import glob, json, os
from PIL import Image
from lot5_feuilles import ESP, STYLE as S5

STYLE = S5 + ", irregular natural outline, never a geometric shape"
FORMES = ["wide low irregular mound of leaves, ragged edges, a few leaves slipped away from it",
          "crescent shaped drift of leaves curving to the left",
          "two small uneven heaps of leaves side by side, touching",
          "loose oval carpet of overlapping leaves, one layer thick, soil showing through",
          "small heap of leaves gathered around a short broken branch",
          "small heap of leaves gathered around a grey pebble",
          "wind swept streak of leaves, dense on the left and thinning to single leaves on the right",
          "low heap of leaves with a few thin green grass blades growing through it",
          "small tight cluster of seven or eight curled leaves",
          "low heap of leaves with two tiny pale brown mushrooms beside it"]
OBJETS = {"feuilles_" + e: {"taille": 40, "manuel": True, "textes": ["%s: %s" % (f, d) for f in FORMES]}
          for e, d in ESP.items()}
# regardées et refusées : croissant et rond trop géométriques, caillou et champignons pris pour des ressources
ECARTES = {2, 6, 9, 10}


def apres():
    import lots_pro
    import palette_pl as pp
    ici = os.path.dirname(os.path.abspath(__file__))
    bruts = os.path.join(ici, "..", "bruts", "lot14_feuilles")
    p = os.path.join(pp.RACINE, "data", "objets", "artisanat.json")
    d = json.load(open(p))
    tous = {o["id"]: o for o in d["objets"]}
    faits = []
    for oid in OBJETS:
        v = [c for c in tous[oid]["sprite"]["variantes"] if "_pl14_" not in c]
        for k in range(1, len(FORMES) + 1):
            f = os.path.join(bruts, "%s_%d.png" % (oid, k))
            if k in ECARTES or not os.path.exists(f):
                continue
            c = "sprites/feuilles/%s_pl14_%d.png" % (oid, k)
            lots_pro.recadrer(Image.open(f).convert("RGBA"), [36, 36]).save(os.path.join(pp.RACINE, "assets", c))
            v.append(c)
            faits.append(c)
        tous[oid]["sprite"]["variantes"] = v
        print(oid, len(v))
    tous["feuilles_mortes"]["sprite"]["variantes"] = [
        c for e in ["chene", "hetre", "bouleau", "saule", "merisier"] for c in tous["feuilles_" + e]["sprite"]["variantes"]]
    open(p, "w").write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    pp.declarer(faits)
