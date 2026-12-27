extends SceneTree
## La cité de l'Antiquité (demande d'Axel du 23/12) : elle naît avec le bronze près du feu de la tribu,
## vit seule (vivres, métiers, chantiers, naissances), se trace et se bâtit depuis la vue d'en haut,
## et le personnage reste jouable. Ce test joue de vrais clics, doigts et touches.
## Usage : godot --headless --path . -s tests/test_cite.gd

const Aide := preload("res://tests/aide_cite.gd")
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
	await _verifier_annonce()
	verifier(cite.population() == 20, "20 habitants au départ (%d)" % cite.population())
	verifier(cite.lots().is_empty() and _etat.cite["quartiers"].is_empty(), "rien n'est tracé d'avance : la ville attend le doigt du joueur")
	for q in [["maisons", Vector2(240, 140)], ["champs", Vector2(330, 140)]]:
		var n: int = Aide.tracer(cite, q[0], Aide.site(cite, q[0], q[1], [130, 900]))
		verifier(n >= 3, "une première rue de %s : %d places" % [q[0], n])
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
		clic(t * (place + Vector2(-110, 40)), true)
		for i in range(1, 12):
			bouger(t * (place + Vector2(-110 + 20 * i, 40 - 60 * sin(PI * i / 11.0))))
		await images(2)
		verifier(hud.vue_cite._parcelles.size() >= 3, "%s : le tracé montre ses parcelles (%d)" % [type, hud.vue_cite._parcelles.size()])
		clic(t * (place + Vector2(110, 40)), false)
		verifier(cite.lots().size() > n, "%s : la rue en arc est tracée (+%d)" % [type, cite.lots().size() - n])
	_verifier_places(cite)
	_verifier_allure(cite)
	_verifier_rues_libres(cite)
	_verifier_quartier_d_avant(cite)
	_verifier_deplacer(cite)
	_verifier_route(cite)
	_verifier_reserve(cite)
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

	_abri_de_la_tribu(cite)
	_place_dans_la_ville(cite)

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


## Le Moyen Âge venu, les pans de bois et les toits pentus remplacent les maisons antiques une à une, sans
## jamais loger moins de monde (critique du 24/12, remarque 6).
func _verifier_moyen_age(cite: Node) -> void:
	var tech: Node = root.get_node("Technologies")
	var avant: String = tech.etats["charrue_lourde"]["etat"]
	var l: Dictionary = {"t": "maisons", "r": "batir_maison_briques", "k": 0, "v": "", "n": 0}
	cite._memo.clear()
	for id in ["pierre", "bois", "argile", "brique"]:
		_etat.cite["stock"][id] = maxf(20.0, float(_etat.cite["stock"].get(id, 0)))
	var antique: String = cite._mieux(l)
	tech.etats["charrue_lourde"]["etat"] = "maitrisee"
	cite._memo.clear()
	verifier(antique != "batir_maison_colombages" and cite._mieux(l) == "batir_maison_colombages", "au Moyen Âge, une maison de briques se rebâtit à colombages (%s avant)" % antique)
	l["r"] = "batir_maison_colombages"
	verifier(cite._mieux(l) == "batir_maison_colombages", "et elle le reste")
	var vues := {}
	for k in 40:
		l["k"] = k
		vues[cite._texture_finie(l)] = true
	verifier(vues.size() == 7, "%d allures de maisons à colombages" % vues.size())
	var b: Array = cite.quartier("maisons")["batiments"].filter(func(x): return x["recette"] in ["batir_maison_colombages", "batir_maison_briques"])
	var o: Dictionary = root.get_node("Donnees").objets
	verifier(b[0]["places_selon_savoirs"] == b[1]["places_selon_savoirs"] and o["maison_colombages"]["camp"]["places"] >= o["maison_briques"]["camp"]["places"], "on n'y loge jamais moins de monde")
	tech.etats["charrue_lourde"]["etat"] = avant
	cite._memo.clear()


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
	_verifier_moyen_age(cite)


## Une rue prend la forme que le joueur lui donne : droite, montante, en S ou en boucle. Les maisons la
## bordent des deux côtés sans la couvrir ; deux traits ne donnent jamais la même ville.
func _verifier_rues_libres(cite: Node) -> void:
	var q: Dictionary = cite.quartier("maisons")
	var formes := {
		"droite": func(a: float): return Vector2(400.0 * a, 0),
		"montante": func(a: float): return Vector2(20.0 * a, -400.0 * a),
		"en biais": func(a: float): return Vector2(300.0 * a, 260.0 * a),
		"en S": func(a: float): return Vector2(420.0 * a, 90.0 * sin(TAU * a)),
		"en boucle": func(a: float): return Vector2.from_angle(TAU * a) * Vector2(150, 125)}
	var cours := 0
	var vues := {}
	for nom in formes:
		# loin de tout : seul le trait compte ; le terrain, plus bas, avec un vrai quartier
		var ou := _grand_terrain(cite, 420.0)
		var brut := PackedVector2Array()
		for i in 81:
			brut.append(ou + formes[nom].call(i / 80.0) - formes[nom].call(0.5) * float(nom != "en boucle"))
		var rue: PackedVector2Array = cite.adoucir(brut)
		var plan: Dictionary = cite.decouper("maisons", rue, cite.obstacles(Rect2(ou, Vector2.ZERO).grow(600.0)))
		var libres: Array = plan["parcelles"].filter(func(c): return c["ok"])
		var faute := ""
		for a in libres:
			cours += int(a["c"] > 0)
			var z: Rect2 = cite.boite(q, a["p"], false)
			if Array(rue).any(func(p): return z.grow(6.0).has_point(p)) or z.intersects(plan["place"]):
				faute = "une maison sur la rue ou la place"
			for b in libres:
				if a != b and cite.boite(q, a["p"]).grow(-0.5).intersects(cite.boite(q, b["p"])):
					faute = "deux maisons l'une sur l'autre"
		verifier(faute == "" and libres.size() >= 7, "rue %s : %d maisons %s" % [nom, libres.size(), faute])
		verifier(plan["place"].has_area() == (nom == "en boucle"), "rue %s : place au milieu ? %s" % [nom, plan["place"].has_area()])
		vues[str(libres.map(func(c): return c["p"] - ou))] = true
		if nom == "en boucle":
			_verifier_place(cite, rue)
		else:                              # allonger le trait ne déplace pas ce qui était montré
			var court: Array = cite.decouper("maisons", rue.slice(0, rue.size() - 4), cite.obstacles(Rect2(ou, Vector2.ZERO).grow(600.0)))["parcelles"]
			verifier(court[0]["p"] == libres[0]["p"], "rue %s : l'allonger ne bouscule pas le début" % nom)
	verifier(vues.size() == formes.size() and cours >= 3, "chaque trait donne une autre ville (%d cours)" % cours)
	# le terrain décide : pas de maison dans l'eau, même si la rue la longe
	var rive := _bord_de_l_eau(cite)
	if rive != Vector2.INF:
		var p: Array = cite.decouper("maisons", cite.adoucir(PackedVector2Array([rive - Vector2(150, 0), rive + Vector2(150, 0)])), [])["parcelles"]
		verifier(p.all(func(c): return not c["ok"] or _partie.monde.eau_a(c["p"]) == 0), "au bord de l'eau, on ne bâtit qu'au sec (%d)" % p.size())
	# d'un simple toucher : une seule maison
	verifier(cite.decouper("maisons", PackedVector2Array([Vector2(9, 9)]), [])["parcelles"].size() == 1, "un simple toucher : une seule maison")


## Une rue en boucle, bâtie d'un coup : sa place est dressée, et on va de toute porte à toute autre.
func _verifier_place(cite: Node, trait_: PackedVector2Array) -> void:
	var avant: Array = _etat.cite["lots"].duplicate()
	cite.tracer("maisons", trait_)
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
	verifier(not cite.decouper("maisons", PackedVector2Array([place.get_center()]), cite.obstacles(place))["parcelles"][0]["ok"], "on ne bâtit pas sur la place")
	verifier(cite.dans_un_quartier(trait_[3]) and cite.dans_un_quartier(place.get_center()), "la rue et la place sont à la cité")
	_verifier_places(cite)
	var rue: Node2D = cite.rue_de(k)
	var murs := 0
	for a in siens:
		for b in siens:
			var pts: PackedVector2Array = rue.trajet(Vector2(a["s"][0], a["s"][1]), Vector2(b["s"][0], b["s"][1]))
			for i in pts.size() - 1:
				for j in 5:
					murs += int(siens.any(func(l): return cite._solide(l).grow(-2.0).has_point(pts[i].lerp(pts[i + 1], j / 4.0))))
	verifier(murs == 0, "aucun trajet ne traverse une maison (%d)" % murs)
	for l in siens:
		cite.retirer(l)
	verifier(not cite._places.has(k) and not cite.reserve(place.get_center()), "le quartier retiré, sa place disparaît")
	_etat.cite["lots"] = avant


## Une partie d'avant garde son quartier en rangées, tel quel.
func _verifier_quartier_d_avant(cite: Node) -> void:
	var o := _grand_terrain(cite, 260.0)
	var siens := []
	for i in 6:
		siens.append({"k": 80000 + i, "q": 79999, "t": "maisons", "x": o.x + 37 + 74 * (i % 3), "y": o.y + 62 + 80 * (i / 3), "r": "batir_maison_briques", "v": "", "n": 0, "f": false})
	_etat.cite["quartiers"].append({"k": 79999, "t": "maisons", "x": o.x, "y": o.y, "w": 240.0, "h": 160.0, "pas": 74})
	_etat.cite["lots"].append_array(siens)
	for l in siens:
		cite._raser(cite.zone_de(l))
		cite._indexer(l)
		cite._dessiner(l)
	cite._refaire_rues()
	_verifier_places(cite)
	var rue: Node2D = cite.rue_de(79999)
	verifier(rue.allees.size() == 2 and not rue.ruelles.is_empty() and rue.trajet(cite._pos(siens[0]), cite._pos(siens[5])).size() >= 3, "un quartier d'avant garde ses rangées et ses ruelles")
	for l in siens:
		cite.retirer(l)


## Un bâtiment se déplace où l'on veut, sans jamais s'empiler (Axel, 24/12).
func _verifier_deplacer(cite: Node) -> void:
	var l: Dictionary = cite.lots().filter(func(a): return cite.bati(a) and a["t"] == "maisons")[0]
	var autre: Dictionary = cite.lots().filter(func(a): return a != l and a["t"] == "maisons")[0]
	var avant: Vector2 = cite._pos(l)
	verifier(not cite.deplacer(l, cite._pos(autre) + Vector2(20, 5)) and cite._pos(l) == avant, "on n'empile pas deux maisons")
	var n: int = cite.lots().size()
	var ou := _grand_terrain(cite, 160.0) + Vector2(13, 7)
	verifier(cite.deplacer(l, ou) and cite._pos(l) == ou, "une maison se pose où l'on veut, au pixel près")
	verifier(cite.lots().size() == n and cite.bati(l) and cite._noeuds[int(l["k"])].position == ou, "elle y est tout de suite, déjà bâtie")
	verifier(not _partie.monde.libre(ou - Vector2(0, 8), 4.0) and not cite.reserve(avant - Vector2(0, 20)), "ses murs ont suivi")
	verifier(cite.rue_de(int(l["q"])) != null, "elle a son bout de rue")
	verifier(cite.deplacer(l, avant), "et elle peut revenir")
	# un bâtiment encore en chantier se déplace aussi, et se montre tel qu'il sera
	var fini: String = l["r"]
	l["v"] = fini
	l["r"] = ""
	verifier(cite._sans_personne({"t": l["t"], "k": l["k"], "r": "", "v": fini, "x": ou.x, "y": ou.y}) and cite.apercu(l) != null, "un chantier se soulève et montre la maison à venir")
	var heros: Node2D = _partie.humain
	var place: Vector2 = heros.position
	heros.position = ou - Vector2(0, 8)
	verifier(cite.refus_deplacer(l, ou) == str(cite.conf()["vue"]["refus"]["personne"]), "un chantier ne se pose pas sur quelqu'un")
	heros.position = place
	l["r"] = fini
	l["v"] = ""
	_verifier_retours(cite)
	_verifier_places(cite)


## Glissée juste à côté puis ramenée, chaque maison retrouve sa place, rue devant, maisons autour ou cour
## comprises (critique du 24/12) ; et tout refus dit ce qui gêne.
func _verifier_retours(cite: Node) -> void:
	var vus := 0
	var revenus := 0
	var cours := 0
	for l in cite.lots():
		var avant: Vector2 = cite._pos(l)
		var cour := int(l.get("c", 0))
		for d in [Vector2(0, -44), Vector2(0, -90), Vector2(60, 0), Vector2(-30, 50)]:
			if not cite.deplacer(l, avant + d):
				continue
			vus += 1
			var ou: Vector2 = cite.place_visee(l, avant + Vector2(5, -4))
			var dit: String = cite.refus_deplacer(l, ou)
			if ou == avant and dit == "" and cite.deplacer(l, ou):
				revenus += 1
				cours += 1 if int(l["c"]) != cour else 0
			else:
				print("    refus : %s, %s %s" % [dit, l["t"], avant])
			break
	verifier(vus > 5 and revenus == vus and cours == 0, "une maison ramenée retrouve sa place et sa cour (%d sur %d)" % [revenus, vus])
	var a: Dictionary = cite.lots()[0]
	var b: Dictionary = cite.lots()[1]
	verifier(cite.refus_deplacer(a, cite._pos(b)) == str(cite.conf()["vue"]["refus"]["pris"]), "un refus dit ce qui gêne")


## La route pavée va d'un point à un autre, s'accroche aux rues, se bâtit avec de la pierre et sert vraiment.
func _verifier_route(cite: Node) -> void:
	var routes: Node = cite.routes
	verifier(routes.tracer(PackedVector2Array([Vector2.ZERO, Vector2(300, 0)])) == 0, "pas de route avant le savoir")
	maitriser(["voie_pavee"])
	var avant: Array = _etat.cite["lots"].duplicate()
	var ou := _grand_terrain(cite, 420.0)
	cite.tracer("maisons", cite.adoucir(PackedVector2Array([ou - Vector2(300, 0), ou - Vector2(170, 0)])))
	var rue: Dictionary = _etat.cite["quartiers"][-1]
	for l in cite.lots().filter(func(a): return int(a["q"]) == int(rue["k"])):
		l["r"] = "construire_maison_torchis"
		cite._indexer(l)
		cite._dessiner(l)
	cite._refaire_rues()
	var bout: Vector2 = cite.rue_de(int(rue["k"])).tous_les_points()[-1]
	var brut := PackedVector2Array()
	for i in 41:
		brut.append((bout + Vector2(18, 8)).lerp(ou + Vector2(280, 60), i / 40.0) + Vector2(0, 30.0 * sin(i / 6.0)))
	var plan: Dictionary = routes.preparer(brut, cite.batiments(cite._cadre_de(brut), 0, false))
	verifier(plan["accroches"][0] != Vector2.INF and plan["pts"][0].distance_to(bout) < 14.0, "son bout s'accroche à la rue voisine")
	verifier(plan["arret"] == "" and plan["pts"][-1].distance_to(brut[-1]) < 14.0, "elle va jusqu'à l'autre bout")
	verifier(routes.tracer(brut) > 20, "la route est tirée")
	var r: Dictionary = routes.toutes()[-1]
	verifier(int(r["fait"]) == 0 and routes.vitesse(plan["pts"][3]) == 1.0, "elle attend ses bâtisseurs")
	verifier(cite.occupe(Rect2(plan["pts"][20], Vector2.ZERO).grow(4.0)) and cite.dans_un_quartier(plan["pts"][20]), "on ne bâtit pas dessus, rien n'y repousse")
	var pierres := 0
	while routes.avancer(func(_id): return pierres < 500):
		pierres += 1
	routes.montrer()
	verifier(routes.finie(r) and pierres == ceili(plan["pts"].size() / 2.0), "%d pierres la pavent jusqu'au bout" % pierres)
	verifier(_partie.monde.vitesse_a(plan["pts"][20]) > _partie.monde.vitesse_a(plan["pts"][20] + Vector2(0, 60)) * 1.2, "on y marche plus vite")
	verifier(routes.pour_les_marchands().size() == 1 and _partie.monde.vivant.routes(ou, _etat.temps_jeu).any(func(x): return x["cle"] == "cite_%d" % int(r["k"])), "un marchand y va et vient")
	verifier(routes.promenade(cite.rue_de(int(rue["k"])), 30).size() > 30, "les habitants de la rue s'y promènent")
	var bloque: Dictionary = routes.preparer(PackedVector2Array([bout, cite._pos(cite.lots()[-1]) + Vector2(0, -10)]), cite.batiments(cite._cadre_de(PackedVector2Array([bout])).grow(300)))
	verifier(bloque["arret"] == "gene", "elle ne traverse pas une maison")
	var stock: float = _etat.cite["stock"].get("pierre", 0.0)
	routes.retirer(r)
	verifier(routes.toutes().is_empty() and _etat.cite["stock"]["pierre"] == stock + pierres and not routes.sur_les_dalles(plan["pts"][20]), "retirée, ses pierres reviennent")
	for l in cite.lots().filter(func(a): return int(a["q"]) == int(rue["k"])):
		cite.retirer(l)
	_etat.cite["lots"] = avant


## Le milieu d'un terrain nu et sec, loin de la cité.
func _grand_terrain(cite: Node, r: float) -> Vector2:
	for d in range(500, 6000, 150):
		for i in 24:
			var c: Vector2 = (cite.centre() + Vector2.from_angle(TAU * i / 24.0) * d).round()
			var sec := true
			for x in range(-4, 5):
				for y in range(-4, 5):
					if sec:
						sec = _partie.monde.eau_a(c + Vector2(x, y) * r * 0.2) == 0
			if sec and cite.obstacles(Rect2(c, Vector2.ZERO).grow(r * 0.8)).filter(func(z): return z.get_center().distance_to(c) < r).is_empty():
				return c
	return cite.centre()


func _bord_de_l_eau(cite: Node) -> Vector2:
	for d in range(100, 3000, 40):
		for i in 24:
			var c: Vector2 = cite.centre() + Vector2.from_angle(TAU * i / 24.0) * d
			if _partie.monde.eau_a(c) != 0:
				return c
	return Vector2.INF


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
			var parcelles: Array = cite.decouper(type, Aide.rues_dans(cite, type, z)[0], cite.obstacles(z))["parcelles"]
			if parcelles.size() > 3 and parcelles.all(func(a): return a["ok"]):
				return p
	return c


## L'annonce de la naissance est ornée (tableau, croix rouge), et chaque tableau tient dans son image.
func _verifier_annonce() -> void:
	var donnees := root.get_node("Donnees")
	var annonces: Array = [donnees.cite["fondation"]["celebration"], donnees.regne["celebration"]]
	for source in [donnees.ages, donnees.technologies_par_id.values()]:
		annonces.append_array(source.filter(func(x): return x.has("celebration")).map(func(x): return x["celebration"]))
	for c in annonces:
		var z: Array = c["tableau"]["zone"]
		var image: Image = donnees.image_art(c["tableau"]["image"])
		verifier(Rect2i(Vector2i.ZERO, image.get_size()).encloses(Rect2i(z[0], z[1], z[2], z[3])), "tableau entier : %s" % c["titre"])
	var bandeau: Control = _partie.hud._bandeau_age
	verifier(is_instance_valid(bandeau), "la naissance de la cité est annoncée")
	if not is_instance_valid(bandeau):
		return
	verifier(bandeau.find_child("Tableau", true, false) != null, "l'annonce montre un tableau")
	bandeau.find_child("CroixFermer", true, false).pressed.emit()
	await images(2)
	verifier(not is_instance_valid(bandeau), "la croix rouge ferme l'annonce")


## Les maisons puisent aussi dans ce que le joueur a déposé au camp (Axel, 26/12 : la ville stagnait
## une heure faute d'herbes, et celles de la réserve ne servaient pas).
func _verifier_reserve(cite: Node) -> void:
	var etat: Node = root.get_node("Etat")
	var stock: Dictionary = etat.cite["stock"].duplicate()
	var reserve: Dictionary = etat.reserve.duplicate()
	for id in stock:
		etat.cite["stock"][id] = 0.0
	etat.reserve.clear()
	cite.manque = {}
	verifier(not cite._poser_sur_un_lot() and not cite.manque.is_empty(), "sans matières nulle part, les bâtisseurs attendent (%s)" % [cite.manque.keys()])
	var id: String = cite.manque.keys()[0] if not cite.manque.is_empty() else "bois"
	etat.reserve[id] = 3
	verifier(cite._poser_sur_un_lot() and int(etat.reserve.get(id, 0)) == 2, "%s déposé au camp : la maison avance" % id)
	etat.cite["stock"] = stock
	etat.reserve = reserve


## La famille du souverain ne meurt plus de chaleur ni de froid dans une cité qui a des lits, de l'eau et du
## bois (27/12) ; dans une cité qui en manque, le danger reste entier.
func _abri_de_la_tribu(cite: Node) -> void:
	var camp: Node = _partie.camp
	var gens: Array = _etat.membres.duplicate()
	var bois: float = _etat.cite["stock"].get("bois", 0.0)
	var climat: Dictionary = _etat.climat_camp
	_etat.membres = _etat.membres.slice(0, maxi(1, mini(3, cite.toits_de_la_tribu())))
	verifier(cite.toits_de_la_tribu() >= _etat.membres.size(), "la cité a des lits pour la famille")
	_etat.climat_camp = {"chaleur": 3, "froid": 3}
	_etat.cite["stock"]["bois"] = 50.0
	verifier(int(cite.abri_de_la_tribu(true).get("chaleur", 0)) >= 3, "de l'eau et des murs : la chaleur ne tue pas (%s)" % cite.abri_de_la_tribu(true))
	verifier(int(cite.abri_de_la_tribu(false).get("chaleur", 0)) < 3, "sans eau, la chaleur reste un danger")
	camp._maj_effets()
	verifier(_etat.exposition_camp("froid") == 0, "du bois et des murs : la famille passe l'hiver")
	_etat.cite["stock"]["bois"] = 0.0
	camp._maj_effets()
	verifier(_etat.exposition_camp("froid") > 0, "sans bois, le froid mord encore")
	while _etat.membres.size() <= cite.toits_de_la_tribu():
		_etat.membres.append(gens[0].duplicate(true))
	verifier(cite.abri_de_la_tribu(true).is_empty(), "trop peu de lits : la cité n'abrite personne")
	_etat.membres = gens
	_etat.cite["stock"]["bois"] = bois
	_etat.climat_camp = climat
	camp._maj_effets()


## Choisir un grand bâtiment au cœur de la ville (27/12) : la place proposée ne mord sur rien, et vient vite.
func _place_dans_la_ville(cite: Node) -> void:
	var camp: Node = _partie.camp
	for id in ["batir_caserne", "batir_cathedrale"]:
		var r: Dictionary = camp.recette(id)
		if r.is_empty():
			continue
		var t := Time.get_ticks_msec()
		var p: Vector2 = camp.proposer_place(r, camp.feu().position)
		t = Time.get_ticks_msec() - t
		verifier(not is_nan(p.x), "%s : une place se trouve en pleine ville" % id)
		verifier(t < 1500, "%s : la place vient sans figer le jeu (%d ms)" % [id, t])
		if not is_nan(p.x):
			var rect: Rect2 = camp.rect_de(r["place_objet"], p)
			verifier(not cite.occupes(rect.grow(200.0)).any(func(q): return q.intersects(rect)), "%s : elle ne mord sur aucune maison" % id)
