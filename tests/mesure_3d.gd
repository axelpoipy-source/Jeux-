extends SceneTree
## Ce que coûte la vue en 3D au processeur : temps de chaque image pendant une longue marche (demande d'Axel, 30/12 : « ça saccade »).
## godot --headless --fixed-fps 60 --path . -s tests/mesure_3d.gd -- [plat] [palier=3] [secondes=30]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var secondes := 30
	var palier := -1
	for x in a:
		if x.begins_with("secondes="):
			secondes = int(x.get_slice("=", 1))
		if x.begins_with("palier="):
			palier = int(x.get_slice("=", 1))
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://mesure_3d.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = not "plat" in a
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(42)
	p.hud.fermer_panneau()
	etat.creatif = true
	if palier >= 0 and p.vue3d != null:
		p.vue3d.regler_la_qualite(palier)
	var n := 0
	while n < 1500 and (n < 90 or p.vue3d != null and not p.vue3d.complet()):
		await process_frame
		n += 1
	for sorte in ["arrêt", "marche"]:
		var l := []
		var t := Time.get_ticks_usec()
		for i in (300 if sorte == "arrêt" else secondes * 60):
			if sorte == "marche":
				var d := Vector2.from_angle(float(i / 400) * 0.9)
				Input.action_press("droite", maxf(0.0, d.x))
				Input.action_press("bas", maxf(0.0, d.y))
			await process_frame
			var q := Time.get_ticks_usec()
			l.append((q - t) / 1000.0)
			t = q
		l.sort()
		var s := 0.0
		for x in l:
			s += x
		print("%s : moyenne %.2f ms, médiane %.2f, 95 %% %.2f, 99 %% %.2f, pire %.1f" % [sorte, s / l.size(), l[l.size() / 2], l[l.size() * 95 / 100], l[l.size() * 99 / 100], l[-1]])
	quit()
