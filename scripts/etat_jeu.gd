extends Node
## État de la partie : graine, stock du camp, besoins, temps de jeu, bus d'événements.
## Les règles (quantités, besoins, aliments) viennent toutes de Donnees.

signal evenement(id: String)
signal inventaire_change
signal besoins_change
signal message(texte: String)
signal mort(cause: String)

const FICHIER_SAUVEGARDE := "user://sauvegarde.json"
const VERSION_SAUVEGARDE := 1

var graine: int = 0
var temps_jeu: float = 0.0
var inventaire: Dictionary = {}
var besoins: Dictionary = {}       # id -> valeur
var manque: Dictionary = {}        # id -> secondes passées à zéro
var vivant := true
var en_cours := false


func nouvelle_partie(g: int) -> void:
	graine = g
	temps_jeu = 0.0
	inventaire.clear()
	besoins.clear()
	manque.clear()
	for b in Donnees.besoins:
		besoins[b["id"]] = float(b["depart"])
		manque[b["id"]] = 0.0
	vivant = true
	en_cours = true
	inventaire_change.emit()
	besoins_change.emit()


static func graine_neuve() -> int:
	# La graine est tirée de l'horloge puis enregistrée dans la sauvegarde : tout le reste en dérive.
	return abs(hash([Time.get_unix_time_from_system(), Time.get_ticks_usec()])) % 1000000000


func _process(delta: float) -> void:
	if not en_cours or not vivant:
		return
	temps_jeu += delta
	for b in Donnees.besoins:
		var id: String = b["id"]
		besoins[id] = max(0.0, besoins[id] - float(b["baisse_par_s"]) * delta)
		if besoins[id] <= 0.0:
			manque[id] += delta
			if manque[id] >= float(b["delai_mortel_s"]):
				vivant = false
				mort.emit(id)
				return
		else:
			manque[id] = 0.0
	besoins_change.emit()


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


func appliquer_besoins(effet: Dictionary) -> void:
	for b in Donnees.besoins:
		var id: String = b["id"]
		if effet.has(id):
			besoins[id] = clamp(besoins[id] + float(effet[id]), 0.0, float(b["max"]))
	besoins_change.emit()


## Mange l'aliment le plus nourrissant du stock. Renvoie le nom mangé ou "".
func manger() -> String:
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
	appliquer_besoins(Donnees.ressources[meilleur]["aliment"])
	signaler("repas_mange")
	return Donnees.nom_ressource(meilleur)


# ------------------------------------------------------------------ sauvegarde
func vers_dict() -> Dictionary:
	return {"graine": graine, "temps_jeu": temps_jeu, "inventaire": inventaire.duplicate(),
		"besoins": besoins.duplicate(), "manque": manque.duplicate()}


func depuis_dict(d: Dictionary) -> void:
	graine = int(d["graine"])
	temps_jeu = float(d["temps_jeu"])
	inventaire.clear()
	for id in d["inventaire"]:
		inventaire[id] = int(d["inventaire"][id])
	besoins = d["besoins"].duplicate()
	manque = d.get("manque", {}).duplicate()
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
