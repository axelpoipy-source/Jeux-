extends SceneTree
## Captures de la fenêtre du sac avec la tenue du personnage (demande d'Axel, 23/12) : rien sur soi, vêtu
## par grand froid, sac bien rempli, une chose à jeter.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_tenue.gd -- dossier [tactile]

var _partie: Node
var _n := 0
var _dossier := ""
var _tactile := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_dossier = args[0] if args.size() > 0 else "/tmp"
	_tactile = args.size() > 1
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_tenue_capture.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _cap(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("capture ", nom)
	# les vraies hauteurs de texte ne se voient qu'ici, pas sans affichage
	var h = _partie.hud
	var r := Rect2(h._panneau.position, h._panneau.size)
	if not Rect2(Vector2.ZERO, h._taille_ecran()).encloses(r) or r.intersects(Rect2(h.barre.position, h.barre.size)):
		print("ÉCHEC la fenêtre déborde : ", r)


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
			E.ajouter({"biface": 1, "bois": 5, "silex": 7})
			hud.basculer("sac")
		45:
			_cap("nu")
			hud.fermer_panneau()
			E.climat_membres[E.id_meneur()] = {"froid": 3}
			E.ajouter({"vetement_leger": 1, "cape_fourrure": 1, "vetement_chaud": 2, "collier": 2, "panier": 1, "hache_polie": 1, "mure": 12, "pomme": 3, "feuilles": 9})
		60:
			hud.basculer("sac")
		100:
			E.climat_membres[E.id_meneur()] = {"froid": 3}
			hud._toucher_sac("silex")
		110:
			_cap("vetu")
			E.climat_membres[E.id_meneur()] = {"chaleur": 2}
			for id in ["os", "peau", "cuir", "ocre", "argile", "fibres", "cordelette", "resine", "colle", "graisse", "pierre", "amadou", "torche",
					"lance", "harpon", "noisette", "champignons", "viande_crue", "coquillages", "racloir", "epieu", "lunettes", "arc", "filet", "poire", "prune", "figue", "ortie"]:
				E.ajouter({id: 1})
			hud._toucher_sac("racloir")
		120:
			_cap("plein")
			E.ajouter({"silex": 30})
			hud._toucher_sac("silex")
			for b in hud._panneau.find_children("Rebut", "Button", true, false):
				if not b.is_queued_for_deletion():
					b.pressed.emit()
		130:
			_cap("jeter")
			E.ajouter({"kit_allumage": 1, "lance": 2})
			hud._sac_choix = "kit_allumage"
			hud._sac_rebut = 1
			hud._rafraichir_panneau()
		140:
			_cap("jeter_un")
			hud._sac_choix = "lance"
			hud._sac_rebut = 1
			hud._rafraichir_panneau()
		150:
			_cap("jeter_long")
			return true
	return false
