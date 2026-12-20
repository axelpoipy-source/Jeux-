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
		return "atelier"
	var verbe := str(Donnees.pistes.get("verbes", {}).get(source.get("action", ""), source.get("action", "")))
	var morceaux := [verbe, str(source.get("nom", ""))]
	var l := lieux(source)
	if l != "":
		morceaux.append(l)
	return " · ".join(morceaux.filter(func(m): return m != ""))


## Ce qu'un savoir demande de chercher, dans l'ordre où le joueur en a besoin :
## entrevu -> les ressources de son coût ; en apprentissage -> ses objectifs (objet à trouver ou
## recette à faire, avec ses ingrédients) ; maîtrisé -> les recettes qu'il ouvre.
## Entrée : {"ressource": id, "quantite": n} ou {"objectif": dict, "source": dict} ou {"recette": dict}.
static func pour_savoir(id: String) -> Array:
	var t: Dictionary = Donnees.technologies_par_id.get(id, {})
	if t.is_empty():
		return []
	var etat := Technologies.etat(id)
	var res := []
	var app: Dictionary = t.get("apprentissage", {})
	if etat == Technologies.ECLAIREE:
		var cout: Dictionary = app.get("cout", {})
		for r in cout:
			res.append({"ressource": r, "quantite": int(cout[r])})
	elif etat == Technologies.EN_APPRENTISSAGE:
		var e: Dictionary = Technologies.etats.get(id, {})
		for o in app.get("objectifs", []):
			if int(e.get("progression", {}).get(o["id"], 0)) >= int(o["quantite"]):
				continue
			res.append({"objectif": o, "source": source_evenement(str(o["evenement"])),
				"fait": int(e.get("progression", {}).get(o["id"], 0))})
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
			_poses[id] = true
			lieux_regles[id] = lieux_regles.get(id, []) + r.get("biomes", [])
	for id in Donnees.carte.get("peuplement", {}).get("exclus", []):
		_poses.erase(id)
	var en_plus: Dictionary = Donnees.pistes.get("objets", {})
	var vus := {}   # ressource -> {nom: source}
	for id in Donnees.objets:
		var d := _def(id)
		if not _poses.has(id) or not d.has("action"):
			continue
		var lx: Array = en_plus.get(id, d.get("biomes", []) + lieux_regles.get(id, []))
		var donne := {}
		for r in d.get("ressource", {}):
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
		var ev := str(d.get("evenement", ""))
		if ev != "" and not _par_evenement.has(ev):
			_par_evenement[ev] = {"objet": id, "nom": nom, "action": str(d.get("action", "")), "lieux": _uniques(lx)}
	# ateliers du camp (four du fondeur, foyer…) : ce qu'ils transforment ; montrés après les recettes
	# de l'atelier (on taille un éclat à la main avant d'avoir une aire de taille)
	var au_camp := {}
	for id in Donnees.objets:
		var d: Dictionary = Donnees.objets[id]
		var cp = d.get("camp", {})
		if not (cp is Dictionary):
			continue
		for tr in cp.get("transformations", []):
			var src := {"objet": id, "nom": str(d.get("nom", id)), "action": "transformer", "lieux": ["camp"], "entree": tr.get("entree", {})}
			for r in tr.get("sortie", {}):
				var par_nom: Dictionary = au_camp.get(r, {})
				au_camp[r] = par_nom
				if not par_nom.has(src["nom"]):
					par_nom[src["nom"]] = src
			var ev := str(tr.get("evenement", ""))
			if ev != "" and not _par_evenement.has(ev):
				_par_evenement[ev] = src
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
	var evs: Dictionary = Donnees.pistes.get("evenements", {})
	for ev in evs:
		var oid := str(evs[ev])
		if Donnees.objets.has(oid) and not _par_evenement.has(ev):
			var d := _def(oid)
			_par_evenement[ev] = {"objet": oid, "nom": str(d.get("nom", oid)), "action": str(d.get("action", "")),
				"lieux": Donnees.pistes.get("objets", {}).get(oid, d.get("biomes", []))}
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
