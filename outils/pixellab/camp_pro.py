"""Camp de la tribu redessiné par PixelLab (objets « pro » de même style, vue 3/4) :
sprites/camp/<id>_pl.png, déclarés dans data/objets/camp.json (feuille, cadre).
Usage : python3 camp_pro.py demander | recuperer | integrer
"""
import io, json, os, sys, time, zipfile
from PIL import Image
import pl
import palette_pl as pp

SUIVI = os.path.join(pl.ICI, "bruts", "camp_pro.json")
DOSSIER = os.path.join(pl.ICI, "bruts", "camp_pro")
STYLE = ("prehistoric stone age camp structure for a top-down 3/4 view survival game, seen from a low 3/4 angle, "
         "built only from wood, hides, bones, stones, clay and plant fibers, highly detailed pixel art, natural muted colors, "
         "no ground, no shadow, transparent background, no fire, no orange")
MOYENS = {   # lot de 84 px (16 éléments)
    "tas_bois": "neat stack of split firewood logs",
    "foyer_pierres": "ring of hearth stones with ashes and charred wood, no flames",
    "cadre_tanner": "wooden frame with an animal hide stretched by cords for tanning",
    "aire_taille": "flint knapping area: flat anvil stone, hammerstones and flint flakes",
    "sechoir": "wooden drying rack with strips of meat and fish hanging",
    "fosse_reserve": "storage pit dug in the ground, lined with stones, covered with a hide",
    "paroi_peinte": "rock slab with prehistoric ochre and charcoal paintings of animals",
    "tumulus": "small burial mound of earth and stones",
    "nasse": "woven wicker fish trap basket",
    "fumoir": "small smokehouse of branches and hides with fish hanging inside, no fire",
    "four_potier": "small domed clay pottery kiln, no fire",
    "puits": "simple well with a ring of stones and a wooden frame",
    "metier_tisser": "upright warp-weighted loom of wood with clay weights and unfinished cloth",
    "four_fondeur": "small clay furnace for smelting copper with a clay nozzle, no fire",
    "chantier": "construction site: piles of poles, bundles of reeds and stacked stones",
    "grenier": "small raised granary on wooden stilts with a thatched roof",
}
GRANDS = {   # lot de 168 px (4 éléments)
    "hutte_herbes": "round hut covered with bundles of dry grass, low entrance",
    "hutte_mammouth": "dome hut made of mammoth bones and tusks covered with hides",
    "champ": "small field of young wheat in rows, bordered by stones",
    "enclos": "round livestock enclosure fence of woven branches and wooden stakes",
    "palissade": "straight section of wooden palisade wall of sharpened logs",
    "menhir": "tall standing stone menhir",
}


def _lots():
    m, g = list(MOYENS.items()), list(GRANDS.items())
    return [(84, m[:16])] + [(168, g[i:i + 4]) for i in range(0, len(g), 4)]


def demander():
    s = json.load(open(SUIVI)) if os.path.exists(SUIVI) else {"lots": []}
    a = pl.solde()
    for n, (t, items) in enumerate(_lots()):
        if n < len(s["lots"]):
            continue
        r = pl.post("/create-1-direction-object", {"description": STYLE, "size": t, "view": "top-down",
                                                    "item_descriptions": [d for _, d in items]})
        s["lots"].append({"taille": t, "cles": [c for c, _ in items], "objet": r["object_id"]})
        json.dump(s, open(SUIVI, "w"), indent=1)
        print(n, r.get("status"), flush=True)
    print(a, pl.solde())


def recuperer():
    s = json.load(open(SUIVI))
    os.makedirs(DOSSIER, exist_ok=True)
    while any(not l.get("fini") for l in s["lots"]):
        for l in s["lots"]:
            if l.get("fini"):
                continue
            o = pl.get(f"/objects/{l['objet']}")
            if o["status"] == "review":
                l["crees"] = pl.post(f"/objects/{l['objet']}/select-frames",
                                     {"indices": list(range(len(o.get("frame_urls") or [])))})["created_object_ids"]
            elif o["status"] == "completed":
                l["crees"] = [l["objet"]]
            else:
                continue
            for c, oid in zip(l["cles"], l["crees"]):
                z = zipfile.ZipFile(io.BytesIO(pl.get(f"/objects/{oid}/zip", brut=True)))
                open(os.path.join(DOSSIER, c + ".png"), "wb").write(z.read([f for f in z.namelist() if f.endswith(".png")][0]))
            l["fini"] = True
            json.dump(s, open(SUIVI, "w"), indent=1)
            print("lot ok", l["cles"][0], flush=True)
        time.sleep(15)


def integrer():
    f = os.path.join(pp.RACINE, "data", "objets", "camp.json")
    d = json.load(open(f))
    faits = []
    for o in d["objets"]:
        brut = os.path.join(DOSSIER, o["id"] + ".png")
        if not os.path.exists(brut):
            continue
        im = pp.quantifier(Image.open(brut))
        im = im.crop(im.getbbox())
        w, h = -(-im.width // 4) * 4, -(-im.height // 4) * 4
        c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        c.alpha_composite(im, ((w - im.width) // 2, h - im.height))
        chemin = "sprites/camp/%s_pl.png" % o["id"]
        c.save(os.path.join(pp.RACINE, "assets", chemin))
        faits.append(chemin)
        o["sprite"]["feuille"], o["sprite"]["cadre"] = chemin, [w // 2, h // 2]
        o["sprite"]["animations"] = {"statique": {"ligne": 0, "frames": 1, "fps": 1}}  # image fixe
    pp.declarer(faits)
    with open(f, "w") as h:
        h.write(json.dumps(d, indent=2, ensure_ascii=False) + "\n")
    print(len(faits), "éléments du camp")


if __name__ == "__main__":
    {"demander": demander, "recuperer": recuperer, "integrer": integrer}[sys.argv[1]]()
