extends SceneTree
## Personnages de face et de dos (carte vue de dessus) : le héros se montre de dos en montant, de
## face en descendant, de profil en travers ; il se tourne vers ce qu'il touche (geste de la vue,
## ou de profil quand la vue n'a pas ce geste) ; la tribu et les nomades ont aussi leurs vues.
## Usage : godot --headless --path . -s tests/test_vues.gd

var _partie: Node
var _n := 0
var _ok := true


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_vues_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n != 8:
		return false
	_partie.hud.fermer_panneau()
	var h: Node2D = _partie.humain
	var sp: AnimatedSprite2D = h.sprite
	for v in ["face", "dos"]:
		for a in ["idle", "marche", "course", "action", "frapper", "boire", "abattre", "miner"]:
			verifier(sp.sprite_frames.has_animation(a + "_" + v), "le héros a « %s_%s »" % [a, v])
	# la direction du pas choisit la vue
	var cas := [[Vector2.DOWN, "marche_face"], [Vector2.UP, "marche_dos"], [Vector2.RIGHT, "marche"],
			[Vector2(1, 1).normalized(), "marche"], [Vector2(0.3, -1).normalized(), "marche_dos"]]
	for c in cas:
		h.vue = ""
		h._marcher(c[0], 1.0 / 60.0)
		verifier(sp.animation == c[1], "vers %s : %s (vu %s)" % [c[0], c[1], sp.animation])
	h.vue = "face"
	h._marcher(Vector2(1, 0.9).normalized(), 1.0 / 60.0)
	verifier(sp.animation == "marche_face", "presque en diagonale, on garde la vue (pas de clignotement)")
	h.court = true
	h.vue = ""
	h._marcher(Vector2.UP, 1.0 / 60.0)
	verifier(sp.animation == "course_dos", "la course a sa vue de dos")
	h.court = false
	verifier(h._nom_repos() == "idle_dos", "au repos, il reste de dos")
	# gestes : on se tourne vers l'objet touché
	h.geste(1.0, func(): pass, h.position + Vector2(0, -20), "abattre")
	verifier(sp.animation == "abattre_dos", "abattre un arbre au-dessus : de dos (vu %s)" % sp.animation)
	h._geste_restant = 0.0
	h.geste(1.0, func(): pass, h.position + Vector2(0, 20), "boire")
	verifier(sp.animation == "boire_face", "boire en contrebas : de face")
	h._geste_restant = 0.0
	h.geste(1.0, func(): pass, h.position + Vector2(0, 20), "ramer")
	verifier(not sp.animation.ends_with("_face"), "un geste sans vue de face se joue de profil")
	h._geste_restant = 0.0
	h.geste(1.0, func(): pass, h.position + Vector2(-20, 2), "cueillir")
	verifier(sp.animation == "cueillir" and sp.flip_h, "cueillir à gauche : de profil, tourné à gauche")
	h._geste_restant = 0.0
	# la tribu et les nomades
	var pop: Dictionary = root.get_node("Donnees").population
	for v in pop["variantes"]:
		if v is Dictionary:
			for t in v["tenues"]:
				verifier(v["tenues"][t].has("directions"), "variante %s : vues de face et de dos" % v["tenues"][t]["feuille"])
	var nom: AnimatedSprite2D = load("res://scripts/fabrique_sprites.gd").creer(root.get_node("Donnees").objets["nomade_homme"]["sprite"])
	verifier(nom.sprite_frames.has_animation("marche_dos") and nom.sprite_frames.has_animation("idle_face"), "le nomade a ses vues")
	nom.free()
	_verifier_debords(pop)
	_verifier_pleines(pop)
	root.get_node("Etat").effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true


## Aucun pied ne déborde sur la case du dessous : à la course, il y laissait un point noir qui sautait
## de gauche à droite au-dessus de la tête (Axel, 23/12). Réparer : outils/pixellab/debords.py.
func _verifier_debords(pop: Dictionary) -> void:
	var feuilles := {}
	for v in pop["variantes"] + [pop["variante_enfant"]]:
		if not (v is Dictionary):
			continue
		for t in v["tenues"].values():
			for d in [t] + t.get("directions", {}).values():
				feuilles[d["feuille"]] = int(t["cadre"][1])
	verifier(feuilles.size() >= 12, "feuilles des personnages trouvées (%d)" % feuilles.size())
	var fautives := []
	for f in feuilles:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/" + f))
		var h: int = feuilles[f] * int(root.get_node("Donnees").ECHELLE_ART)
		for y in range(h, img.get_height(), h):
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					fautives.append("%s rangée %d" % [f, y / h])
					break
	verifier(fautives.is_empty(), "aucun bout de pied au-dessus des têtes %s" % [fautives])


## Aucune image vide dans un geste : le personnage ou la bête disparaîtrait un instant (le héros en
## tunique légère, quand il buvait ou cueillait en hauteur, 23/12).
func _verifier_pleines(pop: Dictionary) -> void:
	var D: Node = root.get_node("Donnees")
	var sprites := []
	for v in pop["variantes"] + [pop["variante_enfant"]]:
		if v is Dictionary:
			for t in v["tenues"].values():
				sprites.append(t)
				for d in t.get("directions", {}).values():
					sprites.append({"feuille": d["feuille"], "cadre": t["cadre"], "animations": d["animations"]})
	for o in D.objets.values():
		if o.has("comportement") and o.get("sprite", {}).has("animations"):
			sprites.append(o["sprite"])
	var images := {}
	var vides := []
	for s in sprites:
		var f: String = s["feuille"]
		if not images.has(f):
			images[f] = Image.load_from_file(ProjectSettings.globalize_path("res://assets/" + f))
		var t := Vector2i(s["cadre"][0], s["cadre"][1]) * int(D.ECHELLE_ART)
		for a in s["animations"]:
			var an = s["animations"][a]
			for i in (int(an["frames"]) if an is Dictionary and an.has("ligne") else 0):
				if images[f].get_region(Rect2i(Vector2i(int(an.get("debut", 0)) + i, int(an["ligne"])) * t, t)).is_invisible():
					vides.append("%s %s %d" % [f, a, i])
	verifier(vides.is_empty(), "aucune image vide dans les gestes de %d personnages et bêtes %s" % [sprites.size(), vides])
