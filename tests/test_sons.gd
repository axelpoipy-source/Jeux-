extends SceneTree
## Vérifie les sons (data/sons.json) : chaque fichier existe et se charge, chaque geste, pas,
## événement, ambiance, cri et musique renvoie à un son connu ; les bus Musique et Bruits existent
## et suivent les curseurs du panneau Réglages ; en partie, les pas, gestes et boucles d'ambiance
## se déclenchent.
## Usage : godot --headless --path . -s tests/test_sons.gd

var echecs := 0
var _partie: Node
var _n := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	var E: Node = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_sons_test.json"
	E.effacer_sauvegarde()
	await process_frame
	var S: Node = root.get_node("Sons")
	var d: Dictionary = S.donnees
	verifier(not d.is_empty(), "data/sons.json se lit")
	var sons: Dictionary = d.get("sons", {})
	var ok := true
	for id in sons:
		for f in sons[id].get("fichiers", []):
			var chemin: String = S.RACINE_AUDIO + str(f)
			if not ResourceLoader.exists(chemin) or not (load(chemin) is AudioStream):
				ok = false
				print("    fichier absent : ", chemin)
		if not (str(sons[id].get("bus", "")) in ["Musique", "Bruits"]):
			ok = false
			print("    bus inconnu : ", id)
	verifier(ok, "les %d sons ont leurs fichiers et un bus connu" % sons.size())
	var refs := []
	refs.append_array(d.get("interface", {}).values())
	for g in d.get("gestes", {}).values():
		refs.append(g.get("son", ""))
	var p: Dictionary = d.get("pas", {})
	refs.append_array([p.get("ramer", ""), p.get("eau", ""), p.get("defaut", "")])
	refs.append_array(p.get("biomes", {}).values())
	for e in d.get("evenements", {}).values():      # un son, ou un moment qui a les siens
		refs.append_array(d["moments"].get(e["moment"], {}).get("sons", [str(e["moment"])]) if e is Dictionary else [e])
	refs.append_array(d.get("jingles", {}).values())
	var c: Dictionary = d.get("cris", {})
	refs.append_array(c.get("especes", {}).values())
	refs.append_array(c.get("nuit", {}).get("sons", []))
	refs.append_array(c.get("jour", {}).get("sons", []))
	if c.has("tonnerre"):
		refs.append(c["tonnerre"].get("son", ""))
	for m in d.get("moments", {}).values():
		refs.append_array(m.get("sons", []))
		for ids in m.get("par_outil", {}).values():
			refs.append_array(ids)
	for g in d.get("gestes", {}).values():
		refs.append_array(g.get("par_outil", {}).values())
	var manquants := refs.filter(func(r): return not sons.has(str(r)))
	verifier(manquants.is_empty(), "chaque geste, pas, événement et cri renvoie à un son connu %s" % str(manquants))
	var fichiers := []
	for a in d.get("ambiances", []):
		fichiers.append(a.get("fichier", ""))
	for liste in d.get("musique", {}).get("pieces", {}).values():
		fichiers.append_array(liste)
	verifier(fichiers.all(func(f): return ResourceLoader.exists(S.RACINE_AUDIO + str(f))), "boucles d'ambiance et musiques présentes")
	# les espèces qui crient existent bien parmi les objets
	var D: Node = root.get_node("Donnees")
	verifier(c.get("especes", {}).keys().all(func(e): return D.objets.has(e)), "chaque espèce qui crie est une bête du jeu")
	# bus et curseurs du panneau Réglages
	var bm := AudioServer.get_bus_index("Musique")
	var bb := AudioServer.get_bus_index("Bruits")
	verifier(bm > 0 and bb > 0, "bus Musique et Bruits créés")
	E.regler_volume("musique", 0.5)
	verifier(absf(AudioServer.get_bus_volume_db(bm) - linear_to_db(0.5)) < 0.1, "le curseur Musique règle le bus")
	E.regler_volume("bruits", 0.0)
	verifier(AudioServer.is_bus_mute(bb), "le curseur Bruits à zéro coupe les bruits")
	E.regler_volume("bruits", 0.8)
	E.regler_volume("musique", 0.8)
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


## Rien ne ressort ni ne part d'un coup (Axel, 26/12).
func _mixage(S: Node, h: Node2D) -> void:
	# un geste fini éteint son bruit en douceur au lieu de le laisser traîner
	S.geste(h, "boire")
	var j: Node = S._gestes[h.get_instance_id()]["joueur"]
	S._clore_geste(h.get_instance_id())
	verifier(j.playing and j.has_meta("fondu"), "le bruit d'un geste fini s'éteint en fondu")
	S._reprendre(j)
	verifier(not j.has_meta("fondu"), "une voix reprise oublie son fondu")
	# toutes les voix prises : jamais un son proche coupé net pour un son plus lointain
	var ici: Vector2 = S._camera_centre()
	for v in S._voix_2d:
		v.stop()
	for k in S._voix_2d.size():
		S.jouer("arbre_tombe", ici + Vector2(20 + k, 0))
	verifier(S.jouer("arbre_tombe", ici + Vector2(200, 0)) == null, "un son lointain ne coupe pas les proches")
	verifier(S.jouer("arbre_tombe", ici + Vector2(5, 0)) != null, "un son proche prend la voix la plus lointaine")
	for v in S._voix_2d:
		v.stop()
	# le crépuscule est lent, et l'hiver n'a pas de grillons
	var d := {}
	for a in S.donnees["ambiances"]:
		d[a["id"]] = a
	verifier(float(d["oiseaux"].get("fondu_s", 0)) >= 8.0 and float(d["grillons"].get("fondu_s", 0)) >= 8.0, "oiseaux et grillons se relaient lentement")
	verifier(float(d["grillons"]["par_saison"]["hiver"]) == 0.0, "pas de grillons l'hiver")
	h.geste(2.0, Callable(), null, "abattre")


func _process(_delta: float) -> bool:
	_n += 1
	var S: Node = root.get_node("Sons")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 10:
		_partie.hud.fermer_panneau()
		verifier(S.partie == _partie, "la partie s'inscrit auprès des sons")
		var h: Node2D = _partie.humain
		var joue: Node = S.jouer("abattre", h.global_position)
		verifier(joue != null and joue.playing, "un son se joue à la place du personnage")
		verifier(S.jouer("abattre", h.global_position + Vector2(5000, 0)) == null, "un son trop loin ne se joue pas")
		var avant: int = _voix_actives(S)
		for k in 6:
			S.pas(h, 5.0)
		verifier(_voix_actives(S) > avant, "marcher fait des pas")
		# pas calés sur l'animation : un son par foulée, quand le pied d'appui se pose
		var app: Array = S.donnees["pas"]["appuis"]["marche"]
		var sonnes := 0
		S._images.erase(h.get_instance_id())
		for tour in 2:
			for im in 8:
				var v0: int = _voix_actives(S)
				S.pas(h, 3.0, "marche", im)
				if _voix_actives(S) > v0:
					sonnes += 1
		verifier(sonnes >= 1 and sonnes <= 2 * app.size(), "un pas par appui de l'animation (%d sur deux foulées)" % sonnes)
		verifier(S._image_franchie([0], 7, 1) and not S._image_franchie([0], 1, 5), "l'appui est vu même si une image est sautée")
		verifier(S._son_du_sol(h.global_position).begins_with("pas_"), "le pas dépend du sol (%s)" % S._son_du_sol(h.global_position))
		h.geste(2.0, Callable(), null, "abattre")
		verifier(S._gestes.has(h.get_instance_id()), "abattre répète ses coups pendant le geste")
		_mixage(S, h)
	if _n == 40:
		var n_amb := 0
		for id in S._ambiances:
			if S._ambiances[id]["joueur"].playing:
				n_amb += 1
		verifier(n_amb > 0, "au moins une boucle d'ambiance tourne (%d) : %s" % [n_amb, str(S._mesures)])
		print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ")
		quit(0 if echecs == 0 else 1)
	return false


func _voix_actives(S: Node) -> int:
	return S._voix_2d.filter(func(v): return v.playing).size()
