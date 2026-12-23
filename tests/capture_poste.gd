extends SceneTree
## Captures de la fenêtre d'un bâtiment de production (cases d'entrée, bâtiment et flèche de
## travail, cases de sortie), pour la validation visuelle.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_poste.gd -- dossier_sortie [largeur hauteur]
## Écrit : four_potier.png (prêt), four_potier_travail.png (flèche à mi-course), fumoir.png
## (deux savoir-faire : vignettes de choix), fumoir_choix (le second choisi), sechoir_manque.png (ressource manquante en rouge),
## champ.png (rien à apporter), feu_camp.png, feu_tribu.png, four_fondeur.png, cadre_tanner.png.

var _partie: Node
var _n := 0
var _args: PackedStringArray
var _etapes := ["four_potier", "four_potier_travail", "fumoir", "fumoir_choix", "sechoir_manque", "champ", "feu_camp", "feu_tribu", "four_fondeur", "cadre_tanner"]
var _postes := {}
var _i := 0


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 2:
		DisplayServer.window_set_size(Vector2i(int(_args[1]), int(_args[2])))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_poste.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _ouvrir(nom: String) -> void:
	var hud = _partie.hud
	hud.fermer_panneau()
	var id: String = nom.split("_travail")[0].split("_manque")[0].split("_choix")[0]
	if nom.ends_with("_choix"):
		_postes[id].set_meta("choix_fenetre", 1)
	hud.ouvrir_poste(_postes[id])
	if nom.ends_with("_travail"):
		# on lance le geste, puis on fige la flèche à mi-course pour la capture
		create_timer(0.1).timeout.connect(func():
			var f = hud._panneau.find_child("Poste", true, false)
			f.lancer(1)
			create_timer(0.12).timeout.connect(func():
				f._progres = 0.55
				f._duree = 1000.0))


func _process(_delta: float) -> bool:
	_n += 1
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 6:
		var t = root.get_node("Technologies")
		var d = root.get_node("Donnees")
		for x in d.technologies:
			if t.epoque(x["id"]) <= t.epoque("bronze"):
				t.etats[x["id"]]["etat"] = "maitrisee"
		t.progression_changee.emit()
		var e = root.get_node("Etat")
		e.ajouter({"argile": 5, "bois": 7, "poisson_cru": 3, "viande_crue": 2, "resine": 2, "peau": 1, "farine": 1})
		var h: Vector2 = _partie.humain.position
		var k = _partie.monde
		_postes["four_potier"] = k.placer_objet("four_potier", h + Vector2(-60, 20))
		_postes["fumoir"] = k.placer_objet("fumoir", h + Vector2(60, 20))
		_postes["sechoir"] = k.placer_objet("sechoir", h + Vector2(0, 60))
		_postes["champ"] = k.placer_objet("champ", h + Vector2(0, -70))
		_postes["feu_camp"] = k.placer_objet("feu_camp", h + Vector2(-110, 60))
		_postes["feu_tribu"] = k.placer_objet("feu_tribu", h + Vector2(110, 60))
		_postes["four_fondeur"] = k.placer_objet("four_fondeur", h + Vector2(-110, -40))
		_postes["cadre_tanner"] = k.placer_objet("cadre_tanner", h + Vector2(110, -40))
	if _n == 8:
		root.get_node("Etat").retirer({"viande_crue": 2})
	if _n >= 10 and (_n - 10) % 40 == 0:
		if _i > 0:
			var img := root.get_texture().get_image()
			img.save_png("%s/%s.png" % [_args[0] if _args.size() > 0 else "user://", _etapes[_i - 1]])
		if _i >= _etapes.size():
			return true
		if _etapes[_i] == "sechoir_manque":
			root.get_node("Etat").retirer({"viande_crue": root.get_node("Etat").quantite("viande_crue")})
		_ouvrir(_etapes[_i])
		_i += 1
	return false
