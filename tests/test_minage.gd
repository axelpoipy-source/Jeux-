extends SceneTree
## Vérifie le minage : roches présentes dans le monde, gisement reproductible, outil obligatoire,
## rendement selon l'outil, veines pauvres perdues puis récupérées par le broyage-lavage,
## épuisement en étapes avec trace.
## Usage : godot --headless --path . -s tests/test_minage.gd

var p: Node
var E: Node
var T: Node
var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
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
	for id in ["bloc_rocher", "bloc_craie", "flanc_rocheux", "andouiller_sol"]:
		verifier(_premier(id) != null, "le monde contient : " + id)
	var bloc: Node = _premier("bloc_rocher")
	if bloc == null:
		return _fin()
	var id_h: int = p.humain.membre_id

	# gisement tiré de la graine : identique si on le tire à nouveau
	var g0: Dictionary = bloc.gisement.duplicate()
	load("res://scripts/minage.gd").preparer(bloc)
	verifier(bloc.gisement == g0, "gisement reproductible (%s)" % [g0])

	# à mains nues : impossible
	E.inventaire.clear()
	verifier(not bloc.verifier()["ok"], "on ne casse pas la roche à mains nues")

	# percuteur : une veine pauvre est perdue et fait naître l'idée du broyage
	bloc.gisement = {"minerai": "ocre", "teneur": 0.2}
	bloc.minage_reste = {}
	E.inventaire["percuteur"] = 1
	verifier(bloc.verifier()["ok"], "avec un percuteur, on peut miner")
	bloc.agir(id_h)
	verifier(E.quantite("pierre") >= 1, "un coup de percuteur détache de la pierre (%d)" % E.quantite("pierre"))
	verifier(E.quantite("ocre") == 0 and E.quantite("gravats_ocre") == 0, "veine pauvre perdue avec le percuteur")
	verifier(T.etat("broyage_ocre") == "eclairee", "la veine perdue éclaire le broyage de l'ocre")
	verifier(bloc.sprite.animation == "ocre_pauvre" and bloc.sprite.frame == 1, "la roche montre sa veine et s'entame (%s, %d)" % [bloc.sprite.animation, bloc.sprite.frame])

	# procédé connu : la même veine donne des gravats à laver
	T.etats["broyage_ocre"]["etat"] = "en_apprentissage"
	bloc.agir(id_h)
	verifier(E.quantite("gravats_ocre") >= 1, "broyage connu : la veine pauvre donne des gravats (%d)" % E.quantite("gravats_ocre"))
	bloc.agir(id_h)
	verifier(bloc.epuise, "le bloc s'épuise après 3 coups")
	var trace := false
	for t in p.monde.traces.actives:
		if t["id"] == "eboulis" and abs(t["x"] - bloc.position.x) < 1.0:
			trace = true
	verifier(trace, "le bloc épuisé laisse des éboulis")

	# rendement : sur 3 coups, le pic en bois de cerf détache plus que le percuteur et prend la veine pauvre
	var autre: Node = _premier("bloc_rocher")
	var b2: Node = _premier("bloc_craie")
	if autre and b2:
		E.inventaire.clear()
		E.inventaire["percuteur"] = 1
		autre.gisement = {"minerai": "ocre", "teneur": 0.6}
		autre.minage_reste = {}
		var duree_percuteur: float = autre.duree_usage()
		for k in 3:
			autre.agir(id_h)
		var pierre_percuteur: int = E.quantite("pierre")
		var ocre_percuteur: int = E.quantite("ocre")
		E.inventaire.clear()
		E.inventaire["pic_andouiller"] = 1
		E.inventaire["percuteur"] = 1
		b2.gisement = {"minerai": "ocre", "teneur": 0.6}
		b2.def = b2.def.duplicate(true)
		b2.def["minage"] = autre.def["minage"]
		b2.minage_reste = {}
		verifier(b2.duree_usage() < duree_percuteur, "le meilleur outil frappe plus vite")
		for k in 3:
			b2.agir(id_h)
		verifier(E.quantite("pierre") > pierre_percuteur, "plus de pierre au pic qu'au percuteur (%d contre %d)" % [E.quantite("pierre"), pierre_percuteur])
		verifier(E.quantite("ocre") > ocre_percuteur, "plus d'ocre au pic qu'au percuteur (%d contre %d)" % [E.quantite("ocre"), ocre_percuteur])
	else:
		verifier(false, "deux roches pour comparer les outils")

	# lavage des gravats : recette au bord de l'eau
	var lav: Dictionary = {}
	for r in root.get_node("Donnees").recettes:
		if r["id"] == "laver_gravats_ocre":
			lav = r
	verifier(not lav.is_empty() and lav in p.recettes_visibles(), "le lavage des gravats est proposé pendant l'apprentissage")

	# sauvegarde : la roche entamée garde son état
	var flanc: Node = _premier("flanc_rocheux")
	if flanc:
		E.inventaire["pic_pierre"] = 1
		flanc.agir(id_h)
		flanc.agir(id_h)
		var d: Dictionary = flanc.vers_dict()
		flanc.usages = 0
		flanc.depuis_dict(d)
		verifier(flanc.usages == 2 and flanc.sprite.frame == 1, "flanc entamé restauré (étape %d)" % flanc.sprite.frame)
	_fin()


func _fin() -> void:
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
