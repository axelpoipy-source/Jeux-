extends SceneTree
## Feux et flammes (demande d'Axel du 20/12) : près du feu de camp on se réchauffe vraiment (le froid
## tombe, la santé mordue par le froid revient, pictogramme et message), le grand feu de la tribu a son
## propre brasier, les fours et foyers du camp ont leurs flammes, le foyer de voyage baisse quand il
## s'épuise, et la foudre embrase un arbre qui brûle, chauffe, puis laisse souche calcinée et braises.
## Usage : godot --headless --path . -s tests/test_feu.gd

var _partie: Node
var _n := 0
var _ok := true
var _arbre: Node = null
var _t0 := 0.0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _flammes_visibles(o: Node) -> int:
	var n := 0
	for f in o._flammes:
		if f["vive"].visible or (f["faible"] != null and f["faible"].visible):
			n += 1
	return n


## Avance le temps de jeu jusqu'à l'hiver, par temps clair ou sous la neige.
func _hiver(E: Node, D: Node) -> void:
	var saison := float(E._tribu()["duree_jour_s"]) * float(D.saisons["duree_jours"])
	E.temps_jeu = saison * 2 + 1.0
	for i in 400:
		if E.saison()["id"] == "hiver" and E.meteo("plaine")["id"] == "neige" and float(E.meteo("plaine")["force"]) >= 1.0:
			return
		E.temps_jeu += E._duree_periode_meteo() * 0.25


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 4000 or (_n > 1990 and _n < 2000):
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	var E: Node = root.get_node("Etat")
	var D: Node = root.get_node("Donnees")
	if _n == 3:
		_partie.nouvelle_partie(7)
	var k: Node = _partie.monde if _n > 3 else null
	var h: Node2D = _partie.humain if _n > 3 else null
	if _n == 10:
		_partie.hud.fermer_panneau()
		# ---- une flamme de cheminée sort du bâtiment, elle ne flotte pas au-dessus
		var flottantes := []
		for id in D.objets:
			var od: Dictionary = D.objets[id]
			for fl in od.get("flammes", []):
				if fl["type"] != "cheminee":
					continue
				var c: Array = od["sprite"]["cadre"]
				for f in od["sprite"].get("variantes", [od["sprite"]["feuille"]]):
					var img: Image = load("res://assets/" + f).get_image()
					var px := Vector2i(int((c[0] / 2.0 + fl["x"]) * D.ECHELLE_ART), int((c[1] + fl["y"]) * D.ECHELLE_ART))
					if px.y < 0 or img.get_pixelv(px).a < 0.5:
						flottantes.append("%s (%s)" % [id, f])
		verifier(flottantes.is_empty(), "chaque flamme de cheminée a le pied dans sa cheminée %s" % [flottantes])
		# ---- toutes les flammes déclarées existent
		for id in D.objets:
			for fl in D.objets[id].get("flammes", []):
				verifier(D.flammes["types"].has(fl["type"]), "%s : flamme « %s » connue" % [id, fl["type"]])
		for t in D.flammes["types"]:
			verifier(D.texture(D.flammes["types"][t]["feuille"]) != null, "feuille de la flamme « %s »" % t)

		# ---- se réchauffer près du feu, en plein hiver sous la neige
		_hiver(E, D)
		var p: Vector2 = h.position
		var froid: int = int(E.climat_compose(k.biome_a(p)).get("froid", 0))
		verifier(froid >= 1, "l'hiver sous la neige, il fait froid ici (%d)" % froid)
		verifier(k.rechauffe_a(p).is_empty(), "sans feu, rien ne réchauffe")
		var feu: Node = k.placer_objet("feu_camp", p + Vector2(20, 0))
		verifier(not k.climat_a(p).has("froid"), "près du feu de camp, le froid tombe (%s)" % str(k.climat_a(p)))
		verifier(not k.rechauffe_a(p).is_empty(), "le feu réchauffe qui a froid")
		verifier(k.rechauffe_a(p + Vector2(300, 0)).is_empty() or k.abri_ici(p + Vector2(300, 0)).has("rechauffe") == false, "loin du feu, plus de chaleur")
		var m: Dictionary = E.membre(h.membre_id)
		m["besoins"]["sante"] = 30.0
		_partie._process(0.0)
		for i in 31:
			_partie._process(0.0)
		E.rechauffe_membres[int(m["id"])] = k.rechauffe_a(p)
		var avant: float = m["besoins"]["sante"]
		E._rechauffer(m, 10.0)
		verifier(m["besoins"]["sante"] > avant + 3.0, "au coin du feu, la santé revient (%.0f -> %.0f)" % [avant, m["besoins"]["sante"]])
		verifier(E.rechauffe_membres.has(int(m["id"])), "le héros se sait réchauffé (pictogramme)")
		# ---- flammes du foyer : vives, puis basses quand le feu s'épuise
		verifier(feu._flammes.size() == 1 and feu._devant != null, "le foyer a ses flammes et ses pierres de devant")
		verifier(feu._flammes[0]["vive"].visible and feu._flammes[0]["vive"].is_playing(), "flammes vives et animées")
		feu.vie = feu._vie_max * 0.2
		feu._process(0.01)
		verifier(not feu._flammes[0]["vive"].visible and feu._flammes[0]["faible"].visible, "le feu qui s'épuise baisse")
		verifier(feu.get_child(feu.get_child_count() - 1) == feu._devant, "les pierres de devant passent devant les flammes")
		k.retirer_objet(feu)

		# ---- le grand feu de la tribu : son brasier, plus large, plus chaud
		var ft: Node = k.placer_objet("feu_tribu", p + Vector2(-60, 40))
		verifier(ft._flammes.size() == 1 and ft._flammes[0]["vive"].sprite_frames.get_frame_texture("flammes", 0).get_width() > 24, "le feu de la tribu a son grand brasier")
		verifier(float(D.objets["feu_tribu"]["abri"]["rayon_px"]) > float(D.objets["feu_camp"]["abri"]["rayon_px"]), "il chauffe plus loin que le feu de voyage")
		# ---- sa lumière : douce en plein jour (l'herbe virait au jaune fluo), entière le soir et la nuit
		var t_avant: float = E.temps_jeu
		var jour := float(E._tribu()["duree_jour_s"])
		var ciel_avant: Color = k.cycle.teinte_meteo
		k.cycle.teinte_meteo = Color.WHITE
		var forces := {}
		for heure in [0.3, 0.66, 0.74, 0.85]:
			E.temps_jeu = jour * heure
			forces[heure] = k.cycle.force_des_feux()
		verifier(forces[0.3] < 0.4 and forces[0.66] == 1.0 and forces[0.74] == 1.0 and forces[0.85] == 1.0, "lumière du feu douce à midi, entière du soir à la nuit %s" % str(forces))
		E.temps_jeu = jour * 0.3
		for temps in ["pluie", "orage"]:
			k.cycle.teinte_meteo = Color.html("#" + str(D.meteo["temps"][temps]["teinte"]))
			E.temps_jeu = jour * 0.3
			var midi: float = k.cycle.force_des_feux()
			E.temps_jeu = jour * 0.74
			verifier(midi > forces[0.3] and midi < 0.4 and k.cycle.force_des_feux() == 1.0, "%s : le feu reste doux à midi (%.2f), entier au crépuscule" % [temps, midi])
		k.cycle.teinte_meteo = ciel_avant
		E.temps_jeu = t_avant
		k.retirer_objet(ft)
		# ---- fours et foyers du camp
		for id in ["foyer_pierres", "four_potier", "four_fondeur"]:
			var o: Node = k.placer_objet(id, p + Vector2(0, 80))
			verifier(o != null and _flammes_visibles(o) >= 1, "%s : flammes qui dansent" % id)
			if o:
				k.retirer_objet(o)

		# ---- la foudre embrase un arbre
		for o in k._tous():
			if "def" in o and is_instance_valid(o) and o.def.get("categorie", "") == "arbre" and o.visible and not o.epuise:
				_arbre = o
				break
		verifier(_arbre != null, "un arbre près du départ")
		if _arbre:
			_arbre.embraser(D.flammes["incendie_arbre"])
			verifier(_arbre.en_feu(), "l'arbre frappé brûle")
			verifier(not _arbre.verifier()["ok"], "on ne coupe pas un arbre en feu")
			verifier(int(_arbre.abri().get("froid_retire", 0)) >= 3, "l'arbre en feu chauffe")
		_t0 = Time.get_ticks_msec()
		return false
	# le feu de l'arbre se calcule par petits bouts : on attend ses étapes, puis on le fait finir
	if _arbre and _n > 10 and _n < 2000 and _arbre._brule > 0.0:
		var sf: SpriteFrames = _arbre._feu_arbre.sprite_frames
		var n_etapes: int = D.flammes["incendie_arbre"]["etapes"].size()
		if not sf.has_animation("etape_%d" % (n_etapes - 1)):
			return false
		print("étapes du feu prêtes en %d images de jeu (%d ms)" % [_n - 10, Time.get_ticks_msec() - _t0])
		verifier(sf.get_frame_count("etape_0") == int(D.flammes["incendie_arbre"]["images"]), "chaque étape est une boucle de %d images" % sf.get_frame_count("etape_0"))
		# le feu épouse l'arbre : ses pixels de braise tombent sur l'arbre ou juste au-dessus
		var img: Image = sf.get_frame_texture("etape_2", 0).get_image()
		var arbre_img: Image = _arbre._image_arbre()
		var marge := int(D.flammes["incendie_arbre"]["marge"])
		var feu := 0
		var dans := 0
		var zone := [0, 0]
		for y in arbre_img.get_height():
			for x in arbre_img.get_width():
				if img.get_pixel(x, y + marge).a8 > 0:
					feu += 1
					if arbre_img.get_pixel(x, y).a8 > 0:
						dans += 1
				if arbre_img.get_pixel(x, y).a8 > 0:
					zone[0] += 1
		verifier(feu > 200 and dans > feu * 0.6, "le feu suit la forme de l'arbre (%d pixels, %d sur l'arbre)" % [feu, dans])
		verifier(dans < zone[0] * 0.9, "l'arbre ne brûle pas d'un bloc : des parts restent intactes (%d / %d)" % [dans, zone[0]])
		var a0: Image = sf.get_frame_texture("etape_0", 0).get_image()
		var n0 := 0
		for y in a0.get_height():
			for x in a0.get_width():
				if a0.get_pixel(x, y).a8 > 0:
					n0 += 1
		verifier(n0 < feu, "le feu gagne l'arbre peu à peu (%d puis %d pixels)" % [n0, feu])
		_arbre._brule = 0.05
		_n = 2000
		return false
	if _n == 2020 and _arbre:
		verifier(not _arbre.en_feu() and _arbre.epuise and not _arbre.visible, "l'arbre s'est consumé")
		var traces_ok := false
		for t in k.traces.actives:
			if t["id"] == "souche_calcinee" and Vector2(t["x"], t["y"]).distance_to(_arbre.position) < 3.0:
				traces_ok = true
		verifier(traces_ok, "il laisse une souche calcinée")
		verifier(k.objet_place_proche("feu_camp", _arbre.position, 40.0) != null, "et des braises où prendre le feu")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
