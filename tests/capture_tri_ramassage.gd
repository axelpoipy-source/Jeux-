extends SceneTree
## Captures du choix de ce que l'on ramasse : le bouton au-dessus de la main, la fenêtre, le choix en cours.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 1920x1080 -s tests/capture_tri_ramassage.gd -- dossier [tactile]

var _p: Node
var _n := 0
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_tri.json"
	root.get_node("Etat").effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _cap(nom: String) -> void:
	root.get_texture().get_image().save_png(_args[0].path_join(nom + ".png"))


func _process(_delta: float) -> bool:
	_n += 1
	var e = root.get_node("Etat")
	var hud = _p.hud
	if _n == 3:
		_p.nouvelle_partie(7)
	if _n == 6:
		hud.fermer_panneau()
		if hud.guide:
			hud.guide.visible = false
		if _args.size() > 1:
			hud._taille_barre(true)
			hud._taille_bouton_agir(true)
		e.ajouter({"silex": 2, "feuilles": 2, "mure": 1, "bois": 3, "pierre": 1, "pomme": 1, "champignons": 1, "noisette": 1,
			"orge_sauvage": 1, "os": 1, "fibres": 1, "herbes": 1, "argile": 1, "ortie": 1, "ecorce_bouleau": 1, "resine": 1, "malachite": 1, "gravats_ocre": 1, "ocre": 1, "lentille_sauvage": 1, "cassiterite": 1, "coquillages": 1, "sable": 1, "amadou": 1, "andouiller": 1, "pepite_or": 1, "hematite": 1, "galene": 1})
		_p.monde.placer_objet("silex_sol" if root.get_node("Donnees").objets.has("silex_sol") else "argile_sol", _p.humain.position + Vector2(12, 0))
		hud._butin.vider()
	if _n == 40:
		_cap("tout")
		hud.basculer("tri")
	if _n == 50:
		_cap("fenetre_tout")
		e.tri_ramassage = ["silex", "argile", "chapitre:baies"]
		hud._tri_chapitre = "pierres"
		hud._maj_tri()
		hud._remplir(null)
	if _n == 60:
		_cap("fenetre_choix")
		for r in load("res://scripts/tri_ramassage.gd").choix():
			e.ressources_connues[r] = true
		hud._tri_chapitre = "baies"
		hud._remplir(null)
	if _n == 68:
		_cap("fenetre_pleine")
		hud.fermer_panneau()
	if _n == 80:
		_cap("choix")
		return true
	return false
