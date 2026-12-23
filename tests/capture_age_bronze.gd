extends SceneTree
## Capture des ajouts de l'âge du bronze (validation visuelle) : maison de briques et stèle des lois au
## camp, héros la lance de bronze en main, maison ouverte, arbre des savoirs, peau de l'atelier.
## Usage : xvfb-run godot --path . --resolution 1920x1080 -s tests/capture_age_bronze.gd -- dossier_sortie

var _partie: Node
var _n := 0
var _dossier := "user://"
var _lieu := Vector2.ZERO


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dossier = args[0].trim_suffix("/") + "/"
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_age_bronze.json"
	root.get_node("Etat").effacer_sauvegarde()
	_partie = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_partie)


func _photo(nom: String) -> void:
	root.get_texture().get_image().save_png(_dossier + nom)


func _clairiere(k: Node, p0: Vector2) -> Vector2:
	for i in 40:
		var q := p0 + Vector2.from_angle(i * 2.4) * (150.0 + i * 40.0)
		k.suivre(q, true)
		var ok := true
		for dy in range(-60, 61, 20):
			for dx in range(-100, 101, 20):
				if not k.libre(q + Vector2(dx, dy), 8.0) or k.eau_a(q + Vector2(dx, dy)) != 0:
					ok = false
		if ok:
			return q.round()
	return p0


func _process(_delta: float) -> bool:
	_n += 1
	var e = root.get_node("Etat")
	var d = root.get_node("Donnees")
	var t = root.get_node("Technologies")
	if _n == 3:
		_partie.nouvelle_partie(7)
	if _n == 12:
		_partie.hud.fermer_panneau()
		var k: Node = _partie.monde
		_lieu = _clairiere(k, _partie.humain.position)
		_partie.humain.position = _lieu
		for tt in d.technologies:
			if t.epoque(tt["id"]) < t.epoque("bronze"):
				t.etats[tt["id"]]["etat"] = "maitrisee"
		for id in ["bronze", "briques", "lance_bronze", "ecriture", "poids_mesures", "lois_ecrites", "soufflet"]:
			t.etats[id]["etat"] = "eclairee"
			t.maitriser(id)
		t.points = 12
		e.ajouter({"lance_bronze": 1, "brique": 9, "balance": 1, "soufflet": 2, "bronze": 3, "cuir": 4, "argile": 6,
			"bois": 8, "tablette_argile": 2})
		e.equiper("lance_bronze")
		_partie._cadrer()
		k.placer_objet("feu_tribu", _lieu + Vector2(20, 45))
		k.placer_objet("maison_briques", _lieu + Vector2(-95, 25))
		k.placer_objet("stele_lois", _lieu + Vector2(75, 10))
		k.placer_objet("four_fondeur", _lieu + Vector2(120, 50))
		k.placer_objet("four_potier", _lieu + Vector2(-15, -45))
		k.suivre(_lieu, true)
	if _n in [200, 330]:
		_partie.hud.fermer_panneau()
	if _n == 415:      # mise en scène : clairière dégagée (le jeu, lui, refuse de bâtir sous un arbre)
		for o in _partie.monde._tous():
			if is_instance_valid(o) and "def" in o and not (o in _partie.monde.places) and o.position.distance_to(_lieu) < 210.0:
				o.visible = false
	if _n == 420:
		_photo("camp.png")
		_partie.hud.basculer("arbre")
		_partie.hud._arbre.aller_a_l_age("antiquite")
	if _n == 480:
		_photo("arbre.png")
		_partie.hud.fermer_panneau()
		_partie.hud.basculer("fabriquer")
	if _n == 500:
		var a: Node = _partie.hud.find_child("Atelier", true, false)
		if a:
			for id in ["brique", "balance", "soufflet", "lance_bronze"]:
				a.poser(id, 1)
	if _n == 520:
		_photo("atelier.png")
		_partie.hud.fermer_panneau()
		for o in _partie.monde.places:
			if is_instance_valid(o) and str(o.def["id"]) == "maison_briques":
				o.agir(e.membres[0]["id"])
	if _n == 620:
		_photo("dedans.png")
		quit()
	return false
