class_name TriRamassage
extends RefCounted
## Choix de ce que l'on ramasse (demande d'Axel, 23/12) : tout, ou une ou plusieurs ressources. Le choix
## est dans Etat.tri_ramassage (vide : tout), gardé avec la partie. Il règle le bouton main et la touche
## d'action, appuyés ou tenus ; toucher un objet lui-même le prend toujours. Les gestes concernés sont
## dans data/controles.json (« ramassage_continu.tri ») : cueillir, mais aussi abattre un arbre ou casser
## une roche ; chasser et pêcher restent libres. Les ressources sont rangées dans les chapitres du livre
## (data/livre.json, demande d'Axel du 23/12 au soir) : on coche une ressource, ou un chapitre entier,
## noté « chapitre:baies », qui vaut aussi pour ce qu'on y trouvera plus tard.

const CHAPITRE := "chapitre:"

static var _choix: Array = []      # toutes les ressources que ces gestes donnent
static var _rang: Dictionary = {}  # ressource -> son chapitre


static func gestes() -> Array:
	return Donnees.ramassage_continu.get("actions", ["ramasser", "cueillir"])


## Gestes que le choix peut retenir.
static func tries() -> Array:
	return Donnees.ramassage_continu.get("tri", gestes())


static func chapitre(res: String) -> String:
	if not _rang.has(res):
		_rang[res] = Repertoire.chapitre_de("ressources", res)
	return _rang[res]


## Ressources qu'un objet du monde donne par ces gestes, déduites des données.
static func choix() -> Array:
	if _choix.is_empty():
		for id in Donnees.objets:
			var d: Dictionary = Donnees.objets[id]
			if str(d.get("action", "")) in tries():
				for r in d.get("ressource", {}).keys() + d.get("entaille", {}).get("ressource", {}).keys():
					_ajouter(r)
				if d.has("minage"):
					_ajouter("pierre")
		if "miner" in tries():
			for mid in Donnees.minage.get("minerais", {}):
				for r in _du_minerai(mid, false):
					_ajouter(r)
	return _choix


static func _ajouter(r: String) -> void:
	if not (r in _choix):
		_choix.append(r)


## Ce qu'on tire d'un minerai : lui-même, et ce qu'en tirent les procédés (connus seulement, ou tous).
static func _du_minerai(mid: String, connus_seulement: bool) -> Array:
	var mi: Dictionary = Donnees.minage.get("minerais", {}).get(mid, {})
	var res := [str(mi.get("ressource", mid))]
	for pr in mi.get("procedes", []):
		if not connus_seulement or Technologies.etat(pr["technologie"]) in pr.get("etats", ["maitrisee"]):
			res.append(str(pr["produit"]))
	return res


## Parmi elles, celles que le joueur connaît déjà ou a choisies, par nom.
static func connus() -> Array:
	var res := choix().filter(func(r): return Etat.ressources_connues.has(r) or r in Etat.tri_ramassage)
	res.sort_custom(func(a, b): return Donnees.nom_ressource(a).naturalnocasecmp_to(Donnees.nom_ressource(b)) < 0)
	return res


## Le sommaire : les chapitres du livre qui ont de quoi choisir, avec leur « contenu ».
static func sommaire() -> Array:
	return Repertoire.chapitres("ressources", connus())


static func entier(c: String) -> bool:
	return CHAPITRE + c in Etat.tri_ramassage


static func pris(res: String) -> bool:
	return res in Etat.tri_ramassage or entier(chapitre(res))


static func tout() -> void:
	Etat.tri_ramassage.clear()


## Coche ou décoche une ressource. Dans un chapitre entier, les autres restent cochées une à une.
static func basculer(res: String) -> void:
	var c := chapitre(res)
	if entier(c):
		Etat.tri_ramassage.erase(CHAPITRE + c)
		Etat.tri_ramassage.append_array(connus().filter(func(r): return r != res and chapitre(r) == c))
	elif res in Etat.tri_ramassage:
		Etat.tri_ramassage.erase(res)
	else:
		Etat.tri_ramassage.append(res)


## Coche ou décoche un chapitre entier.
static func basculer_chapitre(c: String) -> void:
	var y_etait := entier(c)
	Etat.tri_ramassage = Etat.tri_ramassage.filter(func(r): return r != CHAPITRE + c and (str(r).begins_with(CHAPITRE) or chapitre(r) != c))
	if not y_etait:
		Etat.tri_ramassage.append(CHAPITRE + c)


## Le choix relu d'une sauvegarde ; une famille d'avant les chapitres (« baies ») devient le sien.
static func relire(liste: Array) -> Array:
	var res := []
	for r in liste:
		var id := str(r)
		if Donnees.ressources.has(id) and not (id in choix()):
			id = CHAPITRE + chapitre(id)
		var connu: bool = id in choix() or Donnees.livre["ressources"].any(func(c): return CHAPITRE + c["id"] == id)
		if connu and not (id in res):
			res.append(id)
	return res


## Image d'un choix : une ressource ou un chapitre.
static func icone(id: String) -> String:
	for c in Donnees.livre["ressources"]:
		if CHAPITRE + c["id"] == id:
			return str(c["icone"])
	return Donnees.icone_ressource(id)


static func actif() -> bool:
	return not Etat.tri_ramassage.is_empty()


## Ce que donnerait le geste sur cet objet. D'un arbre à résine, l'entaille puis le bois ; d'une roche,
## sa pierre et la veine que l'on voit.
static func _donne(o: Node) -> Array:
	if o.epuise:
		return o.def.get("epuisement", {}).get("restes", {}).get("ressource", {}).keys()
	var res: Array = o.def.get("ressource", {}).keys()
	if o.def.has("entaille") and o.entaillable():
		res += o.def["entaille"].get("ressource", {}).keys()
	if o.def.has("minage"):
		res.append("pierre")
		var mid := Minage.minerai(o)
		if mid != "":
			res += _du_minerai(mid, true)
	return res


## Vrai si le choix du joueur laisse cet objet de côté. Un objet qui donne plusieurs choses est pris
## dès que l'une d'elles est voulue.
static func ecarte(o: Node) -> bool:
	if Etat.tri_ramassage.is_empty() or Defrichage.vise(o) or not (str(o.def.get("action", "")) in tries()):
		return false
	var donne := _donne(o)
	return not donne.is_empty() and not donne.any(func(r): return pris(str(r)))
