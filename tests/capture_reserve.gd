extends SceneTree
## Captures de la limite de poids du sac et des zones de stockage (demande d'Axel du 21/12).
## Usage : xvfb-run godot --path . -s tests/capture_reserve.gd -- dossier_de_sortie [graine] [tactile]

var _p: Node
var _n := 0
var _a: PackedStringArray
var _d := "user://"


func _initialize() -> void:
	_a = OS.get_cmdline_user_args()
	if _a.size() > 0:
		_d = _a[0]
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_reserve.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _capture(nom: String) -> void:
	root.get_texture().get_image().save_png(_d.path_join(nom))
	print("capture ", nom)


func _process(_delta: float) -> bool:
	_n += 1
	var E: Node = root.get_node("Etat")
	if _n == 3:
		_p.nouvelle_partie(int(_a[1]) if _a.size() > 1 else 7)
	if _n == 6:
		_p.hud.fermer_panneau()
		_p.hud.guide.arreter()
		if _a.size() > 2:
			_p.hud._taille_barre(true)
			_p.hud._taille_bouton_agir(true)
		E.temps_jeu = 0.35 * float(E._tribu()["duree_jour_s"])
		E.ajouter({"biface": 1, "panier": 1, "bois": 14, "silex": 6, "pierre": 9, "mure": 12, "viande_crue": 4, "cordelette": 3})
		_p.camp.poser_a_terre("pierre", 2)
		_p.hud._sac_choix = "pierre"
		_p.hud.basculer("sac")
	if _n == 40:
		_capture("1_sac_loin_du_camp.png")
		_p.hud.fermer_panneau()
	if _n == 60:
		E.sac_plein.emit()
	if _n == 70:
		_capture("2_sac_trop_lourd.png")
		var h: Node2D = _p.humain
		_p.monde.placer_objet("feu_tribu", h.position + Vector2(0, 24))
		E.signaler("feu_tribu_allume")
		E.fixer_tribu()
		_p.camp._maj_effets()
		_p.camp.maj_reserve()
		E.reserve = {"bois": 46, "pierre": 22, "silex": 12, "myrtille": 15, "viande_sechee": 9, "os": 6, "cuir": 4, "argile": 8, "feuilles": 20, "fibres": 14}
		for id in ["remise", "fosse_reserve"]:
			var q: Vector2 = _p.camp.proposer_place({"place_objet": id})
			if not is_nan(q.x):
				_p.monde.placer_objet(id, q)
		_p.camp.maj_reserve()
	if _n == 110:
		_capture("3_camp.png")
		_p.agir_sur(_p.camp.depots()[0])
	if _n == 135:
		_capture("4_reserve.png")
		_p.hud.fermer_panneau()
		_p.hud.basculer("sac")
	if _n == 170:
		_capture("5_sac_au_camp.png")
		_p.hud.fermer_panneau()
		_p.hud.basculer("camp")
	if _n == 190:
		_capture("6_batiments.png")
		return true
	return false
