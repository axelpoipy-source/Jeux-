extends SceneTree
## Mode créatif à plusieurs : un hôte en créatif et un invité dont la partie est en survie (deux programmes
## sur cette machine, comme test_ensemble). L'invité pose, efface et meuble chez l'hôte, y prend ce qu'il
## veut, puis retrouve sa partie en survie telle qu'il l'a laissée.
## Usage : godot --headless --path . -s tests/test_ensemble_creatif.gd   (lance lui-même l'invité)

const ECART := Vector2(0, 60)       # où l'invité pose sa maison, depuis l'hôte

var hote := true
var partie: Node
var E: Node
var C: GDScript
var ok := true
var pid := 0


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + ("[hôte] " if hote else "[invité] ") + texte)
	ok = ok and cond


## Attend qu'une condition soit vraie (au plus s secondes).
func jusqua(cond: Callable, s := 15.0) -> bool:
	var fin := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < fin:
		if cond.call():
			return true
		await process_frame
	return false


func _initialize() -> void:
	hote = not ("invite" in OS.get_cmdline_user_args())
	E = root.get_node("Etat")
	C = load("res://scripts/creatif.gd")
	await process_frame
	partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(partie)
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_ensemble_creatif_%s.json" % ("hote" if hote else "invite")
	E.effacer_sauvegarde()
	partie.ensemble.directe = true
	await jusqua(func(): return partie.humain != null)
	partie.nouvelle_partie(7 if hote else 11)
	await process_frame
	await jusqua(func(): return partie.humain != null and E.graine == (7 if hote else 11))
	partie.hud.fermer_panneau()
	if hote:
		await _hote()
		if pid > 0 and OS.is_process_running(pid):
			OS.kill(pid)
		print("RÉUSSI" if ok else "ÉCHOUÉ")
	else:
		await _invite()
	quit(0 if ok else 1)


func _des(id: String) -> Array:
	return partie.monde.places.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() and o.def["id"] == id)


func _hote() -> void:
	var e: Node = partie.ensemble
	C.commencer()
	# un terrain sec et vide, loin de l'entrée de la grotte
	var m: Node = partie.monde
	for k in 400:
		var q: Vector2 = partie.humain.position + Vector2.from_angle(k * 2.4) * (150.0 + k)
		if [Vector2.ZERO, Vector2(-80, 0), Vector2(80, 0), Vector2(0, 80), Vector2(0, -60)].all(func(d): return m.eau_a(q + d) == 0) \
				and m.autour(q, 260.0).all(func(o): return not o.def.has("passage")):
			partie.humain.position = q
			break
	m.suivre(partie.humain.position, true)
	e.inviter()
	verifier(await jusqua(func(): return e.etat == "hote"), "la partie créative est ouverte")
	pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "tests/test_ensemble_creatif.gd", "--", "invite"])
	verifier(await jusqua(func(): return e.joueurs.size() == 2, 40.0), "un invité entre")
	verifier(await jusqua(func(): return not _des("maison_briques").is_empty(), 40.0), "la maison posée par l'invité est là")
	verifier(await jusqua(func(): return not _des("table_basse").is_empty(), 40.0), "sa table aussi")
	if not _des("table_basse").is_empty():
		verifier(m.dedans(_des("table_basse")[0].position), "dans la maison")
	verifier(await jusqua(func(): return _des("maison_briques").is_empty(), 40.0), "la maison effacée par l'invité disparaît")
	verifier(await jusqua(func(): return not OS.is_process_running(pid), 40.0), "l'invité a fini")
	verifier(OS.get_process_exit_code(pid) == 0, "tout est bon du côté de l'invité")
	e.arreter()
	verifier(E.creatif, "l'hôte reste en créatif")


func _invite() -> void:
	var e: Node = partie.ensemble
	e.identite = "invite-creatif"
	partie.sauvegarder()
	var fichier := FileAccess.get_file_as_string(E.FICHIER_SAUVEGARDE)
	e.rejoindre("127.0.0.1")
	verifier(await jusqua(func(): return e._charge, 25.0), "le monde de l'hôte est chargé")
	if not e._charge:
		return
	partie.hud.fermer_panneau()
	verifier(E.creatif and E.possede({"bronze": 50}), "chez un hôte en créatif, tout est à moi aussi")
	partie.hud.basculer("sac")
	verifier(partie.hud._panneau_nom == "creatif", "mon sac s'ouvre sur le catalogue")
	partie.hud.fermer_panneau()
	var chef: Node2D = partie.humains[int(e.joueurs[0]["id"])]
	partie.commencer_placement(C.a_poser(["maison_briques"]))
	partie.placement["pos"] = (chef.position + ECART).round()
	partie.valider_placement()
	partie.annuler_placement()
	verifier(await jusqua(func(): return not _des("maison_briques").is_empty()), "la maison que je pose apparaît")
	if _des("maison_briques").is_empty():
		return
	var maison: Node = _des("maison_briques")[0]
	partie.humain.aller_vers(maison.position + Vector2(0, 20))
	await jusqua(func(): return partie.humain.position.distance_to(maison.position) < 40.0, 8.0)
	partie.agir_sur(maison)
	verifier(await jusqua(func(): return partie.monde.dedans(partie.humain.position), 20.0), "j'y entre")
	await create_timer(1.0).timeout
	partie.commencer_placement(C.a_poser(["table_basse"]))
	partie.valider_placement()
	partie.annuler_placement()
	verifier(await jusqua(func(): return not _des("table_basse").is_empty()), "j'y pose une table")
	await create_timer(1.0).timeout
	partie.interieurs.sortir()
	verifier(await jusqua(func(): return not partie.monde.dedans(partie.humain.position), 20.0), "j'en ressors")
	await create_timer(1.0).timeout
	C.gommer(partie, _des("maison_briques")[0])
	verifier(await jusqua(func(): return _des("maison_briques").is_empty()), "je l'efface")
	partie.sauvegarder()
	await e.arreter()
	verifier(E.graine == 11 and not E.creatif and not E.possede({"bronze": 50}), "en partant, je retrouve ma partie en survie")
	verifier(FileAccess.get_file_as_string(E.FICHIER_SAUVEGARDE) == fichier, "elle n'a pas bougé")
