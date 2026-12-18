"""Bibliothèque de nature redessinée par PixelLab (rochers, buissons, herbes, fleurs, baies, fruitiers,
champignons, céréales, légumes, plantes du désert et de l'eau, bois mort, coquillages, termitières).

Demande d'Axel (18/12 soir) : tout redessiner, beaucoup de détail, beaucoup de variantes : l'œil ne doit
jamais voir deux fois le même élément. Lots « pro » de même style (POST /v2/create-1-direction-object) :
la taille du lot fixe le nombre d'éléments (≤42 px : 64, ≤85 px : 16, ≤170 px : 4) pour ~10 générations.
Chaque espèce reçoit VARIANTES[cat] variantes (ou plus si elle en avait déjà plus) : les variantes en plus
deviennent de nouveaux éléments de la bibliothèque (outils/bibliotheque.py les ajoute).
Les cueillettes ont aussi un aspect « cueilli » : restes génériques par famille (même lot), ou fruits
effacés par couleur (baies, fruitiers) dans biblio_pixellab.py.
Usage : python3 biblio_pro.py plan | demander | recuperer
"""
import io, json, math, os, sys, time, zipfile
import pl

RACINE = os.path.normpath(os.path.join(pl.ICI, "..", ".."))
SUIVI = os.path.join(pl.ICI, "bruts", "biblio_pro.json")
DOSSIER = os.path.join(pl.ICI, "bruts", "biblio_pro")
STYLE = ("natural element for a top-down 3/4 view prehistoric survival game, seen from a low 3/4 angle, "
         "highly detailed pixel art, natural muted colors, soft shading, no ground, no shadow, "
         "transparent background, no orange")

EN = {
    # rochers
    "granit": "grey speckled granite boulder", "calcaire": "pale cream limestone rock with cracks",
    "rocher_moussu": "rounded rock covered in green moss", "roche_plate": "low flat stone slab",
    "gres": "reddish-brown sandstone block with layers", "basalte": "dark basalt rock with angular columns",
    "aiguille": "tall narrow rock spire", "bloc_erratique": "large rounded glacial boulder",
    "dalle_givree": "flat frosty stone slab with ice", "kopje": "pile of rounded granite boulders",
    "galets": "cluster of smooth river pebbles", "lierre_rocher": "rock overgrown with ivy",
    "lichen_rocher": "rock spotted with grey and yellow lichen",
    # herbes
    "graminees": "clump of wild grasses", "herbe_haute": "tall meadow grass tuft",
    "ble_sauvage": "tuft of wild cereal grass with ears", "herbe_seche": "dry yellowed grass tuft",
    "fougere": "lush green fern", "joncs": "clump of rushes and cattails", "herbe_alpine": "short alpine grass cushion",
    "herbe_savane": "golden savanna grass tuft", "herbe_elephant": "very tall elephant grass clump",
    "carex": "sedge clump with arching blades", "mousse_toundra": "patch of tundra moss and lichen",
    "oyat": "dune marram grass tuft",
    # buissons
    "buisson_vert": "dense green leafy shrub", "genet": "broom shrub with thin green stems and yellow flowers",
    "bruyere": "low heather bush with tiny purple flowers", "epineux_sec": "dry thorny shrub",
    "saule_arctique": "creeping arctic willow, low mat of small leaves", "epineux_savane": "thorny savanna bush",
    "houx": "holly bush with glossy spiky dark leaves",
    # fleurs
    "fleurs_blanches": "small clump of white wildflowers", "fleurs_roses": "small clump of pink wildflowers",
    "fleurs_bleues": "small clump of blue wildflowers", "fleurs_melees": "patch of mixed meadow flowers",
    "linaigrette": "cotton grass tufts with white fluffy heads", "pavot_arctique": "yellow arctic poppy",
    "saxifrage": "purple saxifrage cushion", "panicaut": "blue-grey sea holly",
    "coquelicots": "red poppies", "pissenlits": "dandelions with yellow flowers", "edelweiss": "white edelweiss flowers",
    "lavande": "wild lavender clump", "orchidee": "small purple wild orchid",
    # plantes du désert, de l'eau
    "cactus_colonne": "tall columnar cactus", "figuier_barbarie": "prickly pear cactus with flat pads",
    "aloes": "aloe plant with thick spiky leaves", "agave": "agave rosette", "euphorbe": "candelabra euphorbia, tall branching succulent",
    "palmier_nain": "dwarf fan palm", "iris": "yellow marsh iris clump", "papyrus": "papyrus stalks with umbrella heads",
    "prele": "horsetail plants", "roseau_plumet": "tall reeds with feathery plumes",
    # bois mort, rivage, termitières
    "bois_flotte": "bleached driftwood branch", "tronc_couche": "fallen tree trunk lying on its side",
    "souche": "mossy old tree stump", "branches_tombees": "fallen dry branches",
    "coquillages": "small cluster of seashells", "etoile_de_mer": "dried starfish", "algues": "strand of washed-up seaweed",
    "termitiere": "tall clay termite mound", "fourmiliere": "ant hill of pine needles",
    # cueillettes
    "ronce": "bramble bush with ripe blackberries", "framboisier": "raspberry bush with red raspberries",
    "myrtillier": "low blueberry shrub with blue berries", "sureau": "elder bush with clusters of black berries",
    "groseillier": "redcurrant bush with red berry strings", "eglantier": "dog rose bush with red rose hips",
    "genevrier": "juniper bush with blue-black berries", "arbousier": "strawberry tree bush with red round fruits",
    "cassissier": "blackcurrant bush with black berries", "airelle": "low lingonberry shrub with red berries",
    "camarine": "crowberry mat with black berries", "canneberge": "cranberry mat with red berries",
    "plaquebiere": "cloudberry plant with amber berries", "argousier": "sea buckthorn bush with yellow berries",
    "fraisier": "wild strawberry plant with small red strawberries", "prunellier": "blackthorn bush with dark blue sloes",
    "aubepine": "hawthorn bush with red haws", "cornouiller": "cornelian cherry bush with red berries",
    "vigne_sauvage": "wild grapevine with dark grapes", "grewia": "grewia bush with small brown berries",
    "salvadora": "toothbrush tree bush with small red berries",
    "cepe": "brown cep mushrooms", "girolle": "golden chanterelle mushrooms", "coulemelle": "parasol mushroom",
    "pleurote": "oyster mushrooms on a small log", "morille": "morel mushrooms", "amanite": "fly agaric red mushroom",
    "vesse_loup": "puffball mushrooms",
    "engrain_sauvage": "wild einkorn wheat stalks", "orge_sauvage": "wild barley stalks", "avoine_sauvage": "wild oat stalks",
    "seigle_sauvage": "wild rye stalks", "sorgho_sauvage": "wild sorghum plant", "riz_sauvage": "wild rice stalks",
    "lentille_sauvage": "wild lentil plant with pods", "pois_sauvage": "wild pea plant with pods",
    "pois_chiche_sauvage": "wild chickpea plant", "vesce": "vetch plant with purple flowers",
    "carotte_sauvage": "wild carrot with white umbrella flower", "ail_des_ours": "wild garlic leaves with white flowers",
    "oignon_sauvage": "wild onion with round purple flower", "asperge_sauvage": "wild asparagus shoots",
    "ortie": "stinging nettle plant", "chou_sauvage": "wild cabbage plant", "bette_maritime": "sea beet leaves",
    "massette": "cattail plant", "macre": "water chestnut rosette floating", "igname_sauvage": "wild yam vine",
    "melon_tsamma": "tsamma melon on a vine", "oxyrie": "mountain sorrel plant",
    "pommier": "wild crab apple tree with small apples", "poirier": "wild pear tree with small pears",
    "merisier": "wild cherry tree with red cherries", "prunier": "wild plum tree with purple plums",
    "noyer": "walnut tree with green nuts", "chataignier": "sweet chestnut tree with spiky burrs",
    "noisetier": "hazel tree with hazelnuts", "figuier": "wild fig tree with figs", "olivier": "wild olive tree with olives",
    "marula": "marula tree with yellow fruits", "jujubier": "jujube tree with small red fruits",
    "dattier": "date palm with hanging dates", "pistachier": "atlas pistachio tree with small red fruits",
    "sorbier": "rowan tree with red berry clusters",
}
RESTES = {   # aspect « cueilli » commun à une famille (3 variantes chacun, dans le même lot)
    "champignon": "cut mushroom stems left on the ground", "grain": "harvested stubble of cut grass stalks",
    "legume": "small leafy plant with its harvest picked",
}
VARIANTES = {"rocher": 4, "herbe": 3, "buisson": 4, "fleur": 3, "plante_desert": 3, "plante_eau": 3, "bois_mort": 3,
             "coquillage": 3, "termitiere": 2, "baies": 3, "fruitier": 2, "champignon": 3, "grain": 3, "legume": 3}
CLASSES = [(42, 64), (84, 16), (168, 4)]


def _especes():
    d = json.load(open(os.path.join(RACINE, "data", "objets", "bibliotheque.json")))
    es = {}
    for o in d["objets"]:
        c = o.get("categorie")
        if c not in VARIANTES:
            continue
        e = es.setdefault(o["espece"], {"cat": c, "n": 0, "cadre": [0, 0]})
        e["n"] += 1
        e["cadre"] = [max(e["cadre"][0], o["sprite"]["cadre"][0]), max(e["cadre"][1], o["sprite"]["cadre"][1])]
    return es


def plan():
    """Lots : [(taille, [(clé, description)])] ; clé = espece_k (k = 1…) ou _reste_<cat>_k."""
    es = _especes()
    par_classe = {t: [] for t, _ in CLASSES}
    for esp, e in es.items():
        px = 2 * max(e["cadre"])
        t = next((t for t, _ in CLASSES if px <= t * 1.15), 168)
        for k in range(max(e["n"], VARIANTES[e["cat"]])):
            par_classe[t].append(("%s_%d" % (esp, k + 1), EN[esp]))
    for cat, texte in RESTES.items():
        t = 42 if cat != "grain" else 84
        for k in range(3):
            par_classe[t].append(("_reste_%s_%d" % (cat, k + 1), texte))
    lots = []
    for t, cap in CLASSES:
        items = par_classe[t]
        for i in range(0, len(items), cap):
            lots.append((t, items[i:i + cap]))
    return lots


def demander():
    s = json.load(open(SUIVI)) if os.path.exists(SUIVI) else {"lots": []}
    faits = len(s["lots"])
    avant = pl.solde()
    for n, (t, items) in enumerate(plan()):
        if n < faits:
            continue
        r = pl.post("/create-1-direction-object", {"description": STYLE, "size": t, "view": "top-down",
                                                    "item_descriptions": [d for _, d in items]})
        s["lots"].append({"taille": t, "cles": [c for c, _ in items], "objet": r["object_id"]})
        json.dump(s, open(SUIVI, "w"), indent=1, ensure_ascii=False)
        print(n, t, len(items), r.get("status"), flush=True)
    print("solde", avant, "->", pl.solde())


def recuperer():
    s = json.load(open(SUIVI))
    os.makedirs(DOSSIER, exist_ok=True)
    while True:
        reste = 0
        for lot in s["lots"]:
            if lot.get("fini"):
                continue
            o = pl.get(f"/objects/{lot['objet']}")
            if o["status"] == "review":
                n = len(o.get("frame_urls") or [])
                r = pl.post(f"/objects/{lot['objet']}/select-frames", {"indices": list(range(n))})
                lot["crees"] = r["created_object_ids"]
            elif o["status"] == "completed":
                lot["crees"] = [lot["objet"]]
            elif o["status"] in ("failed", "error"):
                print("ÉCHEC", lot["cles"][:3], flush=True)
                lot["fini"] = True
                continue
            else:
                reste += 1
                continue
            for cle, oid in zip(lot["cles"], lot["crees"]):
                dest = os.path.join(DOSSIER, cle + ".png")
                if not os.path.exists(dest):
                    z = zipfile.ZipFile(io.BytesIO(pl.get(f"/objects/{oid}/zip", brut=True)))
                    open(dest, "wb").write(z.read([f for f in z.namelist() if f.endswith(".png")][0]))
            lot["fini"] = True
            json.dump(s, open(SUIVI, "w"), indent=1, ensure_ascii=False)
            print("lot", lot["cles"][0], "ok", flush=True)
        if not reste:
            break
        time.sleep(20)


if __name__ == "__main__":
    if sys.argv[1] == "plan":
        for t, items in plan():
            print(t, len(items), [c for c, _ in items][:5], "…")
    else:
        {"demander": demander, "recuperer": recuperer}[sys.argv[1]]()
