class_name EffetsCiel
## Ce que font vraiment la saison, le temps et le froid (demande d'Axel, 22/12 : « des logos là-haut,
## mais je ne sais pas ce que ça fait »). Un nom puis un effet par ligne. Rien n'est écrit à la main :
## les effets se lisent dans data/saisons.json, meteo.json, besoins.json et les plantes, les mots dans
## besoins.json « effets_du_ciel ».

static var _parts: Dictionary = {}     # part des plantes à récolter, par saison


static func saison() -> String:
	var s: Dictionary = Etat.saison()
	var l := [str(s.get("nom", ""))]
	var part := part_a_cueillir(str(s.get("id", "")))
	for c in _mots().get("cueillette", []):
		if part <= float(c["jusqua"]):
			l.append(str(c["texte"]))
			break
	var texte := _dire(l + _climat(s.get("climat", {})) + _marche(s))
	var apres: Dictionary = Etat.saison_suivante()
	var mots: Dictionary = _mots().get("saison_suivante", {})
	if apres.is_empty() or mots.is_empty():
		return texte
	var j := int(apres["dans_jours"])
	return texte + "\n" + (str(mots["demain"]) % apres["nom"] if j <= 1 else str(mots["jours"]) % [apres["nom"], j])


static func temps(m: Dictionary) -> String:
	var l := [str(m.get("nom", ""))] + _climat(m.get("climat", {})) + _marche(m)
	if float(m.get("usure_feu", 1.0)) > 1.0:
		l.append(str(_mots().get("usure_feu", "")))
	if m.has("foudre") and Etat.jour >= int(m["foudre"].get("jour_min", 0)):
		l.append(str(_mots().get("foudre", "")))
	return _dire(l)


## Sous le flocon ou le soleil : ce que ressent ce membre, vêtements et abri compris.
static func ressenti(m: Dictionary, type: String) -> String:
	var mots: Dictionary = _mots().get("climat", {}).get(type, {})
	var l := [str(mots.get("ressenti", "")), str(mots.get("subit", ""))]
	var degats: Dictionary = Donnees.climat.get(type, {}).get("degats", {})
	if not degats.is_empty() and Etat.exposition(m, type) >= int(degats.get("des_niveau", 2)):
		l.append(str(mots.get("degats", "")))
	l.append(str(mots.get("remede", "")))
	return _dire(l)


static func rechauffe() -> String:
	return _dire(_mots().get("rechauffe", []))


## Part (0 à 1) des plantes à saison qui donnent quelque chose pendant celle-ci.
static func part_a_cueillir(id: String) -> float:
	if not _parts.has(id):
		var toutes := 0
		var bonnes := 0
		for o in Donnees.objets.values():
			if o.has("saisons_recolte"):
				toutes += 1
				bonnes += int(id in o["saisons_recolte"])
		_parts[id] = float(bonnes) / maxi(1, toutes)
	return _parts[id]


static func _mots() -> Dictionary:
	return Donnees.effets_du_ciel


## Le froid d'un hiver ne pèse pas dans un désert brûlant : on ne dit « donne faim » que si le climat
## d'ici, tout compris, est bien froid.
static func _climat(ajout: Dictionary) -> Array:
	var ici: Dictionary = Etat.climat_compose(Etat.biome_ici)
	var l := []
	for type in ajout:
		var cle := "ajoute"
		if int(ici.get(type, 0)) > 0:
			cle = "tribu" if Etat.gestion_tribu else "subit"
		l.append(str(_mots().get("climat", {}).get(type, {}).get(cle, "")))
	return l


static func _marche(d: Dictionary) -> Array:
	return [str(_mots().get("vitesse", ""))] if float(d.get("vitesse", 1.0)) < 1.0 else []


static func _dire(l: Array) -> String:
	if l.size() == 1:
		l.append(str(_mots().get("rien", "")))
	return "\n".join(l.filter(func(t): return t != ""))
