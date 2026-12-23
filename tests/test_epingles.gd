extends SceneTree
## Repères posés par le joueur sur la carte du monde (Axel, 23/12) : toucher la carte ouvre le choix
## des symboles, glisser la déplace sans rien ouvrir ; un repère se montre à l'écran de jeu ou non, un
## par un ou tous d'un coup ; il se change, se retire, et la sauvegarde le garde.
## Usage : godot --headless --path . -s tests/test_epingles.gd

var _partie: Node
var _n := 0
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_epingles_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _vue() -> Control:
	for c in _partie.hud._panneau.find_children("*", "Control", true, false):
		if c.has_method("epingler_ici"):
			return c
	return null


func _bouton(nom: String) -> Button:
	return _partie.hud._panneau.find_child(nom, true, false) as Button


func _doigt(vue: Control, p: Vector2, appuie: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = appuie
	ev.position = p
	vue._gui_input(ev)


func _toucher(vue: Control, p: Vector2) -> void:
	_doigt(vue, p, true)
	_doigt(vue, p, false)


func _ecran() -> Array:
	for c in _partie.hud._racine.get_children():
		if c.has_method("montres"):
			return c.montres()
	return []


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 8:
		return false
	var hud = _partie.hud
	var a = _partie.monde.atlas
	var h: Node2D = _partie.humain
	match _n:
		8:
			hud.fermer_panneau()
			verifier(a.epingles.is_empty() and _ecran().is_empty(), "aucun repère au départ")
			hud.basculer("carte")
		14:
			var vue := _vue()
			verifier(_bouton("OeilReperes").disabled, "l'œil ne sert à rien sans repère")
			# glisser : la carte bouge, rien ne s'ouvre
			var avant: Vector2 = vue._centre
			_doigt(vue, vue.size / 2, true)
			for k in 4:
				var ev := InputEventMouseMotion.new()
				ev.position = vue.size / 2 + Vector2(4, 0) * (k + 1)
				ev.relative = Vector2(4, 0)
				vue._gui_input(ev)
			_doigt(vue, vue.size / 2 + Vector2(16, 0), false)
			verifier(vue._bulle == null and absf((avant.x - vue._centre.x) * vue._zoom() - 16.0) < 0.1, "glisser déplace la carte sans poser de repère")
			vue.recentrer()
			# toucher : choix des symboles, puis le repère au point touché
			var p: Vector2 = vue.size / 2 + Vector2(40, 12)
			_toucher(vue, p)
			verifier(vue._bulle != null and a.epingles.is_empty(), "toucher la carte ouvre le choix des symboles")
			var cadre := Rect2(Vector2.ZERO, vue.size)
			verifier(cadre.encloses(Rect2(vue._bulle.position, vue._bulle.get_combined_minimum_size())), "le choix tient dans la carte")
			# le choix laisse voir l'endroit visé, où qu'il soit sur la carte
			var caches := 0
			for x in [0.05, 0.3, 0.5, 0.7, 0.95]:
				for y in [0.1, 0.4, 0.5, 0.7, 0.95]:
					var q: Vector2 = vue.size * Vector2(x, y)
					var t: Vector2 = vue._bulle.get_combined_minimum_size()
					if Rect2(vue._place_bulle(q, t, ""), t).grow(-0.5).has_point(q):
						caches += 1
			verifier(caches == 0, "le choix ne cache jamais l'endroit visé (%d)" % caches)
			_bouton("eau").pressed.emit()
			verifier(a.epingles.size() == 1 and a.epingles["e1"]["symbole"] == "eau", "choisir un symbole pose le repère")
			var pos := Vector2(a.epingles["e1"]["x"], a.epingles["e1"]["y"])
			var voulu: Vector2 = h.position + Vector2(40, 12) / vue._zoom() * a.case_u
			verifier(pos.distance_to(voulu) < a.case_u, "il est là où on a touché")
			verifier(not _bouton("OeilReperes").disabled, "l'œil de tous les repères s'allume")
			_toucher(vue, Vector2(4, 4))
			verifier(vue._bulle == null and a.epingles.size() == 1, "toucher ailleurs referme le choix")
			# le même, touché : on le change
			_toucher(vue, vue._a_l_ecran(pos / a.case_u) - Vector2(0, 7))
			verifier(vue._epingle == "e1", "toucher un repère l'ouvre")
			_bouton("danger").pressed.emit()
			verifier(a.epingles.size() == 1 and a.epingles["e1"]["symbole"] == "danger", "son symbole se change")
			# un second, ici même, puis un troisième très loin
			vue.epingler_ici()
			_bouton("abri").pressed.emit()
			verifier(Vector2(a.epingles["e2"]["x"], a.epingles["e2"]["y"]).distance_to(h.position) < 1.0, "le bouton pose un repère où je suis")
			a.epingler("croix", h.position + Vector2(6000, 0))
			a.epingler("etoile", h.position + Vector2(6000, 40))
			verifier(_ecran().is_empty(), "rien par-dessus une fenêtre ouverte")
			hud.fermer_panneau()
		18:
			var m := _ecran()
			verifier(m.size() == 4, "les repères se montrent à l'écran (%d)" % m.size())
			var bord := m.filter(func(x): return x["cle"] in ["e3", "e4"])
			verifier(bord.size() == 2 and bord.all(func(x): return x["bord"] == Vector2.RIGHT and x["mot"] != "" and x["dir"].x > 0.9), "ceux hors de vue sont au bord, avec leur distance")
			verifier(bord[0]["mot"] == "380 m" and a.distance_dite(Vector2.ZERO, Vector2(720, 0)) == "45 m" and a.distance_dite(Vector2.ZERO, Vector2(38400, 0)) == "2 400 m",
				"la distance est en mètres (%s)" % bord[0]["mot"])
			verifier(bord[0]["pied"].distance_to(bord[1]["pied"]) >= 33.0, "et ne se recouvrent pas")
			var ecran := Rect2(Vector2.ZERO, hud._taille_ecran())
			verifier(m.all(func(x): return ecran.has_point(x["pied"])), "tous dans l'écran")
			hud.basculer("carte")
		24:
			# l'œil d'un seul repère
			var vue := _vue()
			vue._choisir(h.position, "e2")
			_bouton("oeil").pressed.emit()
			verifier(not a.epingles["e2"]["ecran"] and vue._epingle == "e2", "l'œil cache ce repère de l'écran, il reste sur la carte")
			hud.fermer_panneau()
		28:
			verifier(_ecran().size() == 3 and _ecran().all(func(x): return x["cle"] != "e2"), "lui seul a disparu de l'écran")
			hud.basculer("carte")
		34:
			_bouton("OeilReperes").pressed.emit()
			verifier(not a.epingles_a_l_ecran and a.epingles["e1"]["ecran"], "l'œil du bas les cache tous sans oublier le choix de chacun")
			hud.fermer_panneau()
		38:
			verifier(_ecran().is_empty(), "plus aucun repère à l'écran")
			var a2 = load("res://scripts/atlas.gd").new(_partie.monde)
			a2.depuis_dict(JSON.parse_string(JSON.stringify(_partie.monde.vers_dict()))["atlas"])
			verifier(a2.epingles.size() == 4 and a2.epingles["e1"]["symbole"] == "danger" and not a2.epingles["e2"]["ecran"]
				and not a2.epingles_a_l_ecran, "la sauvegarde garde les repères et leurs yeux")
			a2.depuis_dict({"vus": {}})
			verifier(a2.epingles.is_empty() and a2.epingles_a_l_ecran, "une partie d'avant s'ouvre sans repère")
			a.montrer_epingle("e2", true)
			verifier(a.epingles_a_l_ecran, "en montrer un rouvre l'œil de tous")
			hud.basculer("carte")
		44:
			var vue := _vue()
			vue._choisir(h.position, "e1")
			_bouton("retirer").pressed.emit()
			verifier(not a.epingles.has("e1") and a.epingles.size() == 3, "un repère se retire")
			# un cadre à neuf morceaux garde de quoi répéter entre ses coins, à tous les âges : sinon la carte
			# graphique y tire des rayures (photo d'Axel du 23/12)
			var etats := [["panel", "PanelContainer"], ["normal", "Button"], ["pressed", "Button"], ["panel", "TooltipPanel"]]
			var donnees := root.get_node("Donnees")
			var mauvais := []
			for age in donnees.ages:
				var hab: Dictionary = age.get("interface", {})
				if not hab.has("fenetre_panneau"):
					continue
				hud._habillage_applique = {}
				var th := Theme.new()
				hud._habiller_theme(th, hab)
				for e in etats:
					var st := th.get_stylebox(e[0], e[1]) as StyleBoxTexture
					var reste := st.texture.get_size() - Vector2(st.texture_margin_left + st.texture_margin_right, st.texture_margin_top + st.texture_margin_bottom)
					if minf(reste.x, reste.y) < 2.0:
						mauvais.append("%s %s %s" % [age["id"], e[1], reste])
			verifier(mauvais.is_empty(), "les cadres ont un motif à répéter entre leurs coins %s" % [mauvais])
			while a.epingler("croix", h.position) != "":
				pass
			verifier(a.epingles.size() == int(root.get_node("Donnees").atlas["epingles"]["max"]), "leur nombre est borné")
			for s in root.get_node("Donnees").atlas["epingles"]["symboles"]:
				verifier(root.get_node("Donnees").texture(s["icone"]) != null, "dessin du repère « %s »" % s["nom"])
			print("RÉUSSI" if _ok else "ÉCHOUÉ")
			quit(0 if _ok else 1)
			return true
	return false
