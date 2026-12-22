extends SceneTree
## Captures du livre des ressources, des pages de bâtiments et de la fenêtre des points de savoir.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_livre_ressources.gd -- dossier_sortie [largeur] [hauteur]

const VUES := ["r:colle", "r:resine", "r:ecorce_bouleau", "r:bois", "r:peau", "r:cuir", "r:pot", "r:lance", "r:baies", "r:cassiterite",
	"b:construire_abri_branches", "b:batir_foyer_pierres", "b:batir_peau_provisions", "b:batir_fosse_reserve", "b:batir_enclos",
	"livre", "camp", "arbre", "points", "savoir"]

var _partie: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_livre.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _montrer(v: String) -> void:
	var hud = _partie.hud
	hud.fermer_panneau()
	if v.begins_with("r:"):
		hud.ouvrir_ressource(v.substr(2))
	elif v.begins_with("b:"):
		hud.ouvrir_batiment(v.substr(2))
	elif v == "livre":
		hud.ouvrir_livre()
	elif v == "points":
		hud._ouvrir("points")
	elif v == "savoir":
		hud._ouvrir("savoir", "vannerie")
	else:
		hud.basculer(v)


func _process(_d: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		var t = root.get_node("Technologies")
		for id in ["taille_silex", "maitrise_feu", "travail_peaux", "cordes_fibres", "emmanchement", "abri_branches", "fosse_stockage", "elevage"]:
			t.etats[id]["etat"] = "maitrisee"
		for id in ["vannerie", "peche", "aiguille_os"]:
			t.etats[id]["etat"] = "eclairee"
		t.pratique = 7
		root.get_node("Etat").ajouter({"bois": 3, "silex": 2, "fibres": 2, "mure": 4})
		root.get_node("Etat").decouvrir_recette("tailler_biface")
	if _n < 20:
		return false
	var k := (_n - 20) / 8
	if k >= VUES.size():
		quit()
		return true
	if (_n - 20) % 8 == 0:
		_montrer(VUES[k])
	elif (_n - 20) % 8 == 7:
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [_args[0] if _args.size() > 0 else "user://", k, VUES[k].replace(":", "_")])
	return false
