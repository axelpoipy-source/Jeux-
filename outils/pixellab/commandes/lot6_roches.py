"""Lot 6 : roches à miner de la carte (data/carte/generation.json « apparence_carte »). PixelLab dessine
la roche intacte ; roches_pl.py en tire la feuille complète (veines de minerai discrètes et étapes
d'épuisement : entaille de carrier qui se creuse, gravats au pied)."""
STYLE = ("natural rock seen from a low top-down 3/4 angle for a prehistoric survival game, the whole rock visible, "
         "highly detailed pixel art, realistic geology, natural muted colors, no shadow on the ground, "
         "transparent background, no text, no orange, no plants growing out of the top")
FORMES4 = ["", ", taller and narrower", ", wide and low with a deep crack", ", irregular with a fallen block beside it"]
FORMES3 = ["", ", taller and rounder", ", flatter and wider with a crack"]


def _v(base, formes):
    return [base + f for f in formes]


OBJETS = {
    "flanc_gris": {"taille": 128, "textes": _v("low granite escarpment rising from the ground: grey speckled granite split by rounded joints into big blocks, flat top with lichen patches, small scree at its foot", FORMES4)},
    "flanc_sombre": {"taille": 128, "textes": _v("low basalt escarpment rising from the ground: tight dark grey hexagonal basalt columns, flat column tops, lichen, small scree at its foot", FORMES4)},
    "flanc_gres": {"taille": 128, "textes": _v("low sandstone ledge rising from the ground: horizontal beige and tan sandstone strata, eroded rounded edges, small scree at its foot", FORMES4)},
    "flanc_granite": {"taille": 128, "textes": _v("low pale pinkish-grey granite outcrop with thin white quartz veins, rounded weathered blocks, small gravel at its foot", FORMES3)},
    "bloc_granite": {"taille": 64, "textes": _v("big grey speckled granite boulder, rounded weathered shape", FORMES3)},
    "bloc_gres": {"taille": 64, "textes": _v("flat beige sandstone slab boulder with visible horizontal layers", FORMES3)},
    "bloc_basalte": {"taille": 64, "textes": _v("standing block of dark grey basalt made of a few hexagonal columns", FORMES3)},
    "bloc_calcaire": {"taille": 64, "textes": _v("pale grey-white limestone boulder with a pitted, weathered surface", FORMES3)},
    "craie_ronde": {"taille": 64, "textes": _v("rounded block of soft white chalk with faint grey streaks", FORMES3)},
    "craie_petite": {"taille": 64, "textes": _v("small lump of soft white chalk", ["", ", split in two", ", flat"])},
    "craie_eboulee": {"taille": 64, "textes": _v("low pile of broken white chalk chunks and chalk dust", FORMES3)},
    "graviers_etain": {"taille": 64, "textes": _v("patch of wet river gravel and rounded pebbles, grey and brown, at the water's edge", FORMES3)},
}
