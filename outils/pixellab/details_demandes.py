"""Petits détails du sol dessinés par PixelLab (demande d'Axel : « ce sont les petits détails qui
immergent le joueur ») : 3 lots de 64 objets de 24 px vus de dessus, un lot par groupe de terrains.
Chaque lot coûte ~10 générations (create-1-direction-object, 64 candidats), on garde tout.
Usage : python3 details_demandes.py demander | recuperer
Bruts : bruts/details/<lot>/<n>.png ; intégration : details_pixellab.py.
"""
import json, os, sys, time
import pl

TAILLE = 24
STYLE = ("tiny ground detail for a top-down 3/4 view prehistoric survival game, seen from above, "
         "natural muted earthy colors, detailed pixel art, soft shading, dark outline, transparent background, "
         "no orange, no fire, no man-made metal")

# lot -> {terrain: [descriptions]} ; 64 au plus par lot
LOTS = {
    "tempere": {
        "herbe": ["small clump of white daisies", "tuft of tall grass with seed heads", "three small grey pebbles",
                  "patch of clover with tiny white flowers", "small blue wildflowers cluster", "dandelion with yellow flower",
                  "fallen twig with two leaves", "small mossy stone", "purple thistle flower", "molehill of brown earth",
                  "yellow buttercups cluster", "small fern sprout", "snail with striped shell", "white feather on grass",
                  "tiny red poppy flowers", "old animal bone half in grass", "grass tuft with ladybug", "small anthill",
                  "plantain leaves rosette", "small round flat stone", "violet flowers cluster", "dry grass tuft"],
        "foret": ["red mushroom with white spots", "cluster of small brown mushrooms", "mossy fallen branch",
                  "pile of fallen oak leaves", "pine cone", "small fern", "rotten stump covered in moss",
                  "acorns on the ground", "ivy patch on the ground", "beetle on a leaf", "bracket fungus on bark piece",
                  "green moss patch with small stones", "tiny white mushrooms cluster", "broken dry branch",
                  "wild strawberry plant", "bluebell flowers", "dead leaves and twigs", "lichen covered rock",
                  "deer antler shed on the ground", "small toadstool pair", "spider web between twigs"],
        "steppe": ["dry yellow grass tuft", "small grey rock with lichen", "thorny dry shrub sprig", "sun-bleached bone",
                   "cracked dry earth patch", "wild sage tuft", "small burrow hole", "feather grass tuft",
                   "dry seed pods", "small cairn of three stones", "tumbleweed fragment"],
    },
    "chaud_humide": {
        "sable": ["seashell spiral", "small cockle shell", "dry driftwood twig", "small desert succulent",
                  "pebbles on sand", "sand dune ripple patch", "dried seaweed strand", "crab shell", "small cactus-like plant",
                  "bleached animal skull small", "tiny lizard", "scarab beetle", "smooth white stone", "starfish dried",
                  "sparse dry grass on sand", "dry thorny twig", "feather on sand", "cluster of tiny shells",
                  "half buried flat stone", "snake skin shed", "small dry bush"],
        "rive": ["reeds tuft", "wet rounded pebbles", "river mussel shell", "small frog", "cattail stalks",
                 "wet driftwood branch", "water mint plant", "muddy footprint of a bird", "small water snail",
                 "yellow iris flower", "wet moss on stone", "horsetail plant", "flat river stones stack",
                 "dragonfly resting on reed", "fish bone", "wet clay lump", "forget-me-not flowers", "sedge tuft",
                 "heron feather", "small mud puddle", "tadpoles cluster"],
        "marais": ["small marsh puddle with algae", "cattail reeds", "rotten log in mud", "marsh marigold flowers",
                   "duckweed patch", "sphagnum moss clump", "bog cotton tufts", "dead twisted root",
                   "frog on mud", "mud bubbles", "brown mushrooms on wet wood", "horsetail cluster", "sundew plant",
                   "water lily leaf on puddle", "swamp grass tuft", "rusty brown iron mud patch", "tangled roots",
                   "snail on reed", "dark wet stone", "wet black leaves", "dragonfly"],
    },
    "froid": {
        "toundra": ["arctic cotton grass tuft", "reindeer lichen clump", "small frosted rock", "dwarf willow sprig",
                    "purple saxifrage flowers", "crowberry plant", "frost-covered moss", "caribou antler",
                    "tiny white arctic flowers", "lichen on flat stone", "cranberry sprig", "dry sedge tuft",
                    "small stone ring", "bleached bone", "frozen puddle", "patch of snow with grass", "small mushroom",
                    "feather of a ptarmigan", "rock with orange-free yellow lichen", "pebbles with frost", "bilberry sprig"],
        "roche": ["cracked grey rocks", "small scree pebbles", "rock with green lichen", "flint nodule", "crack in stone with grass",
                  "small boulder", "mossy stone pair", "sharp broken stone shards", "edelweiss flower in rock crack",
                  "rock with quartz vein", "small fern in crack", "gravel patch", "eagle feather", "old bone between rocks",
                  "flat slate stone", "fossil shell imprint stone", "cushion of alpine moss", "tiny alpine flowers",
                  "dark basalt pebble", "loose rubble", "mountain thistle"],
        "neige": ["animal tracks in snow", "small snowdrift", "rock poking out of snow", "dead twig in snow",
                  "pine cone on snow", "frozen grass tips in snow", "ice crystal patch", "snow-covered stone",
                  "bird tracks in snow", "frozen berry sprig", "hare tracks in snow", "small ice chunk",
                  "frozen bone", "snow mound", "fallen pine needles on snow", "wolf paw prints", "icicle shard",
                  "branch tip in snow", "frosted moss", "snowy small shrub", "white feather on snow", "cracked ice"],
    },
}


def demander():
    jobs = {}
    for lot, terr in LOTS.items():
        items = [d for l in terr.values() for d in l]
        assert len(items) <= 64, (lot, len(items))
        avant = pl.solde()
        r = pl.post("/create-1-direction-object", {"description": STYLE, "size": TAILLE, "view": "top-down",
                                                    "item_descriptions": items})
        jobs[lot] = {"objet": r.get("object_id"), "job": r.get("background_job_id"), "items": items, "avant": avant}
        print(lot, r)
    json.dump(jobs, open(os.path.join(pl.ICI, "bruts", "details_jobs.json"), "w"), indent=1, ensure_ascii=False)


def recuperer():
    """Chaque candidat gardé (select-frames) est un objet à part : son image vient de son export ZIP
    (les fichiers backblaze sont bloqués par le proxy)."""
    import io, zipfile
    jobs = json.load(open(os.path.join(pl.ICI, "bruts", "details_jobs.json")))
    for lot, v in jobs.items():
        dossier = os.path.join(pl.ICI, "bruts", "details", lot)
        os.makedirs(dossier, exist_ok=True)
        for n, oid in enumerate(v["selection"]["created_object_ids"]):
            dest = os.path.join(dossier, "%02d.png" % n)
            if os.path.exists(dest):
                continue
            z = zipfile.ZipFile(io.BytesIO(pl.get(f"/objects/{oid}/zip", brut=True)))
            pngs = [f for f in z.namelist() if f.endswith(".png")]
            open(dest, "wb").write(z.read(pngs[0]))
        print(lot, "ok")


if __name__ == "__main__":
    {"demander": demander, "recuperer": recuperer}[sys.argv[1]]()
