extends Node
## Charge tout le contenu de jeu depuis data/ (JSON). Aucun contenu n'est écrit dans le code :
## ajouter un fichier JSON dans un dossier de catégorie suffit à ajouter du contenu.

const RACINE := "res://data/"

var palette: Dictionary = {}          # nom -> Color
var palette_brute: Dictionary = {}
var objets: Dictionary = {}           # id -> définition
var personnage: Dictionary = {}
var recettes: Array = []
var ressources: Dictionary = {}
var technologies: Array = []          # ordre de déclaration
var technologies_par_id: Dictionary = {}
var branches: Dictionary = {}
var ages: Array = []                   # âges du jeu, dans l'ordre (onglets de l'arbre)          # branches de l'arbre des savoirs (data/technologies/branches.json)
var segments: Array = []
var segments_par_id: Dictionary = {}
var fonds: Dictionary = {}            # ciel, couches, brume
var biomes: Dictionary = {}
var generation: Dictionary = {}
var peuplement: Array = []
var cadrage: Array = []
var traces: Dictionary = {}
var besoins: Array = []
var population: Dictionary = {}
var controles: Dictionary = {}
var climat: Dictionary = {}
var ambiance: Dictionary = {}
var meteo: Dictionary = {}          # data/meteo.json
var saisons: Dictionary = {}        # data/saisons.json       # cycle du jour, lucioles (data/ambiance/)         # effets de la chaleur et du froid sur les besoins
var erreurs: Array = []


func _ready() -> void:
	charger()
	for e in erreurs:
		push_error(e)


func charger() -> void:
	erreurs.clear()
	palette_brute = _lire(RACINE + "palettes/prehistoire.json")
	palette.clear()
	for nom in palette_brute.get("couleurs", {}):
		palette[nom] = Color.html("#" + palette_brute["couleurs"][nom])

	objets.clear()
	for d in _lire_dossier("objets"):
		for o in d.get("objets", []):
			objets[o["id"]] = o
		if d.has("personnage"):
			personnage = d["personnage"]

	recettes.clear()
	for d in _lire_dossier("recettes"):
		recettes.append_array(d.get("recettes", []))

	ressources.clear()
	for d in _lire_dossier("ressources"):
		ressources.merge(d.get("ressources", {}))

	technologies.clear()
	technologies_par_id.clear()
	branches.clear()
	ages.clear()
	for d in _lire_dossier("technologies"):
		branches.merge(d.get("branches", {}))
		ages.append_array(d.get("ages", []))
		for t in d.get("technologies", []):
			technologies.append(t)
			technologies_par_id[t["id"]] = t

	segments.clear()
	segments_par_id.clear()
	for d in _lire_dossier("fonds"):
		for s in d.get("segments", []):
			segments.append(s)
			segments_par_id[s["id"]] = s
		for cle in ["ciel", "couches", "brume_jointure_px"]:
			if d.has(cle):
				fonds[cle] = d[cle]

	biomes = _lire(RACINE + "biomes/prehistoire.json")
	generation = _lire(RACINE + "monde/generation.json")
	peuplement.clear()
	cadrage.clear()
	for d in _lire_dossier("peuplement"):
		peuplement.append_array(d.get("regles", []))
		cadrage.append_array(d.get("cadrage", []))
	_resoudre_categories()
	traces.clear()
	for d in _lire_dossier("traces"):
		traces.merge(d.get("traces", {}))
	var b := _lire(RACINE + "besoins.json")
	besoins = b.get("besoins", [])
	climat = b.get("climat", {})
	population = _lire(RACINE + "population.json")
	ambiance = _lire(RACINE + "ambiance/prehistoire.json")
	saisons = _lire(RACINE + "saisons.json")
	meteo = _lire(RACINE + "meteo.json")
	controles = _lire(RACINE + "controles.json").get("actions", {})
	_installer_controles()


## Bibliothèque : une règle de peuplement peut demander une catégorie (« categorie »: "rocher")
## au lieu d'un objet. Elle est remplacée ici par toutes les variantes de cette catégorie qui
## conviennent à au moins un biome de la règle, le poids étant partagé entre elles.
func _resoudre_categories() -> void:
	for r in peuplement + cadrage:
		var liste := []
		for e in r.get("objets", []):
			if not e.has("categorie"):
				liste.append(e)
				continue
			var variantes := []
			for id in objets:
				var o: Dictionary = objets[id]
				if o.get("categorie", "") != e["categorie"]:
					continue
				var ok: bool = not o.has("biomes")
				# « biomes_variantes » : biomes dont on prend les variantes (sinon ceux de la règle),
				# pour qu'une transition vers la savane ne pioche que des plantes de savane
				for b in r.get("biomes_variantes", r.get("biomes", [])):
					if b in o.get("biomes", []):
						ok = true
				if ok:
					variantes.append(id)
			if variantes.is_empty():
				erreurs.append("peuplement : aucune variante « %s » pour %s" % [e["categorie"], r.get("biomes", [])])
			variantes.sort()
			for id in variantes:
				liste.append({"id": id, "poids": float(e["poids"]) / variantes.size()})
		r["objets"] = liste


func couleur(nom: String) -> Color:
	return palette.get(nom, Color.MAGENTA)


func nom_ressource(id: String) -> String:
	return ressources.get(id, {}).get("nom", id)


func texte_cout(cout: Dictionary) -> String:
	var parties := []
	for id in cout:
		parties.append("%d %s" % [cout[id], nom_ressource(id)])
	return ", ".join(parties)


func lire_fiche(chemin: String) -> String:
	var f := FileAccess.open(RACINE + chemin, FileAccess.READ)
	if f == null:
		return "Fiche introuvable : " + chemin
	return f.get_as_text()


func texture(chemin: String) -> Texture2D:
	var t = load("res://assets/" + chemin)
	if t == null:
		erreurs.append("Texture introuvable : " + chemin)
	return t


func _installer_controles() -> void:
	for action in controles:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action)
		for touche in controles[action]:
			var ev := InputEventKey.new()
			ev.keycode = OS.find_keycode_from_string(touche)
			InputMap.action_add_event(action, ev)


func _lire_dossier(categorie: String) -> Array:
	var res := []
	var dir := DirAccess.open(RACINE + categorie)
	if dir == null:
		erreurs.append("Dossier introuvable : " + categorie)
		return res
	var fichiers := Array(dir.get_files())
	fichiers.sort()
	for f in fichiers:
		if f.ends_with(".json"):
			res.append(_lire(RACINE + categorie + "/" + f))
	return res


func _lire(chemin: String) -> Dictionary:
	var f := FileAccess.open(chemin, FileAccess.READ)
	if f == null:
		erreurs.append("Fichier introuvable : " + chemin)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		erreurs.append("JSON invalide : " + chemin)
		return {}
	return d
