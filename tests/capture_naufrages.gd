extends SceneTree
## Les naufrages, en images ou en film (scripts/naufrage.gd) : chaque navire sombre au large, sur la vraie carte.
## Usage : xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --fixed-fps 24 -s tests/capture_naufrages.gd -- dossier [film] [numéro de façon] [groupe=3]
## Sans « film » : cinq images par groupe. Avec : toutes les images, numérotées, à monter par ffmpeg (24 par seconde).

const GROUPES := [["barque", "marchand", "triere"], ["cogue", "nef"], ["caraque", "galion"], ["vapeur"]]
const PLACES := {"barque": Vector2(-190, 70), "marchand": Vector2(-60, -60), "triere": Vector2(130, 60),
	"cogue": Vector2(-130, 0), "nef": Vector2(130, 10), "caraque": Vector2(-150, 0), "galion": Vector2(140, 20), "vapeur": Vector2(0, 20)}

var _partie: Node


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_naufrages.json"
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func images(n: int) -> void:
	for i in n:
		await process_frame


func _jouer() -> void:
	var args := OS.get_cmdline_user_args()
	var dossier: String = args[0] if args.size() > 0 else "/tmp"
	var film := "film" in args
	var tour := 0
	var seul := -1
	for a in args:
		if a.is_valid_int():
			tour = int(a)
		elif a.begins_with("groupe="):
			seul = int(a.trim_prefix("groupe="))
	var etat := root.get_node("Etat")
	var tech := root.get_node("Technologies")
	await images(3)
	await _partie.nouvelle_partie(7)
	await images(5)
	var carte: Node = _partie.monde
	var Naufrage_ = load("res://scripts/naufrage.gd")
	var Navire = load("res://scripts/navire.gd")
	for c in _partie.get_children():
		if c is CanvasLayer:
			c.visible = false
	if _partie.hud.guide:
		_partie.hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	etat.temps_jeu = 360.0 * 60.0 + 100.0
	for k in 2000:
		if etat.meteo(carte.biome_a(_partie.humain.position))["id"] == "clair" and absf(etat.heure() - 0.5) < 0.1:
			break
		etat.temps_jeu += 45.0
	var mer := _au_large(carte, _partie.humain.position)
	print("au large : ", mer)
	var n := 0
	for g in GROUPES.size():
		if seul >= 0 and g != seul:
			continue
		var savoirs: Array = [["bronze", "fer", "alphabet"], ["charrue_lourde"], ["charrue_lourde"], ["machine_vapeur"]][g]
		for id in savoirs:
			if tech.etats.has(id):
				tech.etats[id]["etat"] = "maitrisee"
		_partie.humain.position = mer
		_partie.humain.visible = false
		_partie.humain.process_mode = Node.PROCESS_MODE_DISABLED
		var navires := {}
		for t in GROUPES[g]:
			var b: Node2D = Navire.new()
			carte.objets.add_child(b)
			b.configurer(t, hash(t))
			navires[t] = b
			b.montrer({"p": mer + PLACES[t], "cap": 0.5, "arret": true}, 0.0, true)
		await images(40)
		if g == 3:                            # le vapeur fait route : ses roues battent, sa fumée reste derrière lui
			for i in 150:
				navires["vapeur"].montrer({"p": mer + Vector2(-150 + i * 1.4, -40 + i * 0.5), "cap": 0.34}, 1.0 / 24.0)
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/vapeur_en_mer.png" % dossier)
		var duree: float = Naufrage_.duree()
		var pas := 1.0 / 24.0 if film else duree / 6.0
		var i := 0
		while i * pas < duree:
			for t in navires:
				var facons: Array = Naufrage_.facons(t)
				var graine := 0
				while absi(hash([graine, "facon"])) % facons.size() != tour % facons.size():
					graine += 1
				var s: float = i * pas - 0.8 * GROUPES[g].find(t)
				var v := {"p": mer + PLACES[t], "cap": 0.5, "arret": true, "canons": t in ["caraque", "galion"]}
				if s > 0.0:
					v.merge({"coule": s, "graine": graine, "eau": carte.eau_bloque})
				navires[t].montrer(v, pas)
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if film:
				img.save_jpg("%s/n_%05d.jpg" % [dossier, n], 0.93)
			else:
				img.save_png("%s/naufrages_%d_%d_%d.png" % [dossier, tour, g, i])
			n += 1
			i += 1
		for t in navires:
			navires[t].queue_free()
	print(n, " images")
	etat.effacer_sauvegarde()
	quit()


## Une étendue d'eau assez grande, la plus proche.
func _au_large(carte: Node, p: Vector2) -> Vector2:
	for r in range(400, 9000, 120):
		for j in 24:
			var q := (p + Vector2.from_angle(TAU * j / 24.0) * r).round()
			var libre := true
			for x in range(-320, 321, 80):
				for y in range(-190, 191, 63):
					if not carte.eau_bloque(q + Vector2(x, y)):
						libre = false
						break
				if not libre:
					break
			if libre:
				return q
	return p
