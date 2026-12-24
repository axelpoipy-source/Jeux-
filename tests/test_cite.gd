extends SceneTree
## La cité de l'Antiquité (demande d'Axel du 23/12) : elle naît avec le bronze près du feu de la tribu,
## vit seule (vivres, métiers, chantiers, naissances), se trace et se bâtit depuis la vue d'en haut,
## et le personnage reste jouable. Ce test joue de vrais clics, doigts et touches.
## Usage : godot --headless --path . -s tests/test_cite.gd

var _partie: Node
var _ok := true
var _etat: Node
var _tech: Node


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_tech = root.get_node("Technologies")
	_etat.FICHIER_SAUVEGARDE = "user://sauvegarde_cite_test.json"
	_etat.effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func images(n: int) -> void:
	for i in n:
		await process_frame


func maitriser(ids: Array) -> void:
	for id in ids:
		_tech.etats[id]["etat"] = "maitrisee"


func clic(p: Vector2, presse: bool, bouton := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = root.get_final_transform() * p      # comme un vrai évènement de la fenêtre
	e.global_position = e.position
	e.button_index = bouton
	e.pressed = presse
	root.push_input(e)


func bouger(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * p      # comme un vrai évènement de la fenêtre
	e.global_position = e.position
	root.push_input(e)


func avancer(cite: Node, jours: float) -> void:
	for i in int(jours * 60.0):
		cite.compter(1.0 / 60.0)


func _jouer() -> void:
	await images(5)
	await _partie.nouvelle_partie(20)
	await images(5)
	var cite: Node = _partie.monde.cite
	var hud: Node = _partie.hud
	var h: Node2D = _partie.humain
	for i in 60:                      # pas de seuil : la tribu vit dehors, au sec
		if _partie.monde.libre(h.position + Vector2(60, 0), 12.0):
			break
		h.position += Vector2(24, 0)
	_partie.monde.placer_objet("feu_tribu", h.position + Vector2(40, 0))
	_partie.monde.placer_objet("puits", h.position + Vector2(70, 60))
	_etat.gestion_tribu = true
	_etat.etat_tribu = 100.0
	_etat.eau_accessible = true
	await images(70)
	verifier(not cite.existe(), "pas de cité avant le bronze")
	verifier(not cite.peut_naitre(), "la préhistoire reste comme avant")

	maitriser(["agriculture", "poterie", "maison_torchis", "bronze", "hutte_herbes"])
	cite._attente = 2.0
	await images(3)
	verifier(cite.existe(), "la cité naît quand le bronze est maîtrisé")
	verifier(cite.population() == 20, "20 habitants au départ (%d)" % cite.population())
	var maisons: Array = cite.lots().filter(func(l): return l["t"] == "maisons")
	var champs: Array = cite.lots().filter(func(l): return l["t"] == "champs")
	verifier(maisons.size() >= 3 and champs.size() >= 2, "un premier quartier et des champs sont tracés (%d, %d)" % [maisons.size(), champs.size()])
	_verifier_places(cite)

	# elle vit seule
	var m: Dictionary = cite.metiers()
	var total := 0
	for id in m:
		total += int(m[id])
	verifier(total == cite.actifs(), "chacun a un métier (%d sur %d)" % [total, cite.actifs()])
	_etat.camp_effets = {"eau_potable": true}
	avancer(cite, 4.0)
	verifier(cite.postes("paysan") >= 8, "un champ au moins est bâti en 4 jours")
	verifier(cite.places() >= 12, "des maisons sont bâties en 4 jours (%d places)" % cite.places())
	verifier(cite.jours_de_vivres() > 0.5, "personne n'a faim (%.1f jours)" % cite.jours_de_vivres())
	verifier(cite.population() > 20, "la cité grandit (%d)" % cite.population())
	verifier(_etat.jours_de_vivres() > 0.0 and _etat.reserve_nourriture() > 0, "ses vivres nourrissent aussi la tribu")

	# la vue d'en haut : le bouton Bâtiments
	hud.fermer_panneau()
	hud.basculer("camp")
	await images(3)
	verifier(_partie.vue_haute and hud.vue_cite.visible and hud._panneau == null, "le bouton Bâtiments montre la cité d'en haut")
	verifier(not hud.vue_cite._boutons["ateliers"].visible, "les ateliers attendent le savoir des briques")
	verifier(_etat.astuces_vues.has("cite_autonome") and _etat.astuces_vues.has("cite_tracer"), "les conseils de la cité s'ajoutent aux astuces")
	_partie.joystick._montre = true
	await images(2)
	verifier(not hud.barre.visible and not _partie.joystick.visible and not hud._bouton_agir.visible, "ce qui dirige le personnage se range")
	await images(90)
	var avant: Vector2 = _partie.monde.regard
	var taille: Vector2 = root.get_visible_rect().size
	clic(taille / 2, true)
	bouger(taille / 2 + Vector2(-120, 0))
	clic(taille / 2 + Vector2(-120, 0), false)
	verifier(_partie.monde.regard.x > avant.x + 50.0, "tirer le sol déplace le regard")
	var p0: Vector2 = h.position
	verifier(h.cible_objet == null and h.position == p0, "le personnage ne bouge pas")

	# tracer un quartier en glissant, puis d'un seul toucher
	for type in ["maisons", "champs"]:
		var n: int = cite.lots().size()
		hud.vue_cite.choisir(type)
		var place := _terrain_libre(cite, type)
		_partie.deplacer_regard(place - _partie.monde.regard, true)
		await images(4)
		var t: Transform2D = _partie.monde.get_canvas_transform()
		await images(40)               # la caméra finit de s'élever
		t = _partie.monde.get_canvas_transform()
		clic(t * (place - Vector2(100, 100)), true)
		bouger(t * (place + Vector2(100, 100)))
		await images(2)
		verifier(hud.vue_cite._parcelles.size() >= 4, "%s : le tracé montre ses parcelles (%d)" % [type, hud.vue_cite._parcelles.size()])
		clic(t * (place + Vector2(100, 100)), false)
		verifier(cite.lots().size() > n, "%s : le quartier est tracé (+%d)" % [type, cite.lots().size() - n])
	_verifier_places(cite)
	_verifier_allure(cite)
	_verifier_ilots(cite)
	hud.vue_cite.choisir("effacer")
	var l: Dictionary = cite.lots()[-1]
	var n0: int = cite.lots().size()
	clic(_partie.monde.get_canvas_transform() * cite._pos(l), true)
	clic(_partie.monde.get_canvas_transform() * cite._pos(l), false)
	verifier(cite.lots().size() == n0 - 1, "une parcelle où rien n'est commencé se retire d'un toucher")
	var debout: Dictionary = cite.lots().filter(func(b): return cite.bati(b))[0]
	_partie.deplacer_regard(cite._pos(debout) - _partie.monde.regard, true)
	await images(4)
	for coup in [1, 2]:
		var ou: Vector2 = _partie.monde.get_canvas_transform() * (cite._pos(debout) - Vector2(0, 10))
		clic(ou, true)
		clic(ou, false)
		verifier(cite.lots().has(debout) == (coup == 1), "un bâtiment debout : toucher %d, %s" % [coup, "la question est posée" if coup == 1 else "il est retiré"])
		await images(2)
	# retracer sur ce qui est pris dit pourquoi c'est rouge
	var pris: Dictionary = cite.lots()[0]
	hud.vue_cite.choisir(pris["t"])
	verifier(cite.refus_parcelle(pris["t"], cite._pos(pris)) == str(cite.conf()["vue"]["refus"]["pris"]), "une parcelle prise dit qu'elle est prise")
	verifier(is_instance_valid(hud.vue_cite._plan), "les parcelles tracées se voient")
	hud.vue_cite.choisir("")

	# un grand bâtiment posé d'en haut, monté par les bâtisseurs
	var r: Dictionary = _partie.camp.recette("batir_grenier")
	_partie.camp._maj_rayon_cite()
	_partie.commencer_placement(r)
	verifier(not _partie.placement.is_empty() and _partie.placement["ok"] or _partie.placement.get("pos") != null, "un grand bâtiment se place d'en haut")
	var pg: Vector2 = _partie.camp.proposer_place(r)
	_partie.deplacer_placement(pg)
	_partie.valider_placement()
	verifier(_partie.camp.chantiers().size() == 1 and h.cible_objet == null, "son plan est posé, sans y envoyer le personnage")
	avancer(cite, 3.0)
	verifier(_partie.camp.chantiers().is_empty(), "les bâtisseurs de la cité le montent")

	# métiers
	hud.basculer("metiers")
	await images(3)
	verifier(hud._panneau_nom == "metiers", "la fenêtre des métiers s'ouvre")
	hud.fermer_panneau()
	cite.fixer("bucheron", 3)
	var fixe: int = cite.metiers()["bucheron"]
	avancer(cite, 0.2)
	verifier(cite.metiers()["bucheron"] == fixe, "un nombre fixé par le joueur ne bouge plus")
	cite.rendre_auto()

	# la tribu à côté de la cité : logée, et elle ne grandit plus sans fin
	while _etat.membres.size() < int(cite.conf()["tribu"]["membres_max"]):
		_etat.ajouter_membre(20.0)
	_partie.camp._maj_effets() if _partie.camp.has_method("_maj_effets") else _partie.camp.maj_effets()
	verifier(_etat.sans_logement() <= maxi(0, _etat.membres.size() - cite.toits_de_la_tribu()), "la cité loge les siens (%d places, %d sans toit)" % [cite.toits_de_la_tribu(), _etat.sans_logement()])
	var tribu: int = _etat.membres.size()
	var habitants: float = _etat.cite["population"]
	_etat._attente_naissance = 1e9
	_etat.etat_tribu = 100.0
	_etat.cite["vivres"] = 500.0
	_etat._naissances(0.1)
	verifier(_etat.membres.size() == tribu and _etat.cite["population"] == habitants + 1.0, "une grande tribu donne ses enfants à la cité")

	# un mois : la cité tient, sans jamais dépasser ses savoirs
	avancer(cite, 12.0)
	var c12: int = cite.population()
	verifier(c12 > 30 and c12 <= cite.plafond(), "après 12 jours : %d habitants, %d places, %.1f jours de vivres" % [c12, cite.places(), cite.jours_de_vivres()])
	print("   frein : ", cite.parole(), " ; stock : ", _etat.cite["stock"])

	# sauvegarde et reprise
	_partie.fermer_vue_haute()
	verifier(not _partie.vue_haute and _partie.joystick.visible, "Marcher ramène au personnage")
	var copie: Dictionary = JSON.parse_string(JSON.stringify(_partie._instantane()))
	var lots: int = cite.lots().size()
	await _partie.charger(copie)
	await images(5)
	cite = _partie.monde.cite
	verifier(cite.existe() and cite.lots().size() == lots and absi(cite.population() - c12) <= 1, "la cité revient avec la partie")
	verifier(cite._noeuds.size() == lots, "toutes ses maisons sont redessinées")
	avancer(cite, 0.1)
	var maison: Dictionary = cite.lots().filter(func(a): return a["t"] == "maisons" and cite.bati(a))[0]
	verifier(not _partie.monde.libre(cite._pos(maison) - Vector2(0, 8), 4.0), "on ne traverse pas les murs")
	verifier(_partie.monde.libre(cite._pos(maison) + Vector2(0, 9), 4.0), "on passe dans la rue")

	# la faim fait partir du monde
	for a in cite.lots().filter(func(a): return a["t"] == "champs"):
		cite.retirer(a)
	# le conseil est juste : pas de champs de plus quand il y en a assez, et on dit quand le terrain est plein
	var c: Dictionary = _etat.cite
	var gardes: Array = c["lots"]
	c["vivres"] = 0.1
	c["lots"] = gardes.duplicate()
	for i in 60:
		c["lots"].append({"k": 90000 + i, "q": -9, "t": "champs", "x": 0.0, "y": 0.0, "r": "", "v": "", "n": 0, "f": false})
	verifier(cite.parole() == str(cite.conf()["besoins"]["recolte"]), "assez de champs : « %s »" % cite.parole())
	c["lots"] = []
	verifier(cite.parole() == str(cite.conf()["besoins"]["vivres"]), "pas de champs : « %s »" % cite.parole())
	c["lots"] = gardes
	c["vivres"] = 9000.0
	var avant_plafond: float = c["population"]
	maitriser(["ecriture", "lois_ecrites"])
	c["population"] = float(cite.plafond())
	c["vivres"] = float(cite.plafond()) * 3.0
	cite._memo.clear()
	verifier("bas fourneau" in cite.parole(), "au plafond, la cité dit le geste à faire : « %s »" % cite.parole())
	c["population"] = avant_plafond
	cite._memo.clear()
	_etat.cite["vivres"] = 0.0
	var p12: int = cite.population()
	avancer(cite, 2.0)
	verifier(cite.population() < p12 and cite.population() >= 6, "sans champs, la cité se vide peu à peu (%d → %d)" % [p12, cite.population()])

	await images(5)
	_etat.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


## Deux parcelles ne se touchent jamais, et aucune n'est dans l'eau.
## Une rue ne répète pas la même maison, et les habitants se montrent près de ce qu'on regarde.
func _verifier_allure(cite: Node) -> void:
	var l: Dictionary = {"t": "maisons", "r": "batir_maison_briques", "k": 0}
	var vues := {}
	for k in 40:
		l["k"] = k
		vues[cite._texture_finie(l)] = true
	verifier(vues.size() >= 4, "%d allures de maison de briques" % vues.size())
	var pareilles := 0
	for k in 40:
		var voisine: Dictionary = l.duplicate()
		l["k"] = k
		voisine["k"] = k + 1
		pareilles += int(cite._texture_finie(l) == cite._texture_finie(voisine))
	verifier(pareilles == 0, "deux voisines ne se ressemblent jamais (%d)" % pareilles)
	l["k"] = 7
	verifier(cite._texture_finie(l) == cite._texture_finie(l), "une maison garde son allure")
	for i in 30:
		cite._suivre_passants()
	var portes: Array = cite.lots().filter(func(a): return cite.bati(a) and a["t"] == "maisons")
	verifier(not portes.is_empty(), "des maisons finies à regarder")
	verifier(_partie.vue_haute, "la cité est vue d'en haut")
	var avant: Vector2 = _partie.monde.regard
	var vu: Vector2 = cite._pos(portes[-1])
	_partie.monde.regard = vu
	for i in 30:
		cite._suivre_passants()
	var r: float = float(cite.conf()["passants"]["autour_u"][1]) * 1.3
	verifier(not cite._passants.is_empty() and cite._passants.all(func(a): return a.position.distance_to(vu) <= r),
		"les %d passants sortent des maisons proches de ce qu'on regarde" % cite._passants.size())
	_partie.monde.regard = avant


## Un grand quartier n'est pas une grille : coupures décalées, retraits, cours, une place, et des rues
## où l'on va de toute porte à toute autre.
func _verifier_ilots(cite: Node) -> void:
	var q: Dictionary = cite.quartier("maisons")
	var cours := 0
	var places := 0
	for n in 12:
		var r := Rect2(Vector2(n * 1000.0, 0), Vector2(480, 380))
		var plan: Dictionary = cite._tracer_ilots(q, r)
		var rangees := {}
		for c in plan["parcelles"]:
			cours += int(int(c["c"]) > 0)
			rangees[c["a"]] = rangees.get(c["a"], []) + [c["p"].x]
			var z: Rect2 = cite._parcelle(q, c["p"])
			if not r.grow_side(SIDE_TOP, float(q["trace"]["courbe_u"])).grow(1.0).encloses(z) or plan["place"].intersects(z.grow(-1.0)):
				verifier(false, "une parcelle déborde de son tracé ou sur la place (%s)" % c)
		places += int(plan["place"].has_area())
		var xs: Array = rangees.values()
		if xs.size() < 3 or xs[0] == xs[1] and xs[1] == xs[2]:
			verifier(false, "des rangées toutes pareilles (%s)" % [xs])
		# le même tracé donne le même quartier ; l'étirer ne déplace pas ce qui était montré
		var moins: Array = cite._tracer_ilots(q, Rect2(r.position, Vector2(480, 200)))["parcelles"]
		verifier(range(moins.size()).filter(func(i): return i < xs[0].size() and moins[i]["p"] != plan["parcelles"][i]["p"]).is_empty(), "étirer le tracé ne le bouscule pas")
	verifier(cours >= 6 and places == 12, "douze grands quartiers : %d cours, %d places" % [cours, places])

	# un vrai quartier avec sa place, bâti d'un coup
	var ou := Rect2()
	var c0: Vector2 = cite.centre()
	for d in range(300, 1500, 60):
		for i in 16:
			var z := Rect2(c0 + Vector2.from_angle(TAU * i / 16.0) * d - Vector2(200, 160), Vector2(400, 320))
			var gene: Array = cite.obstacles(z)
			if not ou.has_area() and cite.decouper("maisons", z, gene).all(func(a): return a["ok"]) and cite._parcelle_libre(cite._tracer_ilots(q, z)["place"], gene):
				ou = z
	verifier(ou.has_area(), "un terrain pour un grand quartier")
	var avant: Array = _etat.cite["lots"].duplicate()
	cite.tracer("maisons", ou)
	var k: int = int(_etat.cite["quartiers"][-1]["k"])
	var siens: Array = cite.lots().filter(func(l): return int(l["q"]) == k)
	for l in siens:
		cite._raser(cite.zone_de(l))
		l["r"] = "batir_maison_briques"
		cite._indexer(l)
		cite._dessiner(l)
	cite._refaire_rues()
	var place: Rect2 = cite.place_de(_etat.cite["quartiers"][-1])
	verifier(place.has_area() and cite._places[k].size() == 3 and cite.reserve(place.get_center()), "la place est dressée et réservée")
	verifier(cite.decouper("maisons", place, cite.obstacles(place)).all(func(a): return not a["ok"]), "on ne bâtit pas sur la place")
	_verifier_places(cite)
	var rue: Node2D = cite.rue_de(k)
	var murs := 0
	for a in siens:
		for b in siens:
			var pts: PackedVector2Array = rue.trajet(cite._pos(a) + Vector2(0, 4), cite._pos(b) + Vector2(0, 4))
			for i in pts.size() - 1:
				for j in 9:
					murs += int(siens.any(func(l): return cite._solide(l).grow(-2.0).has_point(pts[i].lerp(pts[i + 1], j / 8.0))))
	verifier(murs == 0, "aucun trajet ne traverse une maison (%d)" % murs)
	for l in siens:
		cite.retirer(l)
	verifier(not cite._places.has(k) and not cite.reserve(place.get_center()), "le quartier retiré, sa place disparaît")
	_etat.cite["lots"] = avant


func _verifier_places(cite: Node) -> void:
	var zones: Array = cite.lots().map(func(l): return cite.zone_de(l).grow(-3.0))
	var croise := 0
	for i in zones.size():
		for j in range(i + 1, zones.size()):
			if zones[i].intersects(zones[j]):
				croise += 1
	verifier(croise == 0, "aucune parcelle n'en recouvre une autre (%d)" % croise)
	verifier(not cite.lots().any(func(l): return _partie.monde.eau_a(cite._pos(l)) != 0), "aucune dans l'eau")


func _terrain_libre(cite: Node, type: String) -> Vector2:
	var c: Vector2 = cite.centre()
	for d in range(200, 900, 40):
		for i in 16:
			var p := c + Vector2.from_angle(TAU * i / 16.0) * d
			var z := Rect2(p - Vector2(100, 100), Vector2(200, 200))
			var parcelles: Array = cite.decouper(type, z, cite.obstacles(z))
			if parcelles.size() > 3 and parcelles.all(func(a): return a["ok"]):
				return p
	return c
