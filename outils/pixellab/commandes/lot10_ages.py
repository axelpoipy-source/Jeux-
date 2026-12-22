"""Lot 10 : bâtiments de l'Antiquité et du Moyen Âge restés à la main (cadran solaire, four à chaux, horloge,
haut fourneau, aqueduc, agora, thermes, voie pavée), radeau et pirogue, entrées de grotte sur la carte."""
import json, os, re
from PIL import Image

STYLE = ("historical survival game, seen from a low top-down 3/4 angle, highly detailed pixel art, natural muted "
         "earthy colors, realistic, no shadow, transparent background, no text, no orange, no fire")
A = "sprites/antiquite"
OBJETS = {
    "cadran_solaire": {"taille": 84, "dossier": A, "textes": [
        "ancient stone sundial on a carved pedestal, bronze gnomon, worn limestone",
        "ancient hemispherical stone sundial bowl on a square base, weathered"]},
    "four_a_chaux": {"taille": 84, "dossier": A, "textes": [
        "ancient lime kiln: squat round tower of rough stones with an arched stoking opening at the base, white lime dust",
        "ancient lime kiln built into a small earth bank, stone arch opening, heaps of white limestone"]},
    "horloge": {"taille": 84, "dossier": A, "textes": [
        "medieval stone clock tower, small square tower with a painted clock face and a little bell under a slate roof",
        "medieval timber clock tower on a stone base, round clock face, small bell turret"]},
    "haut_fourneau": {"taille": 84, "dossier": A, "textes": [
        "medieval blast furnace: tall square stone stack with a tapping arch at the base, a big leather bellows and a waterwheel trough",
        "medieval blast furnace tower of stone, charging ramp of planks, heaps of charcoal and iron ore"]},
    "radeau": {"taille": 84, "manuel": True, "textes": [
        "small raft of six straight logs lashed together with leather cords, floating, seen from the side and slightly above",
        "small raft of logs bound with rope, seen from the side and slightly above"]},
    "pirogue": {"taille": 84, "manuel": True, "textes": [
        "prehistoric dugout canoe carved from a single tree trunk, seen from the side and slightly above",
        "long dugout canoe hollowed from a log, charred inside, seen from the side and slightly above"]},
    "aqueduc": {"taille": 168, "dossier": A, "textes": [
        "section of a roman stone aqueduct: a row of tall arches carrying a water channel on top"]},
    "agora": {"taille": 168, "dossier": A, "textes": [
        "ancient greek agora: a paved square with a colonnaded stoa, a few stone benches and a small altar"]},
    "thermes": {"taille": 168, "dossier": A, "textes": [
        "small roman bath house: brick and stone building with a tiled roof, a domed hall and a courtyard pool"]},
    "voie_pavee": {"taille": 168, "dossier": A, "textes": [
        "short straight section of a roman paved road: large fitted grey paving stones with kerbs and a gravel edge"]},
    "grotte": {"taille": 168, "manuel": True, "textes": [
        "cave entrance in a rounded grey limestone rock outcrop: a dark low arched opening at the front, moss and fallen stones",
        "cave mouth in a mossy grey rock mound, dark opening, ferns and scree at its foot",
        "cave entrance in a craggy limestone boulder hill, wide dark opening, small bushes on top",
        "narrow dark cave opening in a pale rocky knoll with ivy and scattered rocks"]},
}


def apres():
    import palette_pl as pp
    R = pp.RACINE
    br = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bruts", "lot10_ages")
    faits = []

    def poser(fs, canevas=None):
        ims = [pp.quantifier(Image.open(f).convert("RGBA")) for f in fs]
        ims = [i.crop(i.getbbox()) for i in ims]
        if canevas:
            w, h = canevas
            ims = [i.resize((min(i.width, w), max(1, round(i.height * min(i.width, w) / i.width))), Image.NEAREST) if i.width > w else i for i in ims]
        else:
            w = -(-max(i.width for i in ims) // 4) * 4
            h = -(-(max(i.height for i in ims) + 2) // 4) * 4
        out = []
        for i in ims:
            c = Image.new("RGBA", (w, h))
            c.alpha_composite(i, ((w - i.width) // 2, max(0, h - 1 - i.height)))
            out.append(c)
        return out, w, h

    # radeau, pirogue : dessinés en biais par PixelLab, pas à plat sous le rameur ; on garde les anciens
    # entrées de grotte (generation.json « apparence_carte », remplacement ciblé)
    ims, w, h = poser(sorted(f for f in (os.path.join(br, "grotte_%d.png" % k) for k in range(1, 5)) if os.path.exists(f)))
    vs = []
    for k, i in enumerate(ims):
        nom = "sprites/carte/grotte_pl_%d.png" % (k + 1)
        i.save(os.path.join(R, "assets", nom))
        vs.append(nom)
    faits += vs
    g = os.path.join(R, "data/carte/generation.json")
    s = open(g).read()
    a = s.index('    "grotte": {\n      "feuille"')
    b = s.index('"animations"', a)
    s = s[:a] + '    "grotte": {\n      "feuille": "%s",\n      "variantes": %s,\n      "cadre": [%d, %d],\n      ' % (
        vs[0], json.dumps(vs), w // 2, h // 2) + s[b:]
    open(g, "w").write(s)
    json.loads(s)
    pp.declarer(faits)
