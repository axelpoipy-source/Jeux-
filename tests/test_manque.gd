extends SceneTree
## Plus d'eau ou plus de nourriture : la vie baisse (demande d'Axel du 22/12), plus vite pour la soif,
## et cesse de baisser dès qu'on boit ou mange. Au feu de la tribu, son état baisse sans attendre l'aube.
## Usage : godot --headless --path . -s tests/test_manque.gd

var E: Node
var echecs := 0
var dits: Array = []


func verifier(cond: bool, texte: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + texte)
	if not cond:
		echecs += 1


## Fait passer le temps ; « vides » : besoins tenus à zéro, les autres pleins (sauf la santé).
func avancer(m: Dictionary, secondes: float, vides: Array) -> float:
	var t := 0.0
	while t < secondes and E.membres.has(m):
		for b in ["eau", "nourriture", "sommeil"]:
			m["besoins"][b] = 0.0 if b in vides else 100.0
		E._process(0.25)
		t += 0.25
	return t


## Seul, le jeu dit « Tu meurs de soif », jamais « Zia meurt de soif » ; à plusieurs, le nom revient.
func _phrases_du_seul() -> void:
	var D: Node = root.get_node("Donnees")
	var moi: Dictionary = E.membres[0]
	var sources: Array = D.besoins.duplicate()
	for type in D.climat:
		if D.climat[type] is Dictionary:
			sources.append(D.climat[type])
			sources.append(D.climat[type].get("degats", {}))
	var vues := 0
	for s in sources:
		for cle in s:
			if s[cle] is String and str(cle).begins_with("message") and "%s" in s[cle]:
				vues += 1
				verifier(E.phrase_membre(s, cle, moi).begins_with("Tu "), "seul : « %s »" % E.phrase_membre(s, cle, moi))
				E.membres.append(moi)
				verifier(E.phrase_membre(s, cle, moi).begins_with(str(moi["nom"])), "à deux : « %s »" % E.phrase_membre(s, cle, moi))
				E.membres.pop_back()
	verifier(vues >= 6, "soif, faim, sommeil, chaleur, froid et gel vérifiés (%d)" % vues)


## La tribu est prévenue de plus en plus gravement, à temps, sans être harcelée.
func _avertissements() -> void:
	var alertes: Array = []
	var noter := func(_id, t): alertes.append([E.temps_jeu, t])
	E.nouvelle_partie(7)
	E.alerte.connect(noter)
	E.fixer_tribu()
	verifier(alertes.size() == 1 and "vivres" in alertes[0][1], "au feu de la tribu, on apprend que les vivres se comptent ensemble %s" % [alertes])
	alertes.clear()
	E.eau_accessible = true
	E.ajouter({"baies": 1})
	for k in 5:
		E._process(1.0)
	verifier(alertes.size() == 1 and "demain" in alertes[0][1], "vivres trop courts : dit tout de suite, une fois %s" % [alertes])
	E.inventaire.clear()
	for k in 5:
		E._process(1.0)
	verifier(alertes.size() == 2 and "Plus rien" in alertes[1][1], "plus rien à manger : dit aussitôt")
	while E.vivant and E.etat_tribu > 0.0:
		E._process(1.0)
	for k in 2:
		E._process(1.0)
	var fatal: float = alertes[-1][0]
	_phrases_du_seul()
	verifier("à l'aube" in alertes[-1][1], "à zéro : la mort à l'aube est annoncée")
	verifier(E.membres.size() == 1 and "tu mourras" in alertes[-1][1], "seul survivant : on lui parle à lui (%s)" % alertes[-1][1])
	while E.vivant:
		E._process(1.0)
	verifier(E.temps_jeu - alertes[1][0] > 300.0 and E.temps_jeu > fatal, "du premier « plus rien » à la mort : %.0f s pour réagir" % (E.temps_jeu - alertes[1][0]))
	verifier(alertes.size() < 20, "pas de harcèlement (%d phrases)" % alertes.size())
	E.alerte.disconnect(noter)


## Dans la vraie partie : celui qu'on joue meurt, une fenêtre dit qui, de quoi, et qui on joue ; un
## autre meurt, une phrase le dit ; le dernier, c'est la défaite.
func _deces() -> void:
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_manque.json"
	E.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	for k in 4:
		await process_frame
	await p.nouvelle_partie(7)
	for k in 4:
		await process_frame
	p.hud.fermer_panneau()
	E.ajouter_membre(25.0)
	E.ajouter_membre(25.0)
	await process_frame
	var textes := func() -> String:
		return " | ".join(p.hud._panneau.find_children("*", "Label", true, false).map(func(l): return l.text)) if p.hud._panneau else ""
	var mort := func(qui) -> String: return "est morte" if int(qui["variante"]) == 2 else "est mort"
	# un compagnon
	var c: Dictionary = E.membres[2]
	c["besoins"]["nourriture"] = 0.0
	c["besoins"]["sante"] = 0.0
	E._usure(c, 0.1)
	verifier(p.hud._panneau == null and p.hud._phrase.visible and "%s est mort" % c["nom"] in p.hud._phrase.text, "un compagnon meurt : « %s »" % p.hud._phrase.text)
	# en vitesse rapide, on a le même temps pour lire ; une fenêtre ouverte ne la fait pas perdre
	Engine.time_scale = 4.0
	E.alerter(0, "Essai d'une seconde alerte.")
	await create_timer(1.6, true, false, true).timeout
	verifier(p.hud._phrase.visible and str(c["nom"]) in p.hud._phrase.text, "en ×4, la mort se lit encore après une seconde et demie")
	p.hud.basculer("tribu")
	await process_frame
	await process_frame
	verifier(not p.hud._phrase.visible, "une fenêtre s'ouvre : la phrase s'efface")
	p.hud.fermer_panneau()
	await process_frame
	await process_frame
	verifier(p.hud._phrase.visible and str(c["nom"]) in p.hud._phrase.text, "la fenêtre fermée, la mort se redit")
	await create_timer(4.5, true, false, true).timeout
	verifier(p.hud._phrase.visible and "Essai" in p.hud._phrase.text, "puis l'alerte suivante : « %s »" % p.hud._phrase.text)
	p.hud._alertes.clear()
	Engine.time_scale = 1.0
	# celui qu'on joue
	var m: Dictionary = E.membre(p.humain.membre_id)
	m["besoins"]["eau"] = 0.0
	m["besoins"]["sante"] = 0.0
	E._usure(m, 0.1)
	var t: String = textes.call()
	var suivant: Dictionary = E.membre(p.humain.membre_id)
	verifier(p.hud._panneau_nom == "deuil" and "%s %s de soif" % [m["nom"], mort.call(m)] in t and "Tu joues maintenant %s" % suivant["nom"] in t, "celui qu'on joue meurt : %s" % t)
	verifier(paused, "le jeu attend qu'on ait lu")
	p.hud.fermer_panneau()
	suivant["besoins"]["eau"] = 0.0
	suivant["besoins"]["sante"] = 0.0
	E._usure(suivant, 0.1)
	verifier(p.hud._panneau_nom == "defaite", "le dernier meurt : la défaite")
	verifier("%s, dernier membre de la tribu, %s de soif." % [suivant["nom"], mort.call(suivant)] in textes.call(), "il y a eu une tribu : %s" % textes.call())
	p.hud.fermer_panneau()
	# l'accord, au féminin comme au masculin, quelle que soit la cause
	for v in [0, 1, 2]:
		await p.nouvelle_partie(7)
		E.membres[0]["variante"] = v
		E.blesser(int(E.membres[0]["id"]), 1000.0, "un ours")
		verifier(E.dernier_deces["fin"] == ("a été tuée par un ours" if v == 2 else "a été tué par un ours"), "variante %d : « %s »" % [v, E.dernier_deces["fin"]])
		p.hud.fermer_panneau()
	# seul depuis le début : pas un mot d'une tribu qui n'a jamais existé
	await p.nouvelle_partie(7)
	await process_frame
	p.hud.fermer_panneau()
	var seul: Dictionary = E.membres[0]
	seul["variante"] = 2
	seul["besoins"]["eau"] = 0.0
	seul["besoins"]["sante"] = 0.0
	E._usure(seul, 0.1)
	var fin: String = textes.call()
	verifier(p.hud._panneau_nom == "defaite" and "%s %s de soif, sans avoir fondé de tribu." % [seul["nom"], mort.call(seul)] in fin and not "dernier membre" in fin and not "lignée" in fin, "mort seul : %s" % fin)
	p.hud.fermer_panneau()
	E.effacer_sauvegarde()


func _initialize() -> void:
	E = root.get_node("Etat")
	await process_frame
	E.message.connect(func(t): dits.append(t))
	var durees := {}
	for id in ["eau", "nourriture"]:
		E.nouvelle_partie(7)
		dits.clear()
		var m: Dictionary = E.membres[0]
		avancer(m, 20.0, [id])
		var s: float = m["besoins"]["sante"]
		verifier(s < 95.0 and s > 50.0, "%s à zéro : la vie baisse, avec le temps de réagir (%.0f après 20 s)" % [id, s])
		verifier(E.manques(m) == [id], "le manque de %s est montré" % id)
		verifier(dits.filter(func(t): return str(t).begins_with("Tu meurs de")).size() == 1, "et dit une seule fois")
		E.rechauffe_membres[int(m["id"])] = {"besoin": "sante", "par_s": 0.8}
		avancer(m, 5.0, [id])
		verifier(m["besoins"]["sante"] < s, "le feu ne nourrit pas : la vie baisse encore")
		E.rechauffe_membres.clear()
		s = m["besoins"]["sante"]
		avancer(m, 10.0, [])
		verifier(m["besoins"]["sante"] > s and E.manques(m).is_empty(), "comblé : la vie remonte")
		m["besoins"]["sante"] = 100.0
		var fins: Array = []
		var noter := func(f): fins.append(f)
		E.mort.connect(noter)
		durees[id] = avancer(m, 1000.0, [id])
		E.mort.disconnect(noter)
		verifier(fins == [str(root.get_node("Donnees").besoin(id)["mort"]).format({"e": "e" if int(m["variante"]) == 2 else ""})], "sans rien faire : %s (%.0f s)" % [fins, durees[id]])
	verifier(durees["eau"] >= 60.0 and durees["eau"] < durees["nourriture"], "la soif tue plus vite que la faim")

	# au feu de la tribu
	var t: Dictionary = E._tribu()
	var jour := float(t["duree_jour_s"])
	var pertes := {}
	for id in ["eau", "nourriture"]:
		E.nouvelle_partie(7)
		E.fixer_tribu()
		E.eau_accessible = id != "eau"
		if id == "eau":
			E.ajouter({"baies": 50})
		var e0: float = E.etat_tribu
		for k in 60:
			E._process(1.0)
		pertes[id] = e0 - E.etat_tribu
		verifier(pertes[id] > 3.0 and E.manques_tribu() == [id], "tribu sans %s : son état baisse avant l'aube (-%.1f en 1 min)" % [id, pertes[id]])
		if id == "nourriture":
			while E.jour == 0:
				E._process(1.0)
			verifier(absf(e0 - E.etat_tribu - float(t["perte_manque_total"])) < 1.0, "l'aube ne compte pas le manque deux fois (-%.0f)" % (e0 - E.etat_tribu))
			E.ajouter({"baies": 1})
			var e1: float = E.etat_tribu
			E._process(1.0)
			verifier(E.etat_tribu == e1, "des vivres au sac : la chute s'arrête")
	verifier(pertes["eau"] > pertes["nourriture"], "la soif use la tribu plus vite que la faim")
	E.eau_accessible = false
	E.camp_effets = {"eau_potable": true}
	verifier(not "eau" in E.manques_tribu(), "un puits au camp suffit")
	await _avertissements()
	await _deces()
	print("%s : %d échec(s)" % ["RÉUSSI" if echecs == 0 else "ÉCHOUÉ", echecs])
	quit(1 if echecs else 0)
