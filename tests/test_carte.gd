extends SceneTree
## Carte vue de dessus : la graine donne toujours la même carte, le départ est sur la terre ferme
## près de l'eau douce, le personnage marche (clavier simulé par une cible), ne traverse pas
## l'eau, ramasse, boit au bord de l'eau, et l'atelier fabrique (feu de camp posé sur la carte).
## Les étapes se comptent en temps de jeu, jamais en images : sans affichage, une machine libre en fait
## bien plus de 60 par seconde, et le personnage n'était pas encore arrivé (ou se trouvait au milieu du
## gué, où l'on ne pose pas de feu). Rejouer à une autre cadence : --fixed-fps 144.
## Usage : godot --headless --path . -s tests/test_carte.gd

var _partie: Node
var _n := 0
var _ok := true
var _etape := 0
var _t := 0.0                  # temps de jeu écoulé (s)
var _t0 := 0.0
var _x0 := 0.0


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


func _attendu(s: float) -> bool:
	return _t - _t0 >= s


func _process(delta: float) -> bool:
	_n += 1
	_t += delta
	if _t > 90.0:
		print("ÉCHEC délai dépassé à l'étape %d" % _etape)
		print("ÉCHOUÉ")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 8:
		_partie.hud.fermer_panneau()
		var k: Node = _partie.monde
		# reproductibilité
		var a: Dictionary = k.gen.morceau(1, -2)
		var neuf = load("res://scripts/generateur_carte.gd").new(7)
		neuf.depart = k.gen.depart       # gardé avec la partie : ce qui pousse autour de la grotte en dépend
		var b: Dictionary = neuf.morceau(1, -2)
		verifier(a["terrains"] == b["terrains"] and a["objets"].size() == b["objets"].size(), "même graine, même morceau de carte")
		var c: Dictionary = load("res://scripts/generateur_carte.gd").new(8).morceau(1, -2)
		verifier(c["terrains"] != a["terrains"], "autre graine, autre carte")
		var h: Node2D = _partie.humain
		verifier(k.eau_a(h.position) == 0, "départ sur la terre ferme")
		verifier(not k.eau_proche(h.position, 10 * 16.0 + 24).is_empty(), "eau à proximité du départ")
		# tous les biomes de la carte existent dans la configuration
		var vus := {}
		for j in range(-60, 60, 3):
			for i in range(-60, 60, 3):
				vus[k.gen.sommet_brut(i, j)[1]] = true
		print("biomes autour du départ : ", vus.keys())
		# faune : hardes groupées et dans leur biome, solitaires seuls, rien dans un biome trop petit
		var gen = load("res://scripts/generateur_carte.gd").new(7)
		var hardes := 0
		var seuls := 0
		var hors := 0
		var trop_pres := 0
		var petit := 0
		for my in range(-3, 4):
			for mx in range(-3, 4):
				var mo: Dictionary = gen.morceau(mx, my)
				var par_harde := {}
				for o in mo["objets"]:
					if not o.has("biome"):
						continue
					var s: Array = gen.sommet_brut(roundi(o["pos"].x / 16.0), roundi(o["pos"].y / 16.0))
					if s[1] != o["biome"]:
						hors += 1
					var tr: Dictionary = root.get_node("Donnees").objets[o["id"]]["comportement"].get("troupeau", {})
					var rayon: int = 10 if not tr.is_empty() else 5
					if gen.part_du_biome(o["pos"], o["biome"], rayon) < 0.8:
						petit += 1
					if o.has("troupeau"):
						par_harde.get_or_add(o["troupeau"], []).append(o["pos"])
					else:
						seuls += 1
						for q in mo["objets"]:
							if q != o and q.get("id") == o["id"] and not q.has("troupeau") and q["pos"].distance_to(o["pos"]) < 140.0:
								trop_pres += 1
				for t in par_harde:
					hardes += 1
					var cg := Vector2.ZERO
					for p in par_harde[t]:
						cg += p
					cg /= par_harde[t].size()
					for p in par_harde[t]:
						if p.distance_to(cg) > 120.0:
							hors += 1
		print("faune : %d hardes, %d bêtes seules" % [hardes, seuls])
		verifier(hardes > 0 and seuls > 0, "il y a des hardes et des bêtes seules")
		verifier(hors == 0, "chaque bête est dans son biome et près de sa harde (%d écarts)" % hors)
		verifier(trop_pres == 0, "les solitaires vivent seuls (%d trop proches)" % trop_pres)
		verifier(petit == 0, "pas de bête dans un biome trop petit (%d)" % petit)
		# grands fleuves : infranchissables ; petites rivières : à gué
		var fleuve := false
		var gue := false
		for j in range(-300, 300, 2):
			for i in range(-300, 300, 2):
				var s2: Array = gen.sommet_brut(i, j)
				if s2[2] == "fleuve":
					fleuve = true
				elif s2[2] == "riviere":
					gue = true
			if fleuve and gue:
				break
		verifier(fleuve and gue, "la carte a de grands fleuves et de petites rivières")
		# marche vers un point libre
		_t0 = _t
		h.aller_vers(h.position + Vector2(30, 20))
		_etape = 1
	if _etape == 1 and _attendu(2.0):
		var h: Node2D = _partie.humain
		verifier(str(h.sprite.animation).begins_with("idle"), "le personnage s'arrête à destination ou sur un obstacle")
		# vers l'eau : il s'arrête au bord
		var eau: Dictionary = _partie.monde.eau_proche(h.position, 400.0)
		verifier(not eau.is_empty(), "de l'eau en vue")
		if not eau.is_empty():
			h.aller_vers(eau["pos"] + (eau["pos"] - h.position).normalized() * 60.0)
		_t0 = _t
		_etape = 2
	# il marche jusqu'à ce qu'il s'arrête de lui-même (12 s au plus)
	if _etape == 2 and (_attendu(12.0) or _attendu(0.5) and is_nan(_partie.humain.cible.x)):
		var h: Node2D = _partie.humain
		verifier(not _partie.monde.eau_bloque(h.position), "on ne marche pas sur un lac ni sur la mer")
		# au bord de l'eau, sans autre objet à portée, l'action proposée est de boire
		var o: Node = _partie.monde.objet_proche(h.position + Vector2(0, 0), h.portee)
		verifier(o != null, "au bord de l'eau, une action est proposée (%s)" % [o.def["id"] if o else "rien"])
		var e: Dictionary = _partie.monde.eau_proche(h.position, h.portee + 10.0)
		verifier(not e.is_empty(), "l'eau est à portée de main")
		var touche: Node = _partie.monde.objet_sous(e["pos"]) if not e.is_empty() else null
		verifier(touche != null and touche.def["id"] in ["point_eau", "eau_mer"] or touche != null and touche.def.get("plan") == "jeu", "toucher l'eau propose de boire")
		# ramasser : des branches posées à côté
		etat.inventaire.clear()
		var br: Node = _partie.monde.placer_objet("branches_sol", h.position + Vector2(6, 0))
		_partie.agir_sur(br)
		_t0 = _t
		_etape = 3
	if _etape == 3 and _attendu(2.0):
		verifier(etat.quantite("bois") >= 1, "branches ramassées : bois au sac")
		etat.ajouter({"bois": 3, "allume_feu": 1, "kit_allumage": 1})
		# allumer un feu passe par la taille du silex (toute recette dépend d'un savoir)
		root.get_node("Technologies").etats["taille_silex"]["etat"] = "en_apprentissage"
		var r: Dictionary = _partie.combiner({"bois": 3, "allume_feu": 1}, true)
		verifier(r["resultat"] == "reussi", "atelier : bois + allume-feu (kit au sac) = feu (%s)" % r["resultat"])
		# _point_de_pose cherche jusqu'à 3 écarts (42 px) quand le pied du personnage est encombré
		verifier(_partie.monde.objet_place_proche("feu_camp", _partie.humain.position, 48.0) != null, "le feu est posé sur la carte")
		_partie.sauvegarder()
		verifier(not etat.lire_sauvegarde().is_empty(), "sauvegarde de la carte écrite")
		etat.effacer_sauvegarde()
		# manette virtuelle : poussée vers la droite, le personnage avance vers la droite
		var j: Control = _partie.joystick
		verifier(j != null, "manette virtuelle créée")
		j._montre = true
		j._viser(j._centre + Vector2(j._rayon, 0))
		_x0 = _partie.humain.position.x
		_t0 = _t
		_etape = 4
	if _etape == 4 and _attendu(0.5):
		var j: Control = _partie.joystick
		verifier(_partie.humain.position.x > _x0 + 2.0 or _partie.monde.eau_bloque(_partie.humain.position + Vector2(6, 0)) \
			or not _partie.monde.libre(_partie.humain.position + Vector2(6, 0), 4.0, _partie.humain), "la manette fait marcher le personnage")
		j._relacher()
		print("RÉUSSI" if _ok else "ÉCHOUÉ")
		quit(0 if _ok else 1)
	return false
