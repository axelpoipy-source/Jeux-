extends "res://scripts/objet_carte.gd"
## Une case de champ qu'on vise (scripts/champs.gd) : à bêcher, à semer ou à moissonner. Un objet de la
## carte comme un autre, pour que le personnage, les villageois, le bouton d'action et les invités s'en
## servent sans rien savoir des champs. Elle ne dessine que son contour, quand on la vise.

const OBJETS := {"becher": "terre_a_becher", "semer": "terre_a_semer", "moissonner": "culture_mure"}

var case := Vector2i.ZERO
var action := ""


func preparer(k: Node, a: String) -> void:
	action = a
	invisible = true
	var d: Dictionary = Donnees.objets[OBJETS[a]]
	if a == "moissonner":
		d = d.duplicate()
		d["nom"] = Langue.t("%s à moissonner") % Langue.bas(str(Champs.culture(str(k.champs.cases[case]["c"]))["nom"]))
	configurer(d, "_parcelle", k.champs.centre(case), k)
	set_process(false)


func est_interactif() -> bool:
	return carte.champs.action_de(case) == action and not is_queued_for_deletion()


func _verifier(meneur: bool) -> Dictionary:
	match action:
		"becher":
			if meneur and not Champs.houe_en_main():
				return Champs._non("houe")
			return carte.champs.bechable(case)
		"semer":
			return carte.champs.peut_semer(meneur, str(carte.champs.cases[case]["av"]), case)
	return {"ok": true, "raison": ""}


func donne() -> Dictionary:
	return carte.champs.gain(case) if action == "moissonner" else {}


func _gain_attendu(_meneur := true) -> Dictionary:
	return donne()


func duree_usage(meneur := true) -> float:
	return Champs.duree(action, meneur, carte)


func outil_manquant() -> String:
	return ""


func rect_clic() -> Rect2:
	return carte.champs.rect(case)


func toucher_en(p: Vector2) -> int:
	return 1 if rect_clic().has_point(p) else 0


func _agir(_acteur_id: int, meneur: bool) -> void:
	match action:
		"becher":
			carte.champs.becher(case)
		"semer":
			carte.champs.semer(case, meneur)
		"moissonner":
			carte.champs.moissonner(case)
	carte.champs.fait(case)
	usages += 1
	queue_free()


## La case visée : quatre coins clairs, cernés de sombre pour se voir sur l'herbe comme sur les épis.
func _draw() -> void:
	if not selectionne:
		return
	var clair := Donnees.couleur("sable_3")
	var sombre := Donnees.couleur("nuit_1")
	sombre.a = 0.55
	for q in [[sombre, 1.0], [clair, 0.0]]:
		for x in [-1, 1]:
			for y in [-1, 1]:
				var p := Vector2(x * 7, y * 7 + q[1])
				draw_line(p, p - Vector2(x * 4, 0), q[0], 1.0)
				draw_line(p, p - Vector2(0, y * 3), q[0], 1.0)
