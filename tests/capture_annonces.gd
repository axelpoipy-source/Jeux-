extends SceneTree
## Images des annonces (« Une cité naît », nouvel âge, règne…), chacune dans l'habillage de son âge.
## Usage : xvfb-run -a -s "-screen 0 2400x1200x24" godot --path . --rendering-driver opengl3 -s tests/capture_annonces.gd -- dossier largeur hauteur [tactile]

## [nom de l'image, savoirs maîtrisés en plus, où lire « celebration »]
const ANNONCES := [
	["bronze", ["bronze"], "age:antiquite"],
	["cite", [], "cite"],
	["fer", ["fer"], "savoir:fer"],
	["alphabet", ["alphabet"], "savoir:alphabet"],
	["regne", [], "regne"],
	["moyen_age", ["charrue_lourde"], "savoir:charrue_lourde"],
	["imprimerie", ["imprimerie"], "age:ages_intermediaires"],
]


func _initialize() -> void:
	_jouer.call_deferred()


func images(n: int) -> void:
	for i in n:
		await process_frame


func annonce(ou: String) -> Dictionary:
	var donnees := root.get_node("Donnees")
	if ou == "cite":
		return donnees.cite["fondation"]["celebration"]
	if ou == "regne":
		return donnees.regne["celebration"]
	var id := ou.get_slice(":", 1)
	if ou.begins_with("savoir:"):
		return donnees.technologies_par_id[id]["celebration"]
	for a in donnees.ages:
		if a["id"] == id:
			return a["celebration"]
	return {}


func _jouer() -> void:
	Input.warp_mouse(Vector2(4, 400))
	var args := OS.get_cmdline_user_args()
	var dossier: String = args[0]
	root.size = Vector2i(int(args[1]), int(args[2]))
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_annonces_%s.json" % args[1]
	var partie: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(partie)
	await images(3)
	await partie.nouvelle_partie(7)
	await images(5)
	var hud: Node = partie.hud
	if hud.guide:
		hud.guide.visible = false
		hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	if "tactile" in args:
		hud._taille_bouton_agir(true)
		hud._taille_barre(true)
	for a in ANNONCES:
		for id in a[1]:
			root.get_node("Technologies").etats[id]["etat"] = "maitrisee"
		hud._maj_age()
		hud.celebrer(annonce(a[2]))
		await images(60)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [dossier, a[0]])
		print(a[0], " ", hud._bandeau_age.get_global_rect())
	etat.effacer_sauvegarde()
	quit()
