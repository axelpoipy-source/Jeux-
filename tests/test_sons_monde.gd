extends SceneTree
## Les sons du monde (demande d'Axel du 26/12 : les bruits qui manquaient) : chacun part au bon endroit, se fond dans
## l'ensemble (rien ne claque, rien ne se coupe net) et n'est entré dans le jeu qu'avec l'accord de deux avis.
## Usage : godot --headless --path . -s tests/test_sons_monde.gd

var _partie: Node
var _s: Node
var _ok := true


func _initialize() -> void:
	var E: Node = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_sons_monde_test.json"
	E.effacer_sauvegarde()
	_s = root.get_node("Sons")
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_jouer.call_deferred()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _jouer() -> void:
	_avis()
	_fichiers()
	await process_frame
	await _partie.nouvelle_partie(7)
	for i in 5:
		await process_frame
	await _partie_en_cours()
	root.get_node("Etat").effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)


## Chaque son du dossier « monde » a deux avis, tous deux d'accord, et sa ligne dans SOURCES.md.
func _avis() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://outils/sons_cc0/plan_monde.json"))["sons"]
	var sources := FileAccess.get_file_as_string("res://assets/audio/SOURCES.md")
	var sans := []
	for id in _sons_du_monde():
		var avis: Array = plan.get(id, {}).get("avis", [])
		if avis.size() != 2 or not avis.all(func(a): return a["accord"]) or not sources.contains("| monde/%s |" % id):
			sans.append(id)
	verifier(_sons_du_monde().size() > 20 and sans.is_empty(), "%d sons, chacun avec deux avis d'accord et sa source %s" % [_sons_du_monde().size(), str(sans)])


## Une ambiance se compte par son enregistrement : le camion reprend celui du tracteur, déjà jugé.
func _sons_du_monde() -> Array:
	var res := []
	for id in _s.donnees["sons"]:
		if str(_s.donnees["sons"][id]["fichiers"][0]).begins_with("monde/"):
			res.append(id)
	for a in _s.donnees["ambiances"]:
		var id := str(a["fichier"]).get_file().get_basename()
		if str(a["fichier"]).begins_with("monde/") and not res.has(id):
			res.append(id)
	return res


## Un extrait part du silence et y revient : ni attaque sèche, ni coupure.
func _fichiers() -> void:
	var secs := []
	for id in _s.donnees["sons"]:
		for f in _s.donnees["sons"][id]["fichiers"]:
			if not str(f).begins_with("monde/") or not str(f).ends_with(".wav"):
				continue
			var w: AudioStreamWAV = load(_s.RACINE_AUDIO + str(f))
			var brut := FileAccess.get_file_as_bytes(_s.RACINE_AUDIO + str(f))
			if brut.is_empty():                  # export : le fichier d'origine n'y est pas
				continue
			var i_data := 12                     # les blocs du fichier, jusqu'à celui des sons
			while brut.slice(i_data, i_data + 4).get_string_from_ascii() != "data":
				i_data += 8 + brut.decode_u32(i_data + 4)
			brut = brut.slice(i_data + 8)
			var n := brut.size() / 2
			var fort := 0
			for i in range(0, n, 7):
				fort = maxi(fort, absi(brut.decode_s16(i * 2)))
			for i in 40:                         # 2 ms à chaque bout
				if absi(brut.decode_s16(i * 2)) > fort * 0.12 or absi(brut.decode_s16((n - 1 - i) * 2)) > fort * 0.12:
					secs.append(f)
					break
			if w == null:
				secs.append(f)
	verifier(secs.is_empty(), "aucun son ne claque ni ne se coupe net %s" % str(secs))
	verifier(_s.donnees["ambiances"].filter(func(a): return str(a["fichier"]).begins_with("monde/")).all(func(a): return str(a["fichier"]).ends_with(".ogg")), "ce qui dure est une boucle")


func _partie_en_cours() -> void:
	var h: Node2D = _partie.humain
	var carte: Node = _partie.monde
	_partie.hud.fermer_panneau()
	# un bâtiment qui travaille s'entend, puis se tait
	for a in _s.donnees["ambiances"]:
		if a.get("regle", "") != "travail":
			continue
		var produit: Array = a.get("produits", ["rien"])
		_s.au_travail = [a["objets"][0], produit[0]]
		_s._mesurer(true)
		verifier(_s._mesures[a["id"]] == 1.0, "« %s » s'entend quand sa fenêtre travaille" % a["id"])
		_s.au_travail = [a["objets"][0], "autre_chose"]
		_s._mesurer(true)
		verifier((_s._mesures[a["id"]] == 0.0) == a.has("produits"), "« %s » suit ce qu'on y fait" % a["id"])
		_s.au_travail = []
		_s._mesurer(true)
		verifier(_s._mesures[a["id"]] == 0.0, "« %s » se tait ensuite" % a["id"])
	# le geste prend le son de ce qu'on touche
	for cle in _s.donnees["gestes_sur"]:
		_s.annoncer(h, {"id": "x", "action": cle}, cle == "depouille")
		h.geste(2.0, Callable(), null, "cueillir")
		_s.annoncer(h, {"id": "x", "action": cle}, cle == "depouille")
		_s.geste(h, "cueillir", 0.1, 1.0)
		verifier(_s._gestes[h.get_instance_id()]["son"] == _s.donnees["gestes_sur"][cle]["son"], "« %s » a son propre son" % cle)
	_s.geste(h, "cueillir", 0.1, 1.0)
	verifier(_s._gestes[h.get_instance_id()]["son"] == "cueillir", "le geste d'après redevient ordinaire")
	h.annuler()
	# chaque évènement et chaque moment renvoie à quelque chose qui sonne
	root.get_node("Etat").temps_jeu += 1000.0
	for e in _s.donnees["evenements"]:
		var d = _s.donnees["evenements"][e]
		if d is Dictionary and not d.has("pres_de"):
			_s._moments.erase(d["moment"])
			_s._sur_evenement(e)
			verifier(_s._moments.has(d["moment"]), "« %s » s'entend" % e)
	# de près et de loin : une foule compte par sa distance
	verifier(is_equal_approx(_s._foule([h], h.global_position, 100.0), 1.0) and _s._foule([h], h.global_position + Vector2(200, 0), 100.0) == 0.0, "la rumeur s'éteint avec la distance")
	# une usine s'entend le jour, se tait la nuit, et une machine à l'arrêt ne fait aucun bruit
	for a in _s.donnees["ambiances"]:
		if a["id"] != "fontaine":
			continue
		var vraie: Array = a["objets"]
		var f: Node = carte.placer_objet("puits", (h.position + Vector2(40, 0)).round())
		if f == null:
			continue
		a["objets"] = ["puits"]
		a["nuit"] = root.get_node("Etat").est_nuit()
		_s._mesurer(true)
		verifier(_s._mesures["fontaine"] > 0.3, "ouvert, on l'entend")
		a["nuit"] = not root.get_node("Etat").est_nuit()
		_s._mesurer(true)
		verifier(_s._mesures["fontaine"] == 0.0, "fermé, il se tait")
		a.erase("nuit")
		var camp: Node = carte.camp
		var arret := GDScript.new()
		arret.source_code = "extends Node\nfunc arrete(_o): return true\n"
		arret.reload()
		carte.camp = arret.new()
		_s._mesurer(true)
		verifier(_s._mesures["fontaine"] == 0.0, "à l'arrêt, il se tait")
		carte.camp.free()
		carte.camp = camp
		a["objets"] = vraie
		carte.retirer_objet(f)
	# une fontaine posée là s'entend si l'eau y arrive (sèche, elle se tait), plus du tout au loin
	for a in _s.donnees["ambiances"]:
		if a["id"] == "fontaine":
			var o: Node = carte.placer_objet("fontaine", (h.position + Vector2(40, 0)).round())
			_s._mesurer(true)
			verifier(o == null or (_s._mesures["fontaine"] == 0.0 if carte.camp.arrete(o) else _s._mesures["fontaine"] > 0.3), "la fontaine s'entend de près quand l'eau y coule (%.2f)" % _s._mesures["fontaine"])
