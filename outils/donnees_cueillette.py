#!/usr/bin/env python3
"""Ressources de la cueillette (demande d'Axel du 18/12) : chaque baie, chaque fruit, chaque grain et
chaque légume a sa ressource, attribuée à sa plante (outils/bibliotheque.py, table CUEILLETTE et
RECOLTES). Ce script écrit data/ressources/cueillette.json à partir de la table ci-dessous et
vérifie qu'aucun identifiant ne double une ressource existante.

Colonnes : id, nom, famille, effets de l'aliment (nourriture, eau, sante), description (son utilité).
famille : un coût ou une liste qui nomme la famille (« baies », « cereales »…) accepte chaque membre.
perissable False : se garde sans bâtiment (fruits secs, grains durs).
Usage : python3 outils/donnees_cueillette.py   (depuis la racine du projet)
"""
import json
import os

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (id, nom, famille, aliment, description, perissable)
T = [
    # --- baies (buissons)
    ("mure", "mûres", "baies", {"nourriture": 12}, "Mûres de la ronce, juteuses à la fin de l'été.", True),
    ("framboise", "framboises", "baies", {"nourriture": 11, "eau": 2}, "Framboises des lisières, fragiles : à manger vite.", True),
    ("myrtille", "myrtilles", "baies", {"nourriture": 11, "sante": 1}, "Myrtilles des sous-bois et des landes.", True),
    ("baie_sureau", "baies de sureau", "baies", {"nourriture": 7}, "À ne manger que bien noires, et sans excès : vertes, elles rendent malade.", True),
    ("groseille", "groseilles", "baies", {"nourriture": 9, "sante": 2}, "Groseilles acides, riches en vitamine C.", True),
    ("cynorrhodon", "cynorrhodons", "baies", {"nourriture": 8, "sante": 4}, "Fruits de l'églantier : restent sur la branche en hiver, très riches en vitamine C.", False),
    ("baie_genievre", "baies de genièvre", "baies", {"nourriture": 4, "sante": 2}, "Petites baies amères et parfumées, cueillies même en hiver.", False),
    ("arbouse", "arbouses", "baies", {"nourriture": 13}, "Arbouses rouges et farineuses, mûres en plein automne.", True),
    ("cassis", "cassis", "baies", {"nourriture": 9, "sante": 3}, "Baies noires du cassissier, au goût fort, très vitaminées.", True),
    ("airelle", "airelles", "baies", {"nourriture": 9, "sante": 2}, "Airelles rouges des landes froides : se gardent longtemps.", False),
    ("camarine", "camarines", "baies", {"nourriture": 7, "eau": 4}, "Baies noires de la toundra, pleines de jus : désaltèrent.", True),
    ("canneberge", "canneberges", "baies", {"nourriture": 8, "sante": 3}, "Baies rouges des tourbières : acides, elles se gardent tout l'hiver.", False),
    ("plaquebiere", "plaquebières", "baies", {"nourriture": 12, "sante": 3}, "Baies dorées des marais du nord, recherchées pour leur goût.", True),
    ("argouse", "argouses", "baies", {"nourriture": 8, "sante": 5}, "Baies orange de l'argousier : les plus riches en vitamine C.", False),
    ("fraise_des_bois", "fraises des bois", "baies", {"nourriture": 7, "sante": 1}, "Minuscules fraises des clairières, les premières baies de l'année.", True),
    ("prunelle", "prunelles", "baies", {"nourriture": 7}, "Âpres : meilleures après les premières gelées.", False),
    ("cenelle", "cenelles", "baies", {"nourriture": 7}, "Fruits farineux de l'aubépine, une ressource de fin d'automne.", True),
    ("cornouille", "cornouilles", "baies", {"nourriture": 11, "sante": 2}, "Petites olives rouges du cornouiller, acidulées.", True),
    ("raisin_sauvage", "raisin sauvage", "baies", {"nourriture": 12, "eau": 3}, "Grappes de la vigne sauvage qui grimpe aux arbres des rives.", True),
    ("baie_grewia", "baies de grewia", "baies", {"nourriture": 10}, "Baies sucrées des buissons de savane.", True),
    ("baie_salvadora", "baies d'arbre-brosse", "baies", {"nourriture": 7, "eau": 3}, "Baies piquantes de l'arbre-brosse, dont on mâche aussi les rameaux.", True),
    # --- fruits (arbres)
    ("pomme", "pommes sauvages", "fruits", {"nourriture": 13, "eau": 3}, "Petites pommes acides, qui se gardent un peu.", True),
    ("poire", "poires sauvages", "fruits", {"nourriture": 13, "eau": 3}, "Poires dures et âpres, plus douces une fois blettes.", True),
    ("merise", "merises", "fruits", {"nourriture": 10, "eau": 2}, "Cerises sauvages du merisier, au tout début de l'été.", True),
    ("prune", "prunes sauvages", "fruits", {"nourriture": 12, "eau": 2}, "Prunes sauvages sucrées de fin d'été.", True),
    ("figue", "figues", "fruits", {"nourriture": 16}, "Figues très sucrées : séchées, elles se gardent.", True),
    ("olive", "olives sauvages", "fruits", {"nourriture": 5}, "Amères crues : nourrissent peu tant qu'on ne sait pas les préparer.", False),
    ("fruit_marula", "fruits du marula", "fruits", {"nourriture": 12, "eau": 5}, "Fruits jaunes du marula, juteux et parfumés : un festin pour bêtes et humains.", True),
    ("jujube", "jujubes", "fruits", {"nourriture": 12}, "Petits fruits du jujubier, qui sèchent sur l'arbre.", False),
    ("datte", "dattes", "fruits", {"nourriture": 20}, "Dattes du palmier : très nourrissantes et presque impérissables.", False),
    ("sorbe", "sorbes", "fruits", {"nourriture": 7, "sante": 3}, "Baies rouges du sorbier, amères crues, riches en vitamines.", False),
    # --- fruits à coque
    ("noix_commune", "noix", "noix", {"nourriture": 22}, "Noix du noyer : grasses, nourrissantes, elles se gardent tout l'hiver.", False),
    ("chataigne", "châtaignes", "noix", {"nourriture": 24}, "Châtaignes riches en amidon, ramassées à l'automne.", False),
    ("noisette", "noisettes", "noix", {"nourriture": 20}, "Noisettes, la grande réserve d'hiver des chasseurs-cueilleurs.", False),
    ("pistache", "pistaches sauvages", "noix", {"nourriture": 20}, "Petites pistaches de l'Atlas, grasses : on en mange depuis des centaines de milliers d'années.", False),
    # --- céréales sauvages (Paléolithique) et cultivées (Néolithique, champs seulement)
    ("engrain_sauvage", "engrain sauvage", "cereales", {"nourriture": 7}, "Petits épis cassants : les grains tombent au moindre choc.", True),
    ("orge_sauvage", "orge sauvage", "cereales", {"nourriture": 7}, "Orge à deux rangs des steppes, aux longues barbes.", True),
    ("avoine_sauvage", "avoine sauvage", "cereales", {"nourriture": 6}, "Grains d'avoine sauvage, petits mais nombreux.", True),
    ("seigle_sauvage", "seigle sauvage", "cereales", {"nourriture": 6}, "Seigle des pentes, qui pousse là où le blé ne vient pas.", True),
    ("sorgho_sauvage", "sorgho sauvage", "cereales", {"nourriture": 8}, "Grandes panicules de sorgho de la savane.", True),
    ("riz_sauvage", "riz sauvage", "cereales", {"nourriture": 8}, "Riz des marais, récolté en secouant les tiges.", True),
    ("ble_amidonnier", "blé amidonnier", "cereales", {"nourriture": 12}, "Blé cultivé : ses épis ne se cassent plus, ses grains sont plus gros. Il ne pousse qu'aux champs.", False),
    ("orge", "orge cultivée", "cereales", {"nourriture": 11}, "Orge semée au champ, plus robuste que le blé.", False),
    # --- légumineuses
    ("lentille_sauvage", "lentilles sauvages", "legumineuses", {"nourriture": 9}, "Minuscules lentilles des pentes pierreuses.", False),
    ("pois_sauvage", "pois sauvages", "legumineuses", {"nourriture": 9}, "Pois des prairies, aux gousses qui éclatent au soleil.", False),
    ("pois_chiche_sauvage", "pois chiches sauvages", "legumineuses", {"nourriture": 9}, "Pois chiches des collines, rares et précieux.", False),
    ("vesce", "vesce", "legumineuses", {"nourriture": 5}, "Graines amères : mieux vaut ne pas en abuser.", False),
    ("lentille", "lentilles", "legumineuses", {"nourriture": 15}, "Lentilles cultivées, riches en protéines : elles complètent le grain.", False),
    ("pois", "pois", "legumineuses", {"nourriture": 14}, "Pois cultivés, dont les gousses ne s'ouvrent plus seules.", False),
    # --- légumes sauvages
    ("carotte_sauvage", "carottes sauvages", "legumes", {"nourriture": 6, "sante": 1}, "Racines blanches et fines de la carotte sauvage.", True),
    ("ail_des_ours", "ail des ours", "legumes", {"nourriture": 4, "sante": 3}, "Feuilles du printemps des sous-bois, au fort goût d'ail.", True),
    ("oignon_sauvage", "oignons sauvages", "legumes", {"nourriture": 5, "sante": 2}, "Petits bulbes piquants des pentes sèches.", True),
    ("asperge_sauvage", "asperges sauvages", "legumes", {"nourriture": 4, "sante": 2}, "Jeunes pousses amères du printemps.", True),
    ("ortie", "orties", "legumes", {"nourriture": 5, "sante": 2}, "Jeunes feuilles nourrissantes ; les tiges donnent aussi des fibres.", True),
    ("chou_sauvage", "chou sauvage", "legumes", {"nourriture": 6, "sante": 2}, "Chou des falaises du bord de mer, ancêtre de tous les choux.", True),
    ("bette_maritime", "bette maritime", "legumes", {"nourriture": 6, "sante": 1}, "Feuilles charnues et salées des plages.", True),
    ("racine_massette", "rhizomes de massette", "legumes", {"nourriture": 10}, "Rhizomes pleins d'amidon, à déterrer dans la vase toute l'année.", True),
    ("macre", "châtaignes d'eau", "legumes", {"nourriture": 14}, "Fruits cornus de la macre, qui flotte sur les eaux calmes.", False),
    ("igname_sauvage", "ignames sauvages", "legumes", {"nourriture": 16}, "Gros tubercules à déterrer en saison sèche.", True),
    ("melon_tsamma", "melons tsamma", "legumes", {"nourriture": 5, "eau": 15}, "Melons sauvages du désert : presque que de l'eau, une réserve qui sauve la vie.", True),
    ("oxyrie", "oxyrie", "legumes", {"nourriture": 3, "sante": 3}, "Oseille des montagnes et de la toundra, acide et vitaminée.", True),
]

# familles nouvelles (ressources génériques, nommées par les coûts et les listes du camp)
FAMILLES = {
    "legumineuses": ("légumineuses", "Lentilles, pois, pois chiches, vesce."),
    "legumes": ("légumes sauvages", "Racines, bulbes, feuilles et tubercules."),
}


def main():
    existantes = {}
    dossier = os.path.join(RACINE, "data", "ressources")
    for f in os.listdir(dossier):
        if f.endswith(".json") and f != "cueillette.json":
            existantes.update(json.load(open(os.path.join(dossier, f), encoding="utf-8"))["ressources"])
    res, noms = {}, set()
    for (id_, nom, fam, al, desc, per) in T:
        assert id_ not in existantes and id_ not in res, "doublon d'identifiant : " + id_
        assert nom not in noms, "doublon de nom : " + nom
        noms.add(nom)
        r = {"nom": nom, "famille": fam, "aliment": al, "description": desc, "icone": "ui/ressources/%s.png" % id_}
        if not per:
            r["perissable"] = False
        res[id_] = r
    for id_, (nom, desc) in FAMILLES.items():
        res[id_] = {"nom": nom, "aliment": {"nourriture": 8}, "description": desc, "icone": "ui/ressources/%s.png" % id_}
    sortie = {"_doc": "Généré par outils/donnees_cueillette.py : ne pas éditer à la main.", "ressources": res}
    with open(os.path.join(dossier, "cueillette.json"), "w", encoding="utf-8") as f:
        json.dump(sortie, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("%d ressources de cueillette" % len(res))


if __name__ == "__main__":
    main()
