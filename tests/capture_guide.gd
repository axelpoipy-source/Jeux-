extends SceneTree
## Captures du guide du début de partie (la Main des Anciens) : carte d'objectif qui parle, flèche
## au-dessus d'un silex, flèche sous le bouton de l'arbre, flèche au bord de l'écran, rappel de soif, guide arrêté (petite main pour le reprendre).
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_guide.gd -- dossier_sortie [largeur] [hauteur]

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_guide.json"
	root.get_node("Etat").effacer_sauvegarde()
	root.get_node("Etat").regler_option("guide", true)
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _sauver(nom: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_args[0] if _args.size() > 0 else "user://", nom])


func _process(_delta: float) -> bool:
	_n += 1
	var hud = _partie.hud if _partie else null
	var e = root.get_node("Etat")
	var t = root.get_node("Technologies")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n > 5 and hud and hud._panneau:
		hud.fermer_panneau()
	if _n > 5:
		for m in e.membres:
			for b in root.get_node("Donnees").besoins:
				if m["besoins"][b["id"]] < 50.0 and _n < 185:
					m["besoins"][b["id"]] = 100.0
	if _n == 60:
		_sauver("guide_1_bienvenue")
		hud.guide._parcouru = 500.0
	if _n == 100:
		_sauver("guide_2_silex")
		e.ajouter({"silex": 3})
		e.signaler("silex_ramasse")
	if _n == 140:
		_sauver("guide_3_arbre")
		t.commencer("taille_silex")
		for i in 3:
			e.signaler("eclat_taille")
		t.etats["taille_silex"]["temps_restant"] = 0.0
		t._verifier("taille_silex")
		for ev in ["biface_taille", "kit_allumage_monte", "allume_feu_prepare", "feu_allume"]:
			e.signaler(ev)
		e.ajouter({"bois": 10})
		t.commencer("maitrise_feu")
	if _n == 180:
		hud.guide._parle = 0.0
	if _n == 190:
		_sauver("guide_4_rencontre")
		var m: Dictionary = e.membre(_partie.humain.membre_id)
		m["besoins"]["eau"] = 20.0
	if _n == 230:
		_sauver("guide_5_soif")
		hud.guide.arreter()
	if _n == 250:
		_sauver("guide_6_arrete")
		return true
	return false
