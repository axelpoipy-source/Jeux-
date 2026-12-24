extends SceneTree
## Captures de l'aqueduc pour la validation visuelle : au camp du joueur (d'en haut, à la roue, sous les
## arches, à la fontaine, en chantier), puis dans une ville voisine.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_aqueduc.gd -- dossier_de_sortie [graine]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _dossier := "user://"
var _file: Array = []        # [nom, point à regarder, zoom, préparation]
var _attente := 0
var _nom := ""


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_aqueduc.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _voir(p: Vector2, z: float) -> void:
	var k: Node = _partie.monde
	_partie.humain.position = p
	k.suivre(p, true)
	while not k._en_attente.is_empty():
		k._poser_suivant()
	k.aqueducs.maj()
	for i in 200:
		if k.aqueducs._recherches.is_empty() and k.aqueducs._a_degager.is_empty():
			break
		k.aqueducs._process(0.31)
	_partie.hud.fermer_panneau()
	_partie._cadrer()
	_partie.hud.visible = false
	_partie._zoom_cible = z
	_partie._zoom = z


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(int(_args[1]) if _args.size() > 1 else 7)
	if _n < 10 or _partie.monde == null or _partie.humain == null:
		return false
	if _n < _attente:
		return false
	var k: Node = _partie.monde
	if _nom != "":
		root.get_texture().get_image().save_png(_dossier.path_join("aqueduc_%s.png" % _nom))
		print("capture ", _nom)
		_nom = ""
	elif _file.is_empty() and _n < 40:
		_preparer(k)
	if _file.is_empty():
		quit(0)
		return true
	var e: Array = _file.pop_front()
	e[3].call()
	_voir(e[1], e[2])
	_nom = e[0]
	_attente = _n + 25
	return false


func _preparer(k: Node) -> void:
	var etat = root.get_node("Etat")
	etat.temps_jeu = 100.0
	_partie.hud.fermer_panneau()
	var d: Vector2 = _partie.humain.position
	k.placer_objet("feu_tribu", d + Vector2(30, 0))
	for m in [["maison_briques", Vector2(-70, 40)], ["maison_briques", Vector2(110, 60)], ["agora", Vector2(20, 130)]]:
		k.placer_objet(m[0], d + m[1])
	var camp: Node = _partie.camp
	var r: Dictionary = camp.recette("batir_aqueduc")
	var ici: Vector2 = camp.proposer_place(r)
	var trajet: Dictionary = k.aqueducs.chercher(ici)
	print("tracé ", trajet)
	if trajet.is_empty():
		return
	var l: Array = k.aqueducs.travees(ici, trajet)
	var milieu: Vector2 = l[l.size() / 2]["p"]
	var o: Array = [null]
	var poser := func(part: float):
		if is_instance_valid(o[0]):
			k.retirer_objet(o[0])
		if part < 1.0:
			etat.ajouter(r["cout"])
			o[0] = camp.poser_chantier(r, ici)
			for i in 9:
				camp.avancer(o[0])
		else:
			o[0] = k.placer_objet("aqueduc", ici)
			o[0].trajet = trajet
	_file = [["chantier", (ici + milieu) / 2.0, 2.0, func(): poser.call(0.5)],
		["ensemble", (ici + l[-1]["p"]) / 2.0 - Vector2(0, 30), 1.0, func(): poser.call(1.0)],
		["roue", l[-1]["p"] + Vector2(0, 30), 2.0, func(): pass],
		["arches", milieu + Vector2(22, 4), 2.0, func(): pass],
		["fontaine", ici + Vector2(20, 25), 2.0, func(): pass]]
	_ville(k)


## Une ville voisine arrivée à l'âge des aqueducs.
func _ville(k: Node) -> void:
	var mv: Node = k.vivant
	var etat = root.get_node("Etat")
	var techs = root.get_node("Technologies")
	mv._eveiller(etat.temps_jeu)
	for tch in root.get_node("Donnees").technologies:
		techs.etats[tch["id"]]["etat"] = "maitrisee"
		mv.maitrises[tch["id"]] = etat.temps_jeu - mv.jour_s() * 60.0
	mv.eveil = etat.temps_jeu - mv.jour_s() * 200.0
	mv.invalider()
	for tt in mv._territoires_autour(Vector2.ZERO, 7000.0):
		var s: Dictionary = mv.site(tt)
		if s.is_empty() or not "voisin_aqueduc" in mv.etat_site(s, etat.temps_jeu)["batiments"]:
			continue
		var venir := func():
			k.suivre(s["centre"] + Vector2(900, 0), true)
			_partie.humain.position = s["centre"] + Vector2(900, 0)
			mv.maj()
		var vue := func(z: float): return func():
			for o in mv.noeuds:
				if is_instance_valid(o) and o.def["id"] == "voisin_aqueduc" and o.position.distance_to(s["centre"]) < 600.0:
					print("ville ", s["cle"], " fontaine ", o.position, " ", o.trajet)
		_file.append(["ville_approche", s["centre"] + Vector2(900, 0), 1.0, venir])
		_file.append(["ville", s["centre"], 1.0, vue.call(1.0)])
		_file.append(["ville_de_pres", s["centre"], 2.0, vue.call(1.0)])
		return
