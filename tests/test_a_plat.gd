extends SceneTree
## On marche sur ce qui est bas et posé au sol (demande d'Axel du 22/12), dehors comme en grotte : ces objets
## restent sous le personnage, les villageois et les bêtes ; les herbes et ce qui monte haut passent devant.
## Usage : godot --headless --path . -s tests/test_a_plat.gd

const DESSOUS := ["stalagmite_petite", "os_blanchi", "ossements_ours", "silex_sol", "ocre_sol", "branches_sol",
	"feuilles_mortes", "cepe_1", "fleurs_bleues_1", "coquillages_1", "carcasse_cerf", "peau_provisions", "champ"]
const DEVANT := ["stalagmite_grande", "colonne_calcite", "herbe_haute_1", "graminees_1", "chene_pl_adulte",
	"granit_1", "buisson_vert_1", "roseau_plumet_1", "feu_tribu", "loup", "aurochs", "lapin", "nomade_homme"]
var _ok := true


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _initialize() -> void:
	await process_frame
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_a_plat.json"
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(7)
	var k: Node = p.monde
	var ici: Vector2 = p.humain.position
	var z_perso: int = p.humain.z_index
	for id in DESSOUS:
		var o: Node = k.placer_objet(id, ici + Vector2(0, 4))
		verifier(o.z_index < z_perso and o.z_index > k.traces.z_index, "%s : on marche dessus" % id)
		verifier(o.rayon_solide == 0.0, "%s : ne bloque pas le passage" % id)
	for id in DEVANT:
		var o: Node = k.placer_objet(id, ici + Vector2(0, 40))
		verifier(o.z_index == z_perso, "%s : devant ou derrière selon sa place" % id)
	# ce qui bloque le passage n'est jamais à plat, et rien de vivant non plus
	var plats := 0
	var vivants := 0
	for o in k._tous():
		if is_instance_valid(o) and o.has_method("a_plat") and o.a_plat():
			plats += 1
			if o.rayon_solide > 0.0 or o.def.has("comportement"):
				vivants += 1
	verifier(plats > 20 and vivants == 0, "autour du départ, %d petits objets sous les pieds" % plats)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
