class_name Pistes
extends RefCounted
## Pistes : quoi chercher et où (demande d'Axel, 20/12 : « tout est trop compliqué à trouver »).
## Tout est déduit des données : une ressource vient d'un objet posé sur la carte (buisson, rocher,
## bête, filon…), dans les biomes de ses règles de peuplement, ou d'une recette de l'atelier.
## data/pistes.json nomme les lieux et complète ce que les données ne disent pas.

static var _sources: Dictionary = {}       # ressource -> Array de sources
static var _par_evenement: Dictionary = {}  # évènement -> source (objet ou recette) qui l'émet
static var _poses: Dictionary = {}          # objets que la carte pose (peuplement, génération)


## Ce qui donne une ressource, du plus simple au plus détourné : objets de la carte d'abord
## (un par nom, les variantes d'une espèce ne comptent qu'une fois), puis recettes.
## Source : {"objet": id, "nom", "action", "lieux": [biomes]} ou {"recette": dict}.
static func sources(res: String) -> Array:
	_indexer()
	return _sources.get(res, [])


## Ce qui émet un évènement d'objectif (« lapin_chasse », « pot_cuit ») : objet ou recette.
static func source_evenement(ev: String) -> Dictionary:
	_indexer()
	return _par_evenement.get(ev, {})


## Lieux (noms lisibles) d'une source, au plus « max_lieux ».
static func lieux(source: Dictionary) -> String:
	var noms: Dictionary = Donnees.pistes.get("lieux", {})
	var res := []
	for b in source.get("lieux", []):
		var n := str(noms.get(b, ""))
		if n != "" and not (n in res):
			res.append(n)
		if res.size() >= int(Donnees.pistes.get("max_lieux", 3)):
			break
	return ", ".join(res)


## Courte phrase d'une source : « arracher · buisson · forêt, plaine ».
static func phrase(source: Dictionary) -> String:
	if source.has("recette"):
		return Langue.t("atelier") if Donnees.lieu_de_fabrication(source["recette"]) == "" else Donnees.ou_fabriquer(source["recette"])
	var verbe := str(Donnees.pistes.get("verbes", {}).get(source.get("action", ""), source.get("action", "")))
	var morceaux := [verbe, str(source.get("nom", ""))]
	var l := lieux(source)
	if l != "":
		morceaux.append(l)
	return " · ".join(morceaux.filter(func(m): return m != ""))


## Ce qu'un savoir demande de chercher, dans l'ordre où le joueur en a besoin (points de savoir,
## 21/12) : entrevu dont le matériau n'est pas trouvé (« decouverte_requise ») -> où le trouver ;
## maîtrisé -> les recettes qu'il ouvre. Un savoir entrevu sans condition s'achète avec des points.
## Entrée : {"objectif": dict, "source": dict} ou {"recette": dict}.
static func pour_savoir(id: String) -> Array:
	var t: Dictionary = Donnees.technologies_par_id.get(id, {})
	if t.is_empty():
		return []
	var etat := Technologies.etat(id)
	var res := []
	var geste := Technologies.geste_manquant(id) if etat == Technologies.ECLAIREE else ""
	if geste != "":
		# un geste à faire avant le matériau (fondre du cuivre avant le bronze)
		res.append({"objectif": {"id": geste, "libelle": str(t.get("a_faire_aussi", "")),
			"evenement": geste, "quantite": 1}, "source": source_evenement(geste), "fait": 0})
	if etat == Technologies.ECLAIREE and not Technologies.decouvert_materiau(id):
		var d = t.get("eclairee_par", [])
		var evs: Array = d if d is Array else [d]
		var choisi := str(evs[0]) if not evs.is_empty() else ""
		for ev in evs:
			if not source_evenement(str(ev)).is_empty():
				choisi = str(ev)
				break
		if choisi != "":
			# l'évènement vient du code (minerai extrait) : la source est celle du matériau
			var src := source_evenement(choisi)
			if src.is_empty():
				for s in sources(str(t.get("a_trouver_ressource", ""))):
					if not s.has("recette"):
						src = s
						break
			res.append({"objectif": {"id": choisi, "libelle": str(t.get("a_trouver", "")),
				"evenement": choisi, "quantite": 1}, "source": src, "fait": 0,
				"ressource_a_trouver": str(t.get("a_trouver_ressource", ""))})
	elif etat == Technologies.MAITRISEE:
		for r in recettes_ouvertes(id):
			res.append({"recette": r})
	return res


## Recettes qu'un savoir rend possibles (requiert.technologie).
static func recettes_ouvertes(id: String) -> Array:
	var res := []
	for r in Donnees.recettes:
		if str(r.get("requiert", {}).get("technologie", "")) == id:
			res.append(r)
	return res


# ------------------------------------------------------------------ index
static func reinitialiser() -> void:
	_sources.clear()
	_par_evenement.clear()
	_poses.clear()


static func _indexer() -> void:
	if not _sources.is_empty():
		return
	_relever_poses(Donnees.carte)
	_relever_poses(Donnees.generation.get("poissons", {}))   # poissons : espèces par milieu d'eau
	var lieux_regles := {}
	for r in Donnees.peuplement:
		for e in r.get("objets", []):
			var id := str(e.get("id", ""))
			for q in [id, str(Donnees.objets.get(id, {}).get("cousin", {}).get("id", ""))]:      # le mouflon vit où vit le bouquetin
				if q != "":
					_poses[q] = true
					lieux_regles[q] = lieux_regles.get(q, []) + r.get("biomes", [])
	for id in Donnees.carte.get("peuplement", {}).get("exclus", []):
		_poses.erase(id)
	var en_plus: Dictionary = Donnees.pistes.get("objets", {})
	var vus := {}   # ressource -> {nom: source}
	for id in Donnees.objets:
		var d := _def(id)
		if not _poses.has(id) or not d.has("action") or Donnees.sans_tas(id):
			continue
		var lx: Array = en_plus.get(id, d.get("biomes", []) + lieux_regles.get(id, []))
		lx = lx.filter(func(b): return not GenerateurCarte.banni(str(b), d))      # pas d'arbre en plaine (« milieux »)
		var donne := {}
		for r in d.get("ressource", {}):
			donne[r] = true
		# donnée au bout des « etapes » de l'objet (un geste à part, « entaille », a sa propre source)
		if not d.has("entaille"):
			for r in d.get("ressource_etapes", {}):
				donne[r] = true
		var mi: Dictionary = d.get("minage", {})
		if int(mi.get("pierre_par_coup", 0)) > 0:
			donne["pierre"] = true
		for g in mi.get("gisements", []):
			var m: Dictionary = Donnees.minage.get("minerais", {}).get(str(g.get("minerai", "")), {})
			if m.has("ressource"):
				donne[m["ressource"]] = true
			# un procédé (broyage) tire autre chose de la même roche (gravats d'ocre)
			for pr in m.get("procedes", []):
				if pr.has("produit"):
					donne[pr["produit"]] = true
		var nom := str(d.get("nom", id))
		for r in donne:
			var par_nom: Dictionary = vus.get(r, {})
			vus[r] = par_nom
			if par_nom.has(nom):
				for b in lx:
					if not (b in par_nom[nom]["lieux"]):
						par_nom[nom]["lieux"].append(b)
				continue
			par_nom[nom] = {"objet": id, "nom": nom, "action": str(d.get("action", "")), "lieux": _uniques(lx)}
		# arbre à résine : on l'entaille sans l'abattre (bloc « entaille »)
		var en: Dictionary = d.get("entaille", {})
		for r in en.get("ressource", {}):
			var par_nom: Dictionary = vus.get_or_add(r, {})
			if not par_nom.has(nom):
				par_nom[nom] = {"objet": id, "nom": nom, "action": "entailler", "lieux": _uniques(lx)}
			var ev_e := str(en.get("evenement", ""))
			if ev_e != "" and not _par_evenement.has(ev_e):
				_par_evenement[ev_e] = par_nom[nom]
		var ev := str(d.get("evenement", ""))
		if ev != "" and not _par_evenement.has(ev):
			_par_evenement[ev] = {"objet": id, "nom": nom, "action": str(d.get("action", "")), "lieux": _uniques(lx)}
	# ateliers du camp (four du fondeur, foyer…) : ce qu'ils transforment ; montrés après les recettes
	# de l'atelier (on taille un éclat à la main avant d'avoir une aire de taille)
	var au_camp := {}
	for id in Donnees.objets:
		var d: Dictionary = Donnees.objets[id]
		# le lait et la laine d'une bête qu'on élève (scripts/elevage.gd)
		for r in d.get("elevage", {}).get("toison", {}):
			au_camp.get_or_add(r, {})[id] = {"objet": id, "nom": str(d["nom"]), "action": "tondre", "lieux": ["camp"], "savoir": "elevage"}
		for r in d.get("elevage", {}).get("confier", {}).get("donne", {}):
			au_camp.get_or_add(r, {})[id] = {"objet": id, "nom": str(d["nom"]), "action": "confier", "lieux": ["camp"], "savoir": "roue"}
		for r in d.get("elevage", {}).get("lait", {}):
			au_camp.get_or_add(r, {})[id] = {"objet": id, "nom": str(d["nom"]), "action": "traire", "lieux": ["camp"], "savoir": "traite"}
		var cp = d.get("camp", {})
		if not (cp is Dictionary):
			continue
		for tr in cp.get("transformations", []):
			var src := {"objet": id, "nom": str(d.get("nom", id)), "action": "transformer", "lieux": ["camp"], "entree": tr.get("entree", {}),
				"savoir": str(tr.get("requiert", {}).get("technologie", ""))}
			for r in tr.get("sortie", {}):
				var par_nom: Dictionary = au_camp.get(r, {})
				au_camp[r] = par_nom
				if not par_nom.has(src["nom"]):
					par_nom[src["nom"]] = src
			var ev := str(tr.get("evenement", ""))
			if ev != "" and not _par_evenement.has(ev):
				_par_evenement[ev] = src
		# ce que le bâtiment donne de lui-même chaque jour (nasse, enclos, charrette)
		var cycle: Dictionary = cp.get("cycle_jour", {})
		for r in cycle.get("produit", {}):
			var par_nom: Dictionary = au_camp.get(r, {})
			au_camp[r] = par_nom
			par_nom[str(d.get("nom", id))] = {"objet": id, "nom": str(d.get("nom", id)), "action": "transformer",
				"lieux": ["camp"], "entree": cycle.get("consomme", {}), "chaque_jour": true}
	# les champs que l'on bêche et sème (scripts/champs.gd)
	var champs := Champs.sources()
	for r in champs:
		au_camp.get_or_add(r, {})[champs[r]["nom"]] = champs[r]
	var main: Array = Donnees.pistes.get("a_la_main", [])
	for r in vus:
		var liste: Array = vus[r].values()
		# ce qui se fait à la main d'abord (ramasser, cueillir), puis le plus répandu
		liste.sort_custom(func(a, b):
			var ma: bool = a["action"] in main
			var mb: bool = b["action"] in main
			if ma != mb:
				return ma
			return a["lieux"].size() > b["lieux"].size())
		_sources[r] = liste
	var forces: Dictionary = Donnees.pistes.get("ressources", {})
	for r in forces:
		if forces[r] is Dictionary and forces[r].has("lieux"):
			for s in _sources.get(r, []):
				s["lieux"] = forces[r]["lieux"].duplicate()
	for rec in Donnees.recettes:
		for r in rec.get("produit", {}):
			var l: Array = _sources.get(r, [])
			l.append({"recette": rec})
			_sources[r] = l
		var ev := str(rec.get("evenement", ""))
		if ev != "" and not _par_evenement.has(ev):
			_par_evenement[ev] = {"recette": rec}
	for r in au_camp:
		_sources[r] = _sources.get(r, []) + au_camp[r].values()
	# ce que seules les expéditions du règne rapportent (data/regne.json) : les grandes mines de l'ère moderne
	for x in Donnees.regne.get("expeditions", []):
		var src := {"objet": str(Donnees.pistes["objet_expedition"]), "nom": Langue.bas(str(x["nom"])), "action": "expedition", "lieux": [], "savoir": str(x.get("technologie", ""))}
		for b in x["butin"]:
			if _sources.get(b["id"], []).is_empty():
				_sources[b["id"]] = [src]
			if b.has("evenement") and not _par_evenement.has(b["evenement"]):
				_par_evenement[b["evenement"]] = src
	# et ce que rapportent les fusées (data/espace.json)
	for m in Donnees.espace.get("missions", []):
		var vol := {"objet": str(Donnees.espace["batiment"]), "nom": Langue.bas(str(m["nom"])), "action": "mission", "lieux": [], "savoir": str(m["technologie"])}
		for r in m.get("rapporte", {}).keys() + m.get("par_jour", {}).keys():
			if _sources.get(r, []).is_empty():
				_sources[r] = [vol]
		if not _par_evenement.has(m["evenement"]):
			_par_evenement[m["evenement"]] = vol
	var evs: Dictionary = Donnees.pistes.get("evenements", {})
	for ev in evs:
		var dit: Dictionary = evs[ev] if evs[ev] is Dictionary else {"objet": evs[ev]}
		var oid := str(dit["objet"])
		if Donnees.objets.has(oid) and not _par_evenement.has(ev):
			var d := _def(oid)
			_par_evenement[ev] = {"objet": oid, "nom": str(d.get("nom", oid)), "action": str(dit.get("action", d.get("action", ""))),
				"lieux": dit.get("lieux", Donnees.pistes.get("objets", {}).get(oid, d.get("biomes", []) + _uniques(lieux_regles.get(oid, []))))}
	# index non vide même sans aucune source (on ne recalcule pas à chaque appel)
	_sources[""] = []


## Définition telle que la carte la montre (rochers du décor : cassables comme des blocs).
static func _def(id: String) -> Dictionary:
	var d: Dictionary = Donnees.objets[id]
	var rm: Dictionary = Donnees.carte.get("rochers_minables", {})
	if str(d.get("categorie", "")) in rm.get("categories", []) and not d.has("action"):
		d = d.duplicate()
		d.merge(rm.get("modele", {}), true)
	return d


## Tout identifiant d'objet cité par la génération de la carte (faune, flancs, bords de l'eau…).
static func _relever_poses(v) -> void:
	if v is Dictionary:
		for k in v:
			if Donnees.objets.has(str(k)):
				_poses[str(k)] = true
			_relever_poses(v[k])
	elif v is Array:
		for x in v:
			_relever_poses(x)
	elif v is String and Donnees.objets.has(v):
		_poses[v] = true


static func _uniques(a: Array) -> Array:
	var res := []
	for x in a:
		if not (x in res):
			res.append(x)
	return res
