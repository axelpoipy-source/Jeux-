"""Icônes des ressources (assets/ui/ressources/<id>.png, 20 x 20 px) redessinées par PixelLab :
lots « pro » de 64 icônes de même style. Les icônes d'origine sont gardées dans bruts/icones_avant/.
Usage : python3 icones_pro.py demander | recuperer | integrer
"""
import io, json, os, shutil, sys, time, zipfile
from PIL import Image
import pl
import palette_pl as pp

SUIVI = os.path.join(pl.ICI, "bruts", "icones_pro.json")
DOSSIER = os.path.join(pl.ICI, "bruts", "icones_pro")
STYLE = ("inventory item icon for a prehistoric survival game, single object centered, clear readable silhouette, "
         "detailed pixel art, natural muted colors, dark outline, transparent background, no text, no orange")
EN = dict(
    bronze="bronze ingot", hache_bronze="bronze axe", pic_bronze="bronze pickaxe", faucille_bronze="bronze sickle",
    roue="wooden cart wheel", tablette_argile="clay tablet with cuneiform marks", hematite="hematite ore chunk",
    fer="iron bloom lump", hache_fer="iron axe", pic_fer="iron pickaxe", voile="folded linen sail",
    perles_verre="string of glass beads", pepite_or="gold nugget", bijou_or="gold torc necklace", pieces="stack of ancient coins",
    feuilles="pile of green leaves", herbes="bundle of grass", fibres="bundle of plant fibers", ecorce_bouleau="roll of birch bark",
    graisse="lump of animal fat", sable="small pile of sand", cereales="bundle of wild cereal ears", colle="lump of birch tar glue on a stick",
    cordelette="coil of twisted cord", biface="flint hand axe", racloir="flint scraper", epieu="sharpened wooden spear",
    lance="spear with flint point", torche="unlit torch of wood and resin", lampe_graisse="stone fat lamp",
    panier="woven basket", arc="wooden bow and arrows", propulseur="spear thrower and darts", filet="fishing net",
    hamecon="bone fish hook", faucille="flint sickle", hache_polie="polished stone axe", viande_sechee="strips of dried meat",
    collier="seashell necklace", amadou="piece of tinder fungus", allume_feu="fire drill sticks", kit_allumage="fire making kit pouch",
    argile="lump of wet clay", poisson_fume="smoked fish", cuivre="copper ingot", mure="handful of blackberries",
    framboise="handful of raspberries", myrtille="handful of blueberries", baie_sureau="cluster of elderberries",
    groseille="redcurrants", cynorrhodon="rose hips", baie_genievre="juniper berries", arbouse="strawberry tree fruits",
    cassis="blackcurrants", airelle="lingonberries", camarine="crowberries", canneberge="cranberries", plaquebiere="cloudberries",
    argouse="sea buckthorn berries", fraise_des_bois="wild strawberries", prunelle="sloes", cenelle="hawthorn berries",
    cornouille="cornelian cherries", raisin_sauvage="bunch of wild grapes", baie_grewia="grewia berries",
    baie_salvadora="small red salvadora berries", pomme="small wild apples", poire="small wild pears", merise="wild cherries",
    prune="wild plums", figue="figs", olive="olives", fruit_marula="yellow marula fruits", jujube="jujube fruits",
    datte="dates", sorbe="rowan berries", noix_commune="walnuts", chataigne="chestnuts", noisette="hazelnuts",
    pistache="wild pistachios", engrain_sauvage="einkorn wheat ears", orge_sauvage="wild barley ears", avoine_sauvage="wild oat ears",
    seigle_sauvage="wild rye ears", sorgho_sauvage="sorghum head", riz_sauvage="wild rice ears", ble_amidonnier="emmer wheat ears",
    orge="barley ears", lentille_sauvage="small pile of wild lentils", pois_sauvage="wild pea pods", pois_chiche_sauvage="chickpeas",
    vesce="vetch pods", lentille="pile of lentils", pois="pea pods", carotte_sauvage="wild carrot roots", ail_des_ours="wild garlic leaves",
    oignon_sauvage="wild onions", asperge_sauvage="wild asparagus spears", ortie="nettle leaves", chou_sauvage="wild cabbage",
    bette_maritime="sea beet leaves", racine_massette="cattail rhizomes", macre="water chestnuts", igname_sauvage="wild yam tuber",
    melon_tsamma="tsamma melon", oxyrie="mountain sorrel leaves", legumineuses="mixed legume pods", legumes="bundle of wild vegetables",
    meule="grinding stone and handstone", farine="small heap of flour on a leaf", galette="flat bread", bouillie="bowl of porridge",
    soupe="clay bowl of soup", radeau="small log raft", pirogue="dugout canoe", pagaie="wooden paddle", pierre="grey stone",
    gravats_ocre="chunks of ochre rubble", andouiller="deer antler", percuteur="hammerstone", pic_pierre="stone pick",
    pic_andouiller="antler pick", pot="clay pot", malachite="green malachite ore", cassiterite="dark cassiterite tin ore",
    silex="flint nodule", eclat="sharp flint flake", bois="bundle of wooden logs", baies="handful of mixed berries",
    viande_crue="piece of raw meat", viande_cuite="piece of roasted meat", peau="animal hide", os="bone", cuir="folded leather",
    cape_fourrure="fur cape", vetement_chaud="warm fur clothing", vetement_leger="light woven tunic", fruits="mixed wild fruits",
    noix="mixed nuts", champignons="wild mushrooms", poisson_cru="raw fish", poisson_grille="grilled fish",
    harpon="bone harpoon", ocre="red ochre lump", coquillages="seashells",
    aiguille_aimantee="magnetized iron needle floating on a cork in a little bowl of water", papier="sheet of rough handmade paper",
    tisane="clay cup of herbal tea with leaves", plan_geometre="parchment plan with surveyor lines", lunettes="medieval rivet spectacles",
    galene="cubic grey galena lead ore", chaux="small heap of white quicklime", ostracon="pottery shard with scratched letters",
    soc="iron plough share", mortier="stone mortar and pestle", argent="silver ingot", collier_epaule="padded horse collar",
    batee="shallow wooden gold panning dish", livre="bound medieval book",
)


def _ids():
    return sorted(k for k in EN if os.path.exists(os.path.join(pp.RACINE, "assets", "ui", "ressources", k + ".png")))


def demander():
    s = json.load(open(SUIVI)) if os.path.exists(SUIVI) else {"lots": []}
    deja = {k for l in s["lots"] for k in l["cles"]}
    ids = [k for k in _ids() if k not in deja]
    for n, i in enumerate(range(0, len(ids), 64)):
        part = ids[i:i + 64]
        r = pl.post("/create-1-direction-object", {"description": STYLE, "size": 20, "view": "top-down",
                                                    "item_descriptions": [EN[k] for k in part]})
        s["lots"].append({"cles": part, "objet": r["object_id"]})
        json.dump(s, open(SUIVI, "w"), indent=1)
        print(n, len(part), r.get("status"), flush=True)


def recuperer():
    import camp_pro
    camp_pro.SUIVI, camp_pro.DOSSIER = SUIVI, DOSSIER
    camp_pro.recuperer()


def integrer():
    avant = os.path.join(pl.ICI, "bruts", "icones_avant")
    os.makedirs(avant, exist_ok=True)
    faits = []
    for k in _ids():
        brut = os.path.join(DOSSIER, k + ".png")
        if not os.path.exists(brut):
            continue
        dest = os.path.join(pp.RACINE, "assets", "ui", "ressources", k + ".png")
        if not os.path.exists(os.path.join(avant, k + ".png")):
            shutil.copy(dest, avant)
        im = pp.quantifier(Image.open(brut))
        bb = im.getbbox()
        im = im.crop(bb) if bb else im
        c = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
        im.thumbnail((20, 20), Image.NEAREST) if im.width > 20 or im.height > 20 else None
        c.alpha_composite(im, ((20 - im.width) // 2, (20 - im.height) // 2))
        c.save(dest)
        faits.append(os.path.relpath(dest, os.path.join(pp.RACINE, "assets")))
    pp.declarer(faits)
    print(len(faits), "icônes")


if __name__ == "__main__":
    {"demander": demander, "recuperer": recuperer, "integrer": integrer}[sys.argv[1]]()
