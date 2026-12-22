extends SceneTree
## Capture de l'interface à l'âge du bronze (métal et tissu), pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_bronze.gd -- dossier_sortie [largeur] [hauteur]
## Maîtrise le bronze (bandeau de passage d'âge), puis photographie l'arbre des savoirs (onglet
## Antiquité), l'atelier et le sac.

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _dossier := "user://"


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_dossier = _args[0].trim_suffix("/") + "/"
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_bronze.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _photo(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier + nom)


func _process(_delta: float) -> bool:
	_n += 1
	var t = root.get_node("Technologies")
	var e = root.get_node("Etat")
	var d = root.get_node("Donnees")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		for x in d.technologies:
			if t.epoque(x["id"]) < t.epoque("bronze"):
				t.etats[x["id"]]["etat"] = "maitrisee"
		t.etats["bronze"]["etat"] = "en_apprentissage"
		for o in t.etats["bronze"]["progression"]:
			pass
		e.ajouter({"bronze": 3, "cuivre": 2, "cassiterite": 2, "argile": 4, "bois": 6, "hache_bronze": 1, "pic_bronze": 1, "faucille_bronze": 1, "silex": 5})
		var b: Dictionary = t.etats["bronze"]
		b["temps_restant"] = 0.0
		for o in d.technologies_par_id["bronze"]["apprentissage"]["objectifs"]:
			b["progression"][o["id"]] = int(o["quantite"])
		_partie.hud.fermer_panneau()
		t._verifier("bronze")
	if _n == 40:
		_partie.hud.fermer_panneau()
	if _n == 60:
		_photo("bronze_bandeau.png")
		_partie.hud.basculer("arbre")
		_partie.hud._arbre.aller_a_l_age("antiquite")
	if _n == 100:
		_photo("bronze_arbre.png")
		_partie.hud.fermer_panneau()
		_partie.hud.basculer("fabriquer")
	if _n == 140:
		_photo("bronze_atelier.png")
		_partie.hud.fermer_panneau()
		_partie.hud.basculer("sac")
	if _n == 190:
		_photo("bronze_sac.png")
		return true
	return false
