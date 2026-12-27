class_name TenuesEpoque
extends RefCounted
## Une tenue par époque (data/tenues_epoque.json) : peaux de la préhistoire, laine et lin tissés du
## bronze, carreaux et braies du fer, drapés de l'Antiquité classique, cottes du Moyen Âge. Ce que
## l'on porte (léger ou chaud) choisit la coupe ; les feuilles d'époque ont le découpage de celles
## d'origine, donc les mêmes gestes, la même main et le même sommeil.

const DOSSIER := "sprites/epoques/"

static var _motif: RegEx = null


static func conf() -> Dictionary:
	return Donnees.tenues_epoque


## L'époque dont le joueur et les siens portent l'habit ("" : la préhistoire).
static func actuelle() -> String:
	if Etat.creatif:
		var c: Dictionary = conf()["creatif"]
		return str(c.get(str(Etat.monde_creatif.get("epoque", "")), c["*"]))
	var res := ""
	for e in conf()["epoques"]:
		if Technologies.etat(e["savoir"]) == Technologies.MAITRISEE:
			res = e["id"]
	return res


## L'époque du dessin d'un vêtement : la sienne s'il en a une (« habits »), sinon celle qu'on vit.
static func de_l_habit(tenue: String, epoque: String) -> String:
	return str(conf().get("habits", {}).get(tenue, {}).get("epoque", epoque))


## Ce qu'une personne de cette époque a sur la tête sans qu'on le lui fabrique ("" : rien), toujours pareil
## pour la même personne (critique du 24/12, remarque 13).
## « homme » : une coiffe que les femmes de ce temps ne portent pas.
static func coiffe(epoque: String, qui: int, femme := false) -> String:
	for e in conf()["epoques"]:
		if e["id"] != epoque:
			continue
		var choix: Array = e.get("coiffes", []).filter(func(c): return not (femme and c.get("homme", false))) \
			.filter(func(c): return not c.has("savoir") or Technologies.etat(str(c["savoir"])) == Technologies.MAITRISEE)
		var total := 0
		for c in choix:
			total += int(c["poids"])
		if total == 0:
			return ""
		var n := absi(hash(["coiffe", qui])) % total
		for c in choix:
			n -= int(c["poids"])
			if n < 0:
				return str(c["id"])
	return ""


## Le dessin d'une personne (« tenues » d'une variante de data/population.json) portant « tenue ».
static func choisir(tenues: Dictionary, tenue: String, epoque: String) -> Dictionary:
	epoque = de_l_habit(tenue, epoque)
	if epoque == "" or not tenues.has("vetement_leger"):
		return tenues.get(tenue, tenues[""])
	var c := coupe(tenue)
	return habiller(tenues[conf()["origines"][c]], epoque, c)


static func coupe(tenue: String) -> String:
	return str(conf()["coupes"].get(tenue, "leger"))


## La même déclaration de sprite, avec les feuilles de cette époque et de cette coupe.
static func habiller(decl: Dictionary, epoque: String, c: String) -> Dictionary:
	if epoque == "" or not est_une_personne(str(decl.get("feuille", ""))):
		return decl
	var d := decl.duplicate(true)
	d["feuille"] = _feuille(d["feuille"], epoque, c)
	for v in d.get("directions", {}).values():
		if v.has("feuille"):
			v["feuille"] = _feuille(v["feuille"], epoque, c)
	return d


static func est_une_personne(feuille: String) -> bool:
	return _lire(feuille) != null


## La coupe du vêtement que montre une feuille d'origine.
static func coupe_de(feuille: String) -> String:
	var m := _lire(feuille)
	return coupe(m.get_string(2).trim_prefix("_")) if m else "leger"


static func _lire(feuille: String) -> RegExMatch:
	if _motif == null:
		_motif = RegEx.create_from_string("^sprites/(heros_pl|tribu_pl_homme|tribu_pl_femme|tribu_pl_enfant)(_cape_fourrure|_vetement_chaud|_vetement_leger)?(_face|_dos)?\\.png$")
	return _motif.search(feuille)


static func _feuille(feuille: String, epoque: String, c: String) -> String:
	var m := _lire(feuille)
	return "%s%s_%s_%s%s.png" % [DOSSIER, m.get_string(1), epoque, c, m.get_string(3)] if m else feuille


## La feuille d'origine dont celle-ci a le découpage : ses mains et ses attitudes y sont relevées
## (data/outils_en_main.json).
static func origine(feuille: String) -> String:
	if not feuille.begins_with(DOSSIER):
		return feuille
	for e in conf()["epoques"]:
		for c in conf()["origines"]:
			feuille = feuille.replace("_%s_%s" % [e["id"], c], "_" + str(conf()["origines"][c]))
	return feuille.replace(DOSSIER, "sprites/")


## Le dormeur de cette feuille : [personne, ligne], comme data/sommeil.json « gens ».
static func dormeur(feuille: String) -> Array:
	if not feuille.begins_with(DOSSIER):
		return Donnees.sommeil.get("gens", {}).get(feuille, [])
	var nom := feuille.trim_prefix(DOSSIER).trim_suffix(".png")
	var coupes: Array = conf()["origines"].keys()
	for i in coupes.size():
		if nom.ends_with("_" + coupes[i]):
			return [nom.trim_suffix("_" + coupes[i]), i]
	return []


## La teinture de quelqu'un : celle de l'habit qu'il porte (« habits »), celle du vêtement choisi par le
## joueur, sinon une par personne.
static func teinture(vetement: String, qui: int) -> Dictionary:
	var h: Dictionary = conf().get("habits", {}).get(vetement, {})
	if h.has("teinture"):
		return h["teinture"]
	var t: Dictionary = conf()["teintures"]
	return t[vetement] if t.has(vetement) else t.values()[absi(hash(["teinture", qui])) % t.size()]
