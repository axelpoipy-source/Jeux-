extends SceneTree
## Savoirs qui dépendent du monde, sur la carte vue de dessus (audit de cohérence du 18/12) :
## poissons à pêcher, grottes à explorer, bords d'eau qui éclairent pont et bateaux, pont jeté sur
## un grand fleuve, navigation en radeau, filon de cuivre loin du départ.
## Usage : godot --headless --path . -s tests/test_savoirs_carte.gd

var _partie: Node
var _n := 0
var _ok := true
var _vus := {}


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte_test.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		_ok = false


## Premier point (en spirale autour de p) où la condition est vraie.
func _chercher(p: Vector2, cond: Callable, pas := 8.0, rmax := 400) -> Vector2:
	for r in range(1, rmax):
		for a in 32:
			var q := p + Vector2.RIGHT.rotated(TAU * a / 32.0) * r * pas
			if cond.call(q):
				return q
	return Vector2(INF, INF)


func _objet(k: Node, prefixe: String) -> Node:
	for o in k._tous():
		if "def" in o and str(o.def.get("id", "")).begins_with(prefixe):
			return o
	return null


func _process(_delta: float) -> bool:
	_n += 1
	if _n > 3000:
		print("ÉCHOUÉ (délai)")
		quit(1)
		return true
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	if _n == 3:
		etat.evenement.connect(func(id): _vus[id] = true)
		_partie.nouvelle_partie(7)
	if _n != 8:
		return false
	_partie.hud.fermer_panneau()
	var k: Node = _partie.monde
	var h: Node2D = _partie.humain
	var gen = load("res://scripts/generateur_carte.gd").new(7)
	var depart: Vector2 = h.position
	# --- poissons : dans l'eau, espèce selon le milieu
	var poissons := 0
	var hors_eau := 0
	var mer_ok := true
	for my in range(-3, 4):
		for mx in range(-3, 4):
			for o in gen.morceau(mx, my)["objets"]:
				if not donnees.objets.get(o["id"], {}).has("aquatique"):
					continue
				poissons += 1
				var s: Array = gen.sommet_brut(floori(o["pos"].x / 16.0), floori(o["pos"].y / 16.0))
				if s[2] == "":
					hors_eau += 1
				if s[2] == "mer" and not (o["id"] in ["poisson_bar", "poisson_maquereau", "poisson_dorade"]):
					mer_ok = false
	print("poissons autour du départ : %d" % poissons)
	verifier(poissons > 10, "des poissons dans les eaux autour du départ")
	verifier(hors_eau <= poissons / 10, "les poissons sont dans l'eau (%d hors)" % hors_eau)
	verifier(mer_ok, "poissons de mer en mer")
	# --- pêche : harpon en main, savoir en apprentissage
	var tech = root.get_node("Technologies")
	tech.etats["peche"]["etat"] = "en_apprentissage"
	etat.ajouter({"harpon": 1})
	etat.equiper("harpon")
	var poisson: Node = _objet(k, "poisson")
	verifier(poisson != null, "un poisson nage près du départ")
	if poisson:
		var avant: int = etat.quantite("poisson_cru")
		poisson.agir(etat.membres[0]["id"])
		verifier(etat.quantite("poisson_cru") > avant and _vus.has("poisson_peche"), "on pêche le poisson au harpon")
	# --- bord d'un lac ou de la mer : l'idée d'un bateau vient
	var lac := _chercher(depart, func(q): return k.eau_a(q) == 1 or k.eau_a(q) == 2)
	verifier(lac.x != INF, "un lac ou la mer près du départ")
	k.suivre(lac, true)
	var rive := _chercher(lac, func(q): return k.eau_a(q) == 0 and k.libre(q, 4.0, h), 4.0, 60)
	h.position = rive
	for n in 10:      # la rive peut être de biais : il insiste
		h._marcher((lac - h.position).normalized(), 0.1)
	verifier(_vus.has("bord_lac") or _vus.has("bord_mer"), "buter sur le lac ou la mer éclaire les bateaux")
	# --- navigation : avec un radeau, on avance sur le lac
	if k.eau_a(lac) == 1:
		verifier(not k.libre(lac, 4.0, h), "sans embarcation, le lac arrête la marche")
		etat.ajouter({"radeau": 1})
		verifier(not k.libre(lac, 4.0, h), "un radeau sans pagaie ne quitte pas la rive")
		k._bords_signales.clear()
		h.position = rive
		for n in 10:
			h._marcher((lac - h.position).normalized(), 0.1)
		verifier(_vus.has("sans_pagaie"), "buter sur l'eau avec un radeau sans pagaie le fait remarquer")
		var rec := {}
		for r in donnees.recettes:
			if r.get("id", "") == "tailler_pagaie":
				rec = r
		verifier(rec.get("produit", {}).has("pagaie") and rec.get("requiert", {}).get("technologie", "") == "radeau", "la pagaie se taille avec le savoir du radeau")
		etat.ajouter({"pagaie": 1})
		# un peu au large : un arbre de la rive peut déborder sur le premier point d'eau
		var au_large := func(q): return range(8).all(func(a): return k.eau_a(q + Vector2.RIGHT.rotated(TAU * a / 8.0) * 24.0) == 1)
		lac = _chercher(lac, au_large)
		verifier(k.libre(lac, 4.0, h), "avec un radeau et une pagaie, on navigue sur le lac")
		h.position = lac
		var d: Node = h.get_node_or_null("DansLEau")
		verifier(d != null, "le personnage porte son radeau")
		if d:
			d._process(0.05)
			verifier(d.bateau == "radeau", "sur le lac, le personnage est sur son radeau")
			h._marcher(Vector2.RIGHT, 0.05)
			verifier(h.sprite.animation == "ramer", "sur le radeau, il avance à genoux en ramant (anim %s)" % h.sprite.animation)
			verifier(h._nom_repos() == "ramer_repos", "arrêté sur l'eau, il reste à genoux la pagaie en main")
			# la coque est en deux couches : l'une derrière lui, le bord proche devant ses jambes (24/12)
			verifier(d._coque.type == "radeau" and d._bord.type == "radeau" and d._coque.z_index < 0 and d._bord.z_index > 0, "il est assis dans l'embarcation, pas posé dessus")
			h.position += Vector2(4, 0)
			d._process(0.05)
			verifier(not d._sillage.is_empty(), "l'embarcation laisse un sillage")
			etat.ajouter({"voile": 1})
			d._process(0.05)
			h._marcher(Vector2.RIGHT, 0.05)
			verifier(d._coque.voile and h.sprite.animation == "ramer_repos", "la voile hissée, il tient la barre au lieu de ramer (anim %s)" % h.sprite.animation)
			etat.retirer({"voile": 1})
			d._process(0.05)
			# une recrue qui suit le meneur rame elle aussi, à genoux (18/12)
			var id_r: int = etat.ajouter_membre(-1, 1)
			var r: Node2D = _partie.humains.get(id_r)
			verifier(r != null, "une recrue rejoint la tribu")
			if r:
				r.position = lac
				k._pieds_dans_l_eau(r)
				var dr: Node = r.get_node_or_null("DansLEau")
				if dr:
					dr._process(0.05)
				r._marcher(Vector2.RIGHT, 0.05)
				verifier(r.sprite.animation == "ramer", "la recrue rame aussi, à genoux (anim %s)" % r.sprite.animation)
				verifier(r._nom_repos() == "ramer_repos", "arrêtée sur l'eau, la recrue reste à genoux")
		etat.retirer({"pagaie": 1})
	# --- grand fleuve : on jette un pont
	var fleuve := _chercher(depart, func(q): return k.eau_a(q) == 4, 16.0, 300)
	verifier(fleuve.x != INF, "un grand fleuve sur la carte")
	if fleuve.x != INF:
		k.suivre(fleuve, true)
		var berge := Vector2(INF, INF)
		for r in range(1, 40):
			for a in 32:
				var q := fleuve + Vector2.RIGHT.rotated(TAU * a / 32.0) * r * 4.0
				if k.eau_a(q) == 0 and load("res://scripts/pont.gd").franchir(k, q).has("a"):
					berge = q
					break
			if berge.x != INF:
				break
		verifier(berge.x != INF, "une berge d'où jeter un pont")
		if berge.x != INF:
			var tr: Dictionary = load("res://scripts/pont.gd").franchir(k, berge)
			var t: Array = [tr["a"], tr["b"]]
			var milieu: Vector2 = (t[0] + t[1]) * 0.5
			verifier(k.eau_bloque(milieu) and not k.libre(milieu, 4.0, h), "sans pont, le fleuve arrête la marche")
			k.poser_pont(t[0], t[1])
			verifier(k.libre(milieu, 4.0, h), "sur le pont, on passe le fleuve")
	# --- grotte : vue de dessus, on l'explore
	var g_grotte: Dictionary = {}
	var g_cuivre: Dictionary = {}
	for g in donnees.carte["rencontres"]["groupes"]:
		if g["id"] == "grottes":
			g_grotte = g
		elif g["id"] == "filon_cuivre":
			g_cuivre = g
	var grotte_pos := Vector2(INF, INF)
	var cuivre_pos := Vector2(INF, INF)
	var elus := []
	for my in range(-30, 31):
		for mx in range(-30, 31):
			if gen.morceau_elu(g_grotte, mx, my) or gen.morceau_elu(g_cuivre, mx, my):
				elus.append(Vector2i(mx, my))
	elus.sort_custom(func(a, b): return Vector2(a).length() < Vector2(b).length())
	for m in elus:
		if grotte_pos.x != INF and cuivre_pos.x != INF:
			break
		for o in gen.morceau(m.x, m.y)["objets"]:
			if o["id"] == "grotte" and grotte_pos.x == INF:
				grotte_pos = o["pos"]
			if o["id"] in ["flanc_cuivre", "galerie_malachite", "fosse_malachite"] and cuivre_pos.x == INF:
				cuivre_pos = o["pos"]
	print("grotte à %.0f px du départ, filon de cuivre à %.0f px" % [grotte_pos.distance_to(depart), cuivre_pos.distance_to(depart)])
	verifier(grotte_pos.x != INF, "une grotte sur la carte")
	verifier(cuivre_pos.x != INF and cuivre_pos.distance_to(depart) > 6 * 384 * 0.9, "un filon de cuivre, loin du départ")
	if grotte_pos.x != INF:
		k.suivre(grotte_pos, true)
		var gr: Node = k.objet_id_proche("grotte", grotte_pos, 4.0)
		verifier(gr != null and str(gr.def["sprite"]["feuille"]).contains("carte/grotte_") and gr.def["sprite"]["cadre"] == root.get_node("Donnees").carte["apparence_carte"]["grotte"]["cadre"],
			"la grotte a son image vue de dessus")
		if gr:
			gr.agir(etat.membres[0]["id"])
			verifier(_vus.has("grotte_exploree"), "explorer la grotte (peinture pariétale)")
	if cuivre_pos.x != INF:
		k.suivre(cuivre_pos, true)
		var fc: Node = null                  # caché sous la terre tant que la poterie n'est pas maîtrisée
		for o in k._tous():
			if "gisement" in o and o.def["id"] in ["flanc_cuivre", "galerie_malachite", "fosse_malachite"] and o.position.distance_to(cuivre_pos) < 4.0:
				fc = o
		verifier(fc != null and fc.gisement.get("minerai", "") == "malachite", "le filon porte de la malachite")
	# --- animaux désynchronisés : une harde ne broute pas d'un même geste
	k.suivre(depart, true)
	var images := {}
	var cadences := {}
	for o in k._tous():
		if "troupeau" in o and not o.troupeau.is_empty() and o.sprite:
			images[o.sprite.frame] = true
			cadences[snappedf(o.sprite.speed_scale, 0.01)] = true
	verifier(images.size() > 1 and cadences.size() > 1, "les bêtes d'une harde ne bougent pas en même temps")
	# --- os au sol, à ramasser
	var os_vus := 0
	for my in range(-3, 4):
		for mx in range(-3, 4):
			for o in gen.morceau(mx, my)["objets"]:
				if str(o["id"]).begins_with("carcasse"):
					os_vus += 1
				verifier(o["id"] != "os_blanchi", "pas d'os décoratif impossible à ramasser") if o["id"] == "os_blanchi" else null
	verifier(os_vus > 0, "des carcasses de bêtes mortes autour du départ (%d)" % os_vus)
	var un_os: Node = null
	for o in k._tous():
		if "def" in o and o.def.get("categorie", "") == "carcasse":
			un_os = o
			break
	if un_os:
		var avant_os: int = etat.quantite("os")
		un_os.agir(etat.membres[0]["id"])
		verifier(etat.quantite("os") > avant_os, "on récupère les os de la carcasse")
	# --- rochers : tous se cassent ; sans outil, l'icône du percuteur se montre
	var roc: Node = null
	for o in k._tous():
		if "def" in o and o.def.get("categorie", "") == "rocher" and o.def.has("minage"):
			roc = o
			break
	verifier(roc != null and roc.def.get("action", "") == "miner", "les rochers du décor se cassent")
	if roc:
		etat.equipement.clear()
		verifier(roc.outil_manquant() == "percuteur", "sans outil, le rocher montre le percuteur")
		etat.ajouter({"percuteur": 1})
		etat.equiper("percuteur")
		verifier(roc.outil_manquant() == "", "percuteur en main : plus d'icône")
		var hc = load("res://scripts/heros_carte.gd")
		verifier(hc.anim_geste(roc.def) == "miner_percuteur", "on frappe le rocher avec le galet percuteur, pas une pioche")
	etat.effacer_sauvegarde()
	print("RÉUSSI" if _ok else "ÉCHOUÉ")
	quit(0 if _ok else 1)
	return true
