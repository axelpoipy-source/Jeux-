extends SceneTree
## Captures du cadran des saisons : quatre moments de l'année, chaque âge, fenêtre Tribu, bulle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_cadran.gd -- dossier [tactile]

const MOMENTS := {"ete": 0.6, "automne": 1.45, "hiver": 2.5, "printemps": 3.8}    # en saisons depuis le départ
const AGES := ["antiquite", "fer", "classique", "medieval"]

const IMAGES := ["cadran_saisons.png", "calendrier.png", "calendrier_grand.png", "calendrier_signes.png", "calendrier_signes_grand.png"]

var _partie: Node
var _n := 0
var _dossier := "/tmp"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_dossier = args[0] if args.size() > 0 else "/tmp"
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_carte.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)
	_derouler.call_deferred(args.size() > 1)


func _attendre(images: int) -> void:
	for i in images:
		await process_frame


func _cap(nom: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dossier.path_join(nom + ".png"))
	print("capture ", nom)


func _derouler(tactile: bool) -> void:
	var etat = root.get_node("Etat")
	var donnees = root.get_node("Donnees")
	await _attendre(3)
	_partie.nouvelle_partie(7)
	await _attendre(4)
	var hud = _partie.hud
	hud.fermer_panneau()
	if hud.guide:
		hud.guide.visible = false
	if tactile:
		hud._taille_barre(true)
		hud._taille_bouton_agir(true)
	var saison: float = etat._tribu()["duree_jour_s"] * float(donnees.saisons["duree_jours"])
	for m in MOMENTS:
		etat.temps_jeu = saison * MOMENTS[m]
		await _attendre(20)
		await _cap(m)
	for a in AGES:
		for image in IMAGES:
			donnees.habillage_textures["ui/" + image] = "ui/%s/%s" % [a, image]
		await _attendre(8)
		await _cap("age_" + a)
	for image in IMAGES:
		donnees.habillage_textures.erase("ui/" + image)
	# la nuit, puis l'aube du nouvel an : les trois rouleaux du calendrier tournent ensemble
	var jour: float = etat._tribu()["duree_jour_s"]
	etat.temps_jeu = jour * 3.85
	await _attendre(12)
	await _cap("nuit")
	etat.temps_jeu = jour * 28.0 + 0.9
	await _attendre(3)
	await _cap("rouleaux")
	# la bulle au survol
	var p: Vector2 = root.get_final_transform() * (hud.transform * (hud._besoins.position + Vector2(65, 8)))
	Input.warp_mouse(p)
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	root.push_input(ev)
	await _attendre(12)
	await _cap("survol")
	p = root.get_final_transform() * (hud.transform * (hud._besoins.position + hud._calendrier.position + hud._calendrier.size / 2.0))
	Input.warp_mouse(p)
	ev = ev.duplicate()
	ev.position = p
	ev.global_position = p
	root.push_input(ev)
	await _attendre(12)
	await _cap("survol_calendrier")
	hud.basculer("tribu")
	await _attendre(15)
	await _cap("tribu")
	hud.fermer_panneau()
	etat.gestion_tribu = true
	await _attendre(12)
	await _cap("tribu_installee")
	quit()
