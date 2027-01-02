extends SceneTree
## La survie par les yeux du personnage, et seulement par eux : rien n'est présélectionné, la touche d'action et le clic
## gauche portent là où vise le point du milieu (Axel, 2 janvier). En créatif, au choix, avec la caméra libre (1er janvier).
## godot --headless --fixed-fps 60 --path . -s tests/test_regard.gd
var _ko := 0
var p: Node


## Ce qu'il voit, pour comprendre un échec.
func _vue() -> String:
	var w: Dictionary = p.vue3d.regard.visee.vu()
	return " [%s %s à %.1f m, à portée %s, sol %s, lui %s, oeil %s, tangage %.2f %.2f]" % [w["quoi"], str(w["o"].def.get("id", "?")) if w["o"] != null and "def" in w["o"] else w["o"], w["m"], w["pres"], w["sol"], p.humain.position, p.vue3d.camera.global_position - p.vue3d.vers3(p.humain.position), p.vue3d.regard.tangage, p.vue3d.regard._penche]


func _dire(ok: bool, quoi: String) -> void:
	printerr("  ok  " if ok else "  ÉCHEC  ", quoi)
	_ko += 0 if ok else 1


func _passer(n: int) -> void:
	for i in n:
		await process_frame


func _doigt(a: Vector2, b: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.device = InputEvent.DEVICE_ID_EMULATION
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = a
	e.pressed = true
	p.hud._unhandled_input(e)
	if a != b:
		for i in 4:
			var m := InputEventMouseMotion.new()
			m.device = InputEvent.DEVICE_ID_EMULATION
			m.position = a.lerp(b, (i + 1) / 4.0)
			m.relative = (b - a) / 4.0
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			p.hud._unhandled_input(m)
	var f := e.duplicate()
	f.pressed = false
	f.position = b
	p.hud._unhandled_input(f)


func _touche(action: String, oui: bool) -> void:
	var e: InputEventKey = null
	for k in InputMap.action_get_events(action):
		if k is InputEventKey:
			e = k.duplicate()
			break
	e.pressed = oui
	if oui:
		Input.action_press(action)
	else:
		Input.action_release(action)
	p.hud._input(e)
	p.hud._unhandled_input(e)


func _clic(oui: bool, bouton := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = bouton
	e.pressed = oui
	p.hud._input(e)
	p.hud._unhandled_input(e)


## Un appui bref, puis le temps du geste.
func _appui(action: String, images := 120) -> void:
	_touche(action, true)
	await _passer(2)
	_touche(action, false)
	await _passer(images)


func _clic_bref(images := 120) -> void:
	_clic(true)
	await _passer(2)
	_clic(false)
	await _passer(images)


## Il y regarde à l'instant, sans laisser le temps de passer.
func _regarder_une_fois(ou: Vector2, haut: float) -> void:
	var d: Vector3 = p.vue3d.vers3(ou, haut) - p.vue3d.camera.global_position
	p.vue3d.lacet = atan2(-d.x, -d.z)
	p.vue3d.regard.tangage = atan2(d.y, Vector2(d.x, d.z).length())
	await _passer(2)


## Il regarde ce point du sol.
func _regarder(ou: Vector2, haut := 0.0) -> void:
	var r: Node = p.vue3d.regard
	for k in 3:
		var d: Vector3 = p.vue3d.vers3(ou, haut) - p.vue3d.camera.global_position
		p.vue3d.lacet = atan2(-d.x, -d.z)
		r.tangage = atan2(d.y, Vector2(d.x, d.z).length())
		r._penche = 0.0
		await _passer(12)


func _vider(rayon := 300.0) -> void:
	for o in p.monde.autour(p.humain.position, rayon):
		if "def" in o and not o.def.has("camp"):
			p.monde.retirer_objet(o)
	await _passer(3)


func _en_main(id: String) -> void:
	var etat := root.get_node("Etat")
	etat.inventaire[id] = maxi(1, int(etat.inventaire.get(id, 0)))
	etat.equipement[etat.case_main] = id


func _mains_vides() -> void:
	var etat := root.get_node("Etat")
	etat.equipement.erase(etat.case_main)


func _initialize() -> void:
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://test_regard.json"
	etat.effacer_sauvegarde()
	etat.regler_option("yeux", false)
	p = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	await _passer(3)
	await p.nouvelle_partie(7)
	p.hud.fermer_panneau()
	var v: Node3D = p.vue3d
	var r: Node = v.regard
	r.impose = true
	v.lacet = 0.0
	await p._sortir_au_jour()
	_dire(absf(angle_difference(v.lacet, PI)) < 0.4, "il sort de sa grotte face au paysage")
	r.tenue_pour_essai = true
	var h: Node2D = p.humain
	var m: Node = p.monde
	for b in etat.membres:
		for cle in b["besoins"]:
			b["besoins"][cle] = 90.0
	await _vider()
	await _passer(60)
	# ------------------------------------------------ en survie, ses yeux et rien d'autre
	_dire(r.part == 1.0, "la survie s'ouvre par ses yeux")
	_dire(_taille_tete(r) < 0.1, "on ne voit pas sa tête de l'intérieur")
	_dire(v.camera.position.distance_to(v._acteurs[h.get_instance_id()].ou_est_la_tete()) < 0.35, "la caméra est à la place de ses yeux")
	r.choisir_yeux(false)
	p.zoomer(-1)
	await _appui("yeux", 40)
	_dire(r.part == 1.0, "ni la touche, ni le zoom ne montrent le personnage du dehors")
	p.hud.basculer("menu")
	await _passer(3)
	_dire(p.hud.find_child("Yeux", true, false) == null, "les Réglages ne proposent pas d'autre vue")
	p.hud.fermer_panneau()
	for l in [0.0, 1.7, -2.4]:
		v.lacet = l
		var d := h.position
		Input.action_press("haut")
		await _passer(40)
		Input.action_release("haut")
		await _passer(40)
		var vers: Vector3 = -v.camera.global_basis.z
		_dire((h.position - d).normalized().dot(Vector2(vers.x, vers.z).normalized()) > 0.98, "il avance vers où il regarde (%d degrés)" % roundi(rad_to_deg(l)))
	await _vider()
	# ------------------------------------------------ rien n'est choisi d'avance
	_mains_vides()
	var a: Node = m.placer_objet("silex_sol", h.position + Vector2(-16, 0))
	var b: Node = m.placer_objet("silex_sol", h.position + Vector2(0, -24))
	var vers_loin := Vector2(0, 110)        # du côté le plus plat : derrière une butte, on ne la verrait pas
	var bute := INF
	for k in 16:
		var essai := Vector2.from_angle(PI / 2.0 + k * PI / 8.0) * 110.0
		var creux := 0.0
		for e in range(1, 7):
			creux = maxf(creux, absf(v.hauteur(h.position + essai * e / 6.0) - v.hauteur(h.position)))
		if creux < bute - 0.05 and absf(essai.angle_to(Vector2(60, 40))) > 0.9 and absf(essai.angle_to(Vector2(0, -24))) > 0.6 and absf(essai.angle_to(Vector2(-16, 0))) > 0.6:
			bute = creux
			vers_loin = essai
	var loin: Node = m.placer_objet("silex_sol", h.position + vers_loin)
	await _regarder(h.position + Vector2(60, 40))
	_dire(p.hud._selection == null, "le regard ailleurs, rien n'est présélectionné, même à ses pieds")
	await _appui("agir")
	_dire(is_instance_valid(a) and is_instance_valid(b) and not a.epuise and not b.epuise, "et la touche ne ramasse rien")
	var ici := h.position
	await _regarder(loin.position, 0.08)
	_dire(r.visee.vu()["o"] == loin and p.hud._selection == null, "ce qu'il vise de loin se nomme, sans être à prendre" + _vue())
	await _appui("agir", 60)
	_dire(h.position.distance_to(ici) < 1.0 and is_instance_valid(loin) and not loin.epuise, "il ne part pas le chercher tout seul")
	await _regarder(b.position)
	_dire(p.hud._selection == b, "le point du milieu sur la pierre : c'est elle")
	var avant: int = etat.quantite("silex")
	_touche("agir", true)
	await _passer(200)
	_touche("agir", false)
	await _passer(30)
	_dire(etat.quantite("silex") > avant and (not is_instance_valid(b) or b.epuise), "la touche la ramasse")
	_dire(is_instance_valid(a) and not a.epuise, "la touche tenue ne va pas prendre l'autre à côté")
	await _regarder(a.position)
	avant = etat.quantite("silex")
	await _clic_bref()
	_dire(etat.quantite("silex") > avant, "mains vides, le clic gauche ramasse aussi")
	# ------------------------------------------------ l'outil, là où l'on vise
	await _vider()
	_en_main("houe")
	var but: Vector2 = m.champs.centre(m.champs.case_de(h.position + Vector2(20, -24)))
	await _regarder(but)
	var c: Vector2i = m.champs.case_de(but)
	_dire(r.visee.case_visee() == but and v.bataille._signes._montre != null and v.bataille._signes._montre.visible, "la case à ouvrir se dessine au sol")
	var permis: Dictionary = m.champs.bechable(c)
	await _clic_bref(300)
	_dire(m.champs.cases.keys() == [c], "la houe ouvre la terre visée, et elle seule (%s)" % [[permis, c, m.champs.cases.keys()]])
	await _regarder(but + Vector2(0, -60))
	await _clic_bref(30)
	_dire(m.champs.cases.size() == 1, "trop loin, elle ne mord pas")
	_en_main("biface")
	for id in ["taille_silex", "maitrise_feu", "emmanchement"]:
		root.get_node("Technologies").maitriser(id)
	p.hud.fermer_panneau()
	var arbre: Node = m.placer_objet("chene_1", h.position + Vector2(0, 26))
	await _regarder(arbre.position, 1.2)
	_dire(p.hud._selection == arbre, "le tronc se vise" + _vue())
	var us: int = arbre.usages
	await _clic_bref(200)
	_dire(arbre.usages > us or arbre.epuise, "le biface le frappe")
	var n: float = arbre.usages
	await _regarder(h.position + Vector2(-60, -10), 2.0)
	_clic(true)
	await _passer(3)
	_clic(false)
	_dire(h.occupe(), "devant rien, le coup part dans le vide")
	await _passer(120)
	_dire(arbre.usages == n, "et l'arbre d'à côté n'a rien")
	await _vider()
	_en_main("baton_fouir")
	var herbe: Node = m.placer_objet("herbe_haute_1", h.position + Vector2(0, -24))
	await _regarder(herbe.position, 0.15)
	_dire(p.hud._selection == herbe, "l'herbe visée au bâton" + _vue())
	var id_h: int = herbe.get_instance_id()
	await _clic_bref(200)
	_dire(not is_instance_id_valid(id_h) or instance_from_id(id_h).is_queued_for_deletion(), "le bâton à fouir l'arrache")
	# ------------------------------------------------ l'arme
	_en_main("arc")
	etat.inventaire["fleche"] = 4
	await _regarder(h.position + Vector2(0, -90))
	await _clic_bref(150)
	_dire(etat.quantite("fleche") == 3, "l'arc tire où l'on vise, même dans le vide")
	await _vider()
	_en_main("lance")
	var bete: Node = m.placer_objet("sanglier", h.position + Vector2(0, -24))
	bete.set_process(false)
	await _passer(5)
	await _regarder(bete.position, 0.7)
	_dire(p.hud._selection == bete, "la bête visée" + _vue())
	var vie: float = bete.blessures if "blessures" in bete else 0.0
	_clic(true)
	await _passer(2)
	_clic(false)
	await _passer(100)
	_dire(not is_instance_valid(bete) or bete.abattue or bete.blessures > vie, "la lance porte")
	_dire(h.cible_objet == null, "et il ne la poursuit pas de lui-même")
	await _vider()
	bete = m.placer_objet("sanglier", h.position + Vector2(0, -24))
	bete.set_process(false)
	await _passer(40)
	bete.position += Vector2(0, -44)          # lancée : les règles l'ont déjà emmenée, son image freine encore
	var vue_en: Vector2 = r.visee.place_vue(bete)
	await _regarder_une_fois(vue_en, 0.5)
	vie = bete.blessures
	var loin_de_sa_place := vue_en.distance_to(bete.position)
	_dire(loin_de_sa_place > 16.0 and r.visee.vu()["o"] == bete and r.visee.vu()["pres"], "une bête en pleine course se vise là où on la voit (%.0f unités d'écart)" % loin_de_sa_place)
	await _vider()
	# ------------------------------------------------ bâtir, clôturer, retirer, sans quitter ses yeux
	etat.ajouter({"branche": 40, "herbe_seche": 40, "feuille": 40, "tronc": 20, "fibre": 20, "pierre": 20})
	etat.creatif = true
	p.commencer_placement(load("res://scripts/creatif.gd").a_poser(["hutte_herbes"]))
	etat.creatif = false
	r.tangage = -0.3
	await _passer(20)
	_dire(r.part == 1.0 and not p.placement.is_empty(), "un plan se tient devant ses yeux")
	var coeur: Vector2 = p.placement["pos"] + p.coeur_placement()
	var devant := Vector2(-sin(v.lacet), -cos(v.lacet))
	_dire((coeur - h.position).normalized().dot(devant) > 0.97, "droit devant lui")
	v.lacet += 1.0
	await _passer(20)
	_dire((p.placement["pos"] + p.coeur_placement()).distance_to(coeur) > 20.0, "il suit le regard")
	_clic(true, MOUSE_BUTTON_RIGHT)
	_clic(false, MOUSE_BUTTON_RIGHT)
	_dire(p.placement.is_empty(), "le clic droit y renonce")
	etat.creatif = true
	etat.regler_option("yeux", true)
	p.hud.trace.commencer("pieux")
	await _passer(10)
	_dire(p.hud.trace.actif and r.part == 1.0, "une palissade se trace par ses yeux")
	await _regarder(h.position + Vector2(-40, -60))
	_clic(true)
	await _regarder(h.position + Vector2(40, -60))
	_clic(false)
	var sections: int = p.hud.trace.neuf.size()
	_dire(sections >= 4, "le trait suit le regard (%d sections)" % sections)
	await _appui("agir", 30)
	_dire(not p.hud.trace.actif and not m.enceinte.murs.is_empty(), "la touche la plante")
	var hutte: Node = m.placer_objet("hutte_herbes", h.position + Vector2(0, 90))
	m.places.append(hutte) if not m.places.has(hutte) else null
	p.hud.outils.commencer(false)
	await _regarder(hutte.position + Vector2(0, -20), 0.8)
	_dire(r.visee.a_retirer(false) == hutte, "le bâtiment à déconstruire est celui qu'on vise (%s)" % r.visee.a_retirer(true))
	p.hud.outils.arreter()
	# ------------------------------------------------ dormir
	h.geste(4.0, Callable(), h.position, "dormir")
	await _passer(100)
	_dire(r.part == 1.0 and r._paupieres != null and r._paupieres.color.a > 0.8, "il dort : ses yeux se ferment")
	h.interrompre()
	await _passer(120)
	_dire(r._paupieres.color.a == 0.0, "et se rouvrent")
	# ------------------------------------------------ au doigt
	etat.creatif = false
	r.tenue_pour_essai = false
	await _vider()
	_mains_vides()
	etat.inventaire.clear()                # bâtir avait rempli son sac
	p.hud._taille_bouton_agir(true)
	var tourne: float = v.lacet
	_doigt(Vector2(500, 200), Vector2(600, 200))
	_dire(angle_difference(tourne, v.lacet) < -0.2, "un doigt qui glisse tourne le regard")
	var s: Node = m.placer_objet("silex_sol", h.position + Vector2(0, -24))
	await _regarder(s.position)
	await _regarder(s.position)
	_dire(p.hud._bouton_agir.visible and not p.hud._bouton_outil.visible, "le bouton main paraît sur ce qu'on vise" + _vue())
	avant = etat.quantite("silex")
	p.hud._agir()
	await _passer(120)
	_dire(etat.quantite("silex") > avant, "et le prend")
	_en_main("biface")
	await _passer(3)
	_dire(p.hud._bouton_outil.visible, "un outil en main a son bouton")
	p.hud._presser_outil()
	await _passer(2)
	_dire(h.occupe(), "qui s'en sert")
	await _passer(120)
	s = m.placer_objet("silex_sol", h.position + Vector2(0, -24))
	await _regarder(s.position + Vector2(18, -6))
	avant = etat.quantite("silex")
	var la: Vector2 = v.vers_ecran(s.position)
	_dire(p.hud._selection == null, "rien au milieu")
	_doigt(la, la)
	await _passer(160)
	_dire(etat.quantite("silex") > avant, "toucher une chose visible la prend")
	# ------------------------------------------------ en créatif, au choix
	etat.creatif = true
	r.choisir_yeux(false)
	await _passer(60)
	_dire(r.part == 0.0 and _taille_tete(r) > 0.9, "en créatif, on peut se voir du dehors")
	r.choisir_yeux(true)
	await _passer(60)
	_dire(r.part == 1.0, "ou par ses yeux")
	r.choisir_yeux(false)
	await _passer(60)
	# ------------------------------------------------ la caméra libre
	etat.creatif = false
	r.ouvrir_libre()
	_dire(not r.libre, "pas de caméra libre en survie")
	etat.creatif = true
	r.ouvrir_libre()
	_dire(r.libre, "en créatif, elle s'envole")
	var reste := h.position
	var ou: Vector2 = r.lieu
	r.tangage = 0.0
	Input.action_press("haut")
	Input.action_press("sauter")
	await _passer(150)
	Input.action_release("haut")
	Input.action_release("sauter")
	_dire(h.position.distance_to(reste) < 1.0, "lui attend")
	_dire(r.lieu.distance_to(ou) > 100.0, "elle avance")
	_dire(r.haut > v.hauteur(r.lieu) + 4.0, "et monte")
	_dire(p.monde.regard.distance_to(r.lieu) < 1.0, "le paysage se charge autour d'elle")
	r.tangage = -1.4
	Input.action_press("haut")
	await _passer(400)
	Input.action_release("haut")
	_dire(r.haut >= maxf(v.hauteur(r.lieu), v.eau(r.lieu)) + 0.3, "elle ne passe pas sous le sol")
	r.fermer_libre()
	await _passer(30)
	_dire(is_nan(p.monde.regard.x) and v.camera.position.distance_to(v.vers3(h.position, 1.5)) < 30.0, "elle revient à lui")
	p.hud.basculer("menu")
	await _passer(3)
	_dire(p.hud.find_child("Yeux", true, false) != null and p.hud.find_child("CameraLibre", true, false) != null, "les Réglages les proposent")
	etat.regler_option("yeux", false)
	printerr("TOUT EST BON" if _ko == 0 else "%d ÉCHEC(S)" % _ko)
	quit(_ko)


func _taille_tete(r: Node) -> float:
	return r._os.get_bone_global_pose(r._os.find_bone("tete")).basis.get_scale().x
