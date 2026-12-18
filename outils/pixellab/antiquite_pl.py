"""Âge du bronze et du fer dessinés par PixelLab (objets « pro », POST /v2/create-1-direction-object).

Un appel = une grille de candidats décrits un à un (« item_descriptions ») : taille ≤ 85 -> 16 objets,
≤ 170 -> 4 objets (doc PixelLab lue le 18/12). Trois lots :
- caravane : caravanes de marchands d'étain (3 variantes) et comptoir, 160 px ;
- batiments : charrettes, canal d'irrigation, bas fourneau, 128 px ;
- petits : objets posés sur la peau de l'atelier (roue, tablette, hématite, fer…), scories du fondeur,
  four de fondeur redessiné, 80 px.
Usage : python3 antiquite_pl.py demander [lot…] | recuperer
Bruts : bruts/antiquite/<lot>_<n>.png ; intégration : outils/assets_antiquite.py.
"""
import io, json, os, sys, time, zipfile
import pl

STYLE = ("bronze age, about 3000 BC, seen from a low 3/4 top-down angle like a top-down survival game, "
         "highly detailed pixel art, natural muted earthy colors, rich small details, "
         "no ground tile, no grass, no shadow, transparent background, no bright orange")
LOTS = {
    "caravane": (160, [
        "bronze age tin merchants' caravan resting: a grey donkey carrying two woven baskets of dark tin ore, "
        "a bearded trader in a blue wool cloak standing beside it, clay jars and bundles of hides on the ground",
        "bronze age travelling traders' camp: small linen awning on wooden poles, a donkey with saddle bags, "
        "copper ingots shaped like ox hides stacked on a reed mat, two sealed clay amphorae",
        "bronze age pedlar with a laden donkey: leather packs, coiled rope, a bronze balance scale, "
        "baskets of black tin pebbles, a walking staff stuck in the ground",
        "bronze age trading post: low counter of mud brick under a striped blue and undyed linen awning, "
        "bronze scales, stacked clay jars, folded hides, a row of small ingots"]),
    "batiments": (128, [
        "bronze age ox cart with two solid wooden disc wheels made of three planks, empty wooden box, long draw pole",
        "bronze age wooden cart with solid disc wheels loaded with split firewood logs, draw pole on the ground",
        "short straight irrigation ditch dug in dark earth, muddy water flowing, low earth banks, a few reeds, "
        "a small wooden sluice board at one end",
        "iron age clay bloomery furnace: a squat conical shaft of baked clay, a small arched opening at the base, "
        "leather bellows beside it, a heap of charcoal and reddish iron ore"]),
    "petits": (80, [
        "solid wooden wheel made of three planks joined by battens, round hole in the center",
        "solid wooden wheel, older, darker wood, cracked edge",
        "small clay tablet with cuneiform wedge marks, beige baked clay",
        "small rounded clay tablet with rows of wedge marks and a counting token",
        "lump of red hematite iron ore, dark metallic grey with reddish streaks",
        "two pieces of kidney shaped hematite iron ore, rusty red and steel grey",
        "rough iron bloom, spongy dark grey metal lump with bits of slag",
        "small bar of wrought iron, dark grey, hammered",
        "iron axe with a wooden handle, dark grey forged blade",
        "iron axe head with socket on a short wooden haft, dark metal",
        "iron pick, dark forged pointed head on a wooden handle",
        "iron mattock pick with a wooden handle, dark metal",
        "heap of black glassy slag and broken clay moulds from a bronze foundry",
        "small heap of dark slag lumps, broken crucible and charcoal",
        "bronze age copper smelting furnace: low round clay furnace with a chimney mouth, reed blowpipes, "
        "small stone base",
        "stack of three small bronze ingots, golden brown with green patina"]),
}
JOBS = os.path.join(pl.ICI, "bruts", "antiquite.json")
DOSSIER = os.path.join(pl.ICI, "bruts", "antiquite")


def demander(lots=None):
    jobs = json.load(open(JOBS)) if os.path.exists(JOBS) else {}
    for lot, (taille, items) in LOTS.items():
        if (lots and lot not in lots) or lot in jobs:
            continue
        avant = pl.solde()
        r = pl.post("/create-1-direction-object", {"description": items[0] + ", " + STYLE, "size": taille,
                                                    "view": "top-down",
                                                    "item_descriptions": [i + ", " + STYLE for i in items]})
        jobs[lot] = {"objet": r["object_id"], "taille": taille, "items": items}
        json.dump(jobs, open(JOBS, "w"), indent=1, ensure_ascii=False)
        time.sleep(3)
        pl.noter("antiquite " + lot, avant, pl.solde())
        print(lot, r.get("status"), flush=True)


def recuperer():
    jobs = json.load(open(JOBS))
    os.makedirs(DOSSIER, exist_ok=True)
    reste = [l for l in jobs if not os.path.exists(os.path.join(DOSSIER, l + "_0.png"))]
    while reste:
        for lot in list(reste):
            oid = jobs[lot]["objet"]
            o = pl.get(f"/objects/{oid}")
            if o["status"] == "review":
                n = len(o.get("frame_urls") or [0])
                r = pl.post(f"/objects/{oid}/select-frames", {"indices": list(range(n))})
                jobs[lot]["candidats"] = r["created_object_ids"]
                json.dump(jobs, open(JOBS, "w"), indent=1, ensure_ascii=False)
            elif o["status"] in ("failed", "error"):
                print(lot, "ÉCHEC", o, flush=True)
                reste.remove(lot)
                continue
            elif o["status"] != "completed" and "candidats" not in jobs[lot]:
                continue
            for n, c in enumerate(jobs[lot].get("candidats", [oid])):
                z = zipfile.ZipFile(io.BytesIO(pl.get(f"/objects/{c}/zip", brut=True)))
                png = [f for f in z.namelist() if f.endswith(".png")][0]
                open(os.path.join(DOSSIER, "%s_%d.png" % (lot, n)), "wb").write(z.read(png))
            reste.remove(lot)
            print(lot, "ok", len(jobs[lot].get("candidats", [oid])), flush=True)
        if reste:
            time.sleep(15)


if __name__ == "__main__":
    if sys.argv[1] == "demander":
        demander(sys.argv[2:] or None)
    else:
        recuperer()
