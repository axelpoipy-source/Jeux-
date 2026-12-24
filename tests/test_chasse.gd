extends SceneTree
## Chasse proportionnelle à la taille de la bête (demande d'Axel, 21/12 : pas de mammouth tué avec
## un caillou) : arme, coups, chasseurs et butin suivent la taille (data/chasse.json).
## Usage : godot --headless --fixed-fps 30 --path . -s tests/test_chasse.gd [-- dossier] (avec un dossier et un
## affichage : captures).
var _p: Node
var _n := 0
var _ok := true
var E: Node
var D: Node
var _dossier := ""


func _initialize() -> void:
	E = root.get_node("Etat")
	D = root.get_node("Donnees")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_chasse_test.json"
	E.effacer_sauvegarde()
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
		DirAccess.make_dir_recursive_absolute(_dossier)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _v(c: bool, t: String) -> void:
	print(("ok " if c else "ÉCHEC ") + t)
	_ok = _ok and c


func _bete(id: String, dx := 60.0) -> Node:
	var o = _p.monde.poser(id, _p.humain.position + Vector2(dx, 0)) if _p.monde.has_method("poser") else null
	if o == null:
		o = load("res://scripts/objet_carte.gd").new()
		o.configurer(D.objets[id], "", _p.humain.position + Vector2(dx, 0), _p.monde)
		_p.monde.objets.add_child(o)
	return o


func _coups(o: Node, max_coups := 60) -> int:
	var n := 0
	while not o.abattue and n < max_coups:
		o.position = _p.humain.position + Vector2(60, 0)
		o.agir(_p.humain.membre_id)
		E.membre(_p.humain.membre_id)["besoins"]["sante"] = 100.0
		n += 1
	o.agir(_p.humain.membre_id)      # la dépouille se dépèce : le butin vient là
	_v(o.epuise, "%s dépecé" % o.def["id"])
	return n


## Pour les captures : on écarte les grands éléments qui cacheraient la bête.
func _clairiere() -> void:
	var zone := Rect2(_p.humain.position - Vector2(60, 30), Vector2(230, 150))
	for o in _p.monde._tous():
		if is_instance_valid(o) and "_largeur" in o and o != _m and o._largeur > 20.0 and zone.has_point(o.position):
			o.visible = false


func _photo(nom: String) -> void:
	if _dossier != "":
		root.get_texture().get_image().save_png(_dossier + "/" + nom + ".png")


var _m: Node


func _process(_d: float) -> bool:
	_n += 1
	if _n > 12 and paused:
		_p.hud.fermer_panneau()      # une fiche de savoir ouverte met le jeu en pause
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 12:
		_p.hud.fermer_panneau()
		_donnees()
		var T = root.get_node("Technologies") if root.has_node("Technologies") else null
		if T:
			for id in ["taille_silex", "maitrise_feu", "emmanchement"]:
				T.maitriser(id) if T.has_method("maitriser") else E.techs.merge({id: {"etat": "maitrisee"}}, true)
		_regles()
		_m = _bete("mammouth", 75.0)
		E.equiper("biface")
		_m.selectionne = true
	if _dossier != "" and _m != null and is_instance_valid(_m):
		_p.hud.guide.visible = false
		_clairiere()
		_m.position = _p.humain.position + Vector2(75, 0)
		_m.selectionne = true
	if _n == 70:
		_photo("1_biface")
		E.equiper("lance")
	if _n == 100:
		_photo("2_lance_seul")
		for i in 2:
			_p.monde.position_arrivee = _p.humain.position + Vector2(-300, 20 * i)
			E.ajouter_membre(-1)
	if _n == 104:
		for h in _p.humains.values():
			if h != _p.humain:
				h.position = _p.humain.position + Vector2(-300, 10)
		_m.position = _p.humain.position + Vector2(75, 0)
		_v(_m.verifier().get("manque_chasseurs", false), "deux compagnons trop loin : il manque des chasseurs")
		_p.agir_sur(_m)
		var venus := 0
		for h in _p.humains.values():
			if h != _p.humain and h._renfort > 0.0:
				venus += 1
		_v(venus == 2, "appelés, les deux compagnons accourent")
	if _n > 104 and _n < 960 and _m != null and is_instance_valid(_m):
		_m.position = _p.humain.position + Vector2(75, 0)
		if _m.verifier()["ok"] or _n == 959:
			_v(_m.verifier()["ok"], "à trois, lance en main : on peut attaquer le mammouth")
			_m.agir(_p.humain.membre_id)
			_v(_m.blessures == 12 and not _m.epuise, "un coup à trois : 12 blessures, il tient debout")
			_n = 1000
	if _n == 1010:
		_photo("3_a_trois")
		var avant: int = E.quantite("viande_crue")
		var os_avant := _os_en_tout()
		var c := _coups(_m)
		_v(c == 3, "le mammouth tombe au 4e coup (%d de plus)" % c)
		_v(E.quantite("viande_crue") - avant >= 30, "un mammouth rapporte au moins 30 viandes")
		# 35 kg de butin : le surplus reste en ballot à côté, rien n'est perdu
		var os := _os_en_tout() - os_avant
		_v(not E.trop_charge() and os == 14, "le butin trop lourd reste à terre en ballot, rien n'est perdu (%d os)" % os)
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false


## Os du sac et des ballots à terre.
func _os_en_tout() -> int:
	var n: int = E.quantite_sac("os")
	for q in _p.monde.places:
		if is_instance_valid(q) and q.def["id"] == "ballot":
			n += int(q.contenu.get("os", 0))
	return n


## Plus la bête est lourde, plus il faut d'arme, de coups et de monde, et plus elle rapporte.
func _donnees() -> void:
	var betes := []
	for id in D.objets:
		var d: Dictionary = D.objets[id]
		if d.get("action", "") == "chasser":
			_v(d.has("chasse") and D.chasse["tailles"].has(d["chasse"]["taille"]), "%s : taille de gibier déclarée" % id)
			betes.append(d)
	betes.sort_custom(func(a, b): return a["chasse"]["poids_kg"] < b["chasse"]["poids_kg"])
	var croissant := true
	for i in range(1, betes.size()):
		var a: Dictionary = betes[i - 1]
		var b: Dictionary = betes[i]
		var ta: Dictionary = D.chasse["tailles"][a["chasse"]["taille"]]
		var tb: Dictionary = D.chasse["tailles"][b["chasse"]["taille"]]
		if ta["puissance"] > tb["puissance"] or ta["chasseurs"] > tb["chasseurs"] \
				or a["chasse"]["robustesse"] > b["chasse"]["robustesse"] \
				or a["ressource"]["viande_crue"] > b["ressource"]["viande_crue"]:
			croissant = false
			print("  ", a["id"], " > ", b["id"])
	_v(croissant and betes.size() >= 12, "arme, chasseurs, coups et viande croissent avec le poids (%d bêtes)" % betes.size())
	for id in D.ressources:
		var ou: Dictionary = D.ressources[id].get("outil", {})
		if "chasser" in ou.get("gestes", []):
			_v(ou.has("chasse"), "%s : puissance de chasse déclarée" % id)


func _regles() -> void:
	E.ajouter({"biface": 1, "epieu": 1, "arc": 1, "fleche": 30, "lance": 1, "propulseur": 1})
	var attendu := {
		"biface": {"lapin": 1, "biche": 0, "renne": 0, "aurochs": 0, "mammouth": 0},
		"epieu": {"lapin": 1, "biche": 2, "renne": 0, "mammouth": 0},
		"arc": {"biche": 2, "renne": 2, "mammouth": 0},
		"lance": {"lapin": 1, "biche": 1, "renne": 2, "cheval": 2, "aurochs": 0, "mammouth": 0},
	}
	for arme in attendu:
		E.equiper(arme)
		for id in attendu[arme]:
			var o := _bete(id)
			var veut: int = attendu[arme][id]
			var v: Dictionary = o.verifier()
			if veut == 0:
				o.agir(_p.humain.membre_id)
				_v(not v["ok"] and v["raison"] != "" and o.blessures == 0, "%s seul contre %s : impossible (%s)" % [arme, id, v["raison"]])
			else:
				var c := _coups(o)
				_v(v["ok"] and c == veut, "%s contre %s : %d coup(s), attendu %d %s" % [arme, id, c, veut, v["raison"]])
			o.queue_free()
