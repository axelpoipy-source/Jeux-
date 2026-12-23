extends SceneTree
## Rencontres rares de la carte vue de dessus (demande d'Axel, 18/12) : petits groupes de nomades
## qui errent et campements abandonnés, rares, jamais au départ ; un nomade abordé rejoint la tribu
## et suit le meneur ; un campement fouillé donne ses restes et reste sur la carte.
## Usage : godot --headless --path . -s tests/test_rencontres_carte.gd

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _t0 := 0.0
var _s := 0.0             # temps de jeu écoulé : compter les images donnait moins de marche sur une machine rapide
var _nomade: Node = null
var _recrue: Node2D = null
var _p0 := Vector2.ZERO


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


## Le morceau élu le plus proche du départ où la rencontre a vraiment trouvé sa place (un morceau
## élu tout en eau ou en montagne reste vide).
func _elu_le_plus_proche(gen, g: Dictionary, prefixe: String) -> Vector2i:
	var elus := []
	for my in range(-30, 31):
		for mx in range(-30, 31):
			if gen.morceau_elu(g, mx, my):
				elus.append(Vector2i(mx, my))
	elus.sort_custom(func(a, b): return Vector2(a).length() < Vector2(b).length())
	for m in elus:
		for o in gen.morceau(m.x, m.y)["objets"]:
			if str(o["id"]).begins_with(prefixe):
				return m
	return Vector2i(9999, 9999)


func _process(delta: float) -> bool:
	_s += delta
	_n += 1
	if _s > 60.0:
		print("ÉCHEC délai dépassé à l'étape %d" % _etape)
		print("ÉCHOUÉ")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		var gen = load("res://scripts/generateur_carte.gd").new(7)
		var groupes: Array = donnees.carte["rencontres"]["groupes"]
		# rareté : sur 61 x 61 morceaux (environ 1,5 km de côté), quelques-uns seulement
		for g in groupes:
			if not (g["id"] in ["nomades", "campements"]):
				continue
			var elus := 0
			var trop_pres := 0
			var dmin := int(g.get("distance_depart_min_morceaux", 0))
			for my in range(-30, 31):
				for mx in range(-30, 31):
					if gen.morceau_elu(g, mx, my):
						elus += 1
						if absi(mx) < dmin and absi(my) < dmin:
							trop_pres += 1
			print("%s : %d morceaux élus sur 3721" % [g["id"], elus])
			verifier(elus >= 3 and elus <= 3721 / 50, "%s rares mais présents (%d)" % [g["id"], elus])
			verifier(trop_pres == 0, "%s : aucun près du départ" % g["id"])
		# un groupe de nomades : 2 à 4 membres d'une même bande, sur la terre ferme
		var gn: Dictionary = groupes[0]
		var m := _elu_le_plus_proche(gen, gn, "nomade")
		var mo: Dictionary = gen.morceau(m.x, m.y)
		var bande := []
		for o in mo["objets"]:
			if str(o["id"]).begins_with("nomade"):
				bande.append(o)
		print("nomades au morceau ", m, " : ", bande.size())
		if not bande.is_empty():
			var cle: String = bande[0].get("troupeau", "")
			var meme := true
			var sec := true
			for o in bande:
				meme = meme and o.get("troupeau", "") == cle
				var s: Array = gen.sommet_brut(roundi(o["pos"].x / 16.0), roundi(o["pos"].y / 16.0))
				sec = sec and s[2] == ""
			verifier(bande.size() >= 2 and bande.size() <= 4 and meme, "un petit groupe de nomades qui va ensemble")
			verifier(sec, "les nomades sont sur la terre ferme")
		# on va les voir : le monde se charge autour d'eux
		var k: Node = _partie.monde
		var p: Vector2 = bande[0]["pos"] if not bande.is_empty() else Vector2.ZERO
		k.suivre(p, true)
		_partie.humain.position = p + Vector2(0, 260)
		for o in k._tous():
			if "def" in o and o.def.get("recrue", false) and o.def.get("categorie", "") == "nomade":
				_nomade = o
				break
		verifier(_nomade != null, "un nomade adulte sur la carte")
		_p0 = _nomade.position if _nomade else Vector2.ZERO
		_t0 = _s
		_etape = 1
	if _etape == 1 and _s - _t0 >= 3.4:
		# ils errent : le groupe a bougé (ou s'est arrêté pour regarder le personnage)
		print("nomade déplacé de %.1f px" % _nomade.position.distance_to(_p0))
		verifier(_nomade.position.distance_to(_p0) > 3.0, "le groupe de nomades erre")
		_partie.humain.position = _nomade.position + Vector2(0, 30)
		var avant: int = etat.membres.size()
		for b in donnees.besoins:
			etat.membres[0]["besoins"][b["id"]] = 100.0
		_nomade.agir(etat.membres[0]["id"])
		verifier(etat.membres.size() == avant + 1, "le nomade abordé rejoint la tribu")
		verifier(not _nomade.visible, "il quitte son groupe")
		var nouveau: Dictionary = etat.membres[-1]
		verifier(int(nouveau["variante"]) == int(_nomade.def.get("variante_recrue", -1)), "la recrue garde son apparence")
		_recrue = _partie.humains.get(nouveau["id"])
		verifier(_recrue != null and _recrue.position.distance_to(_nomade.position) < 2.0, "la recrue apparaît là où était le nomade")
		# le meneur s'éloigne : la recrue le suit
		_partie.humain.aller_vers(_partie.humain.position + Vector2(80, 0))
		_t0 = _s
		_etape = 2
	if _etape == 2 and _s - _t0 >= 4.0:
		var d: float = _recrue.position.distance_to(_partie.humain.position)
		print("recrue à %.1f px du meneur" % d)
		verifier(d < 60.0, "la recrue suit celui qu'on dirige")
		# campement abandonné : on le fouille
		var gen = load("res://scripts/generateur_carte.gd").new(7)
		var gc: Dictionary = root.get_node("Donnees").carte["rencontres"]["groupes"][1]
		var m := _elu_le_plus_proche(gen, gc, "campement_abandonne")
		var camp_pos := Vector2(INF, INF)
		for o in gen.morceau(m.x, m.y)["objets"]:
			if str(o["id"]).begins_with("campement_abandonne"):
				camp_pos = o["pos"]
		verifier(camp_pos.x != INF, "un campement abandonné au morceau élu %s" % m)
		if camp_pos.x != INF:
			var k: Node = _partie.monde
			k.suivre(camp_pos, true)
			var camp: Node = null
			for o in k._tous():
				if "def" in o and o.def.get("categorie", "") == "campement_abandonne":
					camp = o
			verifier(camp != null and camp.est_interactif(), "le campement se fouille")
			if camp:
				var os_avant: int = etat.quantite("os")
				camp.agir(etat.membres[0]["id"])
				verifier(etat.quantite("os") > os_avant, "la fouille rapporte des restes")
				verifier(camp.visible and camp.epuise and not camp.est_interactif(), "fouillé, il reste sur la carte, vidé")
		etat.effacer_sauvegarde()
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false
