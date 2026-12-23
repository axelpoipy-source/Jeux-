extends SceneTree
## Carte du monde qui se dévoile (21/12) : au départ, seule la zone autour du personnage est vue ;
## marcher en dévoile davantage ; le bord de l'inconnu est irrégulier ; un lieu remarquable vu reste
## marqué ; la fenêtre de la carte s'ouvre (bouton, touche K) avec sa croix et dessine ce qui est vu ;
## la sauvegarde garde tout.
## Usage : godot --headless --path . -s tests/test_atlas.gd

var _partie: Node
var _n := 0
var _ok := true
var _avant := 0
var _depart := Vector2.ZERO
var _sauve := {}


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_atlas_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 2000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 8:
		return false
	var k: Node = _partie.monde
	var a = k.atlas
	var h: Node2D = _partie.humain
	if _n == 8:
		_partie.hud.fermer_panneau()
		_depart = h.position
		var r: float = float(root.get_node("Donnees").atlas.get("rayon_vue_cases", 15))
		_avant = a.cases_vues()
		verifier(_avant > 0, "le départ est vu (%d cases)" % _avant)
		verifier(_avant < 4 * r * r, "seule la zone autour du personnage est vue")
		verifier(a.vu_a(h.position), "la case du personnage est vue")
		verifier(not a.vu_a(h.position + Vector2(r * 3, 0) * a.case_u), "plus loin, c'est l'inconnu")
		# bord irrégulier : à la même distance, certaines cases vues, d'autres pas
		var c: Vector2i = a.case_de(h.position)
		var vues := 0
		var total := 0
		for q in 64:
			var ang := TAU * q / 64.0
			var p: Vector2i = c + Vector2i(roundi(cos(ang) * (r - 1.2)), roundi(sin(ang) * (r - 1.2)))
			total += 1
			if a.vu(p.x, p.y):
				vues += 1
		verifier(vues > 0 and vues < total, "le bord de l'inconnu est irrégulier (%d/%d)" % [vues, total])
		# on marche loin vers l'est : la carte s'agrandit
		h.position += Vector2(60 * a.case_u, 0)
	if _n == 40:
		verifier(a.cases_vues() > _avant + 200, "marcher dévoile la carte (%d -> %d)" % [_avant, a.cases_vues()])
		verifier(a.vu_a(_depart), "le départ reste vu")
		# un lieu remarquable vu reste marqué : on pose une grotte à côté du personnage
		var conf_lieux: Dictionary = root.get_node("Donnees").atlas.get("lieux", {})
		verifier(conf_lieux.has("grotte"), "la grotte est un lieu marqué")
		var m: Vector2i = a.morceau_de_case(a.case_de(h.position).x, a.case_de(h.position).y)
		k.morceaux[m]["donnees"]["objets"].append({"id": "grotte", "pos": h.position + Vector2(40, 0), "cle": "test:grotte"})
		a._candidats.erase(m)
		h.position += Vector2(a.case_u * 2, 0)
	if _n == 50:
		verifier(a.lieux.has("test:grotte"), "la grotte vue est marquée sur la carte")
		# la fenêtre
		var hud = _partie.hud
		verifier(hud._bouton_carte.visible, "le bouton de la carte est à l'écran")
		k.placer_objet("feu_tribu", h.position + Vector2(30, 30))
		hud.basculer("carte")
	if _n == 56:
		var hud = _partie.hud
		verifier(hud._panneau_nom == "carte", "la fenêtre de la carte s'ouvre")
		verifier(is_instance_valid(hud._croix), "elle a sa croix rouge")
		var vue: Control = null
		for c in hud._panneau.find_children("*", "Control", true, false):
			if c.has_method("recentrer"):
				vue = c
		verifier(vue != null and vue._tex != null, "elle dessine ce qui a été vu")
		if vue and vue._tex:
			var img: Image = vue._tex.get_image()
			var p: Vector2i = a.case_de(h.position) - vue._coin
			verifier(img.get_pixelv(p).a > 0.9, "la case du personnage est dessinée")
			var loin: Vector2i = a.case_de(h.position) + Vector2i(0, 40) - vue._coin
			verifier(loin.y >= img.get_height() or img.get_pixelv(loin).a < 0.1, "l'inconnu reste blanc sur la peau")
			vue.zoomer(1)
			vue.zoomer(-1)
		hud.fermer_panneau()
		# touche K
		var ev := InputEventKey.new()
		ev.keycode = KEY_K
		ev.physical_keycode = KEY_K
		ev.pressed = true
		Input.parse_input_event(ev)
	if _n == 62:
		var hud = _partie.hud
		verifier(hud._panneau_nom == "carte", "la touche K ouvre la carte")
		hud.fermer_panneau()
		_details(a, h)
		_sauve = k.vers_dict()
	if _n == 64:
		var vues: int = a.cases_vues()
		var a2 = load("res://scripts/atlas.gd").new(k)
		a2.depuis_dict(JSON.parse_string(JSON.stringify(_sauve))["atlas"])
		verifier(a2.cases_vues() == vues, "la sauvegarde garde les cases vues (%d)" % a2.cases_vues())
		verifier(a2.lieux.has("test:grotte"), "la sauvegarde garde les lieux")
		var r2: Array = a2.assembler(a.case_de(h.position))
		verifier(r2[0] != null, "la carte se redessine après chargement")
		var m: Vector2i = a.morceau_de_case(a.case_de(h.position).x, a.case_de(h.position).y)
		verifier(str(a2.semis(m)) == str(a.semis(m)), "les symboles semés n'ont pas bougé après chargement")
		verifier(a2.chemins.has("essai") and a2.chemins["essai"]["points"].size() > 10, "la carte se souvient des routes vues")
		var avant: Dictionary = _sauve["atlas"].duplicate()
		avant.erase("chemins")
		a2.depuis_dict(avant)
		verifier(a2.cases_vues() == vues and a2.chemins.is_empty(), "une carte d'avant les routes s'ouvre")
		_finir(h)
	return false


func _finir(h: Node2D) -> void:
	await _portraits(_partie, h)
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


## Carte détaillée (23/12) : symboles semés, terrains peints, routes, et rien qui trahisse l'or ou l'argent.
func _details(a, h: Node2D) -> void:
	var d: Node = root.get_node("Donnees")
	var conf: Dictionary = d.atlas
	verifier(not conf["lieux"].has("flanc_or") and not conf["lieux"].has("flanc_argent"), "l'or et l'argent ne sont pas marqués")
	var plan: Dictionary = d.symboles_carte["symboles"]
	var manque := []
	for g in conf["semis"]:
		for t in g["terrains"]:
			if not a.carte.gen.index_terrain.has(t):
				manque.append(t)
			for r in g["terrains"][t]:
				for id in [r["symbole"], r.get("froid", r["symbole"])]:
					for niveau in ["2", "4", "8"]:
						if not plan.has(id) or plan[id].get(niveau, []).is_empty():
							manque.append("%s@%s" % [id, niveau])
	for t in a.carte.gen.terrains:
		if not conf["terrains"].has(t["id"]) or conf["terrains"][t["id"]]["teintes"].any(func(c): return not d.palette.has(c)):
			manque.append(t["id"])
	verifier(manque.is_empty(), "chaque terrain est peint et chaque symbole dessiné aux trois tailles %s" % str(manque))
	var nb := 0
	var dehors := 0
	for m in a.vus:
		for s in a.semis(m):
			nb += 1
			if not a.vu(floori(s[2].x), floori(s[2].y)):
				dehors += 1
	verifier(nb > 20, "des symboles sont semés sur la carte (%d)" % nb)
	verifier(dehors == 0, "aucun ne trahit l'inconnu")
	var pts := PackedVector2Array()
	for k in 60:
		pts.append(h.position + Vector2(k * 7, 0))
	a.carte.vivant.routes_connues = [{"cle": "essai", "points": [pts, []], "t": -1e9, "pavee": INF}]
	a.noter_routes()
	verifier(a.chemins.has("essai") and not a.chemins["essai"]["pavee"], "une route tracée est retenue")


## Portraits de la tribu (23/12) : un visage par membre, jamais un point ; les groupes se rangent.
func _portraits(partie, h: Node2D) -> void:
	var etat: Node = root.get_node("Etat")
	var decl: Dictionary = root.get_node("Donnees").atlas["portraits"]
	var P = load("res://scripts/portrait.gd")
	var loin: Node2D = null
	for v in [[24, 1], [22, 2], [5, 1], [30, 1], [28, 2]]:
		var id: int = etat.ajouter_membre(v[0], v[1])
		if not partie.humains.has(id):
			partie._creer_humain(id, h.position)
		loin = partie.humains[id]
		loin.position = h.position + Vector2(6, 4)
	loin.position = h.position + Vector2(6000, 0)
	var vues := {}
	for id in partie.humains:
		var t = P.de(partie.humains[id], decl["cercle_tribu"], true, false)
		verifier(t != null, "le membre %d a son portrait" % id)
		vues[t.get_image().get_data().hex_encode()] = true
	verifier(vues.size() >= 3, "les visages diffèrent (homme, femme, enfant : %d)" % vues.size())
	var petit: Vector2 = P.de(h, "ocre_rouge_2", true, false).get_size()
	verifier(P.de(h, "ocre_rouge_2", true, true).get_size() == petit * 2.0, "deux fois plus grand au téléphone")
	# une teinte choisie se voit sur le portrait
	var m: Dictionary = etat.membre(h.membre_id)
	var avant: Dictionary = m.get("apparence", {})
	var images := {}
	for r in root.get_node("Donnees").apparence["rangees"]:
		if r["trait"] == "cheveux":
			for c in r["choix"]:
				m["apparence"] = {"cheveux": c["id"]}
				images[P.de(h, "ocre_rouge_2", true, false).get_image().get_data().hex_encode()] = true
			verifier(images.size() == r["choix"].size(), "chaque couleur de cheveux se voit (%d sur %d)" % [images.size(), r["choix"].size()])
	m["apparence"] = avant
	partie.hud.basculer("carte")
	var vue: Control = partie.hud._panneau.find_children("*", "Control", true, false).filter(func(c): return c.has_method("epingler_ici"))[0]
	vue.size = Vector2(400, 200)
	vue.recentrer()
	loin.couleur_joueur = "vegetation_4"
	await process_frame
	await process_frame
	var tous := 0
	for g in vue._groupes:
		tous += g["gens"].size()
	verifier(tous == partie.humains.size(), "chacun est sur la carte (%d)" % tous)
	verifier(vue._groupes[0]["gens"][0]["h"] == h, "le personnage choisi est devant")
	verifier(vue._groupes[0]["gens"].size() == partie.humains.size() - 1, "ceux du camp se rangent ensemble")
	verifier(vue._groupes[-1]["gens"][0]["loin"], "celui qui est loin se tient au bord")
	verifier(vue._groupes[-1]["gens"][0]["cercle"] == "vegetation_4", "un compagnon à plusieurs est cerclé de sa couleur")
	# plusieurs lointains serrés contre le même bord : aucune distance n'en recouvre une autre (critique du 23/12)
	var k := 0
	for id in partie.humains:
		if partie.humains[id] != h:
			partie.humains[id].position = h.position + Vector2(2600 + k * 150, 300 + k * 260)
			k += 1
	for j in 4:
		partie.monde.atlas.marquer("test:%d" % j, "ui/mises_a_jour/village.png", h.position + Vector2(2700 + j * 200, 500 + j * 200), true)
	for z in vue._zooms().size():
		vue.zoomer(z - vue._zoom_i)
		await process_frame
		await process_frame
		var boites: Array = vue._distances.filter(func(d): return d.has("boite")).map(func(d): return d["boite"])
		var heurts := 0
		for i in boites.size():
			for o in boites.slice(i + 1) + vue._bords:
				heurts += int(boites[i].intersects(o))
		verifier(heurts == 0, "zoom %d : %d distances sur %d, aucune superposée (%d)" % [z, boites.size(), vue._distances.size(), heurts])
	verifier(vue._distances.any(func(d): return d.has("boite")), "de près, les lointains disent leur distance")
