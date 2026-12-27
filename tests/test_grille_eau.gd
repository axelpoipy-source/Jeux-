extends SceneTree
## La grille d'eau (Axel, 27/12 : « ça doit être un bâtiment à part des remparts qui se relie avec le reste ») : une
## rivière à gué laisse un rempart ouvert, la grille le ferme, se raccorde, ne se plante que dans l'eau et se brise.
## Usage : godot --headless --path . -s tests/test_grille_eau.gd

var _echecs := 0
var _p: Node
var _n := 0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_grille.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _v(ok: bool, texte: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + texte)
	if not ok:
		_echecs += 1


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_p.nouvelle_partie(3)
	if _n == 10:
		_essais()
	return false


func _essais() -> void:
	var etat = root.get_node("Etat")
	var techno = root.get_node("Technologies")
	var carte: Node = _p.monde
	var en: Node = carte.enceinte
	for t in ["feu", "hutte", "torchis", "maison_torchis", "palissade"]:
		if techno.etats.has(t):
			techno.maitriser(t)
	_p.hud.fermer_panneau()
	paused = false
	var aide = load("res://tests/aide_gue.gd")
	var c: Vector2i = aide.gue(carte, _p.humain.position)
	_v(c != Vector2i.MAX, "une rivière à gué près du départ")
	if c == Vector2i.MAX:
		quit(1)
		return
	var feu: Node = aide.rempart(_p, c)
	en.a_jour()
	en.revoir()
	_v(not en.fermee, "sans grille, la rivière laisse l'enceinte ouverte")

	# elle ne tient que dans l'eau, la palissade que sur la terre
	var eau: Array = aide.trous(en, c)
	_v(not eau.is_empty() and eau.all(func(k): return en.posable(k, true, "grille_eau")["ok"]), "la grille se plante dans l'eau peu profonde")
	_v(eau.all(func(k): return not en.posable(k, true, "pieux")["ok"]), "la palissade, jamais")
	var sec: Vector2i = en.case_de(feu.position) + Vector2i(1, 2)
	_v(not en.posable(sec, true, "grille_eau")["ok"], "la grille ne tient pas sur la terre")

	# l'outil : la palissade dit ce qui manque, la grille se propose toute seule
	_p.humain.position = feu.position + Vector2(10, 20)
	_p.hud.trace.commencer("pieux")
	_p.hud.trace._changer()
	_v(_p.hud.trace._etat == "ouverte_eau", "la palissade dit qu'il faut une grille (%s)" % _p.hud.trace._etat)
	_p.hud.trace.arreter()
	_p.hud.trace.commencer("grille_eau")
	var t: Node = _p.hud.trace
	_v(not t.neuf.is_empty() and t.neuf.values().all(func(r): return r == "section"), "la grille est proposée d'elle-même, sans porte (%d)" % t.neuf.size())
	_v(t._etat == "fermee", "ce tracé ferme l'enceinte (%s)" % t._etat)
	_v(t.prix() == {"bois": 2 * t.neuf.size()}, "deux bois par morceau")
	var pose: Array = t.neuf.keys()
	t._toucher(en.centre_de(pose[0]))
	_v(t.neuf.values().all(func(r): return r == "section"), "un toucher n'y met pas de porte")
	t.valider()
	en.a_jour()
	_v(en.plans.size() == pose.size(), "elle devient un plan à monter")
	for k in en.plans.keys():
		carte.retirer_objet(en.plans[k]["o"])
	for k in pose:
		carte.placer_objet("grille_eau", en.centre_de(k))
		en.plantee(en.centre_de(k))
	en.a_jour()
	en.revoir()
	_v(en.fermee, "avec la grille, l'enceinte est fermée")
	_v(pose.any(func(k): return en.murs[k]["liens"].any(func(d): return en.a(k + d).get("famille", "") == "pieux")), "elle se raccorde à la palissade")
	_v(pose.all(func(k): return en.bloque(en.centre_de(k), 4.0, _p.humain)), "personne ne la traverse")
	_v(en.passages_d_eau("grille_eau", true).is_empty(), "il n'y a plus rien à barrer")

	# à la bataille : ses points de vie, et la brèche
	var combat = load("res://scripts/combat.gd")
	_v(combat.conf()["ouvrages"]["grille_eau"]["pv"] > 0, "elle a ses points de vie")
	en.abimer(pose[0], 0.3)
	_v(en.etat_de(en.murs[pose[0]]) == 2, "les coups se voient")
	carte.retirer_objet(en.murs[pose[pose.size() / 2]]["o"])
	en.a_jour()
	en.revoir()
	_v(not en.fermee, "brisée, elle rouvre le passage")

	var d: Dictionary = carte.vers_dict()
	_v(d["places"].filter(func(e): return e["id"] == "grille_eau").size() == pose.size() - 1, "elle est sauvegardée")

	# les villes voisines barrent aussi leurs rivières
	var viv: Node = carte.vivant
	etat.temps_jeu = 360.0 * 60.0
	viv._eveiller(0.0)
	for id in techno.etats:
		viv.maitrises[id] = 0.0
	viv.invalider()
	var remparts := 0
	var clos := 0
	var barres := 0
	for x in range(-2, 4):
		for y in range(-2, 4):
			var cle := "%d:%d" % [x, y]
			var s: Dictionary = viv.site(Vector2i(x, y))
			if s.is_empty():
				continue
			viv.batir(cle)
			var siens: Array = viv._construits.get(cle, {}).get("murs", [])
			if siens.is_empty():
				continue
			remparts += 1
			var ferme: bool = en.enclos_de(s["centre"], true)["ferme"]
			clos += int(ferme)
			barres += int(ferme and siens.any(func(o): return o.def["id"] == "voisin_grille_eau"))
	_v(barres >= 2 and clos >= remparts * 0.85, "%d remparts voisins sur %d sont fermés, dont %d par une grille" % [clos, remparts, barres])
	print("%d échec(s)" % _echecs)
	etat.effacer_sauvegarde()
	quit(1 if _echecs > 0 else 0)
