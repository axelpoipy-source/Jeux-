extends SceneTree
## Traces persistantes et flancs de montagne sur la carte vue de dessus (18/12) : souche d'un arbre
## abattu (retirée quand il repousse), éboulis d'un rocher cassé, cendres d'un feu éteint, pas dans
## la neige de l'hiver (rien sur l'herbe l'été), flaques sous la pluie, traces gardées par la
## sauvegarde ; flancs et blocs à miner vus de dessus, dans les montagnes.
## Usage : godot --headless --path . -s tests/test_traces_carte.gd

var _partie: Node
var _n := 0
var _ok := true
var _feu: Node = null
var _arbre: Node = null


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _trace(k: Node, id: String, p: Vector2, r := 2.0) -> bool:
	for t in k.traces.actives:
		if t["id"] == id and Vector2(t["x"], t["y"]).distance_to(p) <= r:
			return true
	return false


func _premier(k: Node, cond: Callable) -> Node:
	for o in k._tous():
		if "def" in o and is_instance_valid(o) and cond.call(o):
			return o
	return null


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 3000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	if _n == 3:
		_partie.nouvelle_partie(7)
	var k: Node = _partie.monde if _n > 3 else null
	if _n == 8:
		_partie.hud.fermer_panneau()
		var h: Node2D = _partie.humain
		verifier(k.traces != null and k.traces.a_plat(), "la carte a son calque de traces, posées à plat")
		# --- arbre abattu : souche, retirée à la repousse
		_arbre = _premier(k, func(o): return o.def.get("categorie", "") == "arbre" and o.def.get("epuisement", {}).get("trace", "") == "souche" and o.visible)
		verifier(_arbre != null, "un arbre à abattre près du départ")
		_arbre._epuiser()
		verifier(_trace(k, "souche", _arbre.position), "l'arbre abattu laisse une souche à son pied")
		# il bascule au lieu de disparaître, à l'opposé du bûcheron, puis s'efface sans rien laisser
		var tombants: Array = _arbre.get_parent().get_children().filter(func(o): return o.get_script() == load("res://scripts/arbre_tombant.gd"))
		verifier(tombants.size() == 1 and tombants[0].position == _arbre.position and not _arbre.visible, "l'arbre abattu bascule autour de sa souche")
		if tombants.size() == 1:
			var tombant: Node2D = tombants[0]
			for i in 31:
				tombant._process(0.1)
			verifier(absf(rad_to_deg(tombant.rotation)) > 75.0, "il finit couché (%d degrés)" % rad_to_deg(tombant.rotation))
			for i in 25:
				if not tombant.is_queued_for_deletion():
					tombant._process(0.1)
			verifier(tombant.is_queued_for_deletion(), "puis il s'efface")
		_arbre.repousse_restante = 0.05
		_arbre._revoir_traitement()
		# --- rocher du décor cassé : éboulis
		var roc: Node = _premier(k, func(o): return o.def.get("categorie", "") == "rocher" and o.visible)
		if roc:
			roc._epuiser()
			verifier(_trace(k, "eboulis", roc.position), "le rocher cassé laisse des éboulis")
		# --- feu qui s'éteint : son cercle de pierres reste (règle d'Axel du 22/12)
		_feu = k.placer_objet("feu_camp", h.position + Vector2(30, 0))
		_feu.vie = 0.05
		_feu._revoir_traitement()
		# --- pas : l'été sur l'herbe, rien ; l'hiver dans la neige, des empreintes
		var avant: int = k.traces.nombre("pas_neige") + k.traces.nombre("pas_sable") + k.traces.nombre("pas_boue")
		var depart: Vector2 = h.position
		for i in 40:
			h._marcher(Vector2.RIGHT, 0.05)
		var t_herbe: String = k.trace_de_pas(h.position)
		print("sol au départ : %s, trace « %s »" % [k.gen.terrains[k.sommet(roundi(h.position.x / 16.0), roundi(h.position.y / 16.0))[0]]["id"], t_herbe])
		for i in 400:
			if etat.saison()["id"] == "hiver":
				break
			etat.temps_jeu += float(etat._tribu()["duree_jour_s"])
		etat.temps_jeu += 3.0 * float(etat._tribu()["duree_jour_s"])     # la neige a eu le temps de tomber
		verifier(etat.saison()["id"] == "hiver", "on est en hiver")
		# une prairie ou une forêt (pas de désert, de savane, d'eau ni de sable) près du départ
		var froid := depart
		for r in range(1, 200):
			var q := depart + Vector2.RIGHT.rotated(r * 0.7) * r * 6.0
			var sq: Array = k.sommet(roundi(q.x / 16.0), roundi(q.y / 16.0))
			if sq[2] in ["plaine", "foret"] and k.gen.terrains[sq[0]]["id"] in ["herbe", "foret"] and k.eau_a(q) == 0 \
					and k.biome_a(q + Vector2(40, 40)) == sq[2] and k.biome_a(q - Vector2(40, 40)) == sq[2]:
				froid = q
				break
		h.position = froid
		k.suivre(froid, true)
		var parcouru := 0.0
		for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			for i in 10:
				var avant_pas: Vector2 = h.position
				h._marcher(dir, 0.05)
				parcouru += h.position.distance_to(avant_pas)
		print("parcouru l'hiver : %d unités" % parcouru)
		var apres: int = k.traces.nombre("pas_neige")
		verifier(apres >= 3, "l'hiver, la neige garde les pas (%d empreintes)" % apres)
		verifier(k.traces.nombre("pas_neige") <= int(donnees.traces["pas_neige"]["max"]), "pas plus d'empreintes que le maximum")
		# --- flaques sous la pluie
		var meteo: Node = null
		for c in k.get_children():
			if c.get_script() == load("res://scripts/meteo_carte.gd"):
				meteo = c
		var trouve := false
		for essai in 3000:
			etat.temps_jeu += 20.0
			var m: Dictionary = etat.meteo(k.biome_a(h.position))
			if m["id"] in ["pluie", "orage"] and float(m["force"]) >= 0.8:
				trouve = true
				break
		verifier(trouve, "il finit par pleuvoir là où l'on est")
		if trouve and meteo:
			for i in 30:
				meteo._flaques(3.0)
				etat.temps_jeu += 0.5
			verifier(k.traces.nombre("flaque") > 0, "des flaques se forment sous la pluie (%d)" % k.traces.nombre("flaque"))
		# --- sauvegarde : les traces gardent leur place
		var d: Dictionary = k.vers_dict()
		var avec_y := 0
		for t in d["traces"]:
			if t.has("y"):
				avec_y += 1
		verifier(d["traces"].size() > 0 and avec_y == d["traces"].size(), "la sauvegarde garde les traces et leur position (%d)" % avec_y)
		# --- flancs de montagne et blocs vus de dessus
		var gen = k.gen
		var flancs := 0
		var blocs := 0
		var hors := 0
		for my in range(-6, 7):
			for mx in range(-6, 7):
				for o in gen.morceau(mx, my)["objets"]:
					var cat: String = donnees.objets.get(o["id"], {}).get("categorie", "")
					if cat == "flanc_mine":
						flancs += 1
						var s: Array = gen.sommet_brut(floori(o["pos"].x / 16.0), floori(o["pos"].y / 16.0))
						if not s[1] in ["montagne", "collines"]:
							hors += 1
					elif cat in ["bloc_mine", "craie_mine"]:
						blocs += 1
		print("flancs : %d, blocs : %d" % [flancs, blocs])
		verifier(flancs > 5, "des flancs de montagne à miner sur la carte")
		verifier(hors <= flancs / 5, "les flancs sont dans les montagnes et les collines (%d ailleurs)" % hors)
		for id in ["flanc_gris", "flanc_sombre", "flanc_gres", "flanc_cuivre", "flanc_etain", "bloc_basalte", "craie_ronde"]:
			var dc: Dictionary = k.def_carte(id)
			verifier(str(dc["sprite"]["feuille"]).begins_with("sprites/carte/"), "%s a son dessin vu de dessus" % id)
			for a in donnees.objets[id]["sprite"]["animations"]:
				if not dc["sprite"]["animations"].has(a):
					verifier(false, "%s : veine %s dessinée vue de dessus" % [id, a])
			for v in dc["sprite"].get("variantes", []):
				verifier(ResourceLoader.exists("res://assets/" + v), "%s existe" % v)
		var f: Node = k.placer_objet("flanc_gris", _partie.humain.position + Vector2(0, -60))
		f.usages = 4
		load("res://scripts/minage.gd").apparence(f)
		verifier(f.sprite.frame == 2, "le flanc à moitié taillé montre l'entaille (image %d)" % f.sprite.frame)
		return false
	if _n == 40:
		verifier(is_instance_valid(_feu) and _feu.eteint, "le feu éteint laisse ses pierres, prêtes à resservir")
		var eff := 0
		for t in k.traces.actives:
			if t["id"] == "souche" and Vector2(t["x"], t["y"]).distance_to(_arbre.position) < 2.0:
				eff += 1
		verifier(eff == 0 and _arbre.visible, "l'arbre a repoussé : sa souche s'efface")
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
		return true
	return false
