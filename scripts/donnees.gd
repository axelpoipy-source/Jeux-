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
	for d in _lire_dossier("technologies"):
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
	traces.clear()
	for d in _lire_dossier("traces"):
		traces.merge(d.get("traces", {}))
	besoins = _lire(RACINE + "besoins.json").get("besoins", [])
	population = _lire(RACINE + "population.json")
	controles = _lire(RACINE + "controles.json").get("actions", {})
	_installer_controles()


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
