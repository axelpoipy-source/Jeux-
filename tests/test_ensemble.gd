extends SceneTree
## Jouer à plusieurs, étape 1 : un hôte et un invité (deux programmes sur cette machine, reliés par
## adresse). L'invité reçoit le monde de l'hôte, chacun voit l'autre marcher, une fenêtre n'arrête
## plus le temps, la pause de l'hôte vaut pour tous, ce que l'hôte construit apparaît chez l'invité,
## rien ne touche à la sauvegarde de l'invité, et son personnage reste dans la tribu quand il part.
## Usage : godot --headless --path . -s tests/test_ensemble.gd   (lance lui-même l'invité)

var hote := true
var partie: Node
var E: Node
var ok := true
var pid := 0


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + ("[hôte] " if hote else "[invité] ") + texte)
	if not cond:
		ok = false


## Attend qu'une condition soit vraie (au plus s secondes).
func jusqua(cond: Callable, s := 15.0) -> bool:
	var fin := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < fin:
		if cond.call():
			return true
		await process_frame
	return false


func finir() -> void:
	if hote:
		if pid > 0 and OS.is_process_running(pid):
			OS.kill(pid)
		print("RÉUSSI" if ok else "ÉCHOUÉ")
	quit(0 if ok else 1)


func _initialize() -> void:
	hote = not ("invite" in OS.get_cmdline_user_args())
	E = root.get_node("Etat")
	await process_frame
	partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(partie)
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_ensemble_%s.json" % ("hote" if hote else "invite")
	E.effacer_sauvegarde()
	partie.ensemble.directe = true
	await jusqua(func(): return partie.humain != null)
	partie.nouvelle_partie(7 if hote else 11)
	await process_frame
	await jusqua(func(): return partie.humain != null and E.graine == (7 if hote else 11))
	partie.hud.fermer_panneau()
	if hote:
		await _hote()
	else:
		await _invite()
	finir()


func _hote() -> void:
	var e: Node = partie.ensemble
	e.inviter()
	verifier(await jusqua(func(): return e.etat == "hote"), "la partie est ouverte")
	partie.hud.montrer_ensemble()
	verifier(paused, "seul, une fenêtre arrête encore le temps")
	partie.hud.fermer_panneau()
	pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "tests/test_ensemble.gd", "--", "invite"])
	verifier(await jusqua(func(): return e.joueurs.size() == 2, 40.0), "un invité rejoint la tribu")
	if e.joueurs.size() < 2:
		return
	var id := int(e.joueurs[1]["id"])
	var h: Node2D = partie.humains[id]
	verifier(h.distant and h.couleur_joueur != "" and E.membres.size() == 2, "il dirige un nouveau membre, avec sa plume")
	partie.hud.montrer_ensemble()
	verifier(not paused, "à plusieurs, une fenêtre n'arrête plus le temps")
	partie.hud.fermer_panneau()
	var avant: Vector2 = h.position
	verifier(await jusqua(func(): return h.position.distance_to(avant) > 15.0, 20.0), "l'hôte voit l'invité marcher")
	E.membre(id)["besoins"]["eau"] = 50.0
	E.membre(id)["besoins"]["sante"] = 60.0
	E.blesser(id, 100.0, "un loup")
	await create_timer(1.0).timeout
	verifier(E.membre(id)["besoins"]["eau"] == 50.0 and E.membre(id)["besoins"]["sante"] == 60.0,
		"l'invité ne peut pas mourir de ce qu'il ne peut pas encore soigner")
	# l'hôte marche, bâtit, puis met en pause
	partie.monde.placer_objet("feu_tribu", partie.humain.position + Vector2(30, 0))
	partie.humain.position += Vector2(24, 0)
	await create_timer(4.0).timeout
	e.en_pause = true
	await create_timer(2.0).timeout
	verifier(paused, "la pause de l'hôte tient")
	e.en_pause = false
	verifier(await jusqua(func(): return e.joueurs.size() == 1, 25.0), "l'invité parti est retiré des joueurs")
	verifier(not h.distant and partie.humains.has(id) and h.couleur_joueur == "", "son personnage redevient un villageois")
	verifier(e._membre_de("invite-test") == id, "s'il revient, il retrouve son personnage")
	verifier(await jusqua(func(): return not OS.is_process_running(pid), 20.0), "l'invité a fini")
	verifier(OS.get_process_exit_code(pid) == 0, "tout est bon du côté de l'invité")
	e.arreter()
	verifier(e.etat == "seul" and not E.invite, "l'hôte continue seul")


func _invite() -> void:
	var e: Node = partie.ensemble
	e.identite = "invite-test"
	partie.sauvegarder()
	var fichier := FileAccess.get_file_as_string(E.FICHIER_SAUVEGARDE)
	e.rejoindre("127.0.0.1")
	verifier(await jusqua(func(): return e._charge, 25.0), "le monde de l'hôte est chargé")
	if not e._charge:
		return
	verifier(E.graine == 7 and E.invite and partie.humain.membre_id == e._moi, "même monde, et je dirige mon personnage")
	var chef: Node2D = partie.humains[int(e.joueurs[0]["id"])]
	verifier(chef.distant and chef != partie.humain, "l'hôte est là aussi")
	# je marche jusqu'à être vu
	var depart: Vector2 = partie.humain.position
	var chef_avant: Vector2 = chef.position
	for k in 8:
		partie.humain.aller_vers(depart + Vector2(40, 0).rotated(TAU * k / 8.0))
		if await jusqua(func(): return partie.humain.position.distance_to(depart) > 25.0, 1.5):
			break
	verifier(partie.humain.position.distance_to(depart) > 25.0, "je marche")
	verifier(await jusqua(func(): return chef.position.distance_to(chef_avant) > 10.0), "je vois l'hôte marcher")
	verifier(await jusqua(func(): return partie.feu_tribu() != null), "je vois le feu que l'hôte a posé")
	partie.hud._ouvrir("fabriquer")
	verifier(partie.hud._panneau == null, "je ne peux pas encore fabriquer")
	verifier(await jusqua(func(): return paused), "la pause de l'hôte arrête aussi mon monde")
	verifier(await jusqua(func(): return not paused), "et le temps reprend avec lui")
	partie.sauvegarder()
	verifier(FileAccess.get_file_as_string(E.FICHIER_SAUVEGARDE) == fichier, "ma sauvegarde n'a pas bougé")
	await e.arreter()
	verifier(E.graine == 11 and not E.invite and E.membres.size() == 1, "je retrouve mon monde en partant")
