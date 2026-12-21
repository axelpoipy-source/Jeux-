extends SceneTree
## Le jeu reste fluide quand la tribu grandit et que la partie dure (Axel, 21/12 : « plus de 10 min
## et 4 villageois », l'image saccadait). On vérifie que les recherches allégées trouvent la même
## chose qu'un parcours complet de la carte, et que la sauvegarde ne grossit pas en marchant.
## Usage : godot --headless --path . -s tests/test_fluidite_tribu.gd

var p: Node
var E: Node
var echecs := 0


func _initialize() -> void:
	E = root.get_node("Etat")
	p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	_lancer()


func verifier(ok: bool, quoi: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + quoi)
	if not ok:
		echecs += 1


func _lancer() -> void:
	for i in 3:
		await process_frame
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_test_fluidite.json"
	E.effacer_sauvegarde()
	await p.nouvelle_partie(21)
	for i in 5:
		await process_frame
	var k: Node = p.monde
	var h: Node2D = p.humain
	while E.membres.size() < 5:
		var id: int = E.ajouter_membre(20.0)
		if not p.humains.has(id):
			p._creer_humain(id, h.position + Vector2(8, 6) * E.membres.size())
	verifier(p.humains.size() == 5, "une tribu de cinq sur la carte")

	# --- autour() : la même chose qu'un parcours complet
	var pareil := true
	for q in [h.position, h.position + Vector2(180, -90), h.position + Vector2(-400, 300)]:
		for r in [30.0, 280.0, 520.0]:
			var attendu := {}
			for o in k._tous():
				if is_instance_valid(o) and "cle" in o and q.distance_to(o.position) <= r + o.rayon_solide:
					attendu[o] = true
			var trouve: Array = k.autour(q, r)
			if trouve.size() != attendu.size() or not trouve.all(func(o): return attendu.has(o)):
				pareil = false
	verifier(pareil, "les objets proches sont les mêmes qu'en relisant toute la carte")

	# --- eau : trouvée, dans l'eau, et à peu près la plus proche
	var bon := true
	for i in 12:
		var q: Vector2 = h.position + Vector2.from_angle(i * 0.9) * 40.0 * i
		var e: Dictionary = k.eau_proche(q, 300.0)
		var vraie := INF
		for dy in range(-75, 76, 2):
			for dx in range(-75, 76, 2):
				var a := q + Vector2(dx, dy) * 4.0
				if a.distance_to(q) < minf(vraie, 300.0) and k.eau_a(a) != 0:
					vraie = a.distance_to(q)
		if e.is_empty():
			bon = bon and vraie > 280.0
		else:
			bon = bon and k.eau_a(e["pos"]) == e["type"] and q.distance_to(e["pos"]) <= vraie + 16.0
	verifier(bon, "un villageois qui a soif trouve toujours l'eau la plus proche")

	# --- abris : le feu réchauffe toujours, l'arbre en feu aussi
	var sans: Dictionary = k.abri_ici(h.position)
	var feu: Node = k.placer_objet("feu_camp", h.position + Vector2(10, 4))
	verifier(int(k.abri_ici(h.position).get("froid_retire", 0)) > 0, "le feu posé abrite du froid")
	k.retirer_objet(feu)
	await process_frame
	verifier(k.abri_ici(h.position) == sans, "le feu retiré n'abrite plus")
	var arbre: Node = null
	for o in k._tous():
		if "cle" in o and o.def.get("categorie", "") == "arbre" and not o.epuise:
			arbre = o
			break
	arbre.embraser(root.get_node("Donnees").flammes["incendie_arbre"])
	verifier(k._abris().has(arbre), "l'arbre en feu compte parmi ce qui réchauffe")

	# --- la sauvegarde ne garde que ce qui a changé
	var touche: Node = null
	for o in k._tous():
		if "cle" in o and o.cle != "" and not o.epuise and o.def.has("epuisement") and o != arbre:
			touche = o
			break
	var cle: String = touche.cle
	touche.usages = 1
	var depart: Vector2 = h.position
	for i in 10:
		h.position += Vector2(384, 0)
		k.suivre(h.position, true)
		await process_frame
	verifier(k.etats.has(cle), "l'objet entamé est retenu loin de lui")
	verifier(k.etats.size() < 40, "les objets intacts ne sont pas gardés (%d états)" % k.etats.size())
	h.position = depart
	k.suivre(depart, true)
	var retrouve := false
	for o in k._tous():
		if is_instance_valid(o) and "cle" in o and o.cle == cle:
			retrouve = o.usages == 1
	verifier(retrouve, "au retour, l'objet entamé l'est toujours")
	var d: Dictionary = k.vers_dict().duplicate(true)
	d["etats"]["vieux:1"] = {"usages": 0, "epuise": false, "repousse": 0.0, "restes": 0, "vie": -1.0}
	k.depuis_dict(d)
	verifier(not k.etats.has("vieux:1") and k.etats.has(cle), "une ancienne sauvegarde s'allège au chargement")

	E.effacer_sauvegarde()
	print("RÉUSSI" if echecs == 0 else "ÉCHOUÉ (%d)" % echecs)
	quit(0 if echecs == 0 else 1)
