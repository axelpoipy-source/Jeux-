extends SceneTree
## L'ère moderne (docs/moderne.md) : l'arbre se tient, l'électricité fait vivre la cité (centrale, combustible,
## bâtiments branchés servis d'abord), la nuit s'allume, les immeubles remplacent les vieilles maisons.
## Usage : godot --headless --path . -s tests/test_moderne.gd

var _echecs := 0
var _p: Node


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_moderne.json"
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


func _jouer() -> void:
	var etat = root.get_node("Etat")
	var techno = root.get_node("Technologies")
	var d = root.get_node("Donnees")
	await images(3)
	await _p.nouvelle_partie(12)
	await images(10)

	# l'arbre : un passage, et tout en découle dans l'ordre des dates
	var savoirs := {}
	for t in d.technologies:
		savoirs[t["id"]] = t
	var siens: Array = d.technologies.filter(func(t): return t["age"] == "moderne")
	verifier(siens.size() >= 8, "l'ère moderne a ses savoirs (%d)" % siens.size())
	verifier(savoirs["electricite"].has("decouverte_requise"), "le passage attend son minerai")
	for t in siens:
		var avant: Dictionary = savoirs[t["prerequis"][0]]
		verifier(float(avant["il_y_a_ans"]) >= float(t["il_y_a_ans"]), "%s vient après %s" % [t["id"], avant["id"]])

	# la cité, et ses rues d'immeubles
	for id in techno.etats:
		techno.etats[id]["etat"] = "maitrisee"
	_p.monde.placer_objet("feu_tribu", (_p.humain.position + Vector2(40, 0)).round())
	etat.gestion_tribu = true
	etat.etat_tribu = 100.0
	var cite: Node = _p.monde.cite
	await images(40)
	if not cite.existe():
		cite.fonder()
	var aide: GDScript = load("res://tests/aide_cite.gd")
	aide.tracer(cite, "maisons", aide.site(cite, "maisons", Vector2(420, 290), [120, 700]))
	verifier(cite.lots().size() > 0, "des parcelles pour les immeubles")
	for l in cite.lots():
		l["r"] = "batir_immeuble"
		l["v"] = ""
		cite._indexer(l)
		cite._dessiner(l)
	cite._apres_changement()
	verifier(cite.places() >= 60 * cite.lots().size(), "soixante habitants par immeuble")

	# le courant
	var c: Node = cite.courant
	etat.cite["population"] = 1000.0
	etat.reserve["houille"] = 0
	etat.reserve["petrole"] = 0
	c.compter(0.1)
	verifier(c.part() == 0.0 and c.effet("chantier") == 1.0, "sans centrale, pas de courant et rien de plus")
	var fonderie: Node = _poser("batir_fonderie_aluminium")
	verifier(c.coupe(fonderie) and _p.camp.arrete(fonderie), "la fonderie attend le courant")
	var centrale: Node = _poser("batir_centrale_electrique")
	c.compter(0.1)
	verifier(c.part() == 0.0 and not c.tourne(centrale), "une centrale sans rien à brûler ne sert à rien")
	etat.reserve["houille"] = 40
	c.compter(1.0)
	verifier(etat.reserve["houille"] == 40 and c.part() == 0.0 and c.coupe(fonderie), "sans ligne, rien n'est servi et rien ne brûle")
	aide.relier(cite, "ligne_electrique")
	c.compter(1.0)
	verifier(etat.reserve["houille"] == 32, "elle brûle sa houille (%s)" % etat.reserve["houille"])
	verifier(c.part() == 1.0 and not c.coupe(fonderie) and c.tourne(centrale), "tout le monde est éclairé, la fonderie tourne")
	verifier(cite.apport("chantier") > 1.0, "la ville bâtit plus vite")
	etat.cite["population"] = 7000.0
	c.compter(0.1)
	verifier(absf(c.part() - 0.5) < 0.01 and not c.coupe(fonderie), "l'usine d'abord, puis la moitié des habitants")
	etat.reserve["houille"] = 0
	etat.reserve["petrole"] = 10
	c.compter(0.5)
	verifier(c.part() > 0.0 and etat.reserve["petrole"] == 8, "le pétrole prend le relais")

	# la nuit
	etat.temps_jeu += fposmod(0.85 - etat.heure(), 1.0) * float(etat._tribu()["duree_jour_s"])
	c._attente = 0.0
	c._process(0.6)
	verifier(float(c._fenetres.get_shader_parameter("force")) > 0.5, "les fenêtres s'allument la nuit")
	verifier(c._reverberes.size() > 0, "des réverbères le long des rues (%d)" % c._reverberes.size())
	verifier(centrale.sprite.has_node("nuit"), "la centrale a ses verrières allumées")
	etat.reserve["petrole"] = 0
	c.compter(1.0)
	c._attente = 0.0
	c._process(0.6)
	verifier(float(c._fenetres.get_shader_parameter("force")) == 0.0 and c._cheminees.is_empty(), "plus rien à brûler : tout s'éteint")

	# l'aviation raccourcit les expéditions
	var x: Dictionary = d.regne["expeditions"][0]
	var avant: float = _p.monde.cite.regne.jours_de(x)
	_poser("batir_aerodrome")
	cite._memo.clear()
	var apres: float = _p.monde.cite.regne.jours_de(x)
	verifier(apres < avant * 0.7, "par les airs, %.1f journées au lieu de %.1f" % [apres, avant])
	c.compter(1.0)
	cite._memo.clear()
	verifier(c.etat()["a_sec"] == ["aerodrome"] and cite.regne.jours_de(x) > apres, "sans pétrole, l'avion reste au sol")
	etat.reserve["petrole"] = 5
	c.compter(1.0)
	cite._memo.clear()
	verifier(c.etat()["a_sec"].is_empty() and int(etat.reserve.get("petrole", 0)) < 5 and cite.regne.jours_de(x) == apres, "le plein fait, il redécolle")
	etat.reserve["petrole"] = 0

	# une partie d'avant se recharge sans la clé « courant »
	etat.cite.erase("courant")
	verifier(c.part() == 0.0 and c.effet("matieres") == 1.0, "une partie d'avant n'a pas de courant, et tient")
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ (%d)" % _echecs)
	etat.effacer_sauvegarde()
	quit(1 if _echecs else 0)


func _poser(recette: String) -> Node:
	var rec: Dictionary = _p.camp.recette(recette)
	var o: Node = _p.monde.placer_objet(rec["place_objet"], _p.camp.proposer_place(rec))
	return o
