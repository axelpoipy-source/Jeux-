extends SceneTree
## Le personnage en mouvement, filmé de près (images à assembler) : ses gestes, l'arbre contre lui, l'eau où il entre.
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/capture_gens_3d.gd -- dossier scène [une image sur n]
## Scènes : visee (la survie par ses yeux), arbre (au pied du plus proche arbre), marche, course, saut, nage.

var _p: Node
var _d: String
var _n := 0
var _pas := 6


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_d = a[0]
	_pas = int(a[2]) if a.size() > 2 else 6
	RenderingServer.render_loop_enabled = false
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_gens.json"
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(7)
	_p.hud.fermer_panneau()
	etat.creatif = true
	etat.temps_jeu = 0.45 * float(etat._tribu()["duree_jour_s"])
	if OS.get_environment("PALIER") != "":
		_p.vue3d.regler_la_qualite(int(OS.get_environment("PALIER")))
	await call(a[1])
	quit()


func _attendre() -> void:
	_p.monde.suivre(_p.humain.position, true)
	_p._cadrer()
	var n := 0
	RenderingServer.render_loop_enabled = false        # rien à voir tant qu'on attend (demande --fixed-fps ; à retirer si le jeu prend des particules du moteur)
	while n < 1500 and (n < 90 or not _p.vue3d.complet()):
		await process_frame
		n += 1
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame


func _filmer(duree: float, chaque := Callable()) -> void:
	for i in int(duree * 60.0):
		if chaque.is_valid():
			chaque.call(i)
		var garde := i % _pas == 0
		RenderingServer.render_loop_enabled = garde
		await process_frame
		if garde:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%04d.png" % [_d, _n])
			_n += 1
	RenderingServer.render_loop_enabled = false


func _camera(lacet: float, plongee: float, zoom: float) -> void:
	_p.vue3d.lacet = deg_to_rad(lacet)
	_p.vue3d.plongee = deg_to_rad(plongee)
	_p._zoom_cible = zoom


## L'arbre foudroyé : il flambe, puis ses braises, puis son tronc froid.
func brule() -> void:
	var l: Array = _p.monde.autour(_p.humain.position, 900.0).filter(func(o): return "def" in o and str(o.def.get("espece", "")) == "chene" and not o.epuise)
	l.sort_custom(func(a, b): return a.position.distance_to(_p.humain.position) < b.position.distance_to(_p.humain.position))
	var ou: Vector2 = l[0].position
	_p.humain.position = ou + Vector2(18, 52)
	_camera(0, 24, 2.2)
	await _attendre()
	var conf: Dictionary = root.get_node("Donnees").flammes["incendie_arbre"]
	l[0].embraser(conf, float(conf["duree_s"]) * 0.45)
	await _filmer(0.6)
	l[0]._brule = 0.2
	await _filmer(2.0)
	for o in _p.monde.places:
		if is_instance_valid(o) and o.def["id"] == "braises_arbre":
			o.vie = 0.1
			break
	await _filmer(1.0)


## Un arbre abattu : il craque, bascule, se couche, puis s'efface.
func chute() -> void:
	var l: Array = _p.monde.autour(_p.humain.position, 900.0).filter(func(o): return "def" in o and str(o.def.get("espece", "")) in ["chene", "pin", "hetre", "bouleau"] and not o.epuise)
	l.sort_custom(func(a, b): return a.position.distance_to(_p.humain.position) < b.position.distance_to(_p.humain.position))
	_p.humain.position = l[0].position + Vector2(-14, 20)
	_camera(0, 28, 1.3)
	await _attendre()
	l[0]._epuiser()
	await _filmer(5.2)


func arbre() -> void:
	var mieux: Node = null
	for o in _p.monde.autour(_p.humain.position, 700.0):
		if "def" in o and str(o.def.get("action", "")) == "abattre" and (mieux == null or o.position.distance_to(_p.humain.position) < mieux.position.distance_to(_p.humain.position)):
			mieux = o
	print(mieux.def["id"], " ", mieux.position, " manque ", mieux.outil_manquant())
	for k in 4:
		_p.humain.position = mieux.position + Vector2.from_angle(k * PI / 2.0 - PI / 2.0) * 20.0
		_camera(0, 32, 3)
		await _attendre()
		await _filmer(0.1)


## Les touches du joueur : ce que le jeu en fait.
func _touches(l: Array) -> void:
	for t in ["haut", "bas", "gauche", "droite", "courir", "sauter"]:
		if InputMap.has_action(t):
			if t in l:
				Input.action_press(t)
			else:
				Input.action_release(t)


func marche() -> void:
	_camera(0, 12, 4)
	await _attendre()
	await _filmer(3.5, func(i): _touches(["droite"] if i > 20 and i < 150 else []))


func course() -> void:
	_camera(0, 12, 4)
	await _attendre()
	await _filmer(4.0, func(i): _touches(["droite", "courir"] if i > 20 and i < 120 else (["gauche", "courir"] if i >= 120 and i < 190 else [])))


## Les pierres à côté du personnage : sont-elles à sa taille ?
func pierres() -> void:
	var h: Vector2 = _p.humain.position
	for o in _p.monde.autour(h, 400.0):
		_p.monde.retirer_objet(o)
	var l := ["silex_sol", "pyrite_sol", "galets_1", "galets_2", "galets_3", "ocre_sol", "argile_sol", "craie_petite", "graviers_etain", "roche_plate_1",
		"bloc_gres", "craie_ronde", "craie_eboulee", "rocher_moussu_1", "calcaire_1", "granit_1", "granit_3", "gres_1", "basalte_1", "kopje_1", "bloc_granite", "bloc_basalte", "aiguille_1", "bloc_erratique_1"]
	for k in l.size():
		_p.monde.placer_objet(l[k], h + Vector2((k % 8 - 3.5) * 38.0, -34.0 - 44.0 * (k / 8)))
	_camera(0, 28, 1.6)
	for id in ["silex_sol", "granit_1"]:
		var d: Dictionary = root.get_node("Donnees").objets[id]
		print("dit ", id, " ", _p.vue3d.echelle_de(d), " ", _p.vue3d.pose_de(d, "", h, Vector3.ZERO).basis.get_scale())
	await _attendre()
	await _filmer(0.05)


func saut() -> void:
	_camera(0, 10, 4)
	await _attendre()
	await _filmer(4.2, func(i):
		_touches(["droite", "courir"] if i > 100 and i < 190 else [])
		if i in [12, 150]:
			_p.humain.sauter())


## Sauter sur un rocher, en redescendre.
func rocher() -> void:
	var h: Vector2 = _p.humain.position
	for o in _p.monde.autour(h, 300.0):
		_p.monde.retirer_objet(o)
	_p.monde.placer_objet("granit_1", h + Vector2(42, 0))
	_camera(0, 10, 4)
	await _attendre()
	await _filmer(3.4, func(i):
		_touches(["droite"] if i > 10 and i < 150 else [])
		if i == 46:
			_p.humain.sauter()
		if i % 6 == 0:
			print("dit ", i, " x ", snappedf(_p.humain.position.x - h.x, 0.1), " h ", snappedf(_p.humain.altitude, 0.01), " air ", _p.humain.en_l_air, " f ", snappedf(_p.humain.franchit, 0.01)))


## Une rivière : où elle traîne, puis où elle dévale.
func riviere() -> void:
	var v = _p.vue3d
	var c: Dictionary = v.conf["courant"]
	var h: Vector2 = _p.humain.position
	var vite := [0.0, h]
	var lent := [99.0, h]
	for i in 26000:
		var q: Vector2 = h + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 24.0
		var f: Vector3 = v.courant_brut(q, c)
		var n := Vector2(f.x, f.y).length()
		if n > vite[0]:
			vite = [n, q]
		if n > 0.01 and n < lent[0]:
			lent = [n, q]
	print("dit vite ", vite, " lent ", lent)
	for l in [lent, vite]:
		var f: Vector3 = v.courant_brut(l[1], c)
		var cote := Vector2(-f.y, f.x).normalized()
		var q: Vector2 = l[1]
		while _p.monde.eau_a(q) != 0:
			q += cote * 4.0
		_p.humain.position = q + cote * 14.0
		_camera(rad_to_deg(Vector2.DOWN.angle_to(cote)), 22, 2.6)
		await _attendre()
		await _filmer(2.0)


## Le moulin à eau accroché à la rivière : le plan tenu, puis bâti, sa berge faite.
func moulin() -> void:
	var h: Vector2 = _p.humain.position
	var cr: GDScript = load("res://scripts/creatif.gd")
	var ou := Vector2.INF
	for i in 9000:
		var q: Vector2 = h + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 20.0
		if _p.vue3d.courant(q).length() > 0.5:
			ou = q
			break
	_p.commencer_placement(cr.a_poser(["moulin_eau"]))
	_p.hud._souris = false
	_p.deplacer_placement(ou)
	var pl: Dictionary = _p.placement
	print("dit ", ou, " ", pl["pos"], " tour ", rad_to_deg(pl["tour"]), " ok ", pl["ok"], " ", pl["raison"], " courant ", _p.vue3d.courant(ou))
	var n: Vector2 = Vector2.from_angle(pl["tour"])
	_p.humain.position = (pl["pos"] + Vector2(1.0, 2.2).rotated(pl["tour"]) * 16.0).round()
	_camera(rad_to_deg(Vector2.DOWN.angle_to((n + Vector2(0, 0.9).rotated(pl["tour"])).normalized())), 24, float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 1.5)
	await _attendre()
	await _filmer(0.3)
	_p.valider_placement()
	_p.annuler_placement()
	for i in 60:
		await process_frame
	await _attendre()
	await _filmer(1.5)


## Une roche éclate sur une pente et ses morceaux roulent ; puis les mêmes, lancés au-dessus d'une rivière.
func physique() -> void:
	var v: Node3D = _p.vue3d
	var h: Vector2 = _p.humain.position
	var ou := [Vector2.INF, Vector2.INF]
	for i in 40000:
		var q: Vector2 = h + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 20.0
		if ou[0] == Vector2.INF and absf(v.sol_nu(q + Vector2(0, 32)) - v.sol_nu(q - Vector2(0, 32))) > 1.6 and not _p.monde.touche_l_eau(Rect2(q - Vector2(50, 50), Vector2(100, 100))) and _p.monde.gen.monts.lire(q.x, q.y).y == 0.0:
			ou[0] = q
		if ou[1] == Vector2.INF and v.courant(q).length() > 0.5 and _p.monde.eau_a(q + Vector2(0, 50)) == 0:
			ou[1] = q + Vector2(0, 50)
	print("dit ", ou)
	for k in 2:
		_p.humain.position = ou[k]
		_p.monde.suivre(ou[k], true)
		_camera(0, 24, 2.0)
		await _attendre()
		for o in _p.monde.autour(ou[k], 60.0):
			_p.monde.retirer_objet(o)
		for i in 40:
			await process_frame
		v.physique.gerbe("roche_brisee", ou[k] + Vector2(0, -20), Vector2.UP if k == 1 else Vector2.ZERO)
		v.physique.gerbe("arbre_couche", ou[k] + Vector2(16, -24), Vector2.UP if k == 1 else Vector2.ZERO)
		await _filmer(2.5)


## Au pied d'une falaise, puis une maison bâtie sur la pente d'une colline : elle y a sa terrasse.
func falaise() -> void:
	var g = _p.monde.gen.monts
	var vers := Vector2.UP
	var h: Vector2 = _p.humain.position
	var ou := Vector2.INF
	for i in 40000:
		var q: Vector2 = h + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 45.0
		if g.lire(q.x, q.y).z > 0.3 and _p.monde.eau_a(q) == 0:
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0)
				if g.lire(q.x + d.x * 60.0, q.y + d.y * 60.0).x - g.lire(q.x, q.y).x > 4.0:
					ou = q
					vers = d
		if ou != Vector2.INF:
			break
	_p.humain.position = ou
	_p.monde.suivre(ou, true)
	_camera(rad_to_deg(Vector2.DOWN.angle_to(-vers)), 20, float(OS.get_environment("ZOOM")) if OS.get_environment("ZOOM") != "" else 1.1)
	await _attendre()
	await _filmer(0.3)
	var ici := Vector2.INF
	for i in 9000:
		var q: Vector2 = ou + Vector2.from_angle(i * 2.39996) * sqrt(float(i)) * 16.0
		var a: float = _p.vue3d.sol_nu(q + Vector2(-50, 0)) - _p.vue3d.sol_nu(q + Vector2(50, 0))
		if absf(a) > 1.1 and absf(a) < 2.2 and not _p.monde.touche_l_eau(Rect2(q - Vector2(80, 80), Vector2(160, 160))) and _p.monde.autour(q, 90.0).is_empty():
			ici = q
			break
	print("dit falaise ", ou, " pente ", ici)
	_p.humain.position = ici + Vector2(0, 30)
	_p.monde.suivre(ici, true)
	_camera(0, 22, 0.9)
	for i in 30:
		await process_frame
	var cr: GDScript = load("res://scripts/creatif.gd")
	_p.commencer_placement(cr.a_poser(["maison_briques"]))
	_p.hud._souris = false
	_p.deplacer_placement(ici)
	print("dit ", _p.placement["ok"], _p.placement["raison"])
	_p.valider_placement()
	_p.annuler_placement()
	for i in 90:
		await process_frame
	await _attendre()
	await _filmer(0.3)


## De la rive à l'eau profonde, et retour.
func nage() -> void:
	var m: Node = _p.monde
	var rive := Vector2.INF
	var vers := Vector2.ZERO
	var r := 40.0
	while rive == Vector2.INF and r < 6000.0:
		for k in 48:
			var q: Vector2 = _p.humain.position + Vector2.from_angle(k * TAU / 48.0) * r
			if m.eau_bloque(q) and m.eau_bloque(q + Vector2.from_angle(k * TAU / 48.0) * 90.0):
				rive = q
				vers = Vector2.from_angle(k * TAU / 48.0)
				break
		r += 12.0
	print("dit rive ", rive, " à ", r)
	while m.eau_a(rive) != 0:
		rive -= vers * 4.0
	_p.humain.position = rive - vers * 14.0
	_camera(rad_to_deg(-vers.angle()), 14, 4)
	await _attendre()
	await _filmer(13.0, func(i):
		_touches(["droite"] if i > 10 and i < 260 else (["droite", "courir"] if i >= 260 and i < 360 else (["gauche"] if i >= 420 and i < 740 else [])))
		if i % 30 == 0:
			print("dit ", i, " prof ", snappedf(_p.vue3d.profondeur(_p.humain.position), 0.01), " nage ", _p.humain.nage))


func dormir() -> void:
	_camera(0, 24, 4)
	await _attendre()
	await _filmer(7.5, func(i):
		if i == 10:
			_p.humain.geste(6.5, Callable(), null, "dormir"))


## Entrer dormir dans sa hutte, en ressortir.
func hutte() -> void:
	var h: Vector2 = _p.humain.position
	for o in _p.monde.autour(h, 300.0):
		_p.monde.retirer_objet(o)
	var o: Node = _p.monde.placer_objet("hutte_herbes", h + Vector2(0, -20))
	_p.humain.position = o.position + Vector2(0, 26)
	_camera(35, 20, 3)
	await _attendre()
	await _filmer(7.5, func(i):
		if i == 10:
			_p.humain.geste(6.5, Callable(), o.position, "dormir"))


## La lumière qui vit : un bois au soleil bas, des papillons au printemps, des feuilles en automne, des nuages qui passent.
## HEURE (0 à 1), SAISON (identifiant), LACET et PLONGEE (degrés) choisissent l'image.
func ambiance() -> void:
	var etat := root.get_node("Etat")
	var de := func(nom: String, sinon: float) -> float: return float(OS.get_environment(nom)) if OS.get_environment(nom) != "" else sinon
	var jour := float(etat._tribu()["duree_jour_s"])
	etat.monde_creatif["temps"] = "clair"
	etat.temps_jeu = (float(de.call("HEURE", 0.32)) + 1.0) * jour
	for i in 400:
		if OS.get_environment("SAISON") in ["", str(etat.saison().get("id"))]:
			break
		etat.temps_jeu += jour
	etat.temps_jeu += float(de.call("JOURS", 0.0)) * jour
	var l: Array = _p.monde.autour(_p.humain.position, 1400.0).filter(func(o): return "def" in o and str(o.def.get("espece", "")) != "")
	if not l.is_empty():
		_p.humain.position = l[l.size() / 2].position + Vector2(30, 60)
	_camera(de.call("LACET", 0.0), de.call("PLONGEE", 16.0), 1.2)
	await _attendre()
	for i in 400:          # le temps que l'air se peuple
		await process_frame
	print("dit saison ", etat.saison().get("id"), " meteo ", etat.meteo().get("id"), " ", _p.vue3d.ambiance._bandes.values().map(func(b): return [b[1], range(b[0].multimesh.instance_count).filter(func(i): return b[0].multimesh.get_instance_transform(i).origin.y > -400).size()]), " soleil ", _p.vue3d._soleil.basis.z, " ", _p.monde.biome_a(_p.humain.position), " ", _p.vue3d.ambiance._bandes["faisceaux"][0].multimesh.get_instance_transform(3).origin, _p.vue3d.vers3(_p.humain.position), " ", _p.vue3d.get_viewport().get_camera_3d().global_position)
	await _filmer(0.2)
	if OS.get_environment("SANS") != "":        # la même image sans cette bande, pour comparer
		_p.vue3d.ambiance.c[OS.get_environment("SANS")]["finesse"] = 99.0
		await _filmer(0.2)


## Par ses yeux, puis la caméra libre : devant, en marchant, vers ses pieds, vers la cime, à l'ouvrage, chez soi, et d'en haut.
func yeux() -> void:
	var r: Node = _p.vue3d.regard
	var h: Node2D = _p.humain
	_camera(0, 20, 3)
	await _attendre()
	r.choisir_yeux(true)
	_p.hud.visible = true
	var tous := OS.get_environment("QUOI").split(",", false)
	var oui := func(nom: String) -> bool: return tous.is_empty() or nom in tous
	if oui.call("marche"):
		for l in [0, 120, 240]:
			_p.vue3d.lacet = deg_to_rad(l)
			r.tangage = -0.08
			await _filmer(0.8)
		await _filmer(2.0, func(_i): _touches(["haut"]))
		_touches([])
		r.tangage = -1.35
		await _filmer(0.6)
		r.tangage = 0.9
		await _filmer(0.4)
	if oui.call("geste"):
		r.tangage = -0.08
		var l: Array = _p.monde.autour(h.position, 900.0).filter(func(o): return "def" in o and str(o.def.get("espece", "")) != "" and o.est_interactif())
		if not l.is_empty():
			h.position = l[0].position + Vector2(0, 20)
			await _attendre()
			h.geste(2.0, Callable(), l[0].position, "abattre")
			await _filmer(2.0)
	if oui.call("chez"):
		var ici := h.position
		for nom in (OS.get_environment("LOGIS") if OS.get_environment("LOGIS") != "" else "hutte_herbes").split(","):
			var o: Node = _p.monde.placer_objet(nom, ici + Vector2(0, -60))
			await process_frame
			_p.interieurs.entrer(o)
			for i in 150:
				await process_frame
			for v in [[0, 0.25], [180, 0.0], [120, 0.75]]:
				_p.vue3d.lacet = deg_to_rad(v[0])
				r.tangage = v[1]
				for i in 20:
					await process_frame
				await _filmer(0.017)
			_p.interieurs.sortir()
			for i in 90:
				await process_frame
			_p.monde.retirer_objet(o)
	if oui.call("grotte"):
		_p.entrer_dans_grotte(_p.monde.autour(h.position, 400.0).filter(func(o): return "def" in o and str(o.def["id"]).begins_with("grotte"))[0])
		for i in 200:
			await process_frame
		for a in _p.vue3d._acteurs.values():
			if a._dehors != null or a._jour != null:
				print("dit jour ", a.double.def["id"], " ", a._dehors, " ", a.position, " lui ", _p.vue3d.vers3(h.position), " ", a.modele)
		for l in [0, 90, 180]:
			_p.vue3d.lacet = deg_to_rad(l)
			r.tangage = 0.05
			await _filmer(0.1)
	if oui.call("nage"):
		if not _p.monde.au_grand_air(h.position):
			_p.sortir_de_grotte()
			await _attendre()
		for k in 4000:
			var q: Vector2 = h.position + Vector2(cos(k * 2.4), sin(k * 2.4)) * sqrt(float(k)) * 14.0
			if _p.vue3d.profondeur(q) > 1.5:
				h.position = q
				break
		print("dit cou ", r._os.get_bone_rest(r._os.find_bone("tete")).origin if r._os else "")
		print("dit nage ", _p.vue3d.profondeur(h.position))
		await _attendre()
		await _filmer(1.5, func(_i): _touches(["haut"]))
		_touches([])
		r.tangage = -0.7
		await _filmer(0.1)
	if oui.call("barque"):
		if not _p.monde.au_grand_air(h.position):
			_p.sortir_de_grotte()
			await _attendre()
		root.get_node("Etat").ajouter({"radeau": 1, "pagaie": 1})
		for k in 9000:             # un lac : une rivière ne porte pas de radeau
			var q: Vector2 = h.position + Vector2(cos(k * 2.4), sin(k * 2.4)) * sqrt(float(k)) * 40.0
			if _p.monde.eau_a(q) == 1 and _p.monde.eau_a(q + Vector2(0, -90)) == 1:
				h.position = q
				break
		r.tangage = -0.25
		await _attendre()
		await _filmer(1.5, func(_i): _touches(["haut"]))
		_touches([])
		r.tangage = -0.8
		await _filmer(0.1)
	if oui.call("libre"):
		r.choisir_yeux(false)
		r.ouvrir_libre()
		_touches(["sauter", "haut"])
		await _filmer(1.5)
		_touches(["bas", "sauter", "courir"])
		for i in 90:
			await process_frame
		_touches([])
		r.tangage = -0.35
		for i in 240:
			await process_frame
		await _filmer(0.3)
		r.fermer_libre()
		await _filmer(0.3)
	print("dit fini ", r.part, " ", r.libre)


## La survie par ses yeux : ce qu'il vise, sa case à la houe, le plan qu'il tient, sa clôture, puis les boutons du téléphone.
func visee() -> void:
	var etat := root.get_node("Etat")
	var r: Node = _p.vue3d.regard
	var h: Node2D = _p.humain
	var m: Node = _p.monde
	etat.creatif = false
	r.impose = true
	r.tenue_pour_essai = true
	_p.hud.visible = true
	for k in 4000:                             # un pré au sec, loin de la grotte du départ
		var q: Vector2 = h.position + Vector2(cos(k * 2.4), sin(k * 2.4)) * (220.0 + sqrt(float(k)) * 20.0)
		if m.champs.bechable(m.champs.case_de(q + Vector2(4, 24)))["ok"] and not m.touche_l_eau(Rect2(q - Vector2(90, 90), Vector2(180, 180))):
			h.position = q
			break
	for o in m.autour(h.position, 60.0):
		if "def" in o and not o.def.has("camp"):
			m.retirer_objet(o)
	for id in ["taille_silex", "maitrise_feu", "emmanchement"]:
		root.get_node("Technologies").maitriser(id)
	_p.hud.fermer_panneau()
	if _p.hud.guide:
		_p.hud.guide.visible = false
	await _attendre()
	var tenir := func(id: String) -> void:
		etat.inventaire[id] = maxi(1, int(etat.inventaire.get(id, 0)))
		etat.equipement[etat.case_main] = id
	var voir := func(ou: Vector2, haut: float, duree := 0.1) -> void:
		for k in 3:
			var d: Vector3 = _p.vue3d.vers3(ou, haut) - _p.vue3d.camera.global_position
			_p.vue3d.lacet = atan2(-d.x, -d.z)
			r.tangage = atan2(d.y, Vector2(d.x, d.z).length())
			for i in 8:
				await process_frame
		await _filmer(duree)
	var s: Node = m.placer_objet("silex_sol", h.position + Vector2(-8, -26))
	await voir.call(s.position, 0.05)
	await voir.call(s.position + Vector2(60, -90), 0.0)          # rien de visé, la pierre à ses pieds
	tenir.call("biface")
	var a: Node = m.placer_objet("chene_1", h.position + Vector2(26, -20))
	await _attendre()
	await voir.call(a.position, 1.3)
	r.visee.appuyer("outil")
	r.visee.relacher()
	for i in 20:
		await process_frame
	await _filmer(0.02)
	var b: Node = m.placer_objet("cerf", h.position + Vector2(-40, 10))
	b.set_process(false)
	tenir.call("lance")
	await _attendre()
	await voir.call(b.position, 0.8)
	m.retirer_objet(b)
	tenir.call("houe")
	await voir.call(h.position + Vector2(20, 24), 0.0)
	r.visee.appuyer("outil")
	r.visee.relacher()
	for i in 200:
		await process_frame
	await voir.call(h.position + Vector2(4, 24), 0.0)
	etat.creatif = true
	etat.regler_option("yeux", true)
	_p.commencer_placement(load("res://scripts/creatif.gd").a_poser(["hutte_herbes"]))
	_p.vue3d.lacet = 0.6
	r.tangage = -0.25
	for i in 40:
		await process_frame
	await _filmer(0.1)
	_p.annuler_placement()
	_p.hud.trace.commencer("pieux")
	await voir.call(h.position + Vector2(-60, -50), 0.0)
	_p.hud.trace.poser_la_main()
	await voir.call(h.position + Vector2(40, -60), 0.0)
	_p.hud.trace.valider()
	etat.creatif = false
	r.tenue_pour_essai = false
	tenir.call("biface")
	_p.hud._taille_bouton_agir(true)
	s = m.placer_objet("silex_sol", h.position + Vector2(8, 24))
	await voir.call(s.position, 0.05)
	_p.hud.basculer("menu")
	await _filmer(0.1)
	etat.regler_option("yeux", false)
