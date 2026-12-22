extends SceneTree
## Captures des plans fantômes de bâtiments (demande d'Axel du 21/12) : des plans à différents
## stades (rien de déposé, les bâtons, presque fini), le « ? » au-dessus du plan proche et sa bulle
## des ressources manquantes, l'onglet Bâtiments, la pose d'un plan.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_plans.gd -- dossier_de_sortie [graine]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _dossier := "user://"
var _plans: Array = []


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_plans.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _capture(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom))
	print("capture ", nom)


func _process(_delta: float) -> bool:
	_n += 1
	var etat = root.get_node("Etat")
	var techs = root.get_node("Technologies")
	if _n == 3:
		_partie.nouvelle_partie(int(_args[1]) if _args.size() > 1 else 7)
	if _n == 6:
		_partie.hud.fermer_panneau()
		_partie.hud.guide.arreter()
		var k: Node = _partie.monde
		var camp: Node = _partie.camp
		for t in root.get_node("Donnees").technologies:
			if t.get("age", "") == "prehistoire":
				techs.etats[t["id"]]["etat"] = "maitrisee"
		etat.ajouter({"bois": 60, "pierre": 30, "feuilles": 8, "herbes": 10, "cordelette": 4, "argile": 6, "os": 4})
		var h: Node2D = _partie.humain
		var p: Vector2 = h.position + Vector2(0, 24)
		k.placer_objet("feu_tribu", p)
		etat.signaler("feu_tribu_allume")
		_planche(camp)
		# des plans à tous les stades
		for e in [["construire_abri_branches", 0], ["batir_hutte_herbes", 3], ["batir_grenier", 4], ["batir_tas_bois", 2],
				["batir_foyer_pierres", 3], ["batir_sechoir", 1]]:
			var r: Dictionary = camp.recette(e[0])
			var q: Vector2 = camp.proposer_place(r, p + Vector2(0, 30))
			if is_nan(q.x):
				continue
			var o: Node = camp.poser_chantier(r, q)
			for i in e[1]:
				camp.avancer(o)
			_plans.append(o)
		# il manque des feuilles pour l'abri : le sac n'en a plus
		etat.retirer({"feuilles": etat.disponible("feuilles")})
		_partie._zoom_cible = 2.0
		etat.temps_jeu = 0.35 * float(etat._tribu()["duree_jour_s"])
	if _n == 120:
		_capture("plans_stades.png")
		# le meneur s'approche de l'abri : le « ? » paraît
		var o: Node = _plans[0]
		_partie.humain.position = o.position + Vector2(26, 6)
	if _n == 160:
		_capture("plan_question.png")
		_partie.hud._basculer_bulle_plan()
	if _n == 175:
		_capture("plan_bulle.png")
		_partie.hud._fermer_bulle_plan()
		_partie.hud.basculer("camp")
	if _n == 190:
		_capture("onglet_batiments.png")
		_partie.hud.fermer_panneau()
		_partie.commencer_placement(_partie.camp.recette("batir_palissade"))
	if _n == 205:
		_capture("pose_plan.png")
		return true
	return false


## Planche des étapes : quelques bâtiments, de rien déposé à fini, sur un fond d'herbe.
func _planche(camp: Node) -> void:
	var ids := ["construire_abri_branches", "construire_hutte_peaux", "construire_maison_torchis", "batir_hutte_herbes",
		"batir_hutte_mammouth", "batir_grenier", "batir_enclos", "batir_moulin_vent"]
	var etapes := [0.0, 0.1, 0.25, 0.4, 0.55, 0.7, 0.85, 1.0]
	var case := 156
	var img := Image.create(case * etapes.size(), case * ids.size(), false, Image.FORMAT_RGBA8)
	img.fill(root.get_node("Donnees").couleur("vegetation_2"))
	for j in ids.size():
		var r: Dictionary = camp.recette(ids[j])
		if r.is_empty():
			continue
		var cout: Dictionary = r.get("cout", {})
		var total := 0
		for id in cout:
			total += int(cout[id])
		for i in etapes.size():
			# on dépose dans l'ordre du montage, comme le font les gestes
			var reste := int(round(total * etapes[i]))
			var d := {}
			for q in camp.pieces(r).slice(0, reste):
				d[q["ressource"]] = int(d.get(q["ressource"], 0)) + 1
			var t: Texture2D = camp.texture_plan(r, d)
			if t == null:
				continue
			var im: Image = t.get_image()
			var pos := Vector2i(i * case + (case - im.get_width()) / 2, j * case + case - im.get_height() - 4)
			img.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), pos)
	img.save_png(_dossier.path_join("planche_etapes.png"))
	print("capture planche_etapes.png")
