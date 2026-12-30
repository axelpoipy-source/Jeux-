extends SceneTree
## Captures d'une nouvelle partie : cinématique, « Démarrer », création du personnage, sortie de la grotte, pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --fixed-fps 30 -s tests/capture_creation.gd -- dossier_sortie [largeur] [hauteur] [vue3d]

var _args: Array
var _p: Node


func _initialize() -> void:
	_args = Array(OS.get_cmdline_user_args()).filter(func(x): return x != "vue3d")
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	_p = load("res://scenes/carte.tscn").instantiate()
	current_scene = _p
	root.add_child(_p)
	_jouer()


## Seules les dernières images avant une photo se dessinent (à lancer avec --fixed-fps ; à retirer si le jeu prend
## des particules de carte graphique).
func _attendre(n: int) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = n - i <= 5
		await process_frame
	RenderingServer.render_loop_enabled = true


func _photo(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_args[0].path_join(nom + ".png"))


func _jouer() -> void:
	await _attendre(5)
	if _p.creation == null:
		_p.ouvrir_creation(7)
		await _attendre(5)
	var c = _p.creation
	await _attendre(240)
	await _photo("0_cinematique")
	c._recit.passer()
	RenderingServer.render_loop_enabled = false
	while not c._recit._demarrer.visible:
		await process_frame
	await _attendre(150)
	await _photo("0_demarrer")
	c._recit.demarrer()
	await _attendre(60)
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
	for k in 6:
		await _attendre(16)
		await _photo("5_sortie_%d" % k)
	await _attendre(60)
	await _photo("6_en_jeu")
	quit()
