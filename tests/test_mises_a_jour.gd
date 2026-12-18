extends SceneTree
## Vérifie les notes de l'onglet « Mises à jour » (data/mises_a_jour.json) : identifiants uniques,
## chaque note a un texte court et une icône qui existe ; la pastille s'allume pour une mise à jour
## pas encore lue et s'éteint une fois l'onglet ouvert.
## Usage : godot --headless --path . -s tests/test_mises_a_jour.gd

const LONGUEUR_MAX := 120   # une note = une phrase courte pour un joueur

var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	var D: Node = root.get_node("Donnees")
	await process_frame
	var majs: Array = D.mises_a_jour
	verifier(not majs.is_empty(), "il y a au moins une mise à jour")
	var ids := {}
	var ok_id := true
	var ok_notes := true
	for m in majs:
		var id := str(m.get("id", ""))
		ok_id = ok_id and id != "" and not ids.has(id) and str(m.get("date", "")) != ""
		ids[id] = true
		if (m.get("notes", []) as Array).is_empty():
			ok_notes = false
			print("    sans note : ", id)
		for n in m.get("notes", []):
			var t := str(n.get("texte", ""))
			var ic := str(n.get("icone", ""))
			if t == "" or t.length() > LONGUEUR_MAX or not ResourceLoader.exists("res://assets/" + ic):
				ok_notes = false
				print("    note fautive (%s) : %s [%s]" % [id, t, ic])
	verifier(ok_id, "chaque mise à jour a un identifiant unique et une date")
	verifier(ok_notes, "chaque note a une phrase courte (≤ %d signes) et une icône existante" % LONGUEUR_MAX)
	var ordre := true
	for k in range(1, majs.size()):
		ordre = ordre and str(majs[k - 1]["id"]) > str(majs[k]["id"])
	verifier(ordre, "la plus récente est en premier")

	# l'onglet dans le jeu
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://mise_a_jour_lue"))
	var partie: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(partie)
	for i in 3:
		await process_frame
	var hud: Node = partie.hud
	verifier(hud._onglet_maj != null and hud._onglet_maj.visible, "le petit onglet est là")
	verifier(hud.maj_non_lue() and hud._onglet_maj_point.visible, "une mise à jour pas encore lue allume la pastille")
	hud.basculer("maj")
	await process_frame
	verifier(hud._panneau_nom == "maj", "toucher l'onglet ouvre les notes")
	verifier(not hud.maj_non_lue() and not hud._onglet_maj_point.visible, "une fois lues, la pastille s'éteint")
	hud.fermer_panneau()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(echecs)
