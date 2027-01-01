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
	for lieu in [Etat.inventaire, Etat.reserve, Etat.cite.get("stock", {})]:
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
		return r.get("camp", false) and r.has("place_objet") and Etat.savoir_atteint(r) and not Etat.recette_cachee(r))


## Recettes des bâtiments qu'un savoir à découvrir (« ? » nommé de l'arbre) permettra de bâtir : leur
## page se lit d'avance. Ceux d'un savoir encore caché n'y sont pas.
static func batiments_a_venir() -> Array:
	return Donnees.recettes.filter(func(r):
		return r.get("camp", false) and r.has("place_objet") and not Etat.savoir_atteint(r) and _entrevu(savoir_manquant(r)) \
			and not Etat.recette_cachee(r))


## Ce que fait un bâtiment, en une phrase (« role » de l'objet, sinon sa description).
static func role(objet: String) -> String:
	var d: Dictionary = Donnees.objets.get(objet, {})
	return str(d.get("role", d.get("description", "")))


# ------------------------------------------------------------------ chapitres du livre
## Range ids (ressources ou recettes) dans les chapitres d'une partie du livre (data/livre.json) :
## [{"id", "nom", "icone", "contenu": [ids]}], sans les chapitres vides.
static func chapitres(partie: String, ids: Array) -> Array:
	var contenus := {}
	for id in ids:
		var c := chapitre_de(partie, str(id))
		if not contenus.has(c):
			contenus[c] = []
		contenus[c].append(id)
	var res := []
	for c in Donnees.livre.get(partie, []):
		if contenus.has(c["id"]):
			res.append({"id": c["id"], "nom": c["nom"], "icone": c["icone"], "contenu": contenus[c["id"]]})
	return res


## Le chapitre d'une ressource, d'une recette ou d'un bâtiment (id de sa recette).
static func chapitre_de(partie: String, id: String) -> String:
	var liste: Array = Donnees.livre.get(partie, [])
	for c in liste:
		if id in c.get("ids", []):
			return c["id"]
	var d: Dictionary = Donnees.ressources.get(id, {})
	var donne := ""
	if partie != "ressources":
		var r := _recette(id)
		d = _camp(str(r.get("place_objet", "")))
		if partie == "recettes" and not r.get("produit", {}).is_empty():
			donne = chapitre_de("ressources", str(r["produit"].keys()[0]))
	for c in liste:
		if (d.has("famille") and d["famille"] in c.get("familles", [])) \
				or (d.has("tache") and d["tache"] in c.get("taches", []) and not d.has("etal")) \
				or (donne != "" and donne in c.get("chapitres", [])) \
				or c.get("champs", []).any(func(k): return d.has(k)):
			return c["id"]
	return "divers"


static func _recette(id: String) -> Dictionary:
	for r in Donnees.recettes:
		if r["id"] == id:
			return r
	return {}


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
		if manque == "" and str(s.get("savoir", "")) != "" and Technologies.etat(s["savoir"]) != Technologies.MAITRISEE:
			manque = s["savoir"]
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
	# les ateliers de la cité (data/cite.json « fabrique »)
	if Technologies.etat(str(Donnees.cite.get("savoir", ""))) == Technologies.MAITRISEE:
		for q in Donnees.cite["quartiers"]:
			for b in q["batiments"]:
				if b.get("fabrique", {}).get("produit", {}).has(res):
					var ouvre := str(q.get("technologie", ""))      # le quartier d'abord, puis l'atelier lui-même (la forge attend le fer)
					if Technologies.etat(ouvre) == Technologies.MAITRISEE and b.has("technologie"):
						ouvre = str(b["technologie"])
					autres.append({"genre": "camp", "objet": str(_recette(b["recette"])["place_objet"]), "nom": str(Donnees.cite["biens"]["nom"]),
						"entree": _par_atelier(b)["entree"], "chaque_jour": true,
						"savoir": ouvre if Technologies.etat(ouvre) != Technologies.MAITRISEE else ""})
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
	if Donnees.interieurs.get("batiments", {}).has(objet):
		_usage(res, "interieur")
	var a_venir := []
	var cache := false
	if c.has("etal"):
		_usage(res, "etal")         # vingt échanges : la fenêtre du marchand les montre
	else:
		var faites := transformations(c)
		var ici: Array = Donnees.recettes_du_lieu(d).map(Donnees.en_transformation)
		for t in ici:
			# le foyer de pierres sait déjà cuire la viande : une seule ligne
			if savoir_manquant(t) == "" and not faites.any(func(f): return f.get("entree", {}) == t["entree"] and f.get("sortie", {}) == t["sortie"]):
				faites.append(t)
		for t in faites:
			res.append({"icone": "", "texte": "", "entree": t.get("entree", {}), "sortie": t.get("sortie", {})})
		for t in c.get("transformations", []) + ici:
			var manque := savoir_manquant(t)
			if manque == "":
				continue
			if not _entrevu(manque):
				cache = true
			else:
				a_venir.append({"icone": "", "texte": "", "entree": t.get("entree", {}), "sortie": t.get("sortie", {}), "savoir": manque})
	if c.has("stockage"):
		_usage(res, "stockage", int(c["stockage"]))
	if c.has("outils"):
		_usage(res, "outils", int(c["outils"]))
	if c.has("conserve"):
		var fois := 1.0 / float(c["conserve"].values().min())
		_usage(res, "conserve", ("%.1f" % fois).trim_suffix(".0").replace(".", ","))
		res[-1]["liste"] = c["conserve"].keys().filter(func(id): return id != "tout")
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
	if c.has("eau_courante"):
		_usage(res, "eau_vite" if c["eau_courante"].has("duree") else "eau_ou_puits" if c["eau_courante"].get("puits", false) else "eau_courante")
	if c.has("vapeur"):
		_usage(res, "vapeur_produit" if c["vapeur"].has("produit") else "vapeur_demande", int(c["vapeur"].get("produit", 0)))
		for b in c["vapeur"].get("brule", []):
			_usage(res, "chaque_jour")
			res[-1]["entree"] = b
	if c.has("courant"):
		if c["courant"].has("produit"):
			_usage(res, "courant_garde" if c["courant"].has("garde") else "courant_jour" if c["courant"].get("jour", false) else "courant_produit", int(c["courant"]["produit"]))
			for b in c["courant"].get("brule", []):
				_usage(res, "chaque_jour")
				res[-1]["entree"] = b
		for b in c["courant"].get("carburant", []):
			_usage(res, "chaque_jour")
			res[-1]["entree"] = b
		if c["courant"].has("demande"):
			_usage(res, "courant_demande")
	if c.has("tour"):
		_usage(res, "tour")
	if c.has("vitesse_pres_du_camp"):
		_usage(res, "vitesse")
	if int(c.get("bonus_etat_jour", 0)) > 0:
		_usage(res, "bonus_etat_jour")
	if int(d.get("effet_besoins", {}).get("sommeil", 0)) > 0:
		_usage(res, "sommeil")
	if c.has("saisons"):
		var mortes: Array = Donnees.saisons.get("saisons", []).filter(func(s): return not (s["id"] in c["saisons"]))
		_usage(res, "saisons", ", ".join(mortes.map(func(s): return Langue.bas(str(s["nom"])))))
	# le villageois à qui confier ce poste
	if c.has("tache") and not c.has("etal"):
		for t in Donnees.camp.get("taches", []):
			if t["id"] == c["tache"]:
				_usage(res, "tache", str(t["nom"]), str(t["icone"]))
	if c.has("gare"):
		_usage(res, "gare")
	_usages_cite(res, objet)
	res.append_array(a_venir)
	if cache:
		_usage(res, "cache")
	return res


## Ce qu'un poste sait faire aujourd'hui, sans ce qu'un meilleur savoir-faire remplace (le champ
## irrigué, puis labouré à l'araire) : les plus avancés sont déclarés d'abord.
static func transformations(camp: Dictionary) -> Array:
	var res := []
	for t in camp.get("transformations", []):
		if savoir_manquant(t) != "":
			continue
		var remplacee := res.any(func(m): return m.get("sortie", {}).has_all(t.get("sortie", {}).keys()))
		if not remplacee:
			res.append(t)
	return res


## Le rôle du bâtiment dans la cité, une fois son savoir maîtrisé (quartiers de data/cite.json).
static func _usages_cite(res: Array, objet: String) -> void:
	if Technologies.etat(str(Donnees.cite.get("savoir", ""))) != Technologies.MAITRISEE:
		return
	if _camp(objet).has("cite_postes"):          # un grand bâtiment qui emploie des habitants (la caserne)
		_usage(res, "cite_postes", _qui(_camp(objet)["cite_postes"]))
	for cle in _camp(objet).get("cite_effets", {}):      # ce qu'il apporte à toute la cité (cite.gd apport)
		_usage(res, "cite_" + str(cle), roundi((float(_camp(objet)["cite_effets"][cle]) - 1.0) * 100.0))
	if _camp(objet).get("navires", false):
		_usage(res, "navires")
	var recette := str(recette_de(objet).get("id", ""))
	for q in Donnees.cite.get("quartiers", []):
		for b in q.get("batiments", []):
			if str(b.get("recette", "")) != recette:
				continue
			if b.has("postes"):
				_usage(res, "cite_postes", _qui(b["postes"]))
				if b.has("fabrique") and Technologies.etat(str(q.get("technologie", ""))) == Technologies.MAITRISEE:
					_usage(res, "cite_fabrique")
					res[-1].merge(_par_atelier(b))
			elif q["id"] == "maisons":
				var n := int(b.get("places", _camp(objet).get("places", 0)))
				for s in b.get("places_selon_savoirs", {}):
					if Technologies.etat(s) == Technologies.MAITRISEE:
						n = maxi(n, int(b["places_selon_savoirs"][s]))
				_usage(res, "cite_places", n)


## Ce qu'un atelier de la cité prend et donne en une journée, tous ses postes pris.
static func _par_atelier(b: Dictionary) -> Dictionary:
	var n := int(b["postes"]["artisan"])
	var f := func(q: Dictionary) -> Dictionary:
		var r := {}
		for id in q:
			if Donnees.ressources.has(id):
				r[id] = roundi(float(q[id]) * n)
		return r
	return {"entree": f.call(b["fabrique"].get("consomme", {})), "sortie": f.call(b["fabrique"]["produit"])}


## « 30 soldats, 6 artisans » : les métiers que ces postes emploient.
static func _qui(postes: Dictionary) -> String:
	var qui := []
	for m in Donnees.cite.get("metiers", []):
		if postes.has(m["id"]):
			qui.append("%d %s" % [int(postes[m["id"]]), Langue.bas(str(m["nom"]))])
	return ", ".join(qui)


## Ajoute un usage déclaré dans data/camp.json « usages » ; valeur : le nombre ou le mot de son texte.
static func _usage(liste: Array, cle: String, valeur: Variant = null, icone := "") -> void:
	var u: Dictionary = Donnees.camp.get("usages", {}).get(cle, {})
	if u.is_empty():
		return
	var texte := str(u["texte"])
	liste.append({"icone": icone if icone != "" else str(u.get("icone", "")), "texte": texte % valeur if "%" in texte else texte})


## L'image qui résume un bâtiment sur sa carte : son premier usage (icône, ou ce qu'il produit).
static func icone_usage(objet: String) -> String:
	for u in usages(objet):
		if u.has("savoir"):
			continue             # pas encore à portée
		for id in u.get("sortie", {}):
			if Donnees.icone_ressource(id) != "":
				return Donnees.icone_ressource(id)
		if u["icone"] != "":
			return u["icone"]
	return ""
