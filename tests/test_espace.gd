extends SceneTree
## L'espace et le futur (docs/moderne.md) : les savoirs s'enchaînent, chaque mission se lance d'un centre spatial
## branché, les colonies grandissent, Mars verdit, et des colonies vivantes font la victoire, une seule fois.
## Usage : godot --headless --path . -s tests/test_espace.gd

var _echecs := 0
var _p: Node


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_espace.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func verifier(ok: bool, texte: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + texte)
	if not ok:
		_echecs += 1


func images(n: int) -> void:
	for i in n:
		await process_frame


func _poser(recette: String) -> Node:
	var rec: Dictionary = _p.camp.recette(recette)
	return _p.monde.placer_objet(rec["place_objet"], _p.camp.proposer_place(rec))


func _jouer() -> void:
	var etat = root.get_node("Etat")
	var techno = root.get_node("Technologies")
	var d = root.get_node("Donnees")
	await images(3)
	await _p.nouvelle_partie(7)
	await images(10)

	# les données se tiennent : astres, savoirs, images, missions dans un ordre possible
	var missions: Array = d.espace["missions"]
	var ids: Array = missions.map(func(m): return m["id"])
	var astres: Array = d.espace["astres"].map(func(a): return a["id"])
	for m in missions:
		var bon: bool = m["astre"] in astres and d.technologies_par_id.has(m["technologie"]) and ResourceLoader.exists("res://assets/" + m["icone"])
		for a in m.get("apres", []):
			bon = bon and ids.find(a) < ids.find(m["id"]) and ids.has(a)
		for r in m["cout"]:
			bon = bon and d.ressources.has(r)
		verifier(bon, "mission %s : astre, savoir, image, ordre et prix" % m["id"])
	for t in d.technologies.filter(func(x): return x["age"] == "futurisme"):
		var avant: Dictionary = d.technologies_par_id[t["prerequis"][0]]
		verifier(float(avant["il_y_a_ans"]) >= float(t["il_y_a_ans"]), "%s vient après %s" % [t["id"], avant["id"]])

	for id in techno.etats:
		techno.etats[id]["etat"] = "maitrisee"
	_p.monde.placer_objet("feu_tribu", (_p.humain.position + Vector2(40, 0)).round())
	etat.gestion_tribu = true
	var cite: Node = _p.monde.cite
	await images(40)
	if not cite.existe():
		cite.fonder()
	etat.cite["population"] = 5000.0
	var e: Node = cite.espace
	verifier(e.refus("satellite_meteo") == str(d.espace["textes"]["refus"]["batiment"]), "sans centre spatial, rien ne part")
	var pas := _poser("batir_centre_spatial")
	verifier(pas != null and pas.def["fenetre"] == "espace", "le centre spatial ouvre sa fenêtre")
	verifier(e.refus("satellite_meteo") == str(d.espace["textes"]["refus"]["courant"]), "sans courant non plus")
	_poser("batir_champ_solaire")
	cite.courant.compter(0.01)
	verifier(not _p.camp.arrete(pas), "un champ solaire suffit à l'éclairer, sans rien brûler")
	verifier(e.refus("satellite_meteo").begins_with("Il manque"), "il faut de quoi bâtir la fusée")
	verifier(e.refus("alunissage") != "" and not e.lancer("alunissage"), "la Lune attend le premier satellite")

	# les missions, l'une après l'autre
	var recolte: float = cite.apport("recolte")
	for m in missions:
		for r in m["cout"]:
			etat.cite["stock"][r] = float(m["cout"][r])
			etat.reserve.erase(r)
		var avant: float = etat.cite["population"]
		verifier(e.refus(m["id"]) == "", "on peut lancer %s (%s)" % [m["id"], e.refus(m["id"])])
		verifier(e.lancer(m["id"]) and e._phase == "allumage", "décollage : %s" % m["id"])
		verifier(m["cout"].keys().all(func(r): return cite.stock(r) == 0), "son prix est payé")
		if m.has("habitants"):
			verifier(etat.cite["population"] == avant - int(m["gens"]), "les colons quittent la cité")
		if m["id"] == "terraformation":
			var mars: Dictionary = d.espace["astres"][2]
			var debut: String = e.image_de(mars)
			e.compter(float(m["jours"]) * 0.6)
			verifier(e.image_de(mars) != debut, "Mars change de visage en route")
		e.compter(float(m["jours"]) * 0.5)
		e.compter(float(m["jours"]) * 0.51)
		verifier(e.faite(m["id"]) and e.en_vol(m["id"]).is_empty(), "%s réussie" % m["nom"])
		verifier(e.refus(m["id"]) != "", "elle ne se refait pas")
		if m["id"] == "alunissage":
			verifier(int(etat.tout_le_stock().get("roche_lunaire", 0)) >= 8, "des roches de la Lune à la réserve")
	cite._memo.clear()
	verifier(cite.apport("recolte") > recolte, "le satellite météo aide les récoltes")
	verifier(cite.apport("savoir") > 1.0, "le télescope aide les savants")
	var roches := int(etat.tout_le_stock().get("roche_lunaire", 0))
	e.compter(1.0)
	verifier(int(etat.tout_le_stock().get("roche_lunaire", 0)) >= roches + 3, "la mine de la Lune livre chaque jour")
	var par_jour := func(id): return int(root.get_node("Donnees").espace["missions"].filter(func(m): return m["id"] == id)[0].get("par_jour", {}).get("roche_lunaire", 0))
	verifier(par_jour.call("base_lunaire") > par_jour.call("mine_lune"), "la base lunaire creuse plus que la mine : Mars et l'arche n'attendent pas des heures")

	# la victoire
	for i in 40:
		e.compter(0.5)
	verifier(e.habitants("mars") >= 1000 and e.habitants("proxima") >= 500, "Mars : %d, Proxima : %d" % [e.habitants("mars"), e.habitants("proxima")])
	verifier(etat.cite["espace"]["gagne"], "victoire")
	_p.hud._bandeau_age = null
	e.compter(0.5)
	verifier(_p.hud._bandeau_age == null, "elle ne s'annonce qu'une fois")
	verifier(e.places("mars") == 200000 and e.habitants("mars") <= 200000, "Mars peut encore grandir")

	# la fusée monte, puis revient
	e._passer("montee")
	e._process(3.0)
	var h: float = e.hauteur()
	e._process(2.0)
	verifier(h > 0.0 and e.hauteur() > h, "la fusée monte")
	e._process(3.0)
	e._process(41.0)
	verifier(e._phase == "descente" and e.hauteur() > 100.0, "et la même revient se poser")
	e._process(9.0)
	verifier(e._phase == "prete" and e.hauteur() == 0.0, "debout sur son pas de tir")

	# la fenêtre
	for a in astres:
		_p.hud._ouvrir("espace", a)
		await images(3)
		verifier(_p.hud._panneau_nom == "espace" and _p.hud._panneau.find_children("*", "TextureButton", true, false).filter(func(b): return b.has_meta("astre")).size() == 4, "la fenêtre montre %s" % a)
	_p.hud.fermer_panneau()

	etat.cite.erase("espace")
	cite._memo.clear()
	verifier(e.effet("recolte") == 1.0 and e.habitants("mars") == 0, "une partie d'avant se recharge sans l'espace")
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ (%d)" % _echecs)
	etat.effacer_sauvegarde()
	quit(1 if _echecs else 0)
