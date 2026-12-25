extends SceneTree
## Le jeu propose une rive pour le port dans tous les mondes, même quand des mares ou de petits lacs sont plus
## proches du feu que la vraie eau (mondes 1, 6, 11 et 12 : aucune place proposée jusqu'au 24/12).
##   godot --headless --path . -s tests/test_port_rives.gd [-- graine ...]

const GRAINES := ["1", "6", "11", "12"]

var _echecs := 0


func _initialize() -> void:
	_jouer()


func verifier(ok: bool, quoi: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		_echecs += 1


func _jouer() -> void:
	for i in 3:
		await process_frame
	var tech: Node = root.get_node("Technologies")
	var partie: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(partie)
	for i in 5:
		await process_frame
	var demandees := OS.get_cmdline_user_args()
	for g in (GRAINES if demandees.is_empty() else Array(demandees)):
		await partie.nouvelle_partie(int(g))
		for i in 5:
			await process_frame
		var carte: Node = partie.monde
		var camp: Node = partie.camp
		root.get_node("Etat").gestion_tribu = true
		var feu: Node = carte.placer_objet("feu_tribu", (partie.humain.position + Vector2(40, 0)).round())
		for id in ["agriculture", "poterie", "maison_torchis", "hutte_herbes", "grenier", "puits", "bronze", "voile", "port"]:
			tech.etats[id]["etat"] = "maitrisee"
			carte.vivant.maitrises[id] = 0.0
		carte.cite.set_process(false)
		carte.cite.fonder()
		var r: Dictionary = camp.recette("batir_port")
		var t0 := Time.get_ticks_msec()
		var p: Vector2 = camp.proposer_place(r)
		var ms := Time.get_ticks_msec() - t0
		verifier(not is_nan(p.x) and camp.place_valide(r, p)["ok"] and not camp.dans_l_eau(r, p),
			"monde %s : une rive est proposée, à %d unités du feu, en %d ms" % [g, 0 if is_nan(p.x) else int(p.distance_to(feu.position)), ms])
	print("ÉCHECS : %d" % _echecs)
	quit(1 if _echecs > 0 else 0)
