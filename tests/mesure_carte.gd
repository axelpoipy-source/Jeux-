extends SceneTree
## Mesure ce que coûte une image sur la carte vue de dessus : nœuds, nœuds traités chaque image
## (par script), appels de dessin, temps de traitement, en marchant 8 secondes.
## Usage : xvfb-run godot --path . --rendering-driver opengl3 -s tests/mesure_carte.gd

var p: Node
var E: Node


func _initialize() -> void:
	E = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_carte_mesure.json"
	E.effacer_sauvegarde()
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_mesurer()


func _compter(n: Node, c: Dictionary) -> void:
	c["noeuds"] += 1
	if n.is_processing():
		c["process"] += 1
		var s: Script = n.get_script()
		var k: String = (s.resource_path.get_file() if s.resource_path != "" else "interne:" + n.get_class() + ":" + str(n.get_parent().get_script().resource_path.get_file() if n.get_parent() and n.get_parent().get_script() else "")) if s else n.get_class()
		c["par_script"][k] = c["par_script"].get(k, 0) + 1
	if n is AnimatedSprite2D and n.is_playing() and n.sprite_frames.get_frame_count(n.animation) > 1:
		c["animes"] += 1
	for e in n.get_children():
		_compter(e, c)


func _mesurer() -> void:
	for i in 3:
		await process_frame
	p.nouvelle_partie(7)
	for i in 60:
		await process_frame
	p.hud.fermer_panneau()
	var c := {"noeuds": 0, "process": 0, "animes": 0, "par_script": {}}
	_compter(root, c)
	print("noeuds=", c["noeuds"], " process=", c["process"], " sprites_animes=", c["animes"])
	print(c["par_script"])
	var t1 := Time.get_ticks_usec()
	var n1 := 0
	var proc1 := 0.0
	while Time.get_ticks_usec() - t1 < 3_000_000:
		await process_frame
		proc1 += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n1 += 1
	print("immobile : ips=", n1 / 3.0, " process_moy_ms=", proc1 / n1)
	Input.action_press("droite")
	var t0 := Time.get_ticks_usec()
	var n := 0
	var pire := 0.0
	var lents := 0
	var proc := 0.0
	var appels := 0.0
	while Time.get_ticks_usec() - t0 < 8_000_000:
		var a := Time.get_ticks_usec()
		await process_frame
		var d := float(Time.get_ticks_usec() - a) / 1000.0
		pire = maxf(pire, d)
		if d > 20.0:
			lents += 1
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		appels += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		n += 1
	Input.action_release("droite")
	print("images=", n, " ips=", n / 8.0, " pire_ms=", pire, " process_moy_ms=", proc / n, " appels_dessin_moy=", appels / n, " images_lentes(>20ms)=", lents)
	quit()
