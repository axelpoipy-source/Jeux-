class_name Apparence
extends RefCounted
## Apparence choisie par le joueur pour son personnage (data/apparence.json) : silhouette, peau,
## cheveux, vêtement, nom. Rangée dans le membre (« apparence » : {peau, cheveux, vetement}) et
## appliquée par un matériau qui remplace les couleurs du dessin, quelle que soit la tenue portée.

const SHADER := preload("res://assets/shaders/apparence.gdshader")


static func donnees() -> Dictionary:
	return Donnees.apparence


static func silhouette(id: String) -> Dictionary:
	for s in donnees()["silhouettes"]:
		if s["id"] == id:
			return s
	return donnees()["silhouettes"][0]


## Au féminin ? (pour accorder « est morte de soif »)
static func est_femme(m: Dictionary) -> bool:
	return silhouette_de_variante(int(m.get("variante", 0))).get("genre", "") == "femme"


static func silhouette_de_variante(variante: int) -> Dictionary:
	for s in donnees()["silhouettes"]:
		if int(s["variante"]) == variante:
			return s
	return {}


static func choix(trait_: String, id: String) -> Dictionary:
	for r in donnees()["rangees"]:
		if r["trait"] == trait_:
			for c in r["choix"]:
				if c["id"] == id:
					return c
	return {}


## Le personnage d'origine : première silhouette, teintes de son dessin.
static func par_defaut() -> Dictionary:
	var s: Dictionary = donnees()["silhouettes"][0]
	return completer({"silhouette": s["id"]})


## Remplit ce qui manque et écarte ce qui n'existe plus dans les données (choix gardé d'une partie à
## l'autre, d'une version du jeu à l'autre).
static func completer(p: Dictionary) -> Dictionary:
	var s := silhouette(str(p.get("silhouette", "")))
	var r := {"silhouette": s["id"], "nom": str(p.get("nom", "")).strip_edges().left(int(donnees().get("nom_max", 12)))}
	for rangee in donnees()["rangees"]:
		var t: String = rangee["trait"]
		var id := str(p.get(t, ""))
		r[t] = id if not choix(t, id).is_empty() else str(s["defaut"][t])
	return r


static func au_hasard(rng: RandomNumberGenerator) -> Dictionary:
	var sils: Array = donnees()["silhouettes"]
	var p := {"silhouette": sils[rng.randi_range(0, sils.size() - 1)]["id"]}
	for r in donnees()["rangees"]:
		p[r["trait"]] = r["choix"][rng.randi_range(0, r["choix"].size() - 1)]["id"]
	p["nom"] = nom_au_hasard(rng)
	return completer(p)


static func nom_au_hasard(rng: RandomNumberGenerator, sauf := "") -> String:
	var noms: Array = Donnees.population["noms"].filter(func(n): return n != sauf)
	return noms[rng.randi_range(0, noms.size() - 1)]


## Donne au membre m (le fondateur) la personne p choisie.
static func donner(m: Dictionary, p: Dictionary) -> void:
	p = completer(p)
	m["variante"] = int(silhouette(p["silhouette"])["variante"])
	if p["nom"] != "":
		m["nom"] = p["nom"]
	var a := {}
	for r in donnees()["rangees"]:
		a[r["trait"]] = p[r["trait"]]
	m["apparence"] = a


## La personne (silhouette, traits, nom) que montre le membre m : l'inverse de donner().
static func de_membre(m: Dictionary) -> Dictionary:
	var p: Dictionary = m.get("apparence", {}).duplicate()
	p["silhouette"] = str(silhouette_de_variante(int(m.get("variante", 0))).get("id", ""))
	p["nom"] = str(m.get("nom", ""))
	return completer(p)


## Couleurs à remplacer pour ces traits : [de, vers], vides si le dessin garde ses teintes.
static func couleurs(variante: int, traits: Dictionary) -> Array:
	var de := PackedVector3Array()
	var vers := PackedVector3Array()
	var sources: Dictionary = donnees()["sources"]
	var s := silhouette_de_variante(variante)
	for t in sources:
		var c := choix(t, str(traits.get(t, "")))
		if c.is_empty() or c.get("origine", false) or (t == "cheveux" and s.get("cheveux_origine", "") == c["id"]):
			continue
		var paliers: Array = sources[t]
		for k in paliers.size():
			var v := Color(str(c["teintes"][mini(k, c["teintes"].size() - 1)]))
			for h in paliers[k]:
				var d := Color(str(h))
				if t == "cheveux":
					d.b8 += 1      # teinte réservée aux cheveux (outils/pixellab/cles_apparence.py)
				de.append(Vector3(d.r, d.g, d.b))
				vers.append(Vector3(v.r, v.g, v.b))
	return [de, vers]


## Matériau du personnage, ou null s'il garde les couleurs de son dessin.
static func materiau(variante: int, traits: Dictionary) -> ShaderMaterial:
	if traits.is_empty():
		return null
	var c := couleurs(variante, traits)
	if c[0].is_empty():
		return null
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("de", c[0])
	m.set_shader_parameter("vers", c[1])
	m.set_shader_parameter("nombre", c[0].size())
	return m


## Le personnage p animé, pour l'écran de création et le chargement.
static func sprite(p: Dictionary) -> AnimatedSprite2D:
	var v := int(silhouette(p["silhouette"])["variante"])
	var sp := FabriqueSprites.creer(Donnees.population["variantes"][v]["tenues"][""])
	sp.material = materiau(v, p)
	return sp


## Le membre m animé, vêtu de tenue (id de ressource, "" sans vêtement), pour la fenêtre du sac.
static func sprite_membre(m: Dictionary, tenue: String, adulte: bool) -> AnimatedSprite2D:
	var pop: Dictionary = Donnees.population
	var v: Dictionary = pop["variantes"][int(m["variante"]) % pop["variantes"].size()] if adulte else pop["variante_enfant"]
	var sp := FabriqueSprites.creer(v["tenues"].get(tenue, v["tenues"][""]))
	if adulte:
		sp.material = materiau(int(m["variante"]), m.get("apparence", {}))
	return sp
