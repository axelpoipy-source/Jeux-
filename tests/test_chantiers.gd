extends SceneTree
## Chantiers montés pièce par pièce (demande d'Axel du 22/12) : chaque bâtiment posé en plan a une
## pièce par unité de ressource de son coût ; chaque dépôt change le dessin ; tout déposé redonne le
## bâtiment fini au pixel près ; rien ne tient en l'air sans ce qui le porte.
## Usage : godot --headless --path . -s tests/test_chantiers.gd

var _echecs := 0
var _n := 0
var _partie: Node


func _initialize() -> void:
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_test_chantiers.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func verifier(ok: bool, texte: String) -> void:
	print(("ok " if ok else "ÉCHEC ") + texte)
	if not ok:
		_echecs += 1


func _pixels(t: Texture2D) -> PackedByteArray:
	return t.get_image().get_data()


## Les pixels transparents gardent une couleur sans effet : ne comparer que ce qui se voit.
func _pareil(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.a - q.a) > 0.01 or (p.a > 0.0 and p != q):
				return false
	return true


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n < 8:
		return false
	var donnees = root.get_node("Donnees")
	var etat = root.get_node("Etat")
	var camp: Node = _partie.camp
	var nb := 0
	for r in donnees.recettes:
		if not r.has("chantier"):
			continue
		nb += 1
		var id: String = r["place_objet"]
		var compte := {}
		for q in camp.pieces(r):
			compte[q["ressource"]] = int(compte.get(q["ressource"], 0)) + 1
		var cout := {}
		for x in r["cout"]:
			cout[x] = int(r["cout"][x])
		if compte != cout:
			verifier(false, "%s : une pièce par ressource (pièces %s, coût %s) ; relancer outils/assets_chantiers.py" % [id, compte, cout])
			continue
		# chaque ressource posée se voit
		var d := {}
		var avant := _pixels(camp.texture_plan(r, d))
		var muettes := []
		for i in camp.pieces(r).size():
			var x: String = camp.pieces(r)[i]["ressource"]
			d[x] = int(d.get(x, 0)) + 1
			var apres := _pixels(camp.texture_plan(r, d))
			if apres == avant:
				muettes.append(i)
			avant = apres
		var fini: bool = _pareil(camp.texture_plan(r, cout).get_image(), camp._analyser(r)["image"])
		verifier(muettes.is_empty() and fini, "%s : %d pièces, toutes visibles, et le dessin fini est exact%s" \
			% [id, camp.pieces(r).size(), "" if muettes.is_empty() else " (invisibles : %s)" % str(muettes)])
	verifier(nb >= 41, "%d bâtiments vérifiés" % nb)
	# des feuilles sans perches attendent au pied, puis montent sur le toit
	var abri: Dictionary = camp.recette("construire_abri_branches")
	var m: Dictionary = camp.montage(abri, {"feuilles": 2})
	verifier(m["posees"].is_empty() and m["attente"].size() == 2, "des feuilles sans perches attendent en tas")
	m = camp.montage(abri, {"bois": 6, "feuilles": 2})
	verifier(m["posees"].size() == 8 and m["attente"].is_empty(), "les perches dressées, les feuilles couvrent le toit")
	# dépôt dans l'ordre du montage, et bâtiment fini pareil au plan
	etat.ajouter({"bois": 30, "pierre": 10, "os": 6, "peau": 6, "feuilles": 10})
	root.get_node("Technologies").etats["abri_branches"]["etat"] = "maitrisee"
	var pos: Vector2 = _partie.humain.position + Vector2(0, 40)
	var o: Node = camp.poser_chantier(abri, pos)
	verifier(o != null, "le plan de l'abri est posé")
	if o:
		camp.avancer(o)
		verifier(camp.depose(o).get("bois", 0) == 2 and camp.depose(o).get("feuilles", 0) == 0, "le premier geste dresse deux perches")
		var place: Vector2 = o.position
		for i in 20:
			if camp.avancer(o):
				break
		var b: Node = _partie.monde.objet_place_proche("abri_branches", place, 4.0)
		verifier(b != null and not b.sprite.flip_h, "l'abri fini garde le sens du plan")
	print("RÉUSSI" if _echecs == 0 else "ÉCHOUÉ")
	quit(_echecs)
	return true
