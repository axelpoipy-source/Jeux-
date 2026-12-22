extends SceneTree
## Capture de la suite de l'âge du bronze (validation visuelle) : camp de l'âge du bronze et du fer
## (four, scories, charrette, canal, comptoir, bas fourneau), caravane de marchands, arbre des savoirs
## (onglet Antiquité) et atelier avec les nouveaux objets.
## Usage : xvfb-run godot --path . -s tests/capture_antiquite.gd -- dossier_sortie [largeur] [hauteur]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _dossier := "user://"
var _car: Node = null
var _h := Vector2.ZERO


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0].trim_suffix("/") + "/"
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_antiquite.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _photo(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier + nom)


func _maitriser(t, d, id: String) -> void:
	t.etats[id]["etat"] = "en_apprentissage"
	t.etats[id]["temps_restant"] = 0.0
	for o in d.technologies_par_id[id]["apprentissage"]["objectifs"]:
		t.etats[id]["progression"][o["id"]] = int(o["quantite"])
	t._verifier(id)


## Un endroit libre (ni eau, ni arbre) près de p, pour poser un bâtiment de la capture.
func _libre(k: Node, p: Vector2, r := 22.0) -> Vector2:
	for i in 200:
		var q := p + Vector2.from_angle(i * 2.4) * (i * 1.5)
		if k.libre(q, r) and k.eau_a(q) == 0 and k.eau_a(q + Vector2(r, 0)) == 0 and k.eau_a(q - Vector2(r, 0)) == 0:
			return q.round()
	return p


## Une clairière (ni eau ni arbre sur 160 x 120 px) pas trop loin du départ : le héros y va.
func _clairiere(k: Node, p0: Vector2) -> Vector2:
	for i in 80:
		var q := p0 + Vector2.from_angle(i * 2.4) * (150.0 + i * 40.0)
		k.suivre(q, true)
		var ok := true
		for dy in range(-60, 61, 20):
			for dx in range(-100, 101, 20):
				var c := q + Vector2(dx, dy)
				if not k.libre(c, 8.0) or k.eau_a(c) != 0:
					ok = false
		if ok:
			return q.round()
	return p0


func _process(_delta: float) -> bool:
	_n += 1
	var t = root.get_node("Technologies")
	var e = root.get_node("Etat")
	var d = root.get_node("Donnees")
	var k: Node = _partie.monde if _partie else null
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		for x in d.technologies:
			if t.epoque(x["id"]) < t.epoque("bronze"):
				t.etats[x["id"]]["etat"] = "maitrisee"
		var h: Vector2 = _clairiere(k, _partie.humain.position)
		_h = h
		_partie.humain.position = h
		k.suivre(h, true)
		_partie._cadrer()
		k.placer_objet("four_fondeur", _libre(k, h + Vector2(-40, -28), 30.0))
		_maitriser(t, d, "bronze")
		_maitriser(t, d, "ecriture")
		_maitriser(t, d, "roue")
		t.etats["irrigation"]["etat"] = "eclairee"
		t.etats["commerce_etain"]["etat"] = "en_apprentissage"
		t.etats["commerce_etain"]["temps_restant"] = 60.0
		t.etats["fer"]["etat"] = "eclairee"
		t.progression_changee.emit()
		k.placer_objet("charrette", _libre(k, h + Vector2(48, -30), 30.0))
		k.placer_objet("canal", _libre(k, h + Vector2(-70, 40), 30.0))
		k.placer_objet("comptoir", _libre(k, h + Vector2(-110, -20), 30.0))
		k.placer_objet("bas_fourneau", _libre(k, h + Vector2(100, 30), 30.0))
		_car = k.placer_objet("caravane_marchande_2", _libre(k, h + Vector2(20, 60), 30.0))
		# un convoi en route : le marchand et ses chevaux de bât
		# (immobiles le temps de la capture : sous xvfb une image dure longtemps et ils fileraient)
		for pc in [["marchand_convoi", Vector2(-30, 95), 12.0], ["cheval_bate", Vector2(-75, 92), 20.0], ["cheval_bate", Vector2(-120, 104), 20.0]]:
			var oc: Node = k.placer_objet(pc[0], _libre(k, h + pc[1], pc[2]))
			oc.set_process(false)
		# mise en scène : on dégage la clairière (arbres et buissons masqués autour du camp)
		for o in k._tous():
			if is_instance_valid(o) and "def" in o and not (o in k.places) and o.position.distance_to(h) < 190.0 \
					and not str(o.def.get("categorie", "")) == "caravane":
				o.visible = false
		e.ajouter({"roue": 2, "tablette_argile": 3, "hematite": 3, "fer": 2, "hache_fer": 1, "pic_fer": 1, "bronze": 2})
		_partie.hud.fermer_panneau()
	if _n == 60:
		_partie.hud.fermer_panneau()
	if _n == 400:
		_photo("antiquite_camp.png")
		_partie.hud.basculer("arbre")
		_partie.hud._arbre.aller_a_l_age("antiquite")
	if _n == 440:
		_photo("antiquite_arbre.png")
		_partie.hud.fermer_panneau()
		_partie.hud.basculer("fabriquer")
	if _n == 455:
		var a: Node = _partie.hud.find_child("Atelier", true, false)
		if a:
			for id in ["roue", "tablette_argile", "hematite", "hache_fer"]:
				a.poser(id, 1)
	if _n == 480:
		_photo("antiquite_atelier.png")
		_partie.hud.fermer_panneau()
		e.ajouter({"peau": 4, "pot": 4, "cuir": 2, "viande_sechee": 2})
		_partie.hud.ouvrir_echange(_car)
	if _n == 520:
		_photo("antiquite_echange.png")
		_partie.hud.fermer_panneau()
		for id in ["irrigation", "commerce_etain", "fer"]:
			_maitriser(t, d, id)
	if _n == 700:
		_partie.hud.fermer_panneau()
		_partie.hud.ouvrir_echange(_car)
	if _n == 740:
		_photo("fer_echange.png")
		_partie.hud.fermer_panneau()
		_partie.hud.basculer("arbre")
		_partie.hud._arbre.aller_a_l_age("antiquite")
	if _n == 780:
		_photo("fer_arbre.png")
		_partie.hud.fermer_panneau()
		_partie.hud.basculer("sac")
	if _n == 830:
		_photo("fer_sac.png")
		_partie.hud.fermer_panneau()
		# Antiquité classique : aqueduc, cadran solaire, four à chaux dans une autre clairière
		var h2: Vector2 = _h
		for o in k.places:
			if is_instance_valid(o):
				o.visible = false
		for o in k._tous():
			if is_instance_valid(o) and "def" in o and str(o.def.get("categorie", "")) == "caravane":
				o.visible = false
		_partie.humain.position = h2
		k.suivre(h2, true)
		_partie._cadrer()
		k.placer_objet("aqueduc", _libre(k, h2 + Vector2(-20, -40), 50.0))
		k.placer_objet("cadran_solaire", _libre(k, h2 + Vector2(70, 10), 14.0))
		k.placer_objet("four_a_chaux", _libre(k, h2 + Vector2(-80, 40), 20.0))
		k.placer_objet("voie_pavee", _libre(k, h2 + Vector2(10, 62), 30.0))
		k.placer_objet("agora", _libre(k, h2 + Vector2(-130, -20), 40.0))
		k.placer_objet("thermes", _libre(k, h2 + Vector2(140, -40), 44.0))
		e.ajouter({"ostracon": 3, "plan_geometre": 1, "chaux": 2, "mortier": 2})
		for o in k._tous():
			if is_instance_valid(o) and "def" in o and not (o in k.places) and o.position.distance_to(h2) < 190.0:
				o.visible = false
	if _n == 880:
		_photo("classique_camp.png")
		# sur l'eau, la voile hissée sur la pirogue
		e.ajouter({"pirogue": 1, "radeau": 1, "pagaie": 1, "voile": 1})
		var h0: Vector2 = _partie.humain.position
		for i in 4000:
			var q := h0 + Vector2.from_angle(i * 2.4) * (i * 3.0)
			if k.eau_a(q) in [1, 2] and k.eau_a(q + Vector2(60, 0)) in [1, 2] and k.eau_a(q - Vector2(60, 0)) in [1, 2] \
					and k.eau_a(q + Vector2(0, -50)) in [1, 2]:
				_partie.humain.position = q
				k.suivre(q, true)
				_partie._cadrer()
				break
	if _n == 940:
		_partie.humain.position += Vector2(1, 0)
	if _n == 1000:
		_photo("voile_pirogue.png")
		return true
	return false
