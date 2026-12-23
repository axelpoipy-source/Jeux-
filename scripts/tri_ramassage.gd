class_name TriRamassage
extends RefCounted
## Choix de ce que l'on ramasse (demande d'Axel, 23/12) : tout, ou une ou plusieurs ressources. Le choix
## est dans Etat.tri_ramassage (vide : tout), gardé avec la partie. Il règle le bouton main et la touche
## d'action, appuyés ou tenus ; toucher un objet lui-même le prend toujours. Les gestes concernés sont
## ceux du ramassage continu (data/controles.json). Les aliments d'une même famille (mûres, framboises…)
## se choisissent ensemble : leur choix est l'id de la famille (« baies »).

static var _choix: Array = []      # tout ce qu'on peut choisir : ressources et familles qui se ramassent
static var _vivres: Dictionary = {}  # celles qui se mangent


static func gestes() -> Array:
	return Donnees.ramassage_continu.get("actions", ["ramasser", "cueillir"])


## Ce qui se choisit d'un coup : la famille d'un aliment, sinon la ressource elle-même.
static func groupe(res: String) -> String:
	var f := Donnees.famille(res)
	return f if f != "" else res


## Ressources et familles qu'un objet du monde donne à la main, déduites des données.
static func choix() -> Array:
	if _choix.is_empty():
		for id in Donnees.objets:
			var d: Dictionary = Donnees.objets[id]
			if str(d.get("action", "")) in gestes():
				for r in d.get("ressource", {}):
					if not (groupe(r) in _choix):
						_choix.append(groupe(r))
					if Donnees.famille(r) != "" or Donnees.ressources.get(r, {}).has("aliment"):
						_vivres[groupe(r)] = true
	return _choix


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


## Vrai si le choix du joueur laisse cet objet de côté. Un objet qui donne plusieurs choses est pris
## dès que l'une d'elles est voulue ; un ballot posé à terre compte pour ce qu'il contient.
static func ecarte(o: Node) -> bool:
	if Etat.tri_ramassage.is_empty() or not (str(o.def.get("action", "")) in gestes()):
		return false
	var donne: Dictionary = o.contenu if not o.contenu.is_empty() else o.def.get("ressource", {})
	return not donne.is_empty() and not donne.keys().any(func(r): return groupe(str(r)) in Etat.tri_ramassage)
