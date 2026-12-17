extends SceneTree
## Mesure ce que coûte une image : nœuds, nœuds traités chaque image, appels de dessin, temps.
## Usage : godot --path . -s tests/mesure_fluidite.gd   (avec rendu, sous xvfb-run si besoin)

var p: Node
var E: Node


func _initialize() -> void:
	E = root.get_node("Etat")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_mesurer()


func _compter(n: Node, c: Dictionary) -> void:
	c["noeuds"] += 1
	if n.is_processing():
		c["process"] += 1
		var s: Script = n.get_script()
		var k: String = s.resource_path.get_file() if s else n.get_class()
		c["par_script"][k] = c["par_script"].get(k, 0) + 1
	if n is CanvasItem and n.material != null:
		c["materiaux"] += 1
	if n is CanvasItem and n.has_method("_draw"):
		pass
	for e in n.get_children():
		_compter(e, c)


func _mesurer() -> void:
	for i in 30:
		await process_frame
	var c := {"noeuds": 0, "process": 0, "materiaux": 0, "par_script": {}}
	_compter(root, c)
	print("noeuds=", c["noeuds"], " process=", c["process"], " materiaux=", c["materiaux"])
	print(c["par_script"])
	# marche vers la droite en mesurant
	Input.action_press("droite")
	var t0 := Time.get_ticks_usec()
	var n := 0
	var pire := 0.0
	var proc := 0.0
	var appels := 0.0
	while Time.get_ticks_usec() - t0 < 8_000_000:
		var a := Time.get_ticks_usec()
		await process_frame
		var d := float(Time.get_ticks_usec() - a) / 1000.0
		pire = maxf(pire, d)
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		appels += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		n += 1
	Input.action_release("droite")
	print("images=", n, " ips=", n / 8.0, " pire_ms=", pire, " process_moy_ms=", proc / n, " appels_dessin_moy=", appels / n)
	quit()
