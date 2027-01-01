extends SceneTree
## Statistiques des parties d'essai (scripts/suivi.gd) : l'accord du joueur, la fiche d'une partie, l'endroit où il
## s'arrête, les blocages, et l'envoi (à un petit serveur ouvert ici même, jamais à la vraie base).
## Usage : godot --headless --path . -s tests/test_suivi.gd

var echecs := 0
var E: Node
var S: Node
var T: Node
var D: Node
var serveur := TCPServer.new()
var recus: Array = []            # [fonction, contenu]
var refuser := false             # le serveur répond en erreur


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


func _initialize() -> void:
	E = root.get_node("Etat")
	S = root.get_node("Suivi")
	T = root.get_node("Technologies")
	D = root.get_node("Donnees")
	await process_frame
	E._lire_reglages()
	var avant: String = FileAccess.get_file_as_string(E.FICHIER_REGLAGES) if FileAccess.file_exists(E.FICHIER_REGLAGES) else ""
	E.options.erase("stats")
	E.options["guide"] = true      # un réglage resté d'un autre essai ne change rien ici
	S.fichier = "user://suivi_test.json"
	S.joueur = ""
	S.fiches = {}
	S.attente = []
	S.effacer_joueur = ""
	var vraie: String = D.suivi["adresse"]
	verifier(not S.possible(), "un script de test n'envoie jamais rien à la vraie base")
	serveur.listen(0, "127.0.0.1")
	_servir()
	D.suivi["adresse"] = "http://127.0.0.1:%d" % serveur.get_local_port()
	S.forcer = true

	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_suivi.json"
	var p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_suivi.json"
	E.effacer_sauvegarde()
	for i in 5:
		await process_frame
	verifier(S.a_demander() and not S.d_accord(), "sans réponse, on demande et on ne note rien")
	S.commencer()
	verifier(S.fiches.is_empty() and recus.is_empty(), "sans accord, aucune fiche")

	# la question, avant la première partie
	p.accueil = true
	p.ouvrir_creation(11)
	await process_frame
	var c = p.creation
	c._recit.passer()
	await _jusqu_a(func(): return c._recit._demarrer.visible)
	c._recit._demarrer.pressed.emit()
	await _jusqu_a(func(): return c._panneau != null)
	c._nom.text = "Zorglub"
	c.personne["nom"] = "Zorglub"
	c.commencer()
	await process_frame
	var oui: Button = c._panneau.find_child("Oui", true, false)
	var non: Button = c._panneau.find_child("Non", true, false)
	verifier(p.creation == c and oui != null and non != null, "la question vient avant la partie")
	verifier(oui.size == non.size, "les deux réponses ont la même taille")
	var ecran := Rect2(Vector2.ZERO, c._racine.size)
	verifier(ecran.encloses(Rect2(c._panneau.position, c._panneau.size)), "la question tient à l'écran (%s)" % c._panneau.size)
	oui.pressed.emit()
	await _jusqu_a(func(): return p.creation == null)
	verifier(p.creation == null and S.d_accord(), "« D'accord » lance la partie")
	await _jusqu_a(func(): return not recus.is_empty())
	verifier(recus.size() > 0 and recus[-1][0] == "noter_partie", "la fiche part dès le début : qui quitte aussitôt se voit")
	await _jusqu_a(func(): return p.hud.visible)

	# une étape, un savoir, un refus
	var f: Dictionary = S.fiche()
	E.signaler("silex_ramasse")
	T.maitriser("taille_silex" if T.etat("taille_silex") != "" else D.technologies[0]["id"])
	E.refuser("Zorglub est trop loin")
	E.refuser("Zorglub est trop loin")
	verifier(f["chemin"].any(func(x): return x[1] == "savoir"), "un savoir maîtrisé est une étape")
	verifier(f["refus"].get("… est trop loin", 0) == 2, "un refus est compté, sans le nom du joueur")
	# un envoi plus ancien peut encore être en route : on attend celui qui porte l'étape, sans attendre la minute
	await _jusqu_a(func(): return not recus[-1][1]["p_fiche"]["chemin"].is_empty(), 40000)
	verifier(recus[-1][1]["p_fiche"]["chemin"].size() > 0, "une étape part aussitôt")

	# bloqué : du temps passe sans rien découvrir, puis une découverte clôt le blocage
	paused = true
	f["progres_s"] = f["joue_s"]
	var depart: float = f["joue_s"]
	S._dernier_geste = 0.0
	for i in 400:
		S._dernier_geste = 0.0
		S._compter(f, 1.0)
	verifier(f["blocages"].size() == 1 and int(f["blocages"][0]["duree_s"]) >= 395, "cinq minutes sans découverte : un seul blocage, qui s'allonge (%s)" % [f["blocages"]])
	S._etape("savoir", "essai")
	for i in 10:
		S._compter(f, 1.0)
	verifier(not f["chemin"].any(func(x): return x[1] == "guide") and f["guide"] == "bienvenue", "une partie neuve commence au premier pas du guide")
	verifier(f["blocages"].size() == 1, "une découverte clôt le blocage")
	var joue: float = f["joue_s"]
	S._dernier_geste = 1000.0
	S._compter(f, 1.0)
	verifier(f["joue_s"] == joue and f["inactif_s"] >= 1.0, "sans toucher à rien, le temps ne compte pas comme joué")
	verifier(absf(float(f["temps_age"]["prehistoire"]) - joue) < 1.0 and joue > depart, "le temps est compté par âge")
	S._dernier_geste = 0.0
	paused = false

	# le nom du joueur ne sort jamais
	S._envoyer_vite()
	var n := recus.size()
	await _jusqu_a(func(): return recus.size() > n)
	verifier(not JSON.stringify(recus).contains("Zorglub"), "aucun envoi ne contient le nom du joueur")
	verifier(JSON.stringify(recus[-1][1]).length() < 20000, "une fiche reste légère (%d signes)" % JSON.stringify(recus[-1][1]).length())
	verifier(recus.all(func(r): return r[1]["p_id"] == f["id"]), "toute la partie tient dans une seule fiche")

	# hors ligne : gardé, puis renvoyé
	refuser = true
	S._envoyer_vite()
	n = recus.size()
	await _jusqu_a(func(): return recus.size() > n and not S._en_vol)
	verifier(S.attente.size() == 1, "un envoi refusé est gardé")
	refuser = false
	S._pause_envoi = 0.0
	await _jusqu_a(func(): return S.attente.is_empty())
	verifier(S.attente.is_empty(), "il repart ensuite")

	# la partie gardée se rouvre : la même fiche continue
	p.sauvegarder()
	await p.charger()
	verifier(S.fiche()["id"] == f["id"] and int(S.fiche()["visites"]) == 2, "rouvrir sa partie continue la même fiche")

	# mort de la tribu
	E.blesser(E.membres[0]["id"], 1000.0, "un ours")
	verifier(S.fiche()["fin"] == "mort" and S.fiche()["deces"][-1][1] == "un ours", "la fin de la tribu et sa cause sont notées")
	await _jusqu_a(func(): return recus[-1][1]["p_fiche"]["fin"] == "mort", 40000)
	verifier(recus[-1][1]["p_fiche"]["fin"] == "mort", "la fin part aussitôt")

	# le joueur change d'avis
	var id: String = S.joueur
	S.repondre(false)
	await _jusqu_a(func(): return S.effacer_joueur == "")
	verifier(recus[-1][0] == "oublier_joueur" and recus[-1][1]["p_joueur"] == id, "changer d'avis efface ce qui a été envoyé")
	verifier(S.fiches.is_empty() and S.joueur == "" and not S.a_demander(), "plus rien ici non plus, et la question ne revient pas")

	verifier(vraie == "" or vraie.begins_with("https://"), "l'adresse de la base est protégée")
	E.effacer_sauvegarde()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(S.fichier))
	if avant == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(E.FICHIER_REGLAGES))
	else:
		FileAccess.open(E.FICHIER_REGLAGES, FileAccess.WRITE).store_string(avant)
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ : %d" % echecs)
	quit(mini(echecs, 1))


func _jusqu_a(cond: Callable, au_plus_ms := 60000) -> void:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < au_plus_ms:
		await process_frame


## Un serveur de poche : lit une demande, la range, répond.
func _servir() -> void:
	while true:
		await process_frame
		if not refuser:
			S._pause_envoi = 0.0      # sur une machine chargée, un envoi peut expirer : ne pas attendre la minute de repos
		if not serveur.is_connection_available():
			continue
		var c := serveur.take_connection()
		var brut := PackedByteArray()
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 5000:
			c.poll()
			if c.get_available_bytes() > 0:
				brut.append_array(c.get_data(c.get_available_bytes())[1])
			var texte := brut.get_string_from_utf8()
			var coupe := texte.find("\r\n\r\n")
			if coupe >= 0:
				var taille := 0
				for l in texte.left(coupe).split("\r\n"):
					if l.to_lower().begins_with("content-length:"):
						taille = int(l.split(":")[1])
				var corps := texte.substr(coupe + 4)
				if corps.to_utf8_buffer().size() >= taille:
					recus.append([texte.get_slice(" ", 1).get_file(), JSON.parse_string(corps)])
					break
			await process_frame
		c.put_data(("HTTP/1.1 %s\r\nContent-Length: 0\r\nConnection: close\r\n\r\n" % ("500 Non" if refuser else "204 Oui")).to_utf8_buffer())
		for i in 3:
			await process_frame
		c.disconnect_from_host()
