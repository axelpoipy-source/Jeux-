extends SceneTree
## Apprivoiser et élever (Axel, 24/12) : une bête à qui l'on tend à manger laisse approcher, puis suit ; elle
## s'installe dans un enclos fermé, y mange, y a des petits, donne du lait ; sans enclos elle repart.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_elevage.gd
var _p: Node
var _c: Node
var _e: Node
var _el: GDScript                  # chargé à l'exécution : les tests se lisent avant les autoloads
var _ok := true


func _initialize() -> void:
	_e = root.get_node("Etat")
	_el = load("res://scripts/elevage.gd")
	_e.FICHIER_SAUVEGARDE = "user://sauvegarde_elevage_test.json"
	_e.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func _v(c: bool, t: String) -> void:
	print(("ok " if c else "ÉCHEC ") + t)
	_ok = _ok and c


func _attendre(s: float) -> void:
	var t := 0.0
	while t < s:
		await process_frame
		if paused:
			_p.hud.fermer_panneau()
		t += root.get_process_delta_time()


func _savoir(ids: Array) -> void:
	for id in ids:
		root.get_node("Technologies").etats[id]["etat"] = "maitrisee"


func _jours(n: int) -> void:
	for i in n:
		_e.temps_jeu += float(root.get_node("Donnees").population["tribu"]["duree_jour_s"])
		_el.suivre(_c)


func _sauvage(id: String, p: Vector2) -> Node:
	var o: Node = _c._creer(id, "", p)
	_c.places.append(o)
	return o


func _apprivoiser(id: String, p: Vector2) -> Node:
	var o := _sauvage(id, p)
	for i in int(_el.espece(o.def)["repas"]):
		o.mache = 0.0
		o.agir(_p.humain.membre_id)
	return _el.betes(_c).back()


func _jouer() -> void:
	_p.nouvelle_partie(1)
	for i in 30:
		await process_frame
	_c = _p.monde
	_p.hud.fermer_panneau()
	paused = false
	var h: Node2D = _p.humain
	# le terrain d'essai : rien d'autre que nous
	for e in _c.morceaux.values():
		for o in e["mobiles"].duplicate():
			_c.retirer_objet(o)

	# ---------------------------------------------------------------- apprivoiser
	var b := _sauvage("bouquetin", h.position + Vector2(60, 0))
	_e.ajouter({"herbes": 20, "noisette": 10})
	_e.equiper("herbes")
	_v(not _el.nourrissable(b), "sans le savoir, l'herbe tendue n'y fait rien")
	_savoir(["elevage"])
	_v(_e.en_main() == "herbes" and _el.nourrissable(b), "avec le savoir et de l'herbe en main, le bouquetin se nourrit")
	await _attendre(1.5)
	_v(b.position.distance_to(h.position) < 90.0 and b._peur == "calme", "il ne fuit pas celui qui lui tend à manger")
	h.position = b.position + Vector2(-10, 0)
	var avant: int = _e.quantite("herbes")
	_p.agir_sur(b)
	await _attendre(1.6)
	_v(is_instance_valid(b) and b.confiance == 1 and _e.quantite("herbes") == avant - 1, "une bouchée : une herbe en moins, un point de confiance")
	_v(not b.verifier()["ok"], "tant qu'elle mange, elle n'en reprend pas")
	b._frapper(h.membre_id, true)
	_v(b.confiance == 0, "un coup, et la confiance est perdue")
	_c.retirer_objet(b)
	var chevre := _apprivoiser("bouquetin", h.position + Vector2(20, 0))
	_v(chevre != null and chevre.def["id"] == "chevre" and int(chevre.etat["suit"]) == h.membre_id and not chevre.etat["ne"], "trois bouchées : le bouquetin suit")
	_v(chevre.def["sprite"]["feuille"] == root.get_node("Donnees").objets["bouquetin"]["sprite"]["feuille"], "il garde son allure sauvage")
	_v(chevre.passe_portes, "mené, il passe les portes")

	# ---------------------------------------------------------------- suivre
	var but: Vector2 = h.position + Vector2(-160, 0)
	for i in 240:
		h.position = h.position.move_toward(but, 1.2)
		await process_frame
	await _attendre(1.5)
	_v(chevre.position.distance_to(h.position) < 60.0, "il a suivi le personnage (%d)" % int(chevre.position.distance_to(h.position)))

	# ---------------------------------------------------------------- l'enclos
	var E: GDScript = load("res://scripts/enceinte.gd")
	var centre: Vector2i = E.case_de(chevre.position)
	var barrieres := []
	for x in range(-4, 5):
		for y in range(-4, 5):
			if maxi(absi(x), absi(y)) == 4:
				var k := centre + Vector2i(x, y)
				barrieres.append(_c.placer_objet("porte_barriere" if x == 0 and y == 4 else "barriere", E.centre_de(k)))
	var porte: Vector2 = E.centre_de(centre + Vector2i(0, 4))
	_c.enceinte.a_jour()
	_v(not _c.libre(porte + Vector2(40, 0), 3.0, chevre) and _c.libre(porte, 3.0, chevre), "menée, la bête passe le portillon, pas la barrière")
	_el.suivre(_c)
	_v(int(chevre.etat["suit"]) == -1 and chevre.en_enclos() and not chevre.passe_portes, "entré dans l'enclos, il s'y installe tout seul")
	_v(not _c.libre(porte, 3.0, chevre), "seule, elle ne passe plus le portillon")
	var bouc := _apprivoiser("bouquetin", chevre.position + Vector2(10, 0))
	_v(chevre.etat["femelle"] != bouc.etat["femelle"], "le deuxième est de l'autre sexe")
	_el.faire(bouc, "rester", h.membre_id)
	_el.suivre(_c)
	_jours(1)
	_v(int(chevre.etat["faim"]) == 0, "l'herbe de l'enclos les nourrit")
	_jours(int(_el.conf("jour")["porte_jours"]))
	var petits = _el.betes(_c).filter(func(x): return x.etat["petit"])
	_v(petits.size() == 1 and petits[0].etat["ne"], "un petit est né")
	if petits.size() == 1:
		_v("petit" in str(petits[0].def["sprite"]["feuille"]) and petits[0].nom_affiche() == "chevreau", "c'est un chevreau")
		_el.faire(bouc, "abattre", h.membre_id)
		_v(bouc.abattue and not (bouc in _el.betes(_c)), "abattu, le bouc est à dépecer")
		_jours(int(_el.conf("jour")["grandit_jours"]))
		_v(not petits[0].etat["petit"] and petits[0].nom_affiche() == "chèvre", "le chevreau est devenu une chèvre")

	# ---------------------------------------------------------------- le lait
	var laitiere: Node = chevre if chevre.etat["femelle"] else petits[0]
	_v(not _el.traite_possible(laitiere), "sans le savoir, pas de traite")
	_savoir(["traite"])
	_v(_el.traite_possible(laitiere), "avec la traite, la chèvre nourrie a du lait")
	_el.faire(laitiere, "traire", h.membre_id)
	_v(_e.quantite("lait") == 2 and not _el.traite_possible(laitiere), "deux pots de lait, puis plus rien ce jour-là")
	_jours(1)
	_v(_p.camp.taches_possibles().any(func(t): return t["id"] == "eleveur") and _p.camp.convient(laitiere, _p.camp.tache_def("eleveur")) and laitiere.verifier(false)["ok"], "un villageois éleveur peut la traire")

	# ---------------------------------------------------------------- le mouton et sa laine (vrais usages, 27/12)
	var mouton := _apprivoiser("mouflon", chevre.position + Vector2(-10, 0))
	_v(mouton != null and mouton.def["id"] == "mouton" and mouton.nom_affiche() == "mouflon apprivoisé", "le mouflon apprivoisé est un mouton")
	_el.faire(mouton, "rester", h.membre_id)
	_v(not _el.tonte_possible(mouton), "sa laine n'est pas encore poussée")
	_jours(int(_el.conf("jour")["tonte_jours"]))
	mouton._joie = 0.0
	_v(_el.tonte_possible(mouton) and mouton.verifier(false)["ok"] and mouton._signe() == "ui/ressources/laine.png", "nourri quelques jours, il a une toison, qu'un villageois peut prendre")
	_p.agir_sur(mouton)
	await process_frame
	await process_frame
	var pm: Node = _p.hud._panneau
	_v(pm != null and pm.find_child("Tondre", true, false) != null and pm.find_child("Traire", true, false) == null, "sa fenêtre propose de prendre la laine")
	_p.hud.fermer_panneau()
	paused = false
	var pelotes: int = _e.quantite("laine")
	_el.faire(mouton, "tondre", h.membre_id)
	_v(_e.quantite("laine") == pelotes + 3 and not _el.tonte_possible(mouton), "trois laines, puis elle repousse")
	_v(load("res://scripts/pistes.gd").sources("laine").any(func(s): return s["action"] == "tondre"), "le livre sait d'où vient la laine")
	_c.retirer_objet(mouton)

	# ---------------------------------------------------------------- le cheval : écurie, charrette
	_e.ajouter({"herbes": 10})
	_e.equiper("herbes")
	var sauvage := _sauvage("cheval", h.position + Vector2(20, 0))
	_v(not _el.nourrissable(sauvage), "avant la roue, le cheval ne se laisse pas approcher")
	_savoir(["roue"])
	_v(_el.nourrissable(sauvage), "ensuite, il vient manger dans la main")
	_c.retirer_objet(sauvage)
	var cheval := _apprivoiser("cheval", chevre.position + Vector2(-10, 0))
	_v(cheval != null and cheval.def["id"] == "cheval_domestique" and cheval.nom_affiche() == "cheval apprivoisé", "apprivoisé, il est à nous")
	var foyer: Node = _c.placer_objet("feu_tribu", h.position + Vector2(60, 60)) if _p.camp.feu() == null else null
	var charrette: Node = _c.placer_objet("charrette", h.position + Vector2(120, 60))
	_el.faire(cheval, "rester", h.membre_id)
	var bois: int = _e.quantite("bois")
	var ici: Vector2 = cheval.position
	charrette.agir(h.membre_id)
	await process_frame
	_v(load("res://scripts/ecuries.gd").attelee(charrette) and charrette.has_node("betes") and not is_instance_valid(cheval), "un toucher sur la charrette : le cheval s'y attelle, on le voit")
	_p.camp._produire()
	_v(_e.quantite("bois") == bois + 3, "attelée, la charrette ramène trois bois (%d)" % (_e.quantite("bois") - bois))
	var copie_c: Node = _c.placer_objet("charrette", charrette.position + Vector2(60, 0))
	copie_c.depuis_dict(JSON.parse_string(JSON.stringify(charrette.vers_dict())))
	_v(load("res://scripts/ecuries.gd").attelee(copie_c) and copie_c.has_node("betes"), "l'attelage se sauvegarde")
	copie_c.suivi.clear()
	_c.retirer_objet(copie_c)
	charrette.agir(h.membre_id)
	cheval = _el.betes(_c).filter(func(q): return q.def["id"] == "cheval_domestique")[0]
	_v(int(cheval.etat["suit"]) == h.membre_id and not cheval.etat["ne"], "un autre toucher : dételé, il nous suit")
	_el.faire(cheval, "rester", h.membre_id)
	cheval.position = ici
	_v(not _el.confiable(cheval), "sans écurie, on ne le confie à personne")
	var ecurie: Node = _c.placer_objet("ecurie", h.position + Vector2(-160, 60))
	_v(_el.confiable(cheval), "l'écurie bâtie, il peut la rejoindre")
	_el.faire(cheval, "confier", h.membre_id)
	await process_frame
	_v(root.get_node("Etat").tout_le_stock().get("cheval", 0) == 1 and not is_instance_valid(cheval), "il est à l'écurie, prêt à être dressé")
	bois = _e.quantite("bois")
	_p.camp._produire()
	_v(_e.quantite("bois") == bois + 1, "sans bête, la charrette se pousse à bras : un seul bois")
	# deux chevaux à l'écurie, un poulain quelques jours plus tard
	var Ec: GDScript = load("res://scripts/ecuries.gd")
	_v(Ec.empeche(ecurie) == "haras_seul", "un seul cheval : pas de poulain")
	_e.inventaire["cheval"] = 2
	_e.inventaire["herbes"] = 40
	_v(Ec.chevaux(ecurie) == 2 and Ec.empeche(ecurie) == "", "deux chevaux nourris")
	for i in int(_el.conf("haras")["porte_jours"]):
		Ec.jour(_c)
	_v(Ec.poulains(ecurie) == 1 and ecurie.has_node("betes"), "un poulain est né, on le voit devant l'écurie")
	for i in int(_el.conf("haras")["grandit_jours"]):
		Ec.jour(_c)
	_v(int(_e.inventaire["cheval"]) == 3, "grandi, c'est un cheval de plus (%d)" % int(_e.inventaire["cheval"]))
	_e.inventaire["cheval"] = 8
	_v(Ec.empeche(ecurie) == "haras_plein", "écurie pleine : il en faut une autre")
	_e.inventaire.erase("cheval")
	_c.retirer_objet(charrette)
	_c.retirer_objet(ecurie)
	if foyer != null:
		_c.retirer_objet(foyer)

	# ---------------------------------------------------------------- sauvegarde
	var d: Dictionary = laitiere.vers_dict()
	var copie: Node = _c.placer_objet(laitiere.def["id"], laitiere.position)
	copie.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	_v(copie.etat == laitiere.etat, "la bête se sauvegarde")
	_c.retirer_objet(copie)

	# ---------------------------------------------------------------- la fenêtre
	_p.agir_sur(laitiere)
	await process_frame
	await process_frame
	var pan: Node = _p.hud._panneau
	_v(pan != null and pan.find_child("Suivre", true, false) != null and pan.find_child("Traire", true, false) != null and pan.find_child("Abattre", true, false) != null, "la toucher ouvre sa fenêtre")
	_p.hud.fermer_panneau()
	paused = false

	# ---------------------------------------------------------------- tracer son enclos au doigt
	var tr: Control = _p.hud.trace
	for o in barrieres:
		_c.retirer_objet(o)
	if _p.camp.feu() == null:
		_c.placer_objet("feu_tribu", h.position + Vector2(0, 40))
	for o in _c.autour(h.position, 260.0):
		if o.rayon_solide > 0.0 and o.def.get("action", "") != "nourrir" and o.def["id"] != "feu_tribu" and not (o in _el.betes(_c)):
			_c.retirer_objet(o)
	await _attendre(0.6)
	_p.commencer_placement(_p.camp.recette("batir_barriere"))
	_v(tr.actif and tr.neuf.is_empty() and not tr.boutons["tour"].visible, "l'enclos se trace soi-même : rien n'est tout fait")
	var coin: Vector2 = tr._centre()
	tr._retenir()
	for q in [Vector2(20, -100), Vector2(120, -100), Vector2(120, -20)]:
		tr._tracer_jusqu_a(coin + q)
	tr._donner_une_porte()
	tr._changer()
	_v(tr._etat == "ouverte" and not tr.neuf.values().has("porte"), "un bout de barrière n'est pas un enclos")
	for q in [Vector2(20, -20), Vector2(20, -100)]:
		tr._tracer_jusqu_a(coin + q)
	tr._donner_une_porte()
	tr._changer()
	_v(tr._etat == "fermee" and tr.neuf.values().has("porte") and tr.neuf.values().count("section") > 10, "le tour bouclé, il reçoit son portillon (%s, %d)" % [tr._etat, tr.neuf.size()])
	var mouille := Vector2i.MAX
	for r in range(2, 60):
		for a in 24:
			var k: Vector2i = E.case_de(h.position + Vector2.from_angle(a * TAU / 24.0) * r * 20.0)
			if mouille == Vector2i.MAX and _c.eau_a(E.centre_de(k)) != 0:
				mouille = k
	_v(mouille != Vector2i.MAX and not _c.enceinte.posable(mouille, true, "barriere")["ok"], "aucune barrière ne tient dans l'eau, même en créatif")
	var n_trace: int = tr.neuf.size()
	tr.valider()
	await _attendre(0.3)
	_v(not tr.actif and _c.enceinte.plans.size() == n_trace and _c.enceinte.plans.values().all(func(x): return x["famille"] == "barriere"), "valider pose le plan de l'enclos")
	_v(tr._betes >= 1, "on lit combien de bêtes son herbe nourrit (%d)" % tr._betes)
	h.annuler()
	for k in _c.enceinte.plans.keys():
		_p.camp.demonter(_c.enceinte.plans[k]["o"])

	# ---------------------------------------------------------------- sans enclos, sans nourriture
	var avant_n = _el.betes(_c).size()
	_jours(int(_el.conf("jour")["sauvage_jours"]) + 1)
	_v(avant_n > 0 and _el.betes(_c).is_empty(), "sans enclos, elles repartent")
	await _attendre(4.5)
	_v(not is_instance_valid(laitiere), "et disparaissent au loin")
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
