extends SceneTree
## Captures des tenues d'époque (data/tenues_epoque.json) : à chaque époque, les gens de la tribu
## alignés (habit léger devant, chaud derrière) puis le même village voisin. « avant » : les mêmes vues
## sans tenue d'époque, pour comparer.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_tenues_epoque.gd -- dossier_de_sortie epoque [avant]

const LARGEUR := 34.0

var _p: Node
var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://capture_tenues_%s.json" % "_".join(_args.slice(1))
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)
	_jouer.call_deferred()


func _images(n: int) -> void:
	for i in n:
		await process_frame


func _prendre(nom: String) -> void:
	_p.hud.fermer_panneau()
	if is_instance_valid(_p.hud._bandeau_age):
		_p.hud._bandeau_age.free()
	await _images(3)
	await RenderingServer.frame_post_draw
	var suffixe := "avant" if _args.has("avant") else "apres"
	root.get_texture().get_image().save_png(_args[0].path_join("%s_%s_%s.png" % [_args[1], nom, suffixe]))


func _jouer() -> void:
	var E: Node = root.get_node("Etat")
	var T: Node = root.get_node("Technologies")
	var D: Node = root.get_node("Donnees")
	await _images(3)
	await _p.nouvelle_partie(7)
	await _images(5)
	if _p.hud.guide:
		_p.hud.guide.visible = false
		_p.hud.guide.process_mode = Node.PROCESS_MODE_DISABLED
	var k: Node = _p.monde
	if k.cite:
		k.cite.process_mode = Node.PROCESS_MODE_DISABLED
	var mv: Node = k.vivant
	var epoques: Array = D.tenues_epoque["epoques"]
	var savoir := ""
	for e in epoques:
		if e["id"] == _args[1]:
			savoir = e["savoir"]
	if _args.has("avant"):
		D.tenues_epoque["epoques"] = []

	# l'histoire du joueur, jusqu'au savoir qui ouvre cette époque
	E.signaler("feu_tribu_allume")
	mv._eveiller(E.temps_jeu)
	var jour: float = mv.jour_s()
	mv.eveil = E.temps_jeu - jour * 80.0
	var limite := float(D.technologies_par_id[savoir].get("il_y_a_ans", 0))
	for t in D.technologies:
		var ans := float(t.get("il_y_a_ans", 0))
		if ans >= limite:
			T.etats[t["id"]]["etat"] = "maitrisee"
			mv.maitrises[t["id"]] = E.temps_jeu - jour * (8.0 + minf(60.0, (ans - limite) / 500.0))
	mv.invalider()
	T.progression_changee.emit()
	_p.hud._maj_age()
	_p.humain.mettre_a_jour_apparence()

	# les gens de la tribu, sur un pré dégagé
	var h: Vector2 = _p.humain.position
	for i in 60:
		var q: Vector2 = h + Vector2.from_angle(i * 2.4) * (60.0 + i * 40.0)
		k.suivre(q, true)
		var sec := true
		for dy in range(-90, 111, 25):
			for dx in range(-180, 181, 30):
				sec = sec and k.eau_a(q + Vector2(dx, dy)) == 0
		if sec:
			h = q.round()
			break
	_p.humain.position = h
	k.suivre(h, true)
	_p._cadrer()
	await _images(20)
	for o in k._tous():
		if is_instance_valid(o) and "def" in o and absf(o.position.x - h.x) < 220.0 and absf(o.position.y - h.y) < 130.0:
			o.visible = false
	_p.humain.visible = false
	var choix := ["gris", "blanchi", "ocre_rouge", "ocre_jaune", "cuir", "fume"]
	for rang in 2:
		for i in 6:
			var m := {"variante": i % 3, "id": i, "apparence": {"vetement": choix[(i + rang) % 6]}}
			var sp: AnimatedSprite2D = load("res://scripts/apparence.gd").sprite_membre(m, ["vetement_leger", "vetement_chaud"][rang], i != 5)
			k.objets.add_child(sp)
			sp.position = h + Vector2((i - 2.5) * LARGEUR, 34 - rang * 52)
			sp.play(load("res://scripts/fabrique_sprites.gd").nom(sp, "idle", "face"))
	await _images(5)
	_p.hud.visible = false    # rien devant les visages
	await _prendre("gens")
	_p.hud.visible = true

	# le voisin le plus gros des environs
	var site := {}
	for tt in mv._territoires_autour(Vector2.ZERO, 6000.0):
		var s: Dictionary = mv.site(tt)
		if s.is_empty() or not mv.etat_site(s, E.temps_jeu)["actif"]:
			continue
		if site.is_empty() or mv.etat_site(s, E.temps_jeu)["habitants"] > mv.etat_site(site, E.temps_jeu)["habitants"]:
			site = s
	var c: Vector2 = site["centre"] + Vector2(0, 60)
	_p.humain.position = c + Vector2(900, 0)
	k.suivre(_p.humain.position, true)
	mv.maj()
	_p.humain.position = c
	_p.humain.visible = true
	k.suivre(c, true)
	_p._cadrer()
	await _images(50)
	print(_args[1], " voisin ", mv.etat_site(site, E.temps_jeu)["epoque"])
	await _prendre("voisins")
	E.effacer_sauvegarde()
	quit()
