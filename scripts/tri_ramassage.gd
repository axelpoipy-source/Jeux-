class_name TriRamassage
extends RefCounted
## Choix de ce que l'on ramasse (demande d'Axel, 23/12) : tout, ou une ou plusieurs ressources. Le choix
## est dans Etat.tri_ramassage (vide : tout), gardé avec la partie. Il règle le bouton main et la touche
## d'action, appuyés ou tenus ; toucher un objet lui-même le prend toujours. Les gestes concernés sont
## dans data/controles.json (« ramassage_continu.tri ») : cueillir, mais aussi abattre un arbre ou casser
## une roche ; chasser et pêcher restent libres. Les aliments d'une même famille (mûres, framboises…)
## se choisissent ensemble : leur choix est l'id de la famille (« baies »).

static var _choix: Array = []      # tout ce qu'on peut choisir : ressources et familles qui se ramassent
static var _vivres: Dictionary = {}  # celles qui se mangent


static func gestes() -> Array:
	return Donnees.ramassage_continu.get("actions", ["ramasser", "cueillir"])


## Gestes que le choix peut retenir.
static func tries() -> Array:
	return Donnees.ramassage_continu.get("tri", gestes())


## Ce qui se choisit d'un coup : la famille d'un aliment, sinon la ressource elle-même.
static func groupe(res: String) -> String:
	var f := Donnees.famille(res)
	return f if f != "" else res


## Ressources et familles qu'un objet du monde donne par ces gestes, déduites des données.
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
	if not (groupe(r) in _choix):
		_choix.append(groupe(r))
	if Donnees.famille(r) != "" or Donnees.ressources.get(r, {}).has("aliment"):
		_vivres[groupe(r)] = true


## Ce qu'on tire d'un minerai : lui-même, et ce qu'en tirent les procédés (connus seulement, ou tous).
static func _du_minerai(mid: String, connus_seulement: bool) -> Array:
	var mi: Dictionary = Donnees.minage.get("minerais", {}).get(mid, {})
	var res := [str(mi.get("ressource", mid))]
	for pr in mi.get("procedes", []):
		if not connus_seulement or Technologies.etat(pr["technologie"]) in pr.get("etats", ["maitrisee"]):
			res.append(str(pr["produit"]))
	return res


## Parmi elles, celles que le joueur connaît déjà ou a choisies : matériaux d'abord, puis vivres.
static func connus() -> Array:
	var vus := {}
	for r in Etat.ressources_connues:
		vus[groupe(str(r))] = true
	var res := choix().filter(func(g): return vus.has(g) or g in Etat.tri_ramassage)
	res.sort_custom(func(a, b):
		var va := _vivres.has(a)
		var vb := _vivres.has(b)
		return Donnees.nom_ressource(a) < Donnees.nom_ressource(b) if va == vb else vb)
	return res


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
	return not donne.is_empty() and not donne.any(func(r): return groupe(str(r)) in Etat.tri_ramassage)
