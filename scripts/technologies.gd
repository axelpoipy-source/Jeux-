extends Node
## Système générique de l'arbre masqué : quatre états par technologie, éclairement par
## événement du monde, apprentissage par coût + temps + objectifs concrets, maîtrise et effets.
## Toutes les technologies viennent de data/technologies/.

signal technologie_eclairee(id: String)
signal technologie_commencee(id: String)
signal technologie_maitrisee(id: String)
signal progression_changee

const CACHEE := "cachee"
const ECLAIREE := "eclairee"
const EN_APPRENTISSAGE := "en_apprentissage"
const MAITRISEE := "maitrisee"

var etats: Dictionary = {}   # id -> {etat, progression: {objectif: n}, temps_restant}


func _ready() -> void:
	Etat.evenement.connect(_sur_evenement)


func reinitialiser() -> void:
	etats.clear()
	for t in Donnees.technologies:
		etats[t["id"]] = {"etat": CACHEE, "progression": {}, "temps_restant": 0.0}
	progression_changee.emit()


func etat(id: String) -> String:
	return etats.get(id, {}).get("etat", CACHEE)


func visibles() -> Array:
	var res := []
	for t in Donnees.technologies:
		if etat(t["id"]) != CACHEE:
			res.append(t)
	return res


func est_debloque(cle: String) -> bool:
	for t in Donnees.technologies:
		if etat(t["id"]) == MAITRISEE and cle in t.get("effets", {}).get("debloque", []):
			return true
	return false


func modificateur(cle: String) -> float:
	var m := 1.0
	for t in Donnees.technologies:
		if etat(t["id"]) == MAITRISEE:
			m *= float(t.get("effets", {}).get("modificateurs", {}).get(cle, 1.0))
	return m


func peut_apprendre(id: String) -> Dictionary:
	var t: Dictionary = Donnees.technologies_par_id[id]
	if etat(id) != ECLAIREE:
		return {"ok": false, "raison": ""}
	for p in t.get("prerequis", []):
		if etat(p) != MAITRISEE:
			return {"ok": false, "raison": "Il faut d'abord maîtriser : " + Donnees.technologies_par_id[p]["nom"]}
	var ep := epoque_ouverte(id)
	if not ep["ok"]:
		return ep
	var cout: Dictionary = t["apprentissage"].get("cout", {})
	if not Etat.possede(cout):
		return {"ok": false, "raison": "Il manque : " + Etat.manquants(cout)}
	return {"ok": true, "raison": ""}


## Époque d'un savoir : rang dans data/technologies/branches.json « epoques », d'après sa date.
func epoque(id: String) -> int:
	var ans := float(Donnees.technologies_par_id[id].get("il_y_a_ans", 0))
	var rang := 0
	var liste: Array = Donnees.epoques.get("liste", [])
	for i in liste.size():
		if ans <= float(liste[i]["depuis_ans"]):
			rang = i
	return rang


## On ne brûle pas les étapes : l'époque précédente doit être maîtrisée à la part voulue.
func epoque_ouverte(id: String) -> Dictionary:
	var rang := epoque(id)
	var liste: Array = Donnees.epoques.get("liste", [])
	if rang == 0 or liste.is_empty():
		return {"ok": true, "raison": ""}
	var total := 0
	var faits := 0
	for t in Donnees.technologies:
		if epoque(t["id"]) == rang - 1:
			total += 1
			if etat(t["id"]) == MAITRISEE:
				faits += 1
	# part propre à l'époque (« part_requise » dans sa ligne de « liste »), sinon la part commune
	var part := float(liste[rang - 1].get("part_requise", Donnees.epoques.get("part_requise", 0.5)))
	var requis := ceili(part * total)
	if faits >= requis:
		return {"ok": true, "raison": ""}
	return {"ok": false, "raison": "Trop tôt : maîtrise d'abord %d savoir(s) de plus du %s." % [requis - faits, liste[rang - 1]["nom"]]}


func commencer(id: String) -> bool:
	if not peut_apprendre(id)["ok"]:
		return false
	var t: Dictionary = Donnees.technologies_par_id[id]
	Etat.retirer(t["apprentissage"].get("cout", {}))
	var e: Dictionary = etats[id]
	e["etat"] = EN_APPRENTISSAGE
	# l'écriture garde la mémoire des essais : les savoirs suivants s'apprennent plus vite
	# (effets.modificateurs.temps_apprentissage)
	e["temps_restant"] = float(t["apprentissage"].get("temps_chercheur", 0)) * modificateur("temps_apprentissage")
	e["progression"] = {}
	for o in t["apprentissage"].get("objectifs", []):
		e["progression"][o["id"]] = 0
	technologie_commencee.emit(id)
	progression_changee.emit()
	Etat.dire("Apprentissage commencé : " + t["nom"])
	return true


func objectifs_remplis(id: String) -> bool:
	var t: Dictionary = Donnees.technologies_par_id[id]
	for o in t["apprentissage"].get("objectifs", []):
		if int(etats[id]["progression"].get(o["id"], 0)) < int(o["quantite"]):
			return false
	return true


func _sur_evenement(ev: String) -> void:
	for t in Donnees.technologies:
		var id: String = t["id"]
		var e: Dictionary = etats.get(id, {})
		if e.is_empty():
			continue
		var declencheur = t.get("eclairee_par", "")
		var eclaire: bool = (ev in declencheur) if declencheur is Array else declencheur == ev
		# « eclairee_si_prerequis » : l'idée ne vient qu'une fois les prérequis maîtrisés (la roue ne
		# germe pas devant un tronc qui roule tant qu'on ne travaille pas le bronze)
		if eclaire and t.get("eclairee_si_prerequis", false):
			for p in t.get("prerequis", []):
				if etat(p) != MAITRISEE:
					eclaire = false
		if e["etat"] == CACHEE and eclaire:
			e["etat"] = ECLAIREE
			technologie_eclairee.emit(id)
			Etat.essayer("signal:technologie_eclairee")
			Etat.dire(t.get("message_eclairement", "Une idée germe : " + t["nom"]))
		elif e["etat"] == EN_APPRENTISSAGE:
			for o in t["apprentissage"].get("objectifs", []):
				if o["evenement"] == ev:
					var n := int(e["progression"].get(o["id"], 0))
					if n < int(o["quantite"]):
						e["progression"][o["id"]] = n + 1
						progression_changee.emit()
			_verifier(id)


func _process(delta: float) -> void:
	if not Etat.en_cours or not Etat.vivant or Etat.invite:
		return
	for id in etats:
		var e: Dictionary = etats[id]
		if e["etat"] == EN_APPRENTISSAGE and e["temps_restant"] > 0.0:
			e["temps_restant"] = max(0.0, e["temps_restant"] - delta)
			if e["temps_restant"] == 0.0:
				_verifier(id)


func _verifier(id: String) -> void:
	var e: Dictionary = etats[id]
	if e["etat"] == EN_APPRENTISSAGE and e["temps_restant"] <= 0.0 and objectifs_remplis(id):
		e["etat"] = MAITRISEE
		progression_changee.emit()
		technologie_maitrisee.emit(id)
		var t: Dictionary = Donnees.technologies_par_id[id]
		Etat.dire("Savoir maîtrisé : " + t["nom"])
		# ce que ce savoir laisse entrevoir (« message_maitrise ») : où chercher la suite
		if t.has("message_maitrise"):
			Etat.dire(str(t["message_maitrise"]))
		Etat.essayer("signal:maitrise_" + id)


func vers_dict() -> Dictionary:
	return etats.duplicate(true)


func depuis_dict(d: Dictionary) -> void:
	reinitialiser()
	for id in d:
		if etats.has(id):
			etats[id] = d[id].duplicate(true)
			etats[id]["temps_restant"] = float(etats[id]["temps_restant"])
			for o in etats[id]["progression"]:
				etats[id]["progression"][o] = int(etats[id]["progression"][o])
	progression_changee.emit()


## Avancement d'un apprentissage, de 0 à 1 : objectifs remplis et temps d'étude écoulé.
func avancement(id: String) -> float:
	var t: Dictionary = Donnees.technologies_par_id[id]
	var e: Dictionary = etats[id]
	if e["etat"] == MAITRISEE:
		return 1.0
	if e["etat"] != EN_APPRENTISSAGE:
		return 0.0
	var objectifs: Array = t["apprentissage"].get("objectifs", [])
	var total := 0.0
	for o in objectifs:
		total += min(1.0, float(e["progression"].get(o["id"], 0)) / max(1.0, float(o["quantite"])))
	var duree := maxf(float(t["apprentissage"].get("temps_chercheur", 0)) * modificateur("temps_apprentissage"), float(e["temps_restant"]))
	total += 1.0 - (float(e["temps_restant"]) / duree if duree > 0.0 else 0.0)
	return total / float(objectifs.size() + 1)



## Un âge est ouvert quand l'une de ses technologies est sortie de l'ombre (la préhistoire l'est
## toujours) : son onglet devient consultable dans l'arbre des savoirs.
func age_ouvert(age: String) -> bool:
	if not Donnees.ages.is_empty() and Donnees.ages[0]["id"] == age:
		return true
	for t in Donnees.technologies:
		if t.get("age", "") == age and etat(t["id"]) != CACHEE:
			return true
	return false


## Un âge est atteint quand son savoir d'entrée (« ages[].entree_id ») est maîtrisé : c'est le
## passage d'âge, célébré par le HUD ; l'interface prend alors l'habillage de l'âge. La préhistoire
## est atteinte d'emblée.
func age_atteint(age: String) -> bool:
	for i in Donnees.ages.size():
		var a: Dictionary = Donnees.ages[i]
		if a["id"] == age:
			if i == 0:
				return true
			return a.has("entree_id") and etat(str(a["entree_id"])) == MAITRISEE
	return false


## Dernier âge atteint (id), dans l'ordre de l'histoire.
func age_courant() -> String:
	var res := ""
	for a in Donnees.ages:
		if age_atteint(a["id"]):
			res = a["id"]
	return res
