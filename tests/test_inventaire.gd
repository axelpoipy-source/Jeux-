extends SceneTree
## Vérifie le sac à dos et l'équipement : un outil obtenu s'équipe seul s'il y a de la place ou
## s'il est meilleur, prendre un outil en main fait glisser l'ancien à la ceinture, seuls les
## outils équipés servent (minage, pêche), un outil consommé quitte l'équipement, l'équipement
## survit à la sauvegarde, et le panneau du sac s'ouvre avec une case par ressource.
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


func _jouer() -> void:
	await process_frame
	p.nouvelle_partie(42)
	await process_frame
	verifier(E.equipement.is_empty(), "on part les mains vides")
	E.ajouter({"percuteur": 1})
	verifier(E.equipement.get("main", "") == "percuteur", "le premier outil se prend en main seul")
	E.ajouter({"harpon": 1})
	verifier(E.equipement.get("ceinture", "") == "harpon", "le deuxième va à la ceinture")
	E.ajouter({"pic_pierre": 1})
	verifier(E.equipement.get("main", "") == "pic_pierre", "un meilleur outil de même geste remplace le moins bon")
	verifier(E.equipement.get("ceinture", "") == "harpon", "le harpon reste à la ceinture")
	verifier(not E.est_equipe("percuteur") and E.quantite("percuteur") == 1, "le percuteur retourne au sac")
	verifier(E.outil_pour("miner") == "pic_pierre", "le pic sert à miner")
	verifier(E.outil_pour("pecher") == "harpon", "le harpon sert à pêcher")

	E.equiper("percuteur")
	verifier(E.equipement.get("main", "") == "percuteur" and E.equipement.get("ceinture", "") == "pic_pierre", "prendre le percuteur en main : le pic glisse à la ceinture")
	verifier(not E.est_equipe("harpon"), "le harpon retourne au sac")
	E.equiper("pic_pierre")
	verifier(E.equipement.get("main", "") == "pic_pierre" and E.equipement.get("ceinture", "") == "percuteur", "un outil de la ceinture remonte en main")
	E.equiper("bois")
	verifier(E.equipement.get("main", "") == "pic_pierre", "ce qui n'est pas un outil ne s'équipe pas")

	# seuls les outils équipés servent
	var bloc: Node = _premier("bloc_mine")
	if bloc:
		verifier(bloc.verifier()["ok"], "avec un outil équipé, on mine")
		E.desequiper("main")
		E.desequiper("ceinture")
		var v: Dictionary = bloc.verifier()
		verifier(not v["ok"] and v["raison"] == root.get_node("Donnees").inventaire["message_outil_au_sac"], "outil au fond du sac : il faut le prendre en main")
		E.equiper("percuteur")
		verifier(bloc.verifier()["ok"], "percuteur en main : on mine à nouveau")
	var poisson: Node = null
	for o in p.monde.objets:
		if is_instance_valid(o) and o.def.get("requiert", {}).get("outil", "") == "harpon":
			poisson = o
			break
	if poisson:
		root.get_node("Technologies").etats["peche"]["etat"] = "maitrisee"
		E.desequiper("ceinture")
		E.equiper("percuteur")
		verifier(not E.est_equipe("harpon") and not poisson.verifier()["ok"], "harpon au sac : pas de pêche")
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
	E.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	verifier(E.equipement == avant, "l'équipement survit à la sauvegarde (%s)" % [E.equipement])
	d.erase("equipement")
	E.equipement.clear()
	E.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	verifier(E.est_equipe("pic_pierre"), "ancienne sauvegarde : les outils du stock s'équipent seuls")

	# le panneau du sac
	E.ajouter({"bois": 3, "baies": 2})
	p.hud.basculer("sac")
	await process_frame
	await process_frame
	var ids := {}
	for c in p.hud._panneau.find_children("*", "Button", true, false):
		if c.has_meta("ressource"):
			ids[c.get_meta("ressource")] = true
	verifier(ids.has("bois") and ids.has("baies") and ids.has("pic_pierre"), "le sac montre une case par ressource (%s)" % [ids.keys()])
	p.hud._toucher_sac("percuteur")
	verifier(E.equipement.get("main", "") == "percuteur", "toucher un outil du sac le prend en main")
	p.hud.basculer("sac")
	verifier(p.hud._panneau == null, "le sac se referme")
	_fin()


func _fin() -> void:
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
