extends SceneTree
## Les gens vivent : caractères, causeries, souvenirs qui passent de l'un à l'autre, humeur, sauvegarde, gens chez eux
## et marchands (data/ames.json, scripts/ames.gd). Lancer :
##   godot --headless --fixed-fps 60 --path . -s tests/test_ames.gd

const Aide := preload("res://tests/aide_cite.gd")
var erreurs := 0
var _p
var etat


func verifier(ok: bool, quoi: String) -> void:
	print(("  ok      " if ok else "  ERREUR  ") + quoi)
	if not ok:
		erreurs += 1


func _initialize() -> void:
	call_deferred("_lancer")


func images(n: int) -> void:
	for i in n:
		await process_frame


func _lancer() -> void:
	etat = root.get_node("Etat")
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	await process_frame
	await _p.nouvelle_partie(7)
	etat.creatif = true
	etat.temps_jeu = 60.0
	_contenu()
	_tetes()
	await _tribu()
	await _reponses()
	await _sauvegarde()
	await _ville()
	print("test_ames : %s" % ("tout est bon" if erreurs == 0 else "%d erreur(s)" % erreurs))
	quit(1 if erreurs > 0 else 0)


func _contenu() -> void:
	var D = root.get_node("Donnees")
	var faux := []
	for id in D.ames["sujets"]:
		if not D.paroles["sujets"].has(id) or D.paroles["sujets"][id].get("dire", []).is_empty():
			faux.append(id)
			continue
		var s: Dictionary = D.ames["sujets"][id]
		if not ResourceLoader.exists("res://assets/" + str(s["icone"])):
			faux.append(s["icone"])
		for k in D.paroles["sujets"][id]:
			var l: Array = D.paroles["sujets"][id][k]
			for r in l:
				if str(r["t"]).contains("%s") and not s.has("mot"):
					faux.append("%s : un %%s sans mot" % id)
				if r.has("trait") and not D.ames["traits"].has(r["trait"]):
					faux.append(r["trait"])
			if l.all(func(r): return r.has("trait")):
				faux.append("%s/%s : rien pour tout le monde" % [id, k])
	verifier(faux.is_empty(), "chaque sujet a ses répliques, son signe et de quoi remplir ses trous %s" % [faux])
	var manque: Array = D.ames["evenements"].values().filter(func(e): return e is Dictionary and e.has("sujet") and not D.ames["sujets"].has(e["sujet"]))
	verifier(manque.is_empty(), "chaque évènement donne un souvenir qui se raconte")


func _tetes() -> void:
	var Tete = load("res://scripts/ame.gd")
	var a: RefCounted = Tete.new().naitre("x1", "membre", true, false, "Ena")
	var b: RefCounted = Tete.new().naitre("x1", "membre", true, false, "Ena")
	verifier(a.traits == b.traits and a.traits.size() == 2, "un caractère sort de la graine : %s" % [a.traits])
	var vus := {}
	for k in 60:
		for t in Tete.new().naitre("y%d" % k, "passant", false, false).traits:
			vus[t] = true
	verifier(vus.size() == root.get_node("Donnees").ames["traits"].size(), "tous les caractères se rencontrent")


func _tribu() -> void:
	var feu: Vector2 = _p._place_libre_pres_de(_p.humain.position + Vector2(40, 30), 1)
	_p.monde.placer_objet(str(root.get_node("Donnees").population["tribu"]["camp_objet"]), feu)
	for k in 5:
		etat.ajouter_membre(25.0)
	await images(30)
	var A = _p.monde.ames
	verifier(A.corps.size() >= 5, "ceux de la tribu ont une tête à eux (%d)" % A.corps.size())
	var mots := {}
	var sortes := {}
	var causes := 0
	etat.signaler("naissance")
	for i in 60 * 90:
		await process_frame
		for s in A.scenes:
			sortes[s.sorte] = true
			if s.sorte == "causerie" and s.parle and not s.has_meta("vu"):
				s.set_meta("vu", true)
				causes += 1
		for f in A.corps.values():
			if str(f.bulle.get("texte", "")) != "":
				mots[f.bulle["texte"]] = f.ame.nom
	print("   ", sortes.keys(), " causeries : ", causes)
	for m in mots.keys().slice(0, 24):
		print("    ", mots[m], " : ", m)
	verifier(causes >= 3, "ils se parlent d'eux-mêmes (%d causeries en 90 s)" % causes)
	verifier(mots.size() >= 12, "et disent des choses différentes (%d)" % mots.size())
	verifier(mots.keys().all(func(m): return not str(m).contains("%s")), "sans trou dans leurs phrases")
	var change := false
	for a in A.ames.values():
		var neuve = load("res://scripts/ame.gd").new().naitre(a.cle, a.genre, a.femme, a.enfant, a.nom)
		for b in A.ames.values():
			if a != b and a.liens.has(b.cle):
				change = change or absf(neuve.lien(b) - a.lien(b)) > 1.0
	verifier(change, "se parler change ce qu'ils pensent les uns des autres")
	# une nouvelle passe de l'un à l'autre
	var deux: Array = A.corps.values().filter(func(f): return f.ame.genre == "membre" and not f.n.selectionne).slice(0, 2)
	A.arretees = true
	for s in A.scenes.duplicate():
		A._fermer(s)
	deux[0].ame.retenir("danger", "essai", 1.0)
	A._ouvrir("causerie", deux)
	A._effet(["dit", deux[0], {"id": "danger", "mot": "", "souvenir": deux[0].ame.souvenir("danger", "essai")}])
	var su: Dictionary = deux[1].ame.souvenir("danger", "essai")
	verifier(not su.is_empty() and su["de"] == deux[0].ame.nom and float(su["p"]) < 1.0, "une nouvelle passe de bouche à oreille, un peu affaiblie")
	A._fermer(deux[0].scene)
	# la veillée
	A.arretees = false
	etat.temps_jeu += 240.0 * (0.92 - etat.heure() if etat.heure() < 0.9 else 0.0)
	for k in 40:
		if etat.est_nuit():
			break
		etat.temps_jeu += 20.0
	var veille := false
	for i in 60 * 60:
		await process_frame
		for s in A.scenes:
			if s.sorte == "veillee" and s.parle and not s.gens.is_empty():
				veille = true
		if veille:
			break
	verifier(veille, "la nuit, ils s'assoient autour du feu et l'un raconte")
	# le danger disperse
	A.disperser(_p.humain.position, 2000.0)
	verifier(A.scenes.is_empty() and A.corps.values().all(func(f): return not f.n.has_meta("vivant") or f.visite > 0.0), "le danger les disperse, chacun reprend sa vie")


func _reponses() -> void:
	var A = _p.monde.ames
	var n: Node2D = null
	for h in _p.humains.values():
		if h != _p.humain:
			n = h
	var f = A.aborder(n)
	verifier(f != null and A.accueil(f) != "", "on peut aborder quelqu'un")
	for q in ["humeur", "nouvelles", "vu", "amis"]:
		var r: Dictionary = A.repondre(f, q)
		print("     ", q, " : ", r.get("texte", ""))
		verifier(str(r.get("texte", "")) != "" and not str(r["texte"]).contains("%s"), "il répond à « %s »" % q)
	etat.creatif = false
	etat.inventaire["baies"] = 2
	var l: float = f.ame.lien_joueur()
	var r: Dictionary = A.offrir(f)
	verifier(not r.is_empty() and int(etat.inventaire.get("baies", 0)) == 1 and f.ame.lien_joueur() > l + 5.0, "un repas offert rapproche")
	etat.creatif = true
	A.quitter_joueur(f)
	verifier(f.scene == null, "puis il reprend sa journée")


func _sauvegarde() -> void:
	var A = _p.monde.ames
	var d: Dictionary = JSON.parse_string(JSON.stringify(A.vers_dict()))
	var c: String = d.keys()[0]
	var h: float = A.ames[c].humeur
	A.depuis_dict(d)
	A._relever()
	verifier(A.ames.has(c) and absf(A.ames[c].humeur - h) < 0.5, "une partie rouverte retrouve ses gens tels qu'ils étaient")


## Dans la cité : des marchands derrière les étals, qui parlent aux clients, et du monde dans les maisons.
func _ville() -> void:
	etat.creatif = false
	etat.temps_jeu = 0.45 * float(etat._tribu()["duree_jour_s"])
	var c: Vector2 = await Aide.ville(_p)
	verifier(c != Vector2.INF, "une ville et sa place")
	_p.hud.fermer_panneau()
	etat.creatif = true                 # personne n'a faim pendant qu'on regarde
	_p.humain.position = _p._place_libre_pres_de(c + Vector2(0, 46), 1)
	_p.monde.suivre(_p.humain.position, true)
	var A = _p.monde.ames
	A.arretees = false
	for i in 40:
		_p.monde.cite._suivre_passants()
	await images(60 * 3)
	# quelqu'un disparaît en pleine causerie (il rentre, il meurt, on regarde ailleurs) : l'autre reprend sa vie
	A.disperser(_p.humain.position, 9999.0)
	var l: Array = A.corps.values().filter(func(f): return f.ame.genre == "passant" and A.libre(f))
	if l.size() >= 2:
		A.causer([l[0], l[1]])
		var parti = l[0]
		parti.n.free()
		await images(150)
		verifier(parti.scene == null and l[1].scene == null or l[1].scene.gens.all(func(f): return is_instance_valid(f.n)), "quelqu'un s'en va au milieu d'une phrase, sans dommage")
	else:
		verifier(false, "des passants sur la place (%d)" % l.size())
	var vendeurs: Array = A.occupants.gens.filter(func(o): return o.genre == "marchand")
	verifier(not vendeurs.is_empty(), "des marchands derrière les étals (%d)" % vendeurs.size())
	if not vendeurs.is_empty():
		_p.hud.ouvrir_causerie(vendeurs[0])
		verifier(_p.hud.panneau_ouvert() if _p.hud.has_method("panneau_ouvert") else _p.hud._panneau.visible, "on parle au marchand")
		_p.hud.fermer_panneau()
	var maison: Node = _p.monde.placer_objet("maison_briques", _p._place_libre_pres_de(c + Vector2(260, 0), 0))
	await _p.interieurs.entrer(maison)
	await images(150)
	var chez: Array = A.occupants.gens.filter(func(o): return o.rang >= 0)
	verifier(not chez.is_empty(), "des gens vivent dans la maison (%d)" % chez.size())
	var q = chez[0].position if not chez.is_empty() else Vector2.ZERO
	var bouge := false
	for i in 20:
		await images(60)
		bouge = bouge or (not chez.is_empty() and chez.any(func(o): return o.position.distance_to(q) > 6.0 and A.fiche(o) != null))
	verifier(bouge, "ils y vont et viennent")
	verifier(chez.all(func(o): return _p.monde.gen.rang_interieur(o.position) == o.rang), "sans traverser les murs")
	# un grand bâtiment dont le plan donne des places : une personne par place, déjà assise ou au travail
	var O = A.occupants
	var rang: int = _p.interieurs.rang_ici()
	var piece: Dictionary = _p.monde.gen.piece(rang)
	piece["places"] = [[-30, -40, "assis", 0], [30, -40, "travaille", 90], [0, -60, "debout", 90], [-30, -70, "assis", 270]]
	O._rang = -1
	for o in O.gens:
		o.free()
	O.gens.clear()
	O.suivre()
	var la: Array = O.gens.filter(func(o): return o.rang >= 0)
	verifier(la.size() >= 2 and la.all(func(o): return o.fait_ici() == "debout" or o.tient()), "à sa place dès qu'on entre (%d)" % la.size())
	var double := false
	for i in 20:
		await images(60)
		for a in la:
			for b in la:
				double = double or (a != b and a.ma_place >= 0 and a.ma_place == b.ma_place)
	verifier(not double, "jamais deux sur la même chaise")
