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
		verifier(c.duree > 45.0 and c.duree < 120.0, "%s : %.0f s" % [sil, c.duree])
		var ordre := true
		for s in c.scenes:
			ordre = ordre and s["fin"] - s["debut"] > 1.2
		verifier(ordre, "%s : les scènes se suivent, chacune le temps d'être vue" % sil)
		var inconnus: Array = c._sons.filter(func(b): return not S.donnees["sons"].has(b["son"]))
		for s in c.scenes:
			inconnus += s["decl"].get("boucles", {}).keys().filter(func(b): return S.flux_ambiance(b) == null)
		verifier(inconnus.is_empty(), "%s : les sons existent %s" % [sil, inconnus])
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
		# « Passer » : la dernière scène, celle du titre, puis la partie quand le monde est prêt
		c.temps = 20.0
		c._montrer()
		verifier(c._passer.visible, "%s : on peut passer dès le début" % sil)
		c.passer()
		verifier(c._scene_a(c.temps)["decl"].has("titre") and c.part < 1.0, "%s : passer mène à la scène du titre" % sil)
		c._process(0.05)
		verifier(not c._passer.visible, "%s : au titre, rien à passer tant que le monde se construit" % sil)
		c.passer()
		verifier(c.part < 1.0, "%s : passer au titre attend le monde" % sil)
		# le monde traîne : la dernière image attend ; prêt : la partie peut commencer
		c.temps = c.duree
		c._process(0.05)
		verifier(c.part < 1.0, "%s : pas de partie avant que le monde soit prêt" % sil)
		c.monde_pret()
		c._process(0.05)
		verifier(c.part == 1.0, "%s : le monde prêt, la cinématique rend la main" % sil)
		c.free()
	verifier(D.erreurs.is_empty(), "aucune image manquante %s" % [D.erreurs])
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
