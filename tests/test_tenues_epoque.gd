extends SceneTree
## Une tenue par époque (critique du 24/12, remarque 1) : feuilles présentes au bon découpage, main et
## sommeil retrouvés, habit qui change avec les savoirs, voisins un peu en retard, mode créatif.
## Usage : godot --headless --path . -s tests/test_tenues_epoque.gd

var echecs := 0
var TE: GDScript
var D: Node
var E: Node
var T: Node


func _initialize() -> void:
	_tout.call_deferred()


func verifier(ok: bool, quoi: String) -> void:
	print(("  ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		echecs += 1


func _feuilles(decl: Dictionary) -> Array:
	var res := [str(decl["feuille"])]
	for v in decl.get("directions", {}).values():
		if v.has("feuille"):
			res.append(str(v["feuille"]))
	return res


func _taille(feuille: String) -> Vector2:
	var t: Texture2D = load("res://assets/" + feuille)
	return t.get_size() if t else Vector2.ZERO


func _dessins() -> void:
	var tenues: Array = D.population["variantes"].map(func(v): return v["tenues"])
	tenues.append(D.population["variante_enfant"]["tenues"])
	var manque := []
	var decoupe := []
	var mains := []
	var lits := []
	var poses: Dictionary = D.outils_en_main.get("poses", {})
	for ep in D.tenues_epoque["epoques"]:
		for t in tenues:
			for porte in D.tenues_epoque["coupes"]:
				var decl: Dictionary = TE.choisir(t, porte, ep["id"])
				var source: Dictionary = t[D.tenues_epoque["origines"][TE.coupe(porte)]]
				var fs := _feuilles(decl)
				var sources := _feuilles(source)
				for i in fs.size():
					if not fs[i].begins_with(TE.DOSSIER) or not ResourceLoader.exists("res://assets/" + fs[i]):
						manque.append(fs[i])
					elif _taille(fs[i]) != _taille(sources[i]):
						decoupe.append(fs[i])
					if TE.origine(fs[i]) != sources[i] or poses.has(sources[i]) != poses.has(TE.origine(fs[i])):
						mains.append(fs[i])
				var lit: Array = TE.dormeur(decl["feuille"])
				if lit.is_empty() or not ResourceLoader.exists("res://assets/sprites/sommeil/%s.png" % lit[0]) or not ResourceLoader.exists("res://assets/sprites/sommeil/ombre_%s.png" % lit[0]):
					lits.append(decl["feuille"])
	verifier(manque.is_empty(), "chaque personne a son dessin à chaque époque %s" % str(manque))
	verifier(decoupe.is_empty(), "même découpage que le dessin d'origine %s" % str(decoupe))
	verifier(mains.is_empty(), "la main qui tient l'outil est retrouvée %s" % str(mains))
	verifier(lits.is_empty(), "chacun a son dormeur %s" % str(lits))
	var cles: Dictionary = D.tenues_epoque["cles"]
	var mauvaises: Array = D.tenues_epoque["teintures"].keys().filter(func(n):
		return cles.keys().any(func(k): return D.tenues_epoque["teintures"][n][k].size() != cles[k].size()))
	verifier(mauvaises.is_empty(), "chaque teinture a toutes ses nuances %s" % str(mauvaises))
	for ep in D.tenues_epoque["epoques"]:
		verifier(D.technologies_par_id.has(ep["savoir"]), "le savoir « %s » existe" % ep["savoir"])


func _tout() -> void:
	E = root.get_node("Etat")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	TE = load("res://scripts/tenues_epoque.gd")
	E.FICHIER_SAUVEGARDE = "user://test_tenues_epoque.json"
	_dessins()

	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(7)
	for i in 5:
		await process_frame
	var h: Node = p.humain
	verifier(TE.actuelle() == "" and not h.feuille().begins_with(TE.DOSSIER), "à la préhistoire, les peaux")
	for ep in D.tenues_epoque["epoques"]:
		T.etats[ep["savoir"]]["etat"] = T.MAITRISEE
		h.mettre_a_jour_apparence()
		verifier(TE.actuelle() == ep["id"] and h.feuille().contains("_%s_" % ep["id"]), "« %s » maîtrisé : le héros change d'habit" % ep["savoir"])
	verifier(h.sprite.material != null, "l'habit a sa teinture")

	# les voisins suivent, avec du retard
	var mv: Node = p.monde.vivant
	var jour: float = mv.jour_s()
	mv.maitrises["bronze"] = 1000.0
	var retard: Array = D.tenues_epoque["voisins"]["delai_jours"]
	var s := {"cle": "essai"}
	verifier(mv._epoque_habits(s, 1000.0 + jour * float(retard[0]) * 0.9) == "", "un village voisin garde d'abord ses peaux")
	verifier(mv._epoque_habits(s, 1001.0 + jour * float(retard[1])) == "bronze", "puis il s'habille comme le joueur")

	E.creatif = true
	E.monde_creatif = {"epoque": "prehistoire"}
	verifier(TE.actuelle() == "", "mode créatif : peaux dans un monde préhistorique")
	E.monde_creatif = {"epoque": "antiquite"}
	verifier(TE.actuelle() == "classique", "mode créatif : drapés dans un monde antique")
	E.creatif = false
	E.effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
