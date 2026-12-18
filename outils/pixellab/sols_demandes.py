"""Demande à PixelLab un jeu de 16 tuiles de Wang (standard, 1 génération) par terrain de la carte :
deux variantes d'un même sol qui se raccordent toujours, mêlées au hasard de la graine en jeu
(GenerateurCarte.variante_sol) pour qu'aucune tuile ne se répète en motif.
Les tuiles brutes vont dans outils/pixellab/sols/<terrain>.png (16 tuiles dans l'ordre du code de
Wang) + .json (prompts, identifiant). Usage : python3 sols_demandes.py [terrain...]"""
import base64, io, json, os, sys, time
from PIL import Image
import pl

ICI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sols")
SOLS = {
    "herbe": ("lush short green meadow grass, natural muted earthy greens",
              "meadow grass mixed with clover, tiny pale wildflowers and a few dry yellow blades"),
    "foret": ("dark forest floor with moss, fallen dead leaves and small twigs, deep shade greens and browns",
              "dark forest floor with ferns, pine needles and a few small mushrooms"),
    "steppe": ("dry yellow-green steppe grass, sparse short tufts on pale dusty soil",
               "dry steppe with bare sandy soil patches, small pebbles and straw-colored grass"),
    "sable": ("fine pale golden sand with soft ripples", "pale golden sand with a few small grey pebbles and slightly darker grains"),
    "rive": ("wet brown riverbank mud with small puddles", "riverbank mud with pebbles and short reeds"),
    "marais": ("marshy wet ground, dark green rushes and muddy patches", "boggy marsh with small dark water pools and moss"),
    "toundra": ("cold tundra ground, grey-green lichen and low moss over pale stony soil", "the same cold tundra ground with a few more small grey stones and sparse dwarf shrubs, same colors"),
    "roche": ("bare grey rocky ground, cracked stone slabs", "grey rocky ground with gravel, scree and small pebbles"),
    "neige": ("fresh white snow with soft blue-grey shadows", "snow with small wind ripples and a few icy crystals"),
    "eau": ("calm shallow fresh water, blue-green with soft light ripples", "shallow water with gentle wave ripples and a few light reflections"),
    "eau_profonde": ("deep dark blue-green water", "deep water with slow darker swirls and small wave highlights"),
}


def demander(terrain):
    bas, haut = SOLS[terrain]
    av = pl.solde()
    r = pl.post("/create-tileset", {"lower_description": bas, "upper_description": haut, "tile_size": {"width": 32, "height": 32},
                                   "transition_size": 0.0, "mode": "standard", "shape_style": "round", "raggedness": 0.6,
                                   "detail": "highly detailed"})
    return terrain, r["tileset_id"], av


def recuperer(terrain, tid):
    while True:
        try:
            r = pl.get("/tilesets/" + tid)
            if r.get("tileset", {}).get("tiles"):
                break
        except RuntimeError as e:
            if "423" not in str(e):
                raise
        time.sleep(8)
    planche = Image.new("RGBA", (32 * 16, 32))
    for t in r["tileset"]["tiles"]:
        c = t["corners"]
        code = sum(b for k, b in (("NW", 1), ("NE", 2), ("SW", 4), ("SE", 8)) if c[k] == "upper")
        planche.paste(Image.open(io.BytesIO(base64.b64decode(t["image"]["base64"]))).convert("RGBA"), (code * 32, 0))
    os.makedirs(ICI, exist_ok=True)
    planche.save(os.path.join(ICI, terrain + ".png"))
    json.dump({"tileset_id": tid, "mode": "standard", "prompts": SOLS[terrain], "metadata": r.get("metadata")},
              open(os.path.join(ICI, terrain + ".json"), "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    voulus = sys.argv[1:] or list(SOLS)
    av = pl.solde()
    jobs = [demander(t) for t in voulus]
    for terrain, tid, _ in jobs:
        recuperer(terrain, tid)
        print("ok", terrain)
    pl.noter("sols " + ",".join(voulus), av, pl.solde())
