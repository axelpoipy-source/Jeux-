extends SceneTree
## Captures du campement pour la validation visuelle : le camp bâti avec des villageois au travail,
## le menu des bâtiments, le cercle des tâches, la pose d'un bâtiment.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_camp.gd -- dossier_de_sortie [graine]

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _dossier := "user://"


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_camp.json"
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
		var k: Node = _partie.monde
		var camp: Node = _partie.camp
		for t in root.get_node("Donnees").technologies:
			techs.etats[t["id"]]["etat"] = "maitrisee"
		etat.ajouter({"bois": 80, "pierre": 40, "feuilles": 12, "peau": 6, "os": 12, "cuir": 8, "fibres": 10,
			"cordelette": 6, "argile": 20, "herbes": 10, "cereales": 10, "ocre": 3, "graisse": 2, "biface": 1,
			"ecorce_bouleau": 3, "viande_crue": 6})
		var h: Node2D = _partie.humain
		var p: Vector2 = h.position + Vector2(0, 24)
		k.placer_objet("feu_tribu", p)
		etat.signaler("feu_tribu_allume")
		for i in 4:
			etat.ajouter_membre(-1)
		for id in ["construire_abri_branches", "batir_hutte_herbes", "batir_tas_bois", "batir_sechoir", "batir_foyer_pierres",
				"batir_cadre_tanner", "batir_menhir", "batir_grenier", "batir_hutte_mammouth"]:
			var r: Dictionary = camp.recette(id)
			var q: Vector2 = camp.proposer_place(r, p + Vector2(0, 40))
			if not is_nan(q.x):
				k.placer_objet(r["place_objet"], q)
		var r: Dictionary = camp.recette("batir_four_potier")
		camp.poser_chantier(r, camp.proposer_place(r))
		var taches := ["bois", "cueillette", "batir", "artisan", "cuisine"]
		var i := 0
		for id in _partie.humains:
			var v: Node2D = _partie.humains[id]
			if v != h:
				v.confier(taches[i % taches.size()])
				v.position = p + Vector2(-30 + i * 16, 18)
				i += 1
		_partie._zoom_cible = 2.0
		etat.temps_jeu = 0.35 * float(etat._tribu()["duree_jour_s"])
	if _n == 200:
		_capture("camp_vivant.png")
	if _n == 202:
		_partie.hud.basculer("camp")
	if _n == 215:
		_capture("menu_camp.png")
	if _n == 216:
		_partie.hud.fermer_panneau()
		var v: Node2D = null
		for id in _partie.humains:
			if _partie.humains[id] != _partie.humain:
				v = _partie.humains[id]
		_partie.hud.ouvrir_taches(v)
	if _n == 225:
		_capture("cercle_taches.png")
	if _n == 226:
		_partie.hud.fermer_taches()
		_partie.commencer_placement(_partie.camp.recette("batir_four_potier"))
	if _n == 235:
		_capture("pose_batiment.png")
		return true
	return false
