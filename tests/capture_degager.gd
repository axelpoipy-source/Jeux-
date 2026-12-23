extends SceneTree
## Captures du bâton à fouir (validation visuelle, 23/12) : le cercle avant, pendant, après, et le geste
## image par image vers la droite, de face et de dos.
## Usage (avec un affichage, ex. xvfb-run) : godot --path . -s tests/capture_degager.gd -- dossier [largeur hauteur]

var _p: Node
var _n := 0
var _t := 0.0
var _dos := "user://captures_degager"
var _fini := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dos = a[0]
	DirAccess.make_dir_recursive_absolute(_dos)
	DisplayServer.window_set_size(Vector2i(int(a[1]), int(a[2])) if a.size() > 2 else Vector2i(1920, 1080))
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_capture_degager.json"
	root.get_node("Etat").effacer_sauvegarde()
	root.get_node("Etat").regler_option("guide", false)
	_p = load("res://scenes/carte.tscn").instantiate()
	root.add_child(_p)


func _process(d: float) -> bool:
	_n += 1
	var E: Node = root.get_node("Etat")
	if _n == 3:
		_p.nouvelle_partie(7)
	elif _n == 10:
		_p.hud.fermer_panneau()
		root.get_node("Technologies").etats["taille_silex"]["etat"] = "maitrisee"
		E.ajouter({"biface": 1, "baton_fouir": 1})
		E.equiper("baton_fouir")
		_p.humain.position += Vector2(150, 60)
		_p.monde.placer_objet("granit_2", _p.humain.position + Vector2(34, 6))
	elif _n == 40:
		_image("1_avant")
		var h: Node = _p.humain
		for v in [Vector2(18, 0), Vector2(0, 18), Vector2(0, -18)]:
			h.geste(0.8, Callable(), h.position + v, "degager")
			var nom: String = ["profil", "face", "dos"][[Vector2(18, 0), Vector2(0, 18), Vector2(0, -18)].find(v)]
			_geste(h, nom)
			h._geste_restant = 0.0
		h.sprite.play(h._nom_repos())
		Input.action_press("agir")
	elif _n > 41 and _fini == 0:
		_t += d
		if _t > 5.0 and _t - d <= 5.0:
			_image("2_pendant")
		if _t > 90.0 or (_p._cercle != null and not _p.humain.occupe() and _p.humain.cible_objet == null and _t > 6.0 \
				and load("res://scripts/defrichage.gd").prochain(_p.monde, _p._centre_degage, _p.humain.position, _p.humain.evite) == null):
			print("cercle vidé en %.1f s" % _t)
			_image("3_apres")
			Input.action_release("agir")
			_fini = _n
	elif _fini > 0 and _n == _fini + 5:
		quit()
		return true
	return false


## Le personnage et l'outil, une image sur deux, rassemblés sur une bande.
func _geste(h: Node, nom: String) -> void:
	var sf: SpriteFrames = h.sprite.sprite_frames
	var nb := sf.get_frame_count(h.sprite.animation)
	var bande := Image.create(90 * nb, 90, false, Image.FORMAT_RGBA8)
	for i in nb:
		h.sprite.frame = i
		h._maj_outil_main()
		for n in [h.sprite, h._outil_main]:
			var t: AtlasTexture = n.sprite_frames.get_frame_texture(n.animation, i) if n is AnimatedSprite2D else n.texture
			var im := t.atlas.get_image()
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_RGBA8)
			var k := float(im.get_width()) / t.atlas.get_width()
			im = im.get_region(Rect2i(Rect2(t.region.position * k, t.region.size * k)))
			var coin: Vector2 = n.position + n.offset - (t.region.size / 2.0 if n.centered else Vector2.ZERO)
			bande.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(coin * 2.0) + Vector2i(90 * i + 36, 78))
	bande.save_png("%s/geste_%s.png" % [_dos, nom])


func _image(nom: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_dos, nom])
