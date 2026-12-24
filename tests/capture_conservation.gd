extends SceneTree
## Captures de la fraîcheur des vivres (demande d'Axel, 24/12) : sac, réserve avec une fosse, livre.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_conservation.gd -- dossier [tactile]

var _partie: Node
var _n := 0
var _dossier := "/tmp"
var _tactile := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_dossier = args[0] if args.size() > 0 else "/tmp"
	_tactile = args.size() > 1
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_conservation_capture.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _cap(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom + ("_telephone" if _tactile else "") + ".png"))
	print("capture ", nom)


func _process(_delta: float) -> bool:
	_n += 1
	var E = root.get_node("Etat")
	var hud = _partie.hud
	match _n:
		3:
			_partie.nouvelle_partie(7)
		6:
			hud.fermer_panneau()
			if hud.guide:
				hud.guide.visible = false
			if _tactile:
				hud._taille_barre(true)
				hud._taille_bouton_agir(true)
			var h = _partie.humain
			for o in [["feu_tribu", Vector2(30, 0)], ["fosse_reserve", Vector2(80, 40)], ["grenier", Vector2(-80, 40)]]:
				_partie.monde.placer_objet(o[0], h.position + o[1])
			E.fixer_tribu()
			_partie.camp.maj_reserve()
			_partie.camp._maj_effets()
			E.ajouter({"biface": 1, "silex": 5, "viande_crue": 4, "mure": 6, "noisette": 8, "pomme": 3})
			E.vieillir_vivres(1.3)
			E.ajouter({"viande_cuite": 3, "poisson_cru": 2})
			E.vieillir_vivres(0.8)
			for id in ["viande_crue", "mure", "pomme"]:
				E.deposer(id, 2)
			hud.basculer("sac")
			hud._toucher_sac("viande_crue")
		50:
			_cap("sac")
			hud.fermer_panneau()
			hud.ouvrir_reserve(_partie.camp.depots()[0])
		95:
			_cap("reserve")
			hud.fermer_panneau()
			for t in ["fosse_stockage", "grenier", "fumage_sechage"]:
				root.get_node("Technologies").etats[t]["etat"] = "maitrisee"
			hud.ouvrir_ressource("viande_crue")
		150:
			_cap("livre_viande")
			hud.fermer_panneau()
			hud.ouvrir_ressource("mure")
		190:
			_cap("livre_mures")
			hud.fermer_panneau()
			for r in root.get_node("Donnees").recettes:
				if r.get("place_objet", "") == "fosse_reserve":
					hud.ouvrir_batiment(r["id"])
		240:
			_cap("livre_fosse")
			hud.fermer_panneau()
			E.effacer_sauvegarde()
			quit()
	return false
