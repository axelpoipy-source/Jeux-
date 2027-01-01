extends SceneTree
## Les grands bâtiments, étage par étage (Axel, 01/01/2027 : « une tour avec des escaliers et plein d'appartements », « je ne
## peux pas rentrer dans le bureau de télégraphe ») : on entre dans chacun, on monte à pied sans que rien ne saute, l'ascenseur
## mène où l'on veut, on ne traverse ni mur ni meuble, on s'installe dans son appartement, et une vieille partie le retrouve.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_etages.gd [-- rapide]

var _p: Node
var _etat: Node
var _don: Node
var _ok := true
var _vus := {}


func verifier(c: bool, t: String) -> void:
	print(("ok " if c else "ÉCHEC ") + t)
	_ok = _ok and c


func _images(n: int) -> void:
	for i in n:
		await process_frame


func _jusqua(f: Callable, s: float) -> bool:
	for i in int(s * 60.0):
		if f.call():
			return true
		await process_frame
	return f.call()


func _initialize() -> void:
	_etat = root.get_node("Etat")
	_don = root.get_node("Donnees")
	_etat.FICHIER_SAUVEGARDE = "user://test_etages.json"
	_etat.effacer_sauvegarde()
	_etat.refus.connect(func(t): _vus[t] = true)
	_p = load("res://scenes/carte.tscn").instantiate()
	_p.forcer_3d = true
	root.add_child(_p)
	await _images(3)
	await _p.nouvelle_partie(7)
	await _images(4)
	_p.hud.fermer_panneau()
	_etat.creatif = true                        # ni faim ni froid pendant la visite
	_plans()
	await _tour()
	await _logement()
	await _telegraphe()
	await _vieille_partie()
	await _tous()
	await _chez_la_cite()
	await _gares()
	await _reprise()
	print("TOUT EST BON" if _ok else "DES ÉCHECS")
	quit(0 if _ok else 1)


func _planter(id: String, k: int) -> Node:
	var p: Vector2 = _p.monde.gen.depart + Vector2(300.0 * k, -40)
	for o in _p.monde.autour(p, 130.0):
		_p.monde.retirer_objet(o)
	return _p.monde.placer_objet(id, p)


func _plans() -> void:
	var c: Dictionary = _don.plans_interieurs
	var manque := []
	for b in c["batiments"]:
		if not _don.objets.has(b):
			manque.append(b)
		for n in c["batiments"][b]["etages"]:
			if not ResourceLoader.exists("res://assets/modeles/piece_%s.glb" % n):
				manque.append(n)
	for m in c["meubles"]:
		if not ResourceLoader.exists("res://assets/modeles/mob_%s.glb" % m):
			manque.append(m)
	verifier(manque.is_empty(), "%d bâtiments, %d étages différents, chacun a son modèle %s" % [c["batiments"].size(), c["plans"].size(), manque])
	verifier(c["batiments"]["tour_jardin"]["etages"].size() >= 9, "la tour jardin a %d niveaux" % c["batiments"]["tour_jardin"]["etages"].size())


var _tour_: Node


## Monte ou descend d'un étage à pied et rend le plus grand saut vu à l'écran (m, par image).
func _volee(sens: int) -> float:
	var h: Node2D = _p.humain
	var v: Node3D = _p.vue3d
	var et: Node = _p.interieurs.etages
	var k: int = et.etage(_p.interieurs.rang_ici())
	et.prendre(h, sens)
	var saut := 0.0
	var acteur = v._acteurs.get(h.get_instance_id())
	var avant: Vector3 = acteur.position - v.camera.position if acteur else Vector3.ZERO
	var y0 := 0.0
	for i in 60 * 14:
		await process_frame
		var la: Vector3 = acteur.position - v.camera.position
		saut = maxf(saut, la.distance_to(avant))
		avant = la
		y0 = maxf(y0, absf(acteur.position.y))
		if et.etage(_p.interieurs.rang_ici()) == k + sens and is_nan(h.cible.x):
			break
	verifier(et.etage(_p.interieurs.rang_ici()) == k + sens and y0 > 1.3, "%s à l'étage %d (les pieds à %.1f m), plus grand écart à l'écran d'une image à l'autre : %.2f m" % ["monté" if sens > 0 else "descendu", k + sens, y0, saut])
	return saut


func _tour() -> void:
	var h: Node2D = _p.humain
	_tour_ = _planter("tour_jardin", 0)
	h.position = _tour_.position + Vector2(0, _tour_.devant() + 14)
	await _images(20)
	_p.agir_sur(_tour_)
	verifier(await _jusqua(func(): return _p.interieurs.rang_ici() >= 0 and not _p._passe, 5.0), "on entre dans la tour jardin")
	await _images(30)
	var et: Node = _p.interieurs.etages
	verifier(et.etage(_p.interieurs.rang_ici()) == 0 and et.niveaux(_p.interieurs.rang_ici()).size() >= 9, "dans le hall, %d niveaux au-dessus" % (et.niveaux(_p.interieurs.rang_ici()).size() - 1))
	# au doigt : l'escalier est touché, il y va tout seul, puis monte
	var monter: Array = _p.monde.autour(h.position, 400.0).filter(func(o): return o.def["id"] == "escalier_monter")
	verifier(monter.size() == 1, "l'escalier se touche")
	h.aller_agir(monter[0])
	verifier(await _jusqua(func(): return et.etage(_p.interieurs.rang_ici()) == 1 and is_nan(h.cible.x), 20.0), "touché, il y va et monte au premier")
	var pire := 0.0
	for k in 2:
		pire = maxf(pire, await _volee(1))
	pire = maxf(pire, await _volee(-1))
	verifier(pire < 0.35, "l'image suit sans sauter (%.2f m au plus)" % pire)
	_p.interieurs.etages.ascenseur(et.niveaux(_p.interieurs.rang_ici()).back())
	await _images(5)
	await _jusqua(func(): return not _p._passe, 4.0)
	verifier(_p.monde.gen.plan(_p.interieurs.rang_ici()).get("plein_air", false), "l'ascenseur mène au toit")
	pire = await _volee(-1)
	et.ascenseur(et.niveaux(_p.interieurs.rang_ici())[0])
	await _images(5)
	await _jusqua(func(): return not _p._passe, 4.0)
	h.aller_vers(_p.monde.gen.porte(_p.interieurs.rang_ici()) + Vector2(0, -10))
	await _jusqua(func(): return is_nan(h.cible.x), 15.0)
	_p.interieurs.sortir()
	await _images(5)
	verifier(await _jusqua(func(): return not _p._passe and _p.monde.au_grand_air(h.position), 4.0) and h.position.distance_to(_tour_.position) < 120.0, "on ressort devant la tour")


func _logement() -> void:
	var it: Node = _p.interieurs
	var rang: int = it.etages.logement(_tour_.piece)
	verifier(it.etages.etage(rang) == 1 and it.meubles(rang).size() >= 1, "l'appartement du joueur est au premier, avec son lit (%d)" % it.meubles(rang).size())
	var r: Dictionary = _p.camp.recette("poser_table")
	verifier(not it.place_valide(r, _p.monde.gen.porte(_tour_.piece) + Vector2(0, -60))["ok"], "on ne s'installe pas dans le hall")
	print("   ", it.etages.refus(_tour_.piece))
	var t0 := Time.get_ticks_msec()
	var q: Vector2 = it.proposer(r, it.etages.zone(rang).get_center())
	verifier(q != Vector2.INF and it.place_valide(r, q)["ok"], "une table trouve sa place chez lui (%d ms)" % (Time.get_ticks_msec() - t0))
	if q != Vector2.INF:
		_p.monde.placer_objet("table_basse", q)
	verifier(it.meubles(rang).size() >= 2, "elle y est")


func _telegraphe() -> void:
	var h: Node2D = _p.humain
	var o := _planter("bureau_telegraphe", 1)
	h.position = o.position + Vector2(0, o.devant() + 14)
	await _images(20)
	verifier(o.est_entree(), "le bureau de télégraphe s'ouvre")
	h.aller_agir(o)
	verifier(await _jusqua(func(): return _p.interieurs.rang_ici() >= 0 and not _p._passe, 6.0), "on entre dans le bureau de télégraphe")
	await _images(20)
	var poste: Array = _p.monde.autour(h.position, 400.0).filter(func(x): return x.def["id"] == "poste_interieur")
	verifier(poste.size() >= 1, "on peut s'y servir du manipulateur")
	_vus.clear()
	h.aller_agir(poste[0])
	await _jusqua(func(): return not is_nan(h.cible.x), 1.0)
	var fait := await _jusqua(func(): return _vus.has(str(o.def["description"])), 14.0)
	verifier(fait and h.position.distance_to(poste[0].position) < 40.0, "il y va, l'écoute, et lit ce qu'il dit")
	await _images(120)
	verifier(not o.au_poste and o.est_entree(), "dehors, sa porte s'ouvre toujours")
	_p.interieurs.sortir()
	await _images(5)
	await _jusqua(func(): return not _p._passe, 4.0)
	verifier(_p.monde.au_grand_air(h.position), "on en ressort")


## Une partie d'avant : la tour n'avait qu'une pièce, meublée.
func _vieille_partie() -> void:
	var o := _planter("immeuble", 2)
	var l: Array = _p.monde.gen.interieurs
	l.append({"id": "immeuble", "x": o.position.x, "y": o.position.y, "biome": "plaine"})
	o.piece = l.size() - 1
	_p.monde.gen.en_relief = false
	_p.monde.placer_objet("table_basse", _p.monde.gen.porte(o.piece) + Vector2(-30, -50))
	_p.monde.placer_objet("lit_feuilles", _p.monde.gen.porte(o.piece) + Vector2(50, -50))
	_p.monde.gen.en_relief = true
	await _images(1)
	var h: Node2D = _p.humain
	h.position = o.position + Vector2(0, o.devant() + 14)
	await _images(20)
	_p.agir_sur(o)
	await _jusqua(func(): return _p.interieurs.rang_ici() >= 0 and not _p._passe, 5.0)
	var chez: int = _p.interieurs.etages.logement(o.piece)
	verifier(_p.interieurs.etages.niveaux(o.piece).size() == 7, "l'immeuble d'une vieille partie a maintenant ses étages")
	verifier(_p.interieurs.meubles(chez).size() == 2, "ses meubles sont montés dans l'appartement (%d)" % _p.interieurs.meubles(chez).size())
	_p.interieurs.sortir()
	await _images(5)
	await _jusqua(func(): return not _p._passe, 4.0)
	var d: Dictionary = JSON.parse_string(JSON.stringify(_p.monde.vers_dict())) if _p.monde.has_method("vers_dict") else {}
	verifier(d.is_empty() or d["interieurs"].size() == l.size(), "la sauvegarde garde les étages")


## Chaque bâtiment s'ouvre ; à chaque étage, le chemin au doigt mène à l'escalier, à l'ascenseur et au poste sans traverser.
func _tous() -> void:
	var c: Dictionary = _don.plans_interieurs
	var mal := []
	var k := 0
	for b in c["batiments"]:
		k += 1
		var o: Node = _p.monde.placer_objet(b, _p.monde.gen.depart + Vector2(300.0 * k, -900))
		if not o.est_entree():
			mal.append(b + " fermé")
			continue
		_p.interieurs.ouvrir(o)
		for rang in _p.interieurs.etages.niveaux(o.piece):
			var p: Dictionary = _p.monde.gen.plan(rang)
			var porte: Vector2 = _p.monde.gen.porte(rang)
			var de: Vector2 = Vector2(0, -8)
			if p.has("sans_porte"):
				de = Vector2(p["escalier"][0], p["escalier"][1] + 10.0)
			var buts := []
			if p.has("escalier"):
				buts.append(Vector2(p["escalier"][0], p["escalier"][1] + 10.0))
			for q in p.get("postes", []):
				buts.append(Vector2(q[0], q[1]))
			for q in p.get("places", []):
				if not q[2] in ["chaise", "table"] and not _p.monde.gen.sol_piece(porte + Vector2(q[0], q[1]), 3.0):
					mal.append("%s : personne ne tient en %s" % [_p.monde.gen.interieurs[rang]["plan"], q])
			var g = _p.interieurs.etages._grille(str(_p.monde.gen.interieurs[rang]["plan"]), p)
			for q in buts:
				var ch: Array = _p.interieurs.etages._chemin(g, de, q)
				var ici := de
				for pt in ch:
					var n := ceili(ici.distance_to(pt) / 2.0)
					for i in n:
						if not _p.monde.gen.sol_piece(porte + ici.lerp(pt, float(i) / n), 3.0):
							mal.append("%s : %s traverse en %s" % [_p.monde.gen.interieurs[rang]["plan"], q, ici.lerp(pt, float(i) / n).round()])
							break
					ici = pt
	verifier(mal.is_empty(), "les %d bâtiments s'ouvrent, et l'on y va partout à pied %s" % [k, mal])


## Un immeuble et une maison que la cité a bâtis seule : on y entre à pied, sans pouvoir s'y installer.
func _chez_la_cite() -> void:
	var cite: Node = _p.monde.cite
	var ou: Vector2 = _p.monde.gen.depart + Vector2(0, 500)
	for o in _p.monde.autour(ou, 400.0):
		_p.monde.retirer_objet(o)
	_etat.cite = {} if _etat.cite == null else _etat.cite
	if not cite.existe():
		_p.monde.placer_objet(str(_don.population["tribu"]["camp_objet"]), _p.monde.gen.depart + Vector2(-60, 120))
		cite.fonder()
	var h: Node2D = _p.humain
	var k := 900
	for r in cite._recettes:
		var id := str(cite._recettes[r]["place_objet"])
		if not id in ["maison_briques", "immeuble", "bureau_telegraphe"]:
			continue
		k += 1
		var t := ""
		for q in _don.cite["quartiers"]:
			if q["batiments"].any(func(b): return b["recette"] == r):
				t = str(q["id"])
		if t == "":
			continue
		var l := {"k": k, "q": 1, "t": t, "x": ou.x + 250.0 * (k - 901), "y": ou.y, "r": r, "v": "", "n": 0, "f": false, "s": [ou.x + 250.0 * (k - 901), ou.y + 30.0]}
		cite.lots().append(l)
		cite._tout_redessiner()
		h.position = Vector2(l["x"], l["y"] + 90.0)
		_p._recadrer()
		await _images(60)
		var s: Vector2 = _p.interieurs.portes.seuil(l)
		h.position = s + Vector2(0, 40)
		await _images(20)
		h.aller_vers(s + Vector2(0, 3))
		await _jusqua(func(): return is_nan(h.cible.x), 4.0)
		verifier(_p.interieurs.portes.noeuds.size() == 1 and h.position.distance_to(s) < 12.0, "%s de la cité : sa porte se propose, à %.0f unités" % [id, h.position.distance_to(s)])
		if _p.interieurs.portes.noeuds.is_empty():
			continue
		_p.agir_sur(_p.interieurs.portes.noeuds[0])
		verifier(await _jusqua(func(): return _p.interieurs.rang_ici() >= 0 and not _p._passe, 5.0), "on y entre")
		await _images(20)
		var rang: int = _p.interieurs.rang_ici()
		verifier(str(_p.monde.gen.interieurs[rang]["id"]) == id and _p.interieurs.refus(_p.camp.recette("poser_table"), rang) != "", "c'est bien chez eux : on ne s'y installe pas (%d meubles)" % _p.interieurs.meubles(rang).size())
		_p.interieurs.sortir()
		await _images(5)
		await _jusqua(func(): return not _p._passe, 4.0)
		verifier(_p.monde.au_grand_air(h.position) and h.position.distance_to(s) < 40.0, "on ressort devant")


## Une partie quittée dans un étage y reprend en relief ; rouverte à plat, elle reprend devant la porte.
func _reprise() -> void:
	var rang := -1
	for r in _p.monde.gen.interieurs.size():
		if int(_p.monde.gen.interieurs[r].get("etage", 0)) == 3 and str(_p.monde.gen.interieurs[r]["id"]) == "tour_jardin":
			rang = r
	_etat.creatif = false
	var la: Vector2 = _p.monde.gen.porte(rang) + Vector2(0, -40)
	_p.humain.position = la
	_p._recadrer()
	await _images(5)
	la = _p.humain.position
	_p.sauvegarder()
	await _p.charger()
	await _images(10)
	verifier(_p.interieurs.rang_ici() == rang and _p.humain.position.distance_to(la) < 6.0, "la partie reprend au même étage (écart %.1f)" % _p.humain.position.distance_to(la))
	_p.monde.gen.en_relief = false
	var p: Vector2 = _p.interieurs.au_sol_connu(la)
	verifier(_p.monde.au_grand_air(p), "rouverte à plat, elle reprend dehors, devant la tour")
	_p.monde.gen.en_relief = true


## Au guichet d'une gare, on compose ses trains, ses camions et ses bus, comme on le faisait de dehors.
func _gares() -> void:
	for id in ["gare_routiere", "gare"]:
		var o: Node = _planter(id, 3)
		_p.humain.position = o.position + Vector2(0, o.devant() + 14)
		await _images(20)
		_p.agir_sur(o)
		await _jusqua(func(): return _p.interieurs.rang_ici() >= 0 and not _p._passe, 6.0)
		await _images(20)
		var n: Array = _p.monde.autour(_p.humain.position, 400.0).filter(func(x): return x.def["id"] == "poste_interieur")
		verifier(n.size() == 1, "%s : on y entre, et il y a un guichet" % id)
		if n.size() == 1:
			_p.agir_sur(n[0])
			verifier(await _jusqua(func(): return _p.hud._panneau_nom == "transports", 12.0), "le guichet ouvre la fenêtre des transports")
			_p.hud.fermer_panneau()
		_p.interieurs.sortir()
		await _images(5)
		await _jusqua(func(): return not _p._passe, 4.0)
		_p.monde.retirer_objet(o)
