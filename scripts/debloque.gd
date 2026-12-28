class_name Debloque
extends RefCounted
## Ce qu'un savoir débloque (demande d'Axel, 22/12), déduit des données : les recettes et bâtiments qui
## l'exigent, les gestes devenus possibles, ce que les postes savent produire en plus, ses effets
## permanents. Le HUD le montre au survol de l'arbre, dans la fenêtre du savoir et sur sa fiche.
## Mots des gestes et des effets permanents : data/technologies/branches.json, « debloque ».


## Liste de {"texte", et "icone" (chemin d'image), "objet" (dessin d'un objet du monde) ou "recette"} ;
## « ressource » : celle dont la page du livre explique la suite.
static func pour(id: String) -> Array:
	var res := []
	var vus := {}
	var conf: Dictionary = Donnees.mots_debloque
	for r in Donnees.recettes:
		if str(r.get("requiert", {}).get("technologie", "")) != id or r.get("hors_menu", false):
			continue
		var nom := ""
		if not r.get("produit", {}).is_empty():
			nom = Donnees.nom_ressource(r["produit"].keys()[0])
		elif r.has("place_objet"):
			nom = str(Donnees.objets.get(r["place_objet"], {}).get("nom", r["nom"]))
		else:
			nom = str(r["nom"])
		_noter(res, vus, nom, {"recette": r})
	var cles: Array = Donnees.technologies_par_id[id].get("effets", {}).get("debloque", [])
	var gestes: Dictionary = conf.get("gestes", {})
	for oid in Donnees.objets:
		var o: Dictionary = Donnees.objets[oid]
		var req: Dictionary = o.get("requiert", {}) if o.get("requiert") is Dictionary else {}
		var cle := str(req.get("debloque", ""))
		if str(req.get("technologie", "")) == id or (cle != "" and cle in cles):
			# un même geste sur soixante arbres ne fait qu'une ligne
			var geste: String = cle + ":" + str(o.get("action", ""))
			var texte := str(gestes.get(geste, gestes.get(o.get("action", ""), str(o.get("libelle_action", "")).get_slice(" (", 0))))
			_noter(res, vus, texte, {"objet": oid})
		var poste: Dictionary = o["camp"] if o.get("camp") is Dictionary else {}
		for t in poste.get("transformations", []):
			if str(t.get("requiert", {}).get("technologie", "")) == id and not t.get("sortie", {}).is_empty():
				# un poste qui savait déjà produire la même chose en donne davantage
				var r: String = t["sortie"].keys()[0]
				var deja := false
				for autre in poste["transformations"]:
					deja = deja or (str(autre.get("requiert", {}).get("technologie", "")) != id and autre.get("sortie", {}).has(r))
				var nom := Donnees.nom_ressource(r)
				_noter(res, vus, str(conf.get("davantage", "%s")) % nom if deja else nom, {"icone": Donnees.icone_ressource(r), "ressource": r})
		# ce que donnent les bêtes de l'enclos : la laine dès qu'on élève, le lait
		if o.get("elevage") is Dictionary and "apprivoiser" in cles:
			for r in o["elevage"].get("toison", {}):
				_noter(res, vus, Donnees.nom_ressource(r), {"icone": Donnees.icone_ressource(r), "ressource": r})
		if o.get("elevage") is Dictionary and "traire" in cles:
			for r in o["elevage"].get("lait", {}):
				_noter(res, vus, Donnees.nom_ressource(r), {"icone": Donnees.icone_ressource(r), "ressource": r})
	for c in Champs.ouvre(id):
		_noter(res, vus, str(Champs.culture(c)["nom"]), {"icone": Donnees.icone_ressource(Champs.culture(c)["recolte"]), "ressource": Champs.culture(c)["recolte"]})
	if Champs.ameliore(id):
		var ble := str(Champs.culture("ble")["recolte"])
		_noter(res, vus, str(conf.get("davantage", "%s")) % Donnees.nom_ressource(ble), {"icone": Donnees.icone_ressource(ble), "ressource": ble})
	var mods: Dictionary = Donnees.technologies_par_id[id].get("effets", {}).get("modificateurs", {})
	for m in mods:
		var c: Dictionary = conf.get("modificateurs", {}).get(m, {})
		if not c.is_empty():
			_noter(res, vus, str(c["texte"]), {"icone": c["icone"]})
	_cite(res, vus, id)
	for a in Donnees.diplomatie.get("actions", []):            # ce qu'on pourra proposer aux voisins
		if str(a.get("technologie", "")) == id:
			_noter(res, vus, str(a["nom"]), {"icone": a["icone"]})
	for t in Donnees.marine.get("navires", []):                # les navires qu'on pourra lancer
		if str(t["technologie"]) == id:
			_noter(res, vus, str(t["nom"]), {"icone": "ui/marine/%s.png" % t["id"]})
	for m in Donnees.espace.get("missions", []):               # les fusées qu'on pourra lancer
		if str(m["technologie"]) == id:
			_noter(res, vus, str(Donnees.espace["textes"]["mission"]) % Langue.bas(str(m["nom"])), {"icone": m["icone"]})
	for e in Donnees.combat:                                   # les engins de siège
		if Donnees.combat[e] is Dictionary and str(Donnees.combat[e].get("technologie", "")) == id:
			_noter(res, vus, str(Donnees.combat["types"][e]["nom"]), {"icone": Donnees.combat["types"][e]["icone"]})
	if id == str(Donnees.territoires.get("technologie", "")):   # les terres à prendre entre les cités
		for s in Donnees.territoires["sortes"]:
			_noter(res, vus, str(s["nom"]), {"icone": s["icone"]})
	var canons: Dictionary = Donnees.marine.get("canons", {})
	if str(canons.get("technologie", "")) == id:
		_noter(res, vus, str(canons["nom"]), {"icone": canons["icone"]})
	return res


## Ce que le savoir change dans la cité : sa naissance, son règne, une expédition, un métier, sa taille, des maisons plus grandes.
static func _cite(res: Array, vus: Dictionary, id: String) -> void:
	var mots: Dictionary = Donnees.mots_debloque.get("cite", {})
	var c: Dictionary = Donnees.cite
	if mots.is_empty() or c.is_empty():
		return
	if str(c.get("savoir", "")) == id:
		_noter(res, vus, str(mots["naissance"]["texte"]), {"icone": mots["naissance"]["icone"]})
	if str(Donnees.regne.get("savoir", "")) == id:
		_noter(res, vus, str(mots["regne"]["texte"]), {"icone": mots["regne"]["icone"]})
	for x in Donnees.regne.get("expeditions", []):
		if str(x.get("technologie", "")) == id:
			_noter(res, vus, str(mots["expedition"]["texte"]) % Langue.bas(str(x["nom"])), {"icone": x["icone"]})
	for m in c.get("metiers", []):
		if str(m.get("technologie", "")) == id:
			_noter(res, vus, str(mots["metier"]["texte"]) % Langue.bas(str(m["nom"])), {"icone": m["icone"]})
	for p in c.get("population", {}).get("plafond_selon_savoirs", []):
		if str(p["technologie"]) == id:
			_noter(res, vus, str(mots["plafond"]["texte"]) % int(p["habitants"]), {"icone": mots["plafond"]["icone"]})
	for q in c.get("quartiers", []):
		for b in q.get("batiments", []):
			if b.get("places_selon_savoirs", {}).has(id):
				_noter(res, vus, str(mots["places"]["texte"]) % int(b["places_selon_savoirs"][id]), {"icone": mots["places"]["icone"]})


## Les savoirs qui suivent : leur nom, et un seul « ? » pour ceux qui sont encore cachés.
static func suite(id: String) -> Array:
	var res := []
	var caches := false
	for t in Donnees.technologies:
		if id in t.get("prerequis", []):
			if Technologies.etat(t["id"]) == "cachee":
				caches = true
			else:
				res.append(str(t["nom"]).get_slice(" (", 0))
	if caches:
		res.append("?")
	return res


static func _noter(res: Array, vus: Dictionary, texte: String, e: Dictionary) -> void:
	texte = texte.strip_edges()
	if texte == "" or vus.has(texte.to_lower()):
		return
	vus[texte.to_lower()] = true
	e["texte"] = texte.left(1).to_upper() + texte.substr(1)
	res.append(e)
