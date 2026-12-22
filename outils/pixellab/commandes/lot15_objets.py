"""Lot 15 (22/12) : 88 objets de l'atelier redessinés, neuf par planche de 208 x 208 (create-image-pixen, une
génération la planche). Demande d'Axel : tout ce qui n'était encore que l'icône d'inventaire agrandie, et ce qui
se confondait sur la peau (percuteur et pierre, argile, viande crue, herbes).

Usage : python3 commandes/lot15_objets.py [planche…]   (les planches déjà là sont gardées)
Puis : python3 outils/dessins_objets.py                (découpe, peau, livre et sac)
"""
import base64, os, sys
from concurrent.futures import ThreadPoolExecutor

ICI = os.path.dirname(os.path.abspath(__file__))
DOSSIER = os.path.join(ICI, "..", "bruts", "lot15_objets")
COTE, GRAINE = 208, 3
STYLE = ("pixel art item sprite sheet, 3 rows of 3 separate %s items on empty background, evenly spaced, not touching, "
         "thin dark outline, realistic natural colors. ")
# planche : (sorte, [(objet, description)] dans l'ordre de lecture)
PLANCHES = {
    "a": ("wild berry", [
        ("mure", "three black blackberries with leaf"), ("framboise", "three pink raspberries with leaf"),
        ("myrtille", "pile of round blue blueberries"),
        ("baie_sureau", "umbrella cluster of tiny black elderberries on red stems"),
        ("groseille", "hanging string of bright red currants"), ("cynorrhodon", "two elongated red rose hips on thorny twig"),
        ("baie_genievre", "blue grey juniper berries on spiky needle twig"), ("plaquebiere", "golden yellow cloudberry on a wide leaf"),
        ("fraise_des_bois", "wild strawberries with three leaves")]),
    "b": ("prehistoric survival game", [
        ("kit_allumage", "fire making kit, open brown leather pouch with grey flint stone and dry straw tinder sticking out"),
        ("amadou", "grey brown hoof shaped bracket fungus with concentric rings"),
        ("percuteur", "long smooth oval pale cream beige river cobble with one chipped white end"),
        ("allume_feu", "straight wooden hand drill stick standing in a small flat wooden board"),
        ("vesce", "green vetch sprig with purple pea flowers and small pods"),
        ("argile", "lump of wet reddish brown clay with finger marks"),
        ("viande_crue", "raw red meat steak with white fat and bone"), ("herbes", "tied bundle of fresh green grass"),
        ("batee", "round shallow wooden bowl with grey gravel inside")]),
    "c": ("wild berry", [
        ("arbouse", "round red bumpy strawberry tree fruits, one cut open yellow"), ("cassis", "hanging string of black currants with lobed leaf"),
        ("airelle", "small red lingonberries among thick glossy oval leaves"),
        ("camarine", "tiny jet black crowberries on a twig with green needle leaves"),
        ("canneberge", "three large dark crimson cranberries on a thin creeping stem"),
        ("argouse", "branch packed with small yellow oval berries and narrow silver leaves"),
        ("prunelle", "dark blue sloes on a black thorny branch"), ("cenelle", "bunch of round dark red hawthorn berries with lobed leaves"),
        ("cornouille", "elongated oval glossy red cornelian cherries with a leaf")]),
    "d": ("wild fruit", [
        ("raisin_sauvage", "long bunch of purple grapes with vine leaf"), ("baie_grewia", "reddish brown four lobed berries on a dry twig"),
        ("baie_salvadora", "loose spray of tiny pale pink berries on a pale branch"),
        ("sorbe", "flat bunch of vermilion rowan berries with feathered leaf"), ("pomme", "two small green and red crab apples"),
        ("poire", "two small yellow green pears"), ("merise", "pair of dark red cherries on long stems"),
        ("prune", "two purple plums with a leaf"), ("figue", "purple fig cut in half showing red seeds")]),
    "e": ("nut and fruit", [
        ("olive", "olive branch with green and black olives"), ("fruit_marula", "three round pale yellow marula fruits with a leaf"),
        ("jujube", "small wrinkled reddish brown jujubes on a twig"), ("datte", "hanging cluster of brown dates"),
        ("noix_commune", "brown walnut with an open half shell"), ("chataigne", "shiny brown chestnuts in open spiny green husk"),
        ("noisette", "hazelnuts in ragged green husks"), ("pistache", "pistachios in split beige shells"),
        ("macre", "black horned water chestnuts")]),
    "f": ("wild cereal", [
        ("engrain_sauvage", "two flat golden einkorn wheat ears with awns"), ("orge_sauvage", "one barley ear with very long straight awns"),
        ("avoine_sauvage", "drooping loose oat spikelets on thin stems"), ("seigle_sauvage", "slender grey green rye ears"),
        ("sorgho_sauvage", "dark red brown dense sorghum head"), ("riz_sauvage", "arching green and yellow rice panicle"),
        ("ble_amidonnier", "tied sheaf of thick emmer wheat"), ("orge", "tied sheaf of pale barley"),
        ("lentille_sauvage", "tiny plant with small pods and a few grey lentils")]),
    "g": ("wild vegetable", [
        ("pois_sauvage", "dark brown thin dry pea pods, one open"), ("pois_chiche_sauvage", "small pile of beige chickpeas"),
        ("lentille", "small heap of brown green lentils"), ("pois", "plump green pea pod open with peas"),
        ("legumineuses", "mixed green and brown bean pods with seeds"), ("legumes", "tied bunch of mixed wild vegetables and roots"),
        ("carotte_sauvage", "thin white wild carrot roots with feathery leaves"),
        ("ail_des_ours", "wild garlic wide green leaves with white star flowers"),
        ("oignon_sauvage", "small brown onions with green stalks")]),
    "h": ("wild vegetable", [
        ("asperge_sauvage", "bunch of thin green asparagus spears"), ("ortie", "stinging nettle sprig with toothed leaves"),
        ("chou_sauvage", "loose leafy blue green cabbage"), ("bette_maritime", "bunch of glossy leaves with red stems"),
        ("racine_massette", "white cattail rhizome roots with cut stems"), ("igname_sauvage", "long brown hairy yam tuber"),
        ("melon_tsamma", "round pale green striped melon"), ("oxyrie", "small round kidney shaped green leaves with red flower stalk"),
        ("poisson_fume", "golden brown smoked fish on a stick")]),
    "i": ("prehistoric food and pottery", [
        ("farine", "heap of white flour on a green leaf"), ("galette", "round flat bread with charred spots"),
        ("bouillie", "wooden bowl of thick beige porridge with spoon"), ("soupe", "clay bowl of vegetable soup"),
        ("pot", "round brown clay pot"), ("meule", "flat hollowed grey grinding slab with a round handstone on it"),
        ("cuivre", "reddish copper ingot"), ("cape_fourrure", "brown fur cape spread flat"),
        ("vetement_leger", "cream woven linen tunic spread flat")]),
    "j": ("prehistoric tool", [
        ("harpon", "barbed white bone harpoon head on a wooden shaft"), ("pagaie", "wooden paddle"),
        ("pic_pierre", "pointed grey stone pick lashed on a wooden handle"), ("pic_andouiller", "pick made of one pale tan deer antler"),
        ("radeau", "small raft of lashed logs"), ("pirogue", "dugout canoe carved from a log"),
        ("vetement_chaud", "sewn brown fur parka coat with sleeves spread flat")]),
    # reprise des dessins faux (boucle de métal, clou, boutons, forme de fraise) : cette planche passe après les autres
    "k": ("stone age", [
        ("kit_allumage", "small soft leather pouch closed by a cord, two dark grey flint stones and dry tinder beside it"),
        ("allume_feu", "round nest of dry brown leaves and straw with a brown piece of tinder in the middle"),
        ("amadou", "hoof shaped shelf bracket fungus without stem, grey and brown bands, pale flat underside"),
        ("percuteur", "round fist sized pale speckled cobble stone with one end battered by impact marks"),
        ("arbouse", "cluster of small perfectly round warty red balls with oval green leaves"),
        ("harpon", "wooden fishing spear with a forked end and a flint point tied with cord"),
        ("pic_pierre", "T shaped pickaxe, long pointed grey stone head lashed crosswise on a wooden handle"),
        ("cuivre", "dull reddish brown copper ingot bar"),
        ("vetement_chaud", "primitive fur tunic with long sleeves made of sewn animal hides, no buttons")]),
}


def texte(p):
    sorte, objets = PLANCHES[p]
    d = [t for _, t in objets]
    return STYLE % sorte + " ".join("Row %d: %s." % (i // 3 + 1, "; ".join(d[i:i + 3])) for i in range(0, len(d), 3))


def demander(p):
    import pl
    dest = os.path.join(DOSSIER, "planche_%s.png" % p)
    if os.path.exists(dest):
        return
    r = pl.post("/create-image-pixen", {"description": texte(p), "image_size": {"width": COTE, "height": COTE},
                                        "no_background": True, "seed": GRAINE})
    if "background_job_id" in r:
        r = pl.attendre_tache(r["background_job_id"], pause=4).get("last_response") or {}
    im = r.get("image") or r["images"][0]
    os.makedirs(DOSSIER, exist_ok=True)
    open(dest, "wb").write(base64.b64decode(im["base64"].split(",")[-1]))
    print("planche", p, flush=True)


if __name__ == "__main__":
    sys.path.insert(0, os.path.join(ICI, ".."))
    import pl
    avant = pl.solde()
    with ThreadPoolExecutor(3) as ex:
        list(ex.map(demander, sys.argv[1:] or list(PLANCHES)))
    pl.noter("lot15 objets : planches de neuf", avant, pl.solde())
    print("solde", pl.solde())
