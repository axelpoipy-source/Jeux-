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
		if is_instance_valid(o) and (o.def["id"] == id or o.def.get("categorie", "") == id) and not o.epuise:
			return o
	return null


func _tous(id: String) -> Array:
	var res := []
	for o in p.monde.objets:
		if is_instance_valid(o) and (o.def["id"] == id or o.def.get("categorie", "") == id) and not o.epuise:
			res.append(o)
	return res


func _jouer() -> void:
	await process_frame
	p.nouvelle_partie(42)
	await process_frame
	for id in ["bloc_mine", "craie_mine", "flanc_mine", "andouiller_sol"]:
		verifier(_premier(id) != null, "le monde contient : " + id)
	var especes := {}
	for o in p.monde.objets:
		if o.def.has("minage"):
			especes[o.def["id"]] = true
	verifier(especes.size() >= 4, "plusieurs sortes de roches dans le monde (%s)" % [especes.keys()])
	var bloc: Node = _premier("bloc_mine")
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
	E.ajouter({"percuteur": 1})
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
	var blocs := _tous("bloc_mine")
	var autre: Node = blocs[0] if blocs.size() > 1 else null
	var b2: Node = blocs[1] if blocs.size() > 1 else null
	if autre and b2:
		E.inventaire.clear()
		E.ajouter({"percuteur": 1})
		autre.gisement = {"minerai": "ocre", "teneur": 0.6}
		autre.minage_reste = {}
		var duree_percuteur: float = autre.duree_usage()
		for k in 3:
			autre.agir(id_h)
		var pierre_percuteur: int = E.quantite("pierre")
		var ocre_percuteur: int = E.quantite("ocre")
		E.inventaire.clear()
		E.ajouter({"pic_andouiller": 1})
		E.ajouter({"percuteur": 1})
		E.equiper("pic_andouiller")     # seul l'outil EN MAIN frappe (règle d'Axel du 20/12)
		b2.gisement = {"minerai": "ocre", "teneur": 0.6}
		b2.def = autre.def.duplicate(true)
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
	verifier(not lav.is_empty() and E.savoir_atteint(lav), "le lavage des gravats peut se trouver à l'atelier pendant l'apprentissage")

	# sauvegarde : la roche entamée garde son état
	var flanc: Node = _premier("flanc_mine")
	if flanc:
		E.ajouter({"pic_pierre": 1})
		E.equiper("pic_pierre")
		flanc.agir(id_h)
		flanc.agir(id_h)
		var d: Dictionary = flanc.vers_dict()
		flanc.usages = 0
		flanc.depuis_dict(d)
		verifier(flanc.usages == 2 and flanc.sprite.frame == 1, "flanc entamé restauré (étape %d)" % flanc.sprite.frame)

	# géologie : filons continus, zones riches ou pauvres, rareté relative proche du réel
	var M = load("res://scripts/minage.gd")
	var compte := {"silex": 0, "ocre": 0, "malachite": 0}
	var par_province := {}
	for mid in compte:
		for sg in 3000:
			var nf: int = M.filons(mid, sg).size()
			compte[mid] += nf
			if mid == "ocre":
				par_province[sg / 6] = int(par_province.get(sg / 6, 0)) + nf
	print("    filons sur 3000 segments : ", compte)
	verifier(compte["silex"] > compte["ocre"] and compte["ocre"] > 10 * compte["malachite"], "silex plus commun que l'ocre, cuivre au moins 10 fois plus rare")
	verifier(compte["malachite"] > 0, "le cuivre existe hors du filon garanti, rarement")
	var vals: Array = par_province.values()
	vals.sort()
	verifier(int(vals[vals.size() - 1]) >= 4 * maxi(1, int(vals[vals.size() / 4])), "certaines zones sont bien plus riches en ocre que d'autres")
	var f0: Dictionary = {}
	for sg in 200:
		var fs: Array = M.filons("ocre", sg)
		if not fs.is_empty():
			f0 = fs[0]
			break
	if not f0.is_empty():
		var x0: float = f0["x"]
		var demi: float = f0["demi_largeur"]
		verifier(M.teneur_a("ocre", x0) >= float(f0["teneur"]) - 0.001, "teneur maximale au cœur du filon")
		verifier(M.teneur_a("ocre", x0 + demi * 0.5) > 0.0 and M.teneur_a("ocre", x0 + demi * 0.5) < M.teneur_a("ocre", x0), "le filon s'appauvrit vers ses bords, des roches voisines le partagent")

	# pont vers le bronze : argile et poterie, puis filon de cuivre révélé par la poterie maîtrisée
	verifier(_premier("argile_sol") != null, "le monde contient de l'argile")
	var cuivre: Node = _premier("flanc_cuivre")
	verifier(cuivre != null, "le monde contient un filon de cuivre")
	if cuivre:
		var depart := int(root.get_node("Donnees").generation["segment_depart"])
		verifier(abs(int(cuivre.position.x) / 480 - depart) >= 8, "le filon de cuivre est loin du départ")
		E.inventaire.clear()
		E.ajouter({"pic_andouiller": 1})
		E.equiper("pic_andouiller")
		verifier(cuivre.sprite.animation == "sterile", "avant la poterie, le filon paraît stérile")
		cuivre.agir(id_h)
		verifier(E.quantite("malachite") == 0, "avant la poterie, on n'en tire pas de malachite")
		T.etats["poterie"]["etat"] = "maitrisee"
		T.technologie_maitrisee.emit("poterie")
		verifier(cuivre.sprite.animation.begins_with("malachite_"), "la poterie maîtrisée révèle la malachite (%s)" % cuivre.sprite.animation)
		cuivre.agir(id_h)
		cuivre.agir(id_h)
		verifier(E.quantite("malachite") >= 1, "le filon donne de la malachite (%d)" % E.quantite("malachite"))
	_fin()


func _fin() -> void:
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d échec(s)" % echecs)
	quit(1 if echecs > 0 else 0)
