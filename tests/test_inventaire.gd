extends SceneTree
## Vérifie le sac à dos et la barre d'inventaire : un outil obtenu se range seul dans la barre, la
## case choisie (molette, chiffres, toucher) est ce qu'on a en main, seul l'outil en main sert, un
## vivre en main se mange, ce qui est épuisé quitte la barre, la barre survit à la sauvegarde (et
## reprend celles d'avant), et le panneau du sac s'ouvre avec une case par ressource.
## Usage : godot --headless --path . -s tests/test_inventaire.gd

var p: Node
var E: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	E.effacer_sauvegarde()
	p = load("res://scenes/partie.tscn").instantiate()
	root.add_child(p)
	_jouer()


func _premier(id: String) -> Node:
	for o in p.monde.objets:
		if is_instance_valid(o) and o.def["id"] == id and not o.epuise:
			return o
	return null


func _molette(bouton: int, ctrl := false) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = bouton
	m.pressed = true
	m.ctrl_pressed = ctrl
	p.hud._unhandled_input(m)


func _jouer() -> void:
	await process_frame
	p.nouvelle_partie(42)
	await process_frame
	verifier(E.equipement.is_empty(), "on part les mains vides")
	E.ajouter({"percuteur": 1})
	verifier(E.en_main() == "percuteur", "mains vides : le premier outil se prend en main seul")
	E.ajouter({"harpon": 1})
	verifier(E.equipement.get("case2", "") == "harpon" and E.en_main() == "percuteur", "le deuxième va dans la case suivante")
	E.ajouter({"bois": 3})
	verifier(not E.est_equipe("bois"), "un matériau reste au fond du sac")
	E.ajouter({"mure": 2, "pomme": 1, "poire": 1, "merise": 1})
	verifier(E.equipement.get("case8", "") == "mure" and E.equipement.values().filter(E.est_aliment).size() == 3,
		"les vivres se rangent par la droite, trois sortes au plus (%s)" % [E.equipement])
	E.ajouter({"pic_pierre": 1})
	verifier(E.outil_pour("miner") == "pic_pierre" and E.outil_pour("pecher") == "harpon", "la barre propose le meilleur outil de chaque geste")

	# choisir une case : molette, chiffres, toucher
	_molette(MOUSE_BUTTON_WHEEL_DOWN)
	verifier(E.en_main() == "harpon", "molette vers le bas : case suivante")
	OS.delay_msec(60)
	_molette(MOUSE_BUTTON_WHEEL_UP)
	verifier(E.en_main() == "percuteur", "molette vers le haut : case précédente")
	OS.delay_msec(60)
	_molette(MOUSE_BUTTON_WHEEL_UP)
	verifier(E.case_main == "case8", "la molette fait le tour")
	_molette(MOUSE_BUTTON_WHEEL_UP, true)
	verifier(E.case_main == "case8", "Ctrl + molette ne change pas de case")
	var t := InputEventKey.new()
	t.physical_keycode = KEY_3
	t.keycode = KEY_QUOTEDBL
	t.pressed = true
	p.hud._unhandled_input(t)
	verifier(E.en_main() == "pic_pierre", "touche du 3 (clavier français) : troisième case")
	p.hud.barre.case_de("case8").pressed.emit()
	verifier(E.en_main() == "mure", "toucher une case la prend en main")

	# se servir de ce qu'on a en main
	var m: Dictionary = E.membres[0]
	m["besoins"]["nourriture"] = 30.0
	p.hud.barre.case_de("case8").pressed.emit()
	verifier(E.quantite("mure") == 1 and m["besoins"]["nourriture"] > 30.0, "toucher encore la case : on mange une mûre")
	m["besoins"]["nourriture"] = 100.0
	m["besoins"]["eau"] = 100.0
	m["besoins"]["sante"] = 100.0
	p.hud.utiliser_main()
	verifier(E.quantite("mure") == 1, "rassasié : rien n'est gâché")
	m["besoins"]["nourriture"] = 30.0
	p.hud.utiliser_main()
	verifier(E.quantite("mure") == 0 and E.est_aliment(E.en_main()), "la dernière mangée, un autre vivre du sac prend sa place (%s)" % E.en_main())
	E.equiper("bois")
	verifier(E.en_main() == "bois", "un matériau se prend en main aussi")
	p.hud.utiliser_main()
	verifier(p.hud._panneau_nom == "fabriquer" and p.hud.pieces_atelier.size() == 1, "s'en servir : il se pose sur la peau de l'atelier")
	p.hud.pieces_atelier.clear()
	p.hud.fermer_panneau()

	# ranger la barre
	E.ranger_en_case("percuteur", "case2")
	verifier(E.equipement["case2"] == "percuteur" and E.equipement["case1"] == "harpon", "glisser sur une case prise : les deux échangent")
	E.desequiper("case1")
	verifier(not E.est_equipe("harpon") and E.quantite("harpon") == 1, "ôté de la barre, il reste au fond du sac")
	E.ajouter({"baie_sureau": 1, "biface": 1, "racloir": 1, "lance": 1, "arc": 1, "filet": 1})
	verifier(E.equipement.size() == 8 and E.est_equipe("lance"), "barre pleine : les outils prennent la place des vivres")
	E.ajouter({"hache_bronze": 1})
	verifier(E.est_equipe("hache_bronze") and not E.est_equipe("biface"), "un meilleur outil prend la place d'un moins bon du même geste")

	# seul l'outil en main sert
	E.equipement.clear()
	E.equiper("percuteur")
	var bloc: Node = _premier("bloc_mine")
	if bloc:
		verifier(bloc.verifier()["ok"], "percuteur en main, on mine")
		E.choisir_case("case5")
		verifier(bloc.verifier()["raison"] == root.get_node("Donnees").inventaire["message_outil_barre"], "outil dans une autre case : il faut la choisir")
		E.equipement.clear()
		verifier(bloc.verifier()["raison"] == root.get_node("Donnees").inventaire["message_outil_au_sac"], "outil au fond du sac : il faut le prendre en main")
	var poisson: Node = null
	for o in p.monde.objets:
		if is_instance_valid(o) and o.def.get("requiert", {}).get("outil", "") == "harpon":
			poisson = o
			break
	if poisson:
		root.get_node("Technologies").etats["peche"]["etat"] = "maitrisee"
		E.equiper("percuteur")
		verifier(not poisson.verifier()["ok"], "harpon au sac : pas de pêche")
		E.equiper("harpon")
		verifier(poisson.verifier()["ok"], "harpon en main : on pêche")

	# un outil consommé (recette, perte) quitte l'équipement
	E.retirer({"harpon": 1})
	verifier(not E.est_equipe("harpon") and E.emplacement_de("harpon") == "", "un outil disparu quitte la main")

	# sauvegarde
	E.equiper("pic_pierre")
	var d: Dictionary = E.vers_dict()
	var avant: Dictionary = E.equipement.duplicate()
	E.equipement.clear()
	E.case_main = "case1"
	E.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	verifier(E.equipement == avant and E.en_main() == "pic_pierre", "la barre et la main survivent à la sauvegarde (%s)" % [E.equipement])
	d.erase("case_main")
	d["equipement"] = {"main": "pic_pierre", "ceinture": "percuteur"}
	E.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	verifier(E.en_main() == "pic_pierre" and E.equipement["case2"] == "percuteur" and E.est_equipe("lance"),
		"sauvegarde d'avant la barre : l'outil en main y reste, celui de la ceinture suit, le reste se range")

	# le panneau du sac
	E.ajouter({"bois": 3})
	p.hud.basculer("sac")
	await process_frame
	await process_frame
	var ids := {}
	for c in p.hud._panneau.find_children("*", "Button", true, false):
		if c.has_meta("ressource"):
			ids[c.get_meta("ressource")] = true
	verifier(ids.has("bois") and ids.has("pic_pierre"), "le sac montre une case par ressource (%s)" % [ids.keys()])
	p.hud._toucher_sac("percuteur")
	verifier(E.en_main() == "percuteur", "toucher un outil du sac le prend en main")
	p.hud.basculer("sac")
	verifier(p.hud._panneau == null, "le sac se referme")
	_fin()


func _fin() -> void:
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
