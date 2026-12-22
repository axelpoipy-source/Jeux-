extends SceneTree
## Captures de l'écran de création et du chargement d'une nouvelle partie, pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_creation.gd -- dossier_sortie [largeur] [hauteur]

var _args: PackedStringArray
var _p: Node


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	_p = load("res://scenes/carte.tscn").instantiate()
	current_scene = _p
	root.add_child(_p)
	_jouer()


func _attendre(n: int) -> void:
	for i in n:
		await process_frame


func _photo(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_args[0].path_join(nom + ".png"))


func _jouer() -> void:
	await _attendre(5)
	if _p.creation == null:
		_p.ouvrir_creation(7)
		await _attendre(5)
	var c = _p.creation
	await _photo("1_creation")
	c._choisir_silhouette("femme")
	await _attendre(3)
	await _photo("2_femme")
	c.personne.merge({"peau": "ebene", "cheveux": "noir", "vetement": "ocre_rouge", "nom": "Zia"}, true)
	c._maj()
	await _attendre(3)
	await _photo("3_teintes")
	c.personne.merge({"silhouette": "homme", "peau": "claire", "cheveux": "blond", "vetement": "gris", "nom": "Tor"}, true)
	c._vue = 1
	c._maj()
	await _attendre(3)
	await _photo("4_profil")
	c.commencer()
	for t in [0.08, 0.3, 0.5, 0.58, 0.72, 0.95]:
		while c._recit.part < t:
			await process_frame
		await _photo("5_recit_%02d" % roundi(t * 100))
	while _p.creation != null:
		await process_frame
	await _attendre(60)
	await _photo("6_en_jeu")
	quit()
