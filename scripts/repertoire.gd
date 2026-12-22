class_name Repertoire
extends RefCounted
## Répertoire (demande d'Axel, 22/12 : « un petit livre avec toutes les ressources débloquées, et
## l'explication de comment l'avoir ») : quelles ressources et quels bâtiments ont leur page, comment
## on obtient chacune, à quoi sert chacun. Tout est déduit des données (Pistes, recettes, bloc
## « camp » des objets) : un nouvel objet a sa page sans rien écrire ici.
## Affichage : scripts/livre_ressources.gd. Mots et icônes : data/pistes.json « livre » et
## data/camp.json « usages ».


# ------------------------------------------------------------------ ce qui a sa page
## Ressources débloquées : celles qu'on a eues en main, puis ce que demandent et donnent les
## recettes, bâtiments et ateliers ouverts par un savoir maîtrisé, et le matériau d'un passage
## d'âge entrevu. Une ressource entrée au livre y reste (Etat.ressources_connues, sauvegardé).
static func actualiser() -> void:
	for lieu in [Etat.inventaire, Etat.reserve]:
		for id in lieu:
			_noter(str(id))
	for r in Donnees.recettes:
		if recette_ouverte(r):
			_noter_tout(r.get("cout", {}))
			_noter_tout(r.get("produit", {}))
			var outil := str(r.get("requiert", {}).get("outil", ""))
			if outil != "":
				_noter(outil)
			if r.has("place_objet") and r.get("camp", false):
				var c: Dictionary = _camp(str(r["place_objet"]))
				for t in c.get("transformations", []):
					if savoir_manquant(t) == "":
						_noter_tout(t.get("entree", {}))
						_noter_tout(t.get("sortie", {}))
				_noter_tout(c.get("cycle_jour", {}).get("produit", {}))
	for t in Donnees.technologies:
		if t.get("decouverte_requise", false) and Technologies.etat(t["id"]) == Technologies.ECLAIREE:
			var res := str(t.get("a_trouver_ressource", ""))
			if res != "":
				_noter(res)


## Recette que la tribu sait faire : son savoir est maîtrisé, ou elle est déjà notée au livre.
static func recette_ouverte(r: Dictionary) -> bool:
	var tech := str(r.get("requiert", {}).get("technologie", ""))
	if tech == "" or Technologies.etat(tech) == Technologies.MAITRISEE:
		return true
	return Etat.recette_connue(str(r["id"])) and Etat.savoir_atteint(r)


static func _noter_tout(q: Dictionary) -> void:
	for id in q:
		_noter(str(id))


static func _noter(id: String) -> void:
	if Donnees.ressources.has(id) and not Etat.ressources_connues.has(id):
		Etat.ressources_connues[id] = false


static func ressources() -> Array:
	return Etat.ressources_connues.keys().filter(func(id): return Donnees.ressources.has(id))


## Ressources dont la page n'a pas encore été vue.
static func neuves() -> Array:
	return ressources().filter(func(id): return not Etat.ressources_connues[id])


static func marquer_lues() -> void:
	for id in Etat.ressources_connues:
		Etat.ressources_connues[id] = true


## Recettes des bâtiments que la tribu sait bâtir (même ceux qui en améliorent un autre).
static func batiments() -> Array:
	return Donnees.recettes.filter(func(r):
		return r.get("camp", false) and r.has("place_objet") and Etat.savoir_atteint(r))


# ------------------------------------------------------------------ comment l'obtenir
## Façons d'obtenir une ressource, les plus accessibles d'abord. Chacune :
##  {"genre": "nature", "action", "outil": id ou "", "noms": [], "objets": [ids], "lieux": [noms], "savoir", "etapes"}
##    (« etapes » de l'objet : une récolte en plusieurs temps, [{"icone", "texte", "attente_s"}])
##  {"genre": "atelier", "recette": dict, "savoir"}
##  {"genre": "camp", "objet": id, "nom", "entree": {}, "chaque_jour": bool, "savoir"}
## « savoir » : la technologie qui manque encore pour cette façon-là, "" si elle est à portée.
static func facons(res: String) -> Array:
	var conf: Dictionary = Donnees.pistes.get("livre", {})
	var nature := {}      # action + outil -> façon (vingt arbres donnent du bois : une seule ligne)
	var autres := []
	for s in _sources(res):
		if s.has("recette"):
			if not s["recette"].get("cout", {}).has(res):     # une recette qui rend ce qu'elle a pris
				autres.append({"genre": "atelier", "recette": s["recette"], "savoir": savoir_manquant(s["recette"])})
			continue
		var id := str(s["objet"])
		if s.has("entree"):
			if s.get("entree", {}).has(res):
				continue
			var savoir := str(s.get("savoir", ""))
			if savoir != "" and Technologies.etat(savoir) == Technologies.MAITRISEE:
				savoir = ""
			var bat := recette_de(id)
			if savoir == "" and not bat.is_empty():
				savoir = savoir_manquant(bat)
			autres.append({"genre": "camp", "objet": id, "nom": str(s["nom"]), "entree": s["entree"],
				"chaque_jour": s.get("chaque_jour", false), "savoir": savoir})
			continue
		var d := Pistes._def(id)
		var outil := outil_pour(d)
		# un geste à part sur l'objet (entailler un pin sans l'abattre) a ses propres conditions
		var manque := savoir_manquant(d.get("entaille", {}) if s["action"] == "entailler" else d)
		# les étapes ne valent que pour la ressource qu'elles donnent, pas pour le bois du même arbre
		var etapes: Array = d.get("etapes", []).duplicate(true) if d.get("ressource_etapes", {}).has(res) else []
		# le geste qui donne la ressource dit combien on en prend
		for e in etapes:
			if str(e.get("icone", "")) == "ui/ressources/%s.png" % res:
				e["quantite"] = int(d["ressource_etapes"][res])
		var cle := "%s|%s|%s|%s" % [s["action"], outil, manque, etapes]
		if not nature.has(cle):
			nature[cle] = {"genre": "nature", "action": s["action"], "outil": outil, "noms": [], "objets": [], "lieux": [], "savoir": manque,
				"etapes": etapes}
		var f: Dictionary = nature[cle]
		if not (s["nom"] in f["noms"]):
			f["noms"].append(s["nom"])
			f["objets"].append(id)
		# les lieux de ce qui est montré, pas ceux des vingt autres
		if f["noms"].size() <= int(conf.get("noms_max", 3)):
			for b in s.get("lieux", []):
				var n := str(Donnees.pistes.get("lieux", {}).get(b, ""))
				if n != "" and not (n in f["lieux"]):
					f["lieux"].append(n)
	var toutes: Array = nature.values() + autres
	var ouvertes := toutes.filter(func(f): return f["savoir"] == "")
	var fermees := toutes.filter(func(f): return f["savoir"] != "")
	# ce qu'on ne sait pas encore faire tient en une ligne, d'abord un savoir déjà entrevu
	fermees.sort_custom(func(a, b): return _entrevu(a["savoir"]) and not _entrevu(b["savoir"]))
	# un savoir encore caché n'apprend rien à qui a déjà une autre façon
	if not ouvertes.is_empty():
		fermees = fermees.filter(func(f): return _entrevu(f["savoir"]))
	return ouvertes.slice(0, int(conf.get("facons_max", 3)) - mini(1, fermees.size())) + fermees.slice(0, 1)


static func _entrevu(tech: String) -> bool:
	return Technologies.etat(tech) != Technologies.CACHEE


## Sources d'une ressource ; d'une famille (« baies »), celles de ses membres.
static func _sources(res: String) -> Array:
	var ss: Array = Pistes.sources(res)
	if not ss.is_empty():
		return ss
	for id in Donnees.ressources:
		if Donnees.famille(id) == res:
			ss = ss + Pistes.sources(id)
	return ss


## Le savoir qui manque encore (bloc « requiert » d'une recette, d'un objet ou d'une transformation), ou "".
static func savoir_manquant(d: Dictionary) -> String:
	var req: Dictionary = d.get("requiert", {})
	var tech := str(req.get("technologie", ""))
	if tech == "" or Technologies.etat(tech) in req.get("etats", [Technologies.MAITRISEE]):
		return ""
	return tech


## L'outil le plus simple qu'il faut en main pour récolter cet objet, "" à mains nues.
static func outil_pour(d: Dictionary) -> String:
	if d.has("minage"):
		var outils: Array = Minage.outils_de(d)
		return str(outils[-1]["ressource"]) if not outils.is_empty() else ""
	var exige := str(d.get("requiert", {}).get("outil", ""))
	if exige != "":
		return exige
	if d.has("chasse"):
		return str(Chasse.taille(d).get("arme_montree", ""))
	var geste = Donnees.inventaire.get("gestes_outilles", {}).get(str(d.get("action", "")), {})
	return str(geste.get("outil_montre", "")) if geste is Dictionary else ""


## Recette qui bâtit cet objet, ou {}.
static func recette_de(objet: String) -> Dictionary:
	for r in Donnees.recettes:
		if str(r.get("place_objet", "")) == objet:
			return r
	return {}


# ------------------------------------------------------------------ à quoi sert un bâtiment
static func _camp(objet: String) -> Dictionary:
	var c = Donnees.objets.get(objet, {}).get("camp", {})
	return c if c is Dictionary else {}


## Ce qu'apporte un bâtiment, le plus important d'abord. Chaque usage :
## {"icone": chemin, "texte"} et, pour ce qu'il transforme ou donne, "entree" et "sortie".
static func usages(objet: String) -> Array:
	var d: Dictionary = Donnees.objets.get(objet, {})
	var c := _camp(objet)
	var res := []
	if c.has("places"):
		_usage(res, "places", int(c["places"]))
	for t in c.get("transformations", []):
		if savoir_manquant(t) == "":
			res.append({"icone": "", "texte": "", "entree": t.get("entree", {}), "sortie": t.get("sortie", {})})
	if c.has("stockage"):
		_usage(res, "stockage", int(c["stockage"]))
	if c.has("conserve"):
		_usage(res, "conserve")
	var cycle: Dictionary = c.get("cycle_jour", {})
	if cycle.has("produit"):
		_usage(res, "chaque_jour")
		res[-1]["entree"] = cycle.get("consomme", {})
		res[-1]["sortie"] = cycle["produit"]
	var protege: Dictionary = c.get("protection", {}).duplicate()
	protege.merge(cycle.get("protection", {}))
	for type in protege:
		_usage(res, str(type))
	if d.get("abri", {}).has("rechauffe"):
		_usage(res, "rechauffe")
	if c.get("eau_potable", false):
		_usage(res, "eau_potable")
	if c.has("vitesse_pres_du_camp"):
		_usage(res, "vitesse")
	if int(c.get("bonus_etat_jour", 0)) > 0:
		_usage(res, "bonus_etat_jour")
	if int(d.get("effet_besoins", {}).get("sommeil", 0)) > 0:
		_usage(res, "sommeil")
	# rien de chiffré (le canal d'irrigation) : sa description
	if res.is_empty() and str(d.get("description", "")) != "":
		res.append({"icone": "", "texte": str(d["description"])})
	return res


static func _usage(liste: Array, cle: String, n := 0) -> void:
	var u: Dictionary = Donnees.camp.get("usages", {}).get(cle, {})
	if u.is_empty():
		return
	var texte := str(u["texte"])
	liste.append({"icone": str(u["icone"]), "texte": texte % n if "%d" in texte else texte})


## L'image qui résume un bâtiment sur sa carte : son premier usage (icône, ou ce qu'il produit).
static func icone_usage(objet: String) -> String:
	for u in usages(objet):
		for id in u.get("sortie", {}):
			if Donnees.icone_ressource(id) != "":
				return Donnees.icone_ressource(id)
		if u["icone"] != "":
			return u["icone"]
	return ""
