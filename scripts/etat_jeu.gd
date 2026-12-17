extends Node
## État de la partie : graine, stock du camp, membres de la tribu et leurs besoins, temps de jeu,
## bus d'événements. Les règles (besoins, aliments, population) viennent toutes de Donnees.

signal evenement(id: String)
signal inventaire_change
signal besoins_change
signal message(texte: String)
signal membre_arrive(id: int)
signal membre_mort(id: int, cause: String)
signal mort(cause: String)        # la tribu entière s'est éteinte

const FICHIER_SAUVEGARDE := "user://sauvegarde.json"
const VERSION_SAUVEGARDE := 2

var graine: int = 0
var temps_jeu: float = 0.0
var inventaire: Dictionary = {}
var membres: Array = []           # {id, nom, naissance, variante, besoins{}, manque{}}
var prochain_id := 1
var vivant := true
var en_cours := false
var _attente_naissance := 0.0
var _rng := RandomNumberGenerator.new()


func nouvelle_partie(g: int) -> void:
	graine = g
	temps_jeu = 0.0
	inventaire.clear()
	membres.clear()
	prochain_id = 1
	_attente_naissance = 0.0
	vivant = true
	en_cours = true
	ajouter_membre(-1)
	inventaire_change.emit()
	besoins_change.emit()


static func graine_neuve() -> int:
	# La graine est tirée de l'horloge puis enregistrée dans la sauvegarde : tout le reste en dérive.
	return abs(hash([Time.get_unix_time_from_system(), Time.get_ticks_usec()])) % 1000000000


func _pop() -> Dictionary:
	return Donnees.population


## age : -1 = adulte d'âge de départ (tiré par la graine), 0 = nouveau-né.
func ajouter_membre(age: float) -> int:
	var p := _pop()
	_rng.seed = hash([graine, "membre", prochain_id])
	if age < 0.0:
		age = _rng.randi_range(int(p["age_depart"][0]), int(p["age_depart"][1]))
	var noms: Array = p["noms"]
	var m := {
		"id": prochain_id,
		"nom": noms[_rng.randi_range(0, noms.size() - 1)],
		"naissance": temps_jeu - age * float(p["duree_annee_s"]),
		"variante": _rng.randi_range(0, p["variantes"].size() - 1),
		"besoins": {},
		"manque": {},
	}
	for b in Donnees.besoins:
		m["besoins"][b["id"]] = float(b["depart"])
		m["manque"][b["id"]] = 0.0
	prochain_id += 1
	membres.append(m)
	membre_arrive.emit(m["id"])
	return m["id"]


func membre(id: int) -> Dictionary:
	for m in membres:
		if m["id"] == id:
			return m
	return {}


func age(m: Dictionary) -> float:
	return (temps_jeu - float(m["naissance"])) / float(_pop()["duree_annee_s"])


func est_adulte(m: Dictionary) -> bool:
	return age(m) >= float(_pop()["age_adulte"])


func moyenne_besoins() -> float:
	if membres.is_empty():
		return 0.0
	var s := 0.0
	var n := 0
	for m in membres:
		for b in Donnees.besoins:
			s += m["besoins"][b["id"]] / float(b["max"]) * 100.0
			n += 1
	return s / n


func _process(delta: float) -> void:
	if not en_cours or not vivant:
		return
	temps_jeu += delta
	for m in membres.duplicate():
		for b in Donnees.besoins:
			var id: String = b["id"]
			m["besoins"][id] = max(0.0, m["besoins"][id] - float(b["baisse_par_s"]) * delta)
			if m["besoins"][id] <= 0.0:
				m["manque"][id] += delta
				if m["manque"][id] >= float(b["delai_mortel_s"]):
					_mourir(m, b["nom"].to_lower())
					break
			else:
				m["manque"][id] = 0.0
	_naissances(delta)
	besoins_change.emit()


func _naissances(delta: float) -> void:
	var n: Dictionary = _pop()["naissance"]
	var parents := 0
	for m in membres:
		if est_adulte(m) and age(m) <= float(n["age_max_parent"]):
			parents += 1
	if parents >= int(n["adultes_min"]) and moyenne_besoins() >= float(n["besoins_min"]):
		_attente_naissance += delta
		if _attente_naissance >= float(n["duree_s"]):
			_attente_naissance = 0.0
			var id := ajouter_membre(0.0)
			dire("Une naissance ! %s agrandit la tribu." % membre(id)["nom"])
			signaler("naissance")
	else:
		_attente_naissance = 0.0


func _mourir(m: Dictionary, cause: String) -> void:
	membres.erase(m)
	membre_mort.emit(m["id"], cause)
	dire("%s est mort de manque de %s." % [m["nom"], cause])
	signaler("deces")
	if membres.is_empty():
		vivant = false
		mort.emit(cause)


func signaler(id: String) -> void:
	evenement.emit(id)


func dire(texte: String) -> void:
	message.emit(texte)


# ------------------------------------------------------------------ stock
func quantite(id: String) -> int:
	return int(inventaire.get(id, 0))


func possede(cout: Dictionary) -> bool:
	for id in cout:
		if quantite(id) < int(cout[id]):
			return false
	return true


func manquants(cout: Dictionary) -> String:
	var m := {}
	for id in cout:
		if quantite(id) < int(cout[id]):
			m[id] = int(cout[id]) - quantite(id)
	return Donnees.texte_cout(m)


func retirer(cout: Dictionary) -> bool:
	if not possede(cout):
		return false
	for id in cout:
		inventaire[id] = quantite(id) - int(cout[id])
		if inventaire[id] <= 0:
			inventaire.erase(id)
	inventaire_change.emit()
	return true


func ajouter(gain: Dictionary) -> void:
	for id in gain:
		inventaire[id] = quantite(id) + int(gain[id])
	inventaire_change.emit()


func appliquer_besoins(effet: Dictionary, membre_id: int) -> void:
	var m := membre(membre_id)
	if m.is_empty():
		return
	for b in Donnees.besoins:
		var id: String = b["id"]
		if effet.has(id):
			m["besoins"][id] = clamp(m["besoins"][id] + float(effet[id]), 0.0, float(b["max"]))
	besoins_change.emit()


## Le membre mange l'aliment le plus nourrissant du stock. Renvoie le nom mangé ou "".
func manger(membre_id: int) -> String:
	var meilleur := ""
	var valeur := 0.0
	for id in inventaire:
		var al = Donnees.ressources.get(id, {}).get("aliment")
		if al != null and float(al.get("nourriture", 0)) > valeur:
			valeur = float(al["nourriture"])
			meilleur = id
	if meilleur == "":
		return ""
	retirer({meilleur: 1})
	appliquer_besoins(Donnees.ressources[meilleur]["aliment"], membre_id)
	signaler("repas_mange")
	return Donnees.nom_ressource(meilleur)


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	return {"graine": graine, "temps_jeu": temps_jeu, "inventaire": inventaire.duplicate(),
		"membres": membres.duplicate(true), "prochain_id": prochain_id, "attente_naissance": _attente_naissance}


func depuis_dict(d: Dictionary) -> void:
	graine = int(d["graine"])
	temps_jeu = float(d["temps_jeu"])
	inventaire.clear()
	for id in d["inventaire"]:
		inventaire[id] = int(d["inventaire"][id])
	membres = d["membres"].duplicate(true)
	for m in membres:
		m["id"] = int(m["id"])
		m["variante"] = int(m["variante"])
	prochain_id = int(d["prochain_id"])
	_attente_naissance = float(d.get("attente_naissance", 0.0))
	vivant = true
	en_cours = true
	inventaire_change.emit()
	besoins_change.emit()


func ecrire_sauvegarde(contenu: Dictionary) -> bool:
	contenu["version"] = VERSION_SAUVEGARDE
	var f := FileAccess.open(FICHIER_SAUVEGARDE, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(contenu))
	return true


func lire_sauvegarde() -> Dictionary:
	if not FileAccess.file_exists(FICHIER_SAUVEGARDE):
		return {}
	var f := FileAccess.open(FICHIER_SAUVEGARDE, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or int(d.get("version", 0)) != VERSION_SAUVEGARDE:
		return {}
	return d


func effacer_sauvegarde() -> void:
	if FileAccess.file_exists(FICHIER_SAUVEGARDE):
		DirAccess.remove_absolute(FICHIER_SAUVEGARDE)
