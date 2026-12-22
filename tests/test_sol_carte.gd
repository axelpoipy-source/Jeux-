extends SceneTree
## Sol varié de la carte (demande d'Axel du 18/12 : « aucune tuile qui se répète des centaines de
## fois ») : les nappes (taches d'un autre sol) et les petits détails sont posés, chaque terrain
## déclaré a ses planches de détails, une planche ajoutée en données compte dans le choix, et sur
## une grande étendue aucune combinaison de tuiles ne domine.
## Usage : godot --headless --path . -s tests/test_sol_carte.gd

var _partie: Node
var _n := 0
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n != 8:
		return false
	var k: Node = _partie.monde
	var conf: Dictionary = root.get_node("Donnees").carte
	# planches déclarées : toutes les nappes et tous les détails ont leur image
	for nd in conf.get("nappes", []):
		verifier(ResourceLoader.exists("res://assets/" + nd["tuiles"]), "planche de la nappe %s" % nd["id"])
		verifier(k.gen.index_terrain.has(nd["sur"]), "la nappe %s se pose sur un terrain connu" % nd["id"])
	var attendu := 0
	for id in conf.get("details", {}):
		for chemin in conf["details"][id]["planches"]:
			verifier(ResourceLoader.exists("res://assets/" + chemin), "planche de détails %s" % chemin)
			var tex: Texture2D = load("res://assets/" + chemin)
			attendu += int(tex.get_width()) / 32 * int(tex.get_height()) / 32
	var total := 0
	for t in k._choix_details:
		total += k._choix_details[t]["choix"].size()
	verifier(total == attendu and total >= 200, "chaque case de chaque planche de détails compte dans le choix (%d)" % total)
	# posés autour du départ
	var nappes_posees := 0
	for nd in k._nappes:
		nappes_posees += nd["calque"].get_used_cells().size()
	verifier(nappes_posees > 200, "des nappes d'un autre sol autour du départ (%d cases)" % nappes_posees)
	var details: int = k._details.get_used_cells().size()
	verifier(details > 100, "des petits détails autour du départ (%d)" % details)
	# aucune combinaison ne domine : sur les cases pleines d'un même terrain, la case la plus
	# fréquente (terrain + nappe + détail) reste rare
	var par_terrain := {}
	for t in k._calques.size():
		var compte := {}
		var cases := 0
		for cell in k._calques[t].get_used_cells():
			if k._calques[t].get_cell_atlas_coords(cell).x != 15:
				continue
			cases += 1
			var sig := [k._calques[t].get_cell_atlas_coords(cell), k._details.get_cell_source_id(cell), k._details.get_cell_atlas_coords(cell)]
			for nd in k._nappes:
				if nd["terrain"] == t:
					sig.append(nd["calque"].get_cell_atlas_coords(cell))
			compte[str(sig)] = compte.get(str(sig), 0) + 1
		if cases > 400:
			var maxi := 0
			for s in compte:
				maxi = maxi(maxi, compte[s])
			par_terrain[t] = [cases, maxi]
			# 64 variantes périodiques (variante = position) : une case vaut 1/64 = 1,56 % en moyenne, la
			# forme de la zone chargée (lac coupé par le bord) la fait varier : plafond à 1,5 fois la
			# moyenne, 2,34 %. 16 tuiles de Wang (sols PixelLab) : 5 %
			var plafond := 0.05 if k.gen.terrains[t].get("variantes", "") == "wang" else 1.5 / 64.0
			verifier(float(maxi) / cases < plafond, "terrain %s : la case la plus fréquente revient %d fois sur %d" % [k.gen.terrains[t]["id"], maxi, cases])
	verifier(not par_terrain.is_empty(), "au moins un grand terrain mesuré")
	# décor figé (demande d'Axel du 18/12) : arbres et plantes ne s'animent plus, le feu et les bêtes si
	var figes: Array = conf.get("decor_fige", {}).get("categories", [])
	var plantes := 0
	var animees := 0
	for o in k._tous():
		if is_instance_valid(o) and "def" in o and o.sprite and str(o.def.get("categorie", "")) in figes:
			plantes += 1
			if o.sprite.is_playing():
				animees += 1
	verifier(plantes > 100 and animees == 0, "arbres et plantes figés (%d sur %d s'animent)" % [animees, plantes])
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true
