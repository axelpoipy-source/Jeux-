extends SceneTree
## Cinématique d'ouverture : textes, voix, scènes et sons se répondent, pour un homme et pour une femme.
## Usage : godot --headless --path . -s tests/test_cinematique.gd

var echecs := 0


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	await process_frame
	var D = root.get_node("Donnees")
	var S = root.get_node("Sons")
	var A = load("res://scripts/apparence.gd")
	verifier(AudioServer.get_bus_index("Voix") > 0, "la voix a son bus, réglable à part")
	for sil in ["homme", "femme"]:
		var c = load("res://scripts/cinematique.gd").new()
		c.personne = A.completer({"silhouette": sil})
		root.add_child(c)
		c.set_process(false)
		c.placer(Vector2(480, 270))
		var avance: float = c.temps
		for k in c.scenes.size():
			c._process(0.016)
		verifier(c.temps == avance and c._voile.color == Color.BLACK, "%s : toutes les scènes sont peintes d'avance sous le noir" % sil)
		var muettes: Array = c.lignes.filter(func(l): return not ResourceLoader.exists("res://assets/audio/voix/%s.ogg" % l["son"]))
		verifier(muettes.is_empty(), "%s : chaque phrase a sa voix %s" % [sil, muettes])
		var faux := []
		for l in c.lignes:
			var d: float = load("res://assets/audio/voix/%s.ogg" % l["son"]).get_length()
			if absf(d - (l["fin"] - l["debut"])) > 0.15:
				faux.append(l["son"])
		verifier(faux.is_empty(), "%s : les durées sont celles des fichiers %s" % [sil, faux])
		var tout := " ".join(c.lignes.map(func(l): return l["texte"]))
		verifier(tout.contains("une femme sortit" if sil == "femme" else "un homme sortit"), "%s : le conteur s'accorde" % sil)
		verifier(c.duree > 45.0 and c.duree < 125.0, "%s : %.0f s" % [sil, c.duree])
		var ordre := true
		for s in c.scenes:
			ordre = ordre and s["fin"] - s["debut"] > 1.2
		verifier(ordre, "%s : les scènes se suivent, chacune le temps d'être vue" % sil)
		var inconnus: Array = c._sons.filter(func(b): return not S.donnees["sons"].has(b["son"]))
		for s in c.scenes:
			inconnus += s["decl"].get("boucles", {}).keys().filter(func(b): return S.flux_ambiance(b) == null)
		verifier(inconnus.is_empty(), "%s : les sons existent %s" % [sil, inconnus])
		# les chemins suivis pas à pas : instants dans l'ordre, animations connues, et l'homme reprend sa place d'une scène à l'autre
		var pas_faux := []
		var places := {}
		for sc in c.scenes:
			var id: String = sc["decl"]["id"]
			for o in sc["decl"]["couches"]:
				var et: Array = o.get("etapes", [])
				for k in range(1, et.size()):
					if float(et[k][0]) <= float(et[k - 1][0]) or et[k].size() != et[0].size():
						pas_faux.append([id, et[k]])
				if str(o.get("humain", "")) == "heros" and id in ["monde", "vision", "retour"]:
					places[id] = Vector2(et[-1][1], et[-1][2]) if not et.is_empty() else Vector2(o["x"], o["y"])
			for o in sc["couches"]:
				if o["decl"].has("etapes") and o["noeud"] is AnimatedSprite2D:
					for e in o["decl"]["etapes"]:
						if not o["noeud"].sprite_frames.has_animation(e[3]):
							pas_faux.append([id, e])
		verifier(pas_faux.is_empty(), "%s : les chemins des personnages se tiennent %s" % [sil, pas_faux])
		verifier(places.size() == 3 and places["monde"] == places["vision"] and places["monde"] == places["retour"], "%s : l'homme garde sa place dans la prairie %s" % [sil, places])
		# la marche (règle d'Axel, 22/12) : des pas de vraie taille, à une vraie allure, et chacun fondu dans son décor
		var allures := []
		var poses := []
		for sc in c.scenes:
			for o in sc["couches"]:
				if not c._vivant(o["decl"]):
					continue
				if not o.has("gens"):
					poses.append(sc["decl"]["id"])
				var tr: Array = o["trajet"]
				for k in range(1, tr.size()):
					var v: float = (tr[k][4] - tr[k - 1][4]) / (tr[k][0] - tr[k - 1][0])
					if tr[k - 1][5] and (v < 18.0 or v > (40.0 if o["decl"].get("anim", "") == "course" else 30.0)):
						allures.append([sc["decl"]["id"], tr[k - 1], v])
		verifier(allures.is_empty(), "%s : chacun avance d'un vrai pas %s" % [sil, allures])
		verifier(poses.is_empty(), "%s : chaque personnage prend la lumière de sa scène %s" % [sil, poses])
		# d'un bout à l'autre : une seule scène à l'écran, deux pendant un fondu
		var vues := {}
		var trop := 0
		var t := 0.0
		while t < c.duree:
			c.temps = t
			c._montrer()
			var n := 0
			for s in c.scenes:
				if s["noeud"].visible:
					n += 1
					vues[s["decl"]["id"]] = true
			if n < 1 or n > 2:
				trop += 1
			t += 0.25
		verifier(trop == 0 and vues.size() == c.scenes.size(), "%s : les %d scènes passent" % [sil, vues.size()])
		verifier(c._titre.visible and c._titre.modulate.a == 1.0 and c._credit.visible, "%s : le titre et la mention de la voix à la fin" % sil)
		verifier(c._tableau.get_rect().encloses(c._titre.get_rect()), "%s : le logo tient dans l'image" % sil)
		verifier(c._credit.text.contains("elevenlabs.io" if sil == "homme" else "Supertonic") and c._credit.text.contains("synthèse"), "%s : la mention demandée par la licence de la voix" % sil)
		var sans_musique: Array = c.musiques.filter(func(m): return not ResourceLoader.exists("res://assets/audio/cinematique/%s.ogg" % m["fichier"]))
		verifier(sans_musique.is_empty(), "%s : les musiques existent %s" % [sil, sans_musique])
		c.placer(Vector2(600, 270))
		var longs := []
		for k in c.lignes.size():
			var pages: Array = c._pages(c.lignes[k]["texte"])
			if " ".join(pages) != c.lignes[k]["texte"]:
				longs.append(pages)
			for q in pages:
				if c._sous_titre.get_theme_font("font").get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > c._sous_titre.size.x or not q.contains(" "):
					longs.append(q)
			print("         ", pages)
		verifier(longs.is_empty(), "%s : les sous-titres tiennent sur une ligne, sans mot seul %s" % [sil, longs])
		# la caméra glisse sans marche : d'une image à l'autre, l'écart de vitesse reste minuscule
		var secousse := 0.0
		c.temps = c._debut_scene("cite") + 1.0
		var pas := []
		for k in 60:
			c.temps += 1.0 / 60.0
			c._montrer()
			pas.append(c._plans[c.scenes.find(c._scene_a(c.temps)) % 2]["vue"].material.get_shader_parameter("lieu"))
		for k in range(2, 60):
			secousse = maxf(secousse, (pas[k] - 2.0 * pas[k - 1] + pas[k - 2]).length())
		verifier(secousse < 0.05 and pas[0] != pas[1], "%s : la caméra avance sans à-coup (%.3f)" % [sil, secousse])
		# « Passer » : la dernière scène, celle du titre, puis « Démarrer » quand le monde est prêt
		c.temps = 20.0
		c._montrer()
		verifier(c._passer.visible, "%s : on peut passer dès le début" % sil)
		c.passer()
		verifier(c._scene_a(c.temps)["decl"].has("titre") and c.part < 1.0, "%s : passer mène à la scène du titre" % sil)
		c._process(0.05)
		verifier(not c._passer.visible and not c._demarrer.visible, "%s : au titre, aucun bouton tant que le monde se construit" % sil)
		c.demarrer()
		verifier(c.part < 1.0, "%s : démarrer attend le monde" % sil)
		# le monde traîne, puis il est prêt : la dernière image attend le joueur
		c.temps = c.duree
		c._process(0.05)
		c.monde_pret()
		c._process(0.05)
		verifier(c.part < 1.0 and c._demarrer.visible, "%s : le monde prêt, « Démarrer » attend le joueur" % sil)
		var finie := [false]
		c.fini.connect(func(): finie[0] = true)
		c._demarrer.pressed.emit()
		verifier(finie[0] and c.part == 1.0 and not c._demarrer.visible, "%s : « Démarrer » rend la main" % sil)
		c.free()
	# la même voix dans chaque langue (Axel, 29/12) : le déroulé suit ses durées à elle, et le logo change
	var L = load("res://scripts/langue.gd")
	for l in ["en", "de", "zh", "ja"]:
		L.imposee = l
		D.charger()
		var c = load("res://scripts/cinematique.gd").new()
		c.personne = A.completer({"silhouette": "homme"})
		root.add_child(c)
		c.set_process(false)
		c.placer(Vector2(480, 270))
		var faux: Array = c.lignes.filter(func(x):
			var chemin := "res://assets/audio/voix/%s.ogg" % x["son"]
			return not str(x["son"]).begins_with(l + "/") or not ResourceLoader.exists(chemin) or absf(load(chemin).get_length() - (x["fin"] - x["debut"])) > 0.15)
		verifier(faux.is_empty(), "%s : chaque phrase a sa voix, à sa durée %s" % [l, faux])
		var courtes := []
		for sc in c.scenes:
			if sc["fin"] - sc["debut"] < 1.2:
				courtes.append(sc["decl"]["id"])
		verifier(courtes.is_empty() and c.duree > 45.0 and c.duree < 125.0, "%s : %.0f s, chaque scène le temps d'être vue %s" % [l, c.duree, courtes])
		var allures := []
		for sc in c.scenes:
			for o in sc["couches"]:
				var tr: Array = o.get("trajet", [])
				for k in range(1, tr.size()):
					var v: float = (tr[k][4] - tr[k - 1][4]) / (tr[k][0] - tr[k - 1][0])
					if tr[k - 1][5] and (v < 18.0 or v > (40.0 if o["decl"].get("anim", "") == "course" else 30.0)):
						allures.append([sc["decl"]["id"], v])
		verifier(allures.is_empty(), "%s : chacun avance d'un vrai pas %s" % [l, allures])
		var longs := []
		for x in c.lignes:
			for q in c._pages(x["texte"]):
				if c._sous_titre.get_theme_font("font").get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > c._sous_titre.size.x:
					longs.append(q)
		verifier(longs.is_empty(), "%s : les sous-titres tiennent sur une ligne %s" % [l, longs])
		verifier(c._logo().contains("logo_" + l) and c._credit.text.contains("elevenlabs.io"), "%s : son logo, et la mention de la voix" % l)
		c.free()
	L.imposee = ""
	D.charger()
	verifier(D.erreurs.is_empty(), "aucune image manquante %s" % [D.erreurs])
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
