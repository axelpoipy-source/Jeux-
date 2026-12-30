extends SceneTree
## Photographie chaque navire en mer dans le vrai jeu en 3D, équipage habillé selon l'époque : ce que montre la fenêtre du
## port de la version 3D à la place des dessins au pixel (assets/lisse/ui/marine/). Le tableau du haut, lui, vient de
## tests/capture_marine.gd, « tableau ».
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1152x720 -s outils/lisse/marines.gd -- [époque,époque…|toutes] [navire,navire…]

const TAILLE := Vector2i(384, 240)
const OEIL := Vector3(-0.10, 0.62, 0.78)
const HAUT := {"barque": 0.16, "vapeur": 0.15, "triere": 0.13}
const Prise := preload("res://outils/lisse/prise.gd")
var _p: Node


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false          # rien à dessiner entre deux images : demande --fixed-fps 60
	var a := OS.get_cmdline_user_args()
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://marines.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(3)
	for i in 4:
		await process_frame
	_p.hud.fermer_panneau()
	var c: Node = _p.monde
	var depart: Vector2 = _p.humain.position
	var mer := Vector2.INF
	for r in range(100, 15000, 80):
		for k in 24:
			var q: Vector2 = depart + Vector2.from_angle(k * TAU / 24.0) * r
			if mer == Vector2.INF and range(12).all(func(i): return c.eau_bloque(q + Vector2.from_angle(i * TAU / 12.0) * 620.0) and c.eau_bloque(q + Vector2.from_angle(i * TAU / 12.0) * 400.0) and c.eau_bloque(q + Vector2.from_angle(i * TAU / 12.0) * 160.0)):
				mer = q
	print("mer ", mer - depart)
	etat.creatif = true
	_p.humain.position = mer
	_p.humain.visible = false
	c.suivre(mer, true)
	_p._cadrer()
	etat.temps_jeu = 10.42 * float(etat._tribu()["duree_jour_s"])
	etat.monde_creatif["temps"] = "clair"
	var types: Dictionary = {}
	for t in root.get_node("Donnees").marine["navires"]:
		types[str(t["id"])] = t
	var liste := []
	for id in types:
		if a.size() > 1 and not id in a[1].split(","):
			continue
		liste.append([id, false])
		if types[id].has("canons"):
			liste.append([id, true])
	var epoques: Array = root.get_node("Donnees").marine_naufrages["epoques"]
	var eau := 0.0
	var prise := Prise.new()
	prise.vue = _p.vue3d
	root.add_child(prise)
	for e in epoques:
		if a.size() > 0 and a[0] != "toutes" and not e in a[0].split(","):
			continue
		for x in root.get_node("Donnees").tenues_epoque["epoques"]:
			root.get_node("Technologies").etats[x["savoir"]]["etat"] = "maitrisee"
			if x["id"] == e:
				break
		etat.creatif = false
		var classe: GDScript = load("res://scripts/navire.gd")
		print(e, " ", classe.epoque_a_bord())
		for x in liste:
			var n: Node2D = classe.new()
			c.objets.add_child(n)
			n.configurer(x[0], hash(x[0]))
			var v := {"p": mer, "vers": Vector2.RIGHT.rotated(0.32), "cap": 0.32, "canons": x[1], "blason": 0, "quai": false}
			var long: float = float(types[x[0]]["long_u"]) / 16.0
			for i in 100:
				v["p"] = mer + v["vers"] * 0.3 * i
				n.montrer(v, 1.0 / 60.0, true)
				var ici: Vector3 = _p.vue3d.vers3(v["p"])
				for y in _p.vue3d.find_children("*", "Node3D", true, false) if i == 90 else []:
					if "double" in y and is_instance_valid(y.double) and y.double == n:
						eau = y.global_position.y              # la flottaison
				ici.y = eau + long * HAUT.get(x[0], 0.25)
				prise.viser(ici, OEIL, long * 1.8)
				if i == 92:
					RenderingServer.render_loop_enabled = true
				await process_frame
			var nom := "grand_%s%s" % [x[0], "_canons" if x[1] else ""]
			await prise.prendre("ui/marine/gens/%s_%s" % [nom, e], TAILLE)
			if e == epoques[0]:
				await prise.prendre("ui/marine/" + nom, TAILLE)
			RenderingServer.render_loop_enabled = false
			n.queue_free()
			await process_frame
	etat.effacer_sauvegarde()
	quit()
