extends SceneTree
## Ce qui arrêtait un débutant dans la préhistoire (parcours du critique, 23/12) :
##  - un clic sur la carte du guide n'atteint jamais la grotte cachée derrière, et rouvre ses paroles ;
##  - dans une grotte, la flèche du guide montre la sortie, pas un silex perdu dans le noir ;
##  - « Fais quelques pas » s'efface dès qu'on a un peu marché ;
##  - la flèche ne passe jamais derrière la carte, les paroles attendent le réveil ;
##  - à deux pas d'un feu, on cuit ; plus loin, on lit « Rapproche-toi d'un feu » ;
##  - réserves vides, ou nuit sans feu : le guide le dit avant la pierre verte et ne lâche pas ;
##  - ce qui fait baisser la vie de la tribu se lit sous sa jauge ;
##  - les tas de pierres du départ sont tous là, sans coincer personne contre la grotte ;
##  - la flèche mène à l'argile, même hors des morceaux chargés ;
##  - de loin, la flèche ramène au camp quand il faut y bâtir ;
##  - les deux premières aubes sans toit ne coûtent rien, et se disent ;
##  - l'arrivée d'un compagnon s'écrit au-dessus de sa tête.
## Usage : godot --headless --path . -s tests/test_debutant.gd

var echecs := 0
var p: Node
var E: Node
var g: Node


func verifier(cond: bool, msg: String) -> void:
	print(("ok   " if cond else "ÉCHEC ") + msg)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_debutant.json"
	E.effacer_sauvegarde()
	E.regler_option("guide", true)
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_tout()


func _images(n := 3) -> void:
	for i in n:
		await process_frame


func _tout() -> void:
	await _images()
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	g = p.hud.guide
	await _pas()
	await _carte()
	await _fleche()
	await _derriere_la_carte()
	await _sommeil()
	await _arrivee()
	await _feu()
	await _urgences()
	await _passages()
	await _au_loin()
	await _detour()
	await _arbre_devant()
	await _etal_devant()
	await _bandeau()
	await _abri()
	await _rondin()
	await _touche_tenue()
	await _main_au_doigt()
	await _chantier()
	await _retour_au_camp()
	await _toit()
	E.effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	quit(1 if echecs else 0)


func _pas() -> void:
	g.demarrer()
	await _images()
	verifier(g.courant()["id"] == "bienvenue", "le guide commence par les premiers pas")
	verifier(g._parle > 15.0, "une longue explication reste plus longtemps (%.0f s)" % g._parle)
	var x: float = p.humain.position.x
	for i in 14:
		p.humain.position.x += 4.0 if i < 7 else -4.0
		await _images(1)
	g._attente = 0.0
	await _images()
	verifier(g.courant()["id"] != "bienvenue", "une seconde de marche suffit (arrivé à %.0f)" % (p.humain.position.x - x))


func _clic(pos: Vector2) -> void:
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		e.position = pos
		e.global_position = pos
		root.push_input(e, true)
		await _images(2)


func _carte() -> void:
	var c: Control = g._carte
	g._parle = 0.0
	await _images()
	verifier(c.visible and not g._parole.visible, "la carte s'est repliée")
	# la grotte juste derrière la carte
	var centre: Vector2 = c.get_global_transform_with_canvas() * (c.size / 2.0)
	var au_monde: Vector2 = p.get_viewport().get_canvas_transform().affine_inverse() * centre
	# le décor de ce monde peut avoir un arbre juste devant : il recevrait le clic à sa place
	for o in p.monde.autour(au_monde, 280.0, true):
		if is_instance_valid(o) and not o.is_queued_for_deletion() and o.toucher_en(au_monde) > 0:
			p.monde.retirer_objet(o)
	var grotte = p.monde.placer_objet("grotte", au_monde + Vector2(0, 20))
	await _images()
	verifier(p.monde.objet_sous(au_monde) == grotte, "une grotte est cachée derrière la carte")
	var h: Node2D = p.humain
	h.annuler()
	await _clic(centre)
	verifier(g._parole.visible, "un clic sur la carte repliée rouvre les paroles")
	verifier(h.cible_objet == null and is_nan(h.cible.x) and not p.monde.sous_terre(h.position), "… et le personnage ne bouge pas")
	centre = c.get_global_transform_with_canvas() * (c.size / 2.0)
	await _clic(centre)
	verifier(g._parole.visible and h.cible_objet == null, "un clic sur la carte ouverte ne vise pas la grotte non plus")
	E.regler_option("guide", false)
	await _images()
	au_monde = p.get_viewport().get_canvas_transform().affine_inverse() * centre
	verifier(not c.visible and not g.sur_la_carte(centre), "guide éteint : l'endroit redevient libre")
	E.regler_option("guide", true)
	p.monde.retirer_objet(grotte)
	await _images()


func _fleche() -> void:
	var m: Node = p.monde
	var entree: Node = p._grotte_depart
	verifier(entree != null, "la grotte du départ")
	E.guide["etape"] = 1          # « Ramasse un silex »
	g._avancer(false)
	await p.entrer_dans_grotte(entree)
	await _images(10)
	var gal = m.gen.galerie(m.gen.rang_grotte(p.humain.position))
	verifier(m.sous_terre(p.humain.position), "au fond de la grotte")
	var c: Dictionary = g.cible_actuelle()
	verifier(c.get("pos", Vector2.ZERO) == gal.sortie, "la flèche montre la sortie (%s)" % c)
	g._attente_cible = 0.0
	await _images()
	verifier(g._objectif.text == str(g._conf()["sortir"]), "… et la carte le dit (%s)" % g._objectif.text)
	var silex = m.placer_objet("silex_sol", p.humain.position + Vector2(20, -10))
	await _images()
	verifier(g.cible_actuelle().get("objet") == silex, "… sauf s'il y a un silex juste à côté")
	m.retirer_objet(silex)
	p.humain.position = entree.position + Vector2(0, 40)
	m.suivre(p.humain.position, true)
	await _images()
	verifier(g.cible_actuelle().has("objet"), "dehors, elle montre de nouveau un silex")


## Une cible cachée par la carte, ou plus haut qu'elle : la flèche se voit toujours en entier.
func _derriere_la_carte() -> void:
	var e: Vector2 = g._ecran()
	g.relire()
	for y in range(-60, 150, 6):
		var au_monde: Vector2 = p.get_viewport().get_canvas_transform().affine_inverse() * (Vector2(e.x / 2.0, y) * float(root.get_node("Donnees").ECHELLE_ART))
		g._cible = {"pos": au_monde}
		g._attente_cible = 10.0
		g._afficher(false)
		var f := Rect2(g._fleche.position, g._fleche.size)
		if not g._fleche.visible or f.intersects(Rect2(g._carte.position, g._carte.size)) or f.position.y < 0.0:
			verifier(false, "cible à y = %d : la flèche %s reste visible hors de la carte" % [y, f])
			return
	verifier(true, "la flèche ne passe jamais derrière la carte")


func _sommeil() -> void:
	var h: Node2D = p.humain
	h.geste(30.0, Callable(), h.position, "dormir")
	await _images()
	verifier(h.dort(), "le personnage dort")
	g._parle = 5.0
	await _images(20)
	verifier(g._parle == 5.0, "les paroles attendent son réveil")
	h.annuler()
	h._lever()
	await _images(5)
	verifier(g._parle < 5.0, "… puis se comptent")


func _arrivee() -> void:
	var o = null
	for d in root.get_node("Donnees").objets:
		if root.get_node("Donnees").objets[d].get("recrue", false):
			o = p.monde.placer_objet(d, p.humain.position + Vector2(30, 0))
			break
	verifier(o != null and o._recruter(), "un inconnu rejoint la tribu")
	await _images()
	verifier(p.hud._phrase.visible and p.hud._phrase.text.replace("\n", " ").contains("rejoint"), "et cela s'écrit (%s)" % p.hud._phrase.text)


func _feu() -> void:
	var h: Node2D = p.humain
	var r := {"pres_de": "feu_camp"}
	for o in p.monde.places.duplicate():
		if is_instance_valid(o) and o.def.has("flammes"):
			p.monde.retirer_objet(o)
	verifier(str(p.verifier_recette(r).get("raison", "")) == "Rapproche-toi d'un feu", "sans feu : %s" % p.verifier_recette(r))
	var f = p.monde.placer_objet("feu_tribu", h.position + Vector2(65, 0))
	await _images()
	verifier(p.verifier_recette(r)["ok"], "à deux pas du feu, la cuisson est permise (%s)" % p.verifier_recette(r))
	p.monde.retirer_objet(f)
	f = p.monde.placer_objet("feu_tribu", h.position + Vector2(200, 0))
	await _images()
	verifier(not p.verifier_recette(r)["ok"], "de loin, non")


func _urgences() -> void:
	E.fixer_tribu()
	await _images()
	E.inventaire.clear()
	E.reserve.clear()
	E.etat_tribu = 70.0
	E.guide["rappels"] = ["tribu_faim", "nuit_feu_loin"]      # déjà montrés une fois
	g._rappel = {}
	g._avancer(true)
	verifier(g.courant()["id"] == "tribu_faim", "réserves vides : « %s », même déjà dit" % g.courant()["objectif"])
	g._depuis_annonce = 500.0
	g._avancer(true)
	verifier(g.courant()["id"] == "tribu_faim", "… et il ne passe pas à autre chose")
	verifier(E.raison_vie().begins_with("Elle baisse"), "la jauge dit pourquoi (%s)" % E.raison_vie())
	var vivre := ""
	for id in root.get_node("Donnees").ressources:
		var al = root.get_node("Donnees").ressources[id].get("aliment")
		if al != null and int(al.get("nourriture", 0)) > 20:
			vivre = id
	E.reserve[vivre] = 400
	E.inventaire[vivre] = 400
	g._avancer(true)
	verifier(g.courant()["id"] != "tribu_faim", "de quoi manger : le rappel s'en va")
	# loin de tout feu, la nuit
	E.evenements_vus["feu_allume"] = true
	for o in p.monde.places.duplicate():
		if is_instance_valid(o) and o.def.has("flammes"):
			o.position += Vector2(3000, 0)
	E.temps_jeu = floorf(E.temps_jeu / 360.0) * 360.0 + 330.0
	verifier(E.est_nuit(), "il fait nuit")
	g._rappel = {}
	g._avancer(true)
	g._depuis_annonce = 500.0
	g._avancer(true)
	verifier(str(g.courant()["id"]) in ["nuit_feu_loin", "tribu_soif"], "nuit sans feu : « %s » reste affiché" % g.courant()["objectif"])
	if g.courant()["id"] == "nuit_feu_loin":
		verifier(g.cible_actuelle().has("objet"), "la flèche ramène au feu")


func _passages() -> void:
	for graine in [7, 2, 11, 23, 58, 104]:
		await p.nouvelle_partie(graine)
		p.hud.fermer_panneau()
		var tas := 0
		var serres := []
		for o in p.monde.places:
			if not str(o.def["id"]).begins_with("galets"):
				continue
			tas += 1
			if absf(p._rayon_solide(o.def["id"]) - o.rayon_solide) > 0.1:
				verifier(false, "rayon solide prévu %s, réel %s" % [p._rayon_solide(o.def["id"]), o.rayon_solide])
			for s in p.monde.autour(o.position, 80.0):
				var d: Vector2 = s.position - o.position
				d.y *= 2.0
				if s != o and s.visible and s.rayon_solide > 0.0 and d.length() < s.rayon_solide + o.rayon_solide + 20.0:
					serres.append([s.def["id"], s.position, o.position])
		verifier(tas == 4 and serres.is_empty(), "graine %d : %d tas de pierres, passage libre autour %s" % [graine, tas, serres])


func _au_loin() -> void:
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	var m: Node = p.monde
	# tout ce qui est chargé autour a déjà été ramassé
	for o in m._tous():
		if is_instance_valid(o) and "def" in o and o.def.get("ressource", {}).has("argile"):
			m.retirer_objet(o)
	await _images()
	var c := {}
	for i in 1200:
		c = g._cible_ressource("argile", 0)
		if c.has("pos"):
			break
		await _images(1)
	verifier(c.has("pos"), "plus d'argile alentour : la flèche en montre plus loin (%s)" % c)
	if not c.has("pos"):
		return
	p.humain.position = c["pos"] + Vector2(90, 0)
	m.suivre(p.humain.position, true)
	await _images()
	var o = g._cible_ressource("argile", 0).get("objet")
	verifier(o != null and o.def["ressource"].has("argile"), "sur place, il y a bien de l'argile")


## La mer ou un lac entre deux : suivre la flèche mène au but sans jamais entrer dans l'eau.
func _detour() -> void:
	await p.nouvelle_partie(2)
	p.hud.fermer_panneau()
	var gen = p.monde.gen
	# un but à pied sec, de l'autre côté d'une grande eau
	var but := Vector2.INF
	for k in 16:
		var q: Vector2 = p.humain.position + Vector2.from_angle(TAU * k / 16.0 - PI / 2.0) * 2500.0
		var au_sec := true
		for e in [Vector2.ZERO, Vector2(48, 0), Vector2(-48, 0), Vector2(0, 48), Vector2(0, -48)]:
			var c := Vector2i(((q + e) / gen.case_u).round())
			au_sec = au_sec and gen.sommet_brut(c.x, c.y)[2] == ""
		if au_sec and gen._eau_sur_la_ligne(p.humain.position, q) > 200.0:
			but = q
			break
	verifier(gen._eau_sur_la_ligne(p.humain.position, but) > 200.0, "tout droit, il y a de l'eau")
	g.set_process(false)
	p.set_process(false)
	g._cible = {"pos": but}
	g._suivre_detour()
	for i in 3000:
		if not g._chemin_cherche:
			break
		await _images(1)
	var mouille := 0
	var pos: Vector2 = p.humain.position
	for i in 400:
		p.humain.position = pos
		g._suivre_detour()
		var vers: Vector2 = g._etape_detour if g._etape_detour != Vector2.INF else but
		pos = pos.move_toward(vers, 24.0)
		var s := Vector2i((pos / gen.case_u).round())
		if gen.sommet_brut(s.x, s.y)[2] in ["mer", "douce", "fleuve"]:
			mouille += 1
		if pos.distance_to(but) < 30.0:
			break
	verifier(pos.distance_to(but) < 30.0, "la flèche suivie mène au but (reste %d)" % pos.distance_to(but))
	verifier(mouille == 0, "sans entrer dans l'eau (%d pas mouillés)" % mouille)
	p.set_process(true)
	g.set_process(true)


## L'étal du comptoir laisse voir le personnage qui passe derrière, sans disparaître (critique du 24/12).
func _etal_devant() -> void:
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	var ou: Vector2 = p.humain.position
	var etal = p.monde.placer_objet("comptoir", ou + Vector2(0, 14))
	var plus_bas := 1.0
	for i in 200:
		p.humain.position = ou
		await _images(1)
		plus_bas = minf(plus_bas, etal.sprite.modulate.a)
	verifier(plus_bas < 0.7 and plus_bas >= 0.45, "derrière l'étal, on se voit et l'étal reste visible (%.2f)" % plus_bas)
	p.monde.retirer_objet(etal)


## Un grand arbre devant ce que montre la flèche devient translucide ; plus loin, il reste plein.
func _arbre_devant() -> void:
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	var m: Node = p.monde
	var ou: Vector2 = p.humain.position + Vector2(170, 60)
	var pierre = m.placer_objet("silex_sol", ou)
	var arbre = m.placer_objet("chene_1", ou + Vector2(0, 14))
	g.set_process(false)
	g._cible = {"objet": pierre}
	for i in 240:
		g._devoiler()
		await _images(1)
		if arbre.sprite.modulate.a < 0.7:
			break
	verifier(arbre.sprite.modulate.a < 0.7, "l'arbre devant la chose montrée s'efface (%.2f)" % arbre.sprite.modulate.a)
	g._cible = {}
	g._devoiler()
	for i in 600:
		await _images(1)
		if arbre.sprite.modulate.a >= 1.0:
			break
	verifier(arbre.sprite.modulate.a >= 1.0, "puis redevient plein")
	g.set_process(true)


## Le bandeau d'un nouvel âge se lit seul : la phrase d'alerte attend.
func _bandeau() -> void:
	p.hud._alerte = []
	p.hud._alertes.clear()
	p.hud._phrase.visible = false
	E.alerter(p.humain.membre_id, "Tu as faim")
	await _images()
	verifier(not p.hud._alerte.is_empty(), "l'alerte se dit")
	p.hud.celebrer({"titre": "Essai", "texte": "Un nouvel âge"})
	await _images()
	verifier(p.hud._alerte.is_empty() and p.hud._alertes.size() == 1 and not p.hud._phrase.visible, \
			"le bandeau arrive : l'alerte se retire et attend")
	p.hud._bandeau_age.queue_free()
	await _images(5)
	verifier(not p.hud._alerte.is_empty(), "bandeau fini : elle se redit")


func _au_pas(id: String) -> void:
	for i in g.etapes().size():
		if g.etapes()[i]["id"] == id:
			E.guide = {"etape": i, "rappels": g.rappels().map(func(r): return str(r["id"]))}
	g._rappel = {}


## Les cordes apprises en avance ne font pas sauter l'abri ; une fois le savoir pris, Bâtiments.
func _abri() -> void:
	var T: Node = root.get_node("Technologies")
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	T.points = 60
	E.ajouter_membre(20.0)
	p.monde.placer_objet("feu_tribu", p.humain.position + Vector2(40, 0))
	for t in ["taille_silex", "maitrise_feu", "cordes_fibres"]:
		T.maitriser(t)
	for ev in ["feu_allume", "kit_allumage_monte", "allume_feu_prepare", "feu_tribu_allume"]:
		E.evenements_vus[ev] = true
	E.gestion_tribu = false
	_au_pas("feu_tribu")
	g._avancer(true)
	verifier(g.courant()["id"] == "abri", "cordes déjà apprises : l'abri est quand même demandé (%s)" % g.courant()["id"])
	verifier(g._cible_ici().get("ui", "") == "arbre", "avant le savoir, la flèche montre l'arbre")
	T.maitriser("abri_branches")
	verifier(g._cible_ici().get("ui", "") == "camp", "savoir pris : la flèche montre Bâtiments (%s)" % g._cible_ici())
	p.hud.fermer_panneau()
	g._cible = {"ui": "camp"}
	g._placer_fleche(false)
	verifier(g._fleche.visible, "la flèche est affichée sous Bâtiments")
	p.placement = {"pos": p.humain.position}
	g._placer_fleche(false)
	verifier(not g._fleche.visible, "elle se cache pendant qu'on choisit où poser le plan")
	p.placement = {}
	E.evenements_vus["hutte_herbes_construite"] = true
	g._avancer(true)
	verifier(g.courant()["id"] != "abri", "une hutte d'herbes compte aussi comme un toit")


## Un rondin de décor devant la branche montrée s'efface.
func _rondin() -> void:
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	var ou: Vector2 = p.humain.position + Vector2(90, 40)
	var branche = p.monde.placer_objet("branches_sol", ou)
	var rondin = p.monde.placer_objet("tronc_couche_1", ou + Vector2(0, 12))
	g.set_process(false)
	g._cible = {"objet": branche}
	for i in 240:
		g._devoiler()
		await _images(1)
		if rondin.sprite.modulate.a < 0.7:
			break
	verifier(rondin.sprite.modulate.a < 0.7, "le rondin devant la branche montrée s'efface (%.2f)" % rondin.sprite.modulate.a)
	# la branche ramassée quitte la carte : le rondin ne s'y perd pas
	p.monde.retirer_objet(branche)
	for i in 600:
		await _images(1)
		if rondin.sprite.modulate.a >= 1.0:
			break
	verifier(rondin.sprite.modulate.a >= 1.0, "branche ramassée, il redevient plein")
	g.set_process(true)


func _appui(enfonce: bool) -> void:
	var e := InputEventAction.new()
	e.action = "agir"
	e.pressed = enfonce
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Devant une grotte : la touche tenue ramasse sans entrer, un appui bref entre.
func _touche_tenue() -> void:
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	var m: Node = p.monde
	var h: Node2D = p.humain
	var grotte = m.placer_objet("grotte", h.position + Vector2(0, -60))
	for o in m.autour(grotte.position + Vector2(0, 60), 130.0):
		if o != grotte:
			m.retirer_objet(o)
	h.position = grotte.position + Vector2(0, grotte.rayon_solide + 4.0)
	var branche = m.placer_objet("branches_sol", h.position + Vector2(44, 10))
	h.portee = minf(h.portee, 24.0)
	for i in 60:
		await _images(1)
		if p.hud._selection == grotte:
			break
	verifier(p.hud._selection == grotte, "devant la grotte, le bouton la vise")
	_appui(true)
	p.hud._agir()
	var t := 0.0
	var pris := false
	while t < 6.0 and not pris:
		await _images(1)
		t += p.get_process_delta_time()
		pris = not is_instance_valid(branche) or not branche.est_interactif()
	verifier(pris, "touche tenue : la branche voisine est ramassée")
	_appui(false)
	await _images(20)
	verifier(not p._passe and not m.sous_terre(h.position), "et l'on n'entre pas dans la grotte")
	h.annuler()
	h.position = grotte.position + Vector2(0, grotte.rayon_solide + 4.0)
	for i in 120:
		await _images(1)
		if p.hud._selection == grotte and not h.occupe():
			break
	p.hud._agir()
	t = 0.0
	while t < 4.0 and not p._passe and not m.sous_terre(h.position):
		await _images(1)
		t += p.get_process_delta_time()
	verifier(p._passe or m.sous_terre(h.position), "un appui bref y entre toujours")


func _doigt(pos: Vector2, pose: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.position = root.get_final_transform() * pos
	t.pressed = pose
	Input.parse_input_event(t)
	Input.flush_buffered_events()


## Au téléphone, un vrai toucher sur la main : tenue, elle ramasse tout et n'entre jamais, même quand il
## ne reste que la grotte à portée ; un toucher bref entre.
func _main_au_doigt() -> void:
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	p.hud._taille_bouton_agir(true)
	var m: Node = p.monde
	var h: Node2D = p.humain
	var grotte = m.placer_objet("grotte", h.position + Vector2(0, -60))
	for o in m.autour(grotte.position + Vector2(0, 40), 130.0):
		if o != grotte:
			m.retirer_objet(o)
	h.position = grotte.position + Vector2(20, grotte.rayon_solide * 0.6 + 4.0)
	m.placer_objet("feuilles_mortes", h.position + Vector2(3, 3))
	m.placer_objet("branches_sol", h.position + Vector2(-2, 8))
	await _images(40)
	var b: Button = p.hud._bouton_agir
	var c: Vector2 = b.get_global_transform_with_canvas() * (b.size / 2)
	_doigt(c, true)
	await _images()
	verifier(b.is_pressed(), "le doigt tient la main")
	var t := 0.0
	var seule := 0.0
	while t < 20.0 and seule < 2.0:
		await _images(1)
		t += p.get_process_delta_time()
		if p.hud._selection == grotte and not h.occupe():
			seule += p.get_process_delta_time()
			p.agir_sur(grotte)      # quel que soit le chemin, la main tenue n'ouvre pas la grotte
	verifier(seule >= 2.0, "tout est ramassé, il ne reste que la grotte à portée")
	verifier(not p._passe and not m.sous_terre(h.position), "main tenue : on reste dehors")
	_doigt(c, false)
	await _images(30)
	verifier(not p._passe and not m.sous_terre(h.position), "et l'on n'entre pas non plus en levant le doigt")
	_doigt(c, true)
	await _images(2)
	_doigt(c, false)
	t = 0.0
	while t < 4.0 and not p._passe and not m.sous_terre(h.position):
		await _images(1)
		t += p.get_process_delta_time()
	verifier(p._passe or m.sous_terre(h.position), "un toucher bref sur la main y entre")


## Plan de l'abri posé, des feuilles au sac mais pas de bois : au bois d'abord, puis retour au plan.
func _chantier() -> void:
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	var h: Node2D = p.humain
	p.monde.placer_objet("feu_tribu", h.position + Vector2(40, 0))
	root.get_node("Technologies").etats["abri_branches"] = {"etat": "maitrisee"}
	var r: Dictionary = g._recette("construire_abri_branches")
	var plan = p.monde.placer_objet("chantier", h.position + Vector2(-40, 10))
	plan.chantier = {"recette": r["id"], "depose": {}}
	for id in ["bois", "feuilles"]:
		E.inventaire.erase(id)
	E.ajouter({"feuilles": 4})
	await _images()
	var c: Dictionary = g._cible_batiment(r, 0)
	verifier(c.get("objet") != plan and (c.has("pos") or g._donne(c["objet"], "bois")), "il manque du bois : la flèche y mène (%s)" % c)
	E.ajouter({"bois": 6})
	verifier(g._cible_batiment(r, 0).get("objet") == plan, "tout est au sac : elle revient au plan")
	g.set_process(false)
	g._cible = {"objet": plan}
	await _images(20)
	g._placer_fleche(false)
	var q: Control = p.hud._question
	verifier(q.visible and g._fleche.visible, "devant le plan, le « ? » et la flèche se montrent")
	verifier(not Rect2(g._fleche.position, g._fleche.size).intersects(Rect2(q.position, q.size)), "la flèche ne cache pas le « ? »")
	g.set_process(true)


func _toit() -> void:
	E.nouvelle_partie(1)
	E.ajouter_membre(20.0)
	E.fixer_tribu()
	E.eau_accessible = true
	E.camp_effets = {"places": 0}
	E.climat_camp = {}
	var vies := []
	for aube in 3:
		E.inventaire["baies"] = 500
		E._bilan_journalier()
		vies.append(E.etat_tribu)
		if aube == 0:
			verifier(E.raison_vie().begins_with("Bâtis vite"), "première aube sans toit : « %s »" % E.raison_vie())
	verifier(vies[1] >= vies[0] and vies[0] >= 70.0 and vies[2] < vies[1], "deux aubes de répit, puis le manque de toit pèse %s" % [vies])
	E.camp_effets = {"places": 2}
	E._bilan_journalier()
	verifier(E.etat_tribu > vies[2], "un abri pour tous : la tribu se remet (%.0f)" % E.etat_tribu)


func _retour_au_camp() -> void:
	await p.nouvelle_partie(1)
	p.hud.fermer_panneau()
	var h: Node2D = p.humain
	var feu = p.monde.placer_objet("feu_tribu", h.position + Vector2(40, 0))
	root.get_node("Technologies").etats["abri_branches"] = {"etat": "maitrisee"}
	await _images()
	var r: Dictionary = g._recette("construire_abri_branches")
	verifier(g._cible_batiment(r, 0).get("ui", "") == "camp", "au camp, la flèche montre la fenêtre Bâtiments")
	h.position += Vector2(900, 0)
	verifier(g._cible_batiment(r, 0).get("objet") == feu, "au loin, elle ramène au feu de la tribu")
