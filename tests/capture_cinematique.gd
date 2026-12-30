extends SceneTree
## Captures de la cinématique d'ouverture, seule, à des instants donnés (secondes), ou le film entier.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . -s tests/capture_cinematique.gd -- dossier silhouette [instant…]
##   godot --path . --write-movie film.avi --fixed-fps 30 -s tests/capture_cinematique.gd -- film silhouette

func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await process_frame
	if "vue3d" in args:                 # comme dans la version 3D : aucun pixel
		args.erase("vue3d")
		root.get_node("Donnees").passer_au_lisse(true)
		root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var A = load("res://scripts/apparence.gd")
	var couche := CanvasLayer.new()
	couche.scale = Vector2(2, 2)
	root.add_child(couche)
	var c = load("res://scripts/cinematique.gd").new()
	c.personne = A.completer({"silhouette": args[1]})
	couche.add_child(c)
	c.placer(root.get_visible_rect().size / 2.0)
	c.monde_pret()
	if args[0] == "film":
		c._passer.modulate.a = 0.0
		c._demarrer.modulate.a = 0.0
		while c.temps < c.duree:
			await process_frame
		quit()
		return
	c.set_process(false)
	print("durée %.1f s" % c.duree)
	var instants: Array = args.slice(2)
	if instants.is_empty():      # le milieu et la fin de chaque scène
		for s in c.scenes:
			print("%-10s %5.1f -> %5.1f" % [s["decl"]["id"], s["debut"], s["fin"]])
			for f in [0.45, 0.88]:
				instants.append(lerpf(s["debut"], s["fin"], f))
	for t in instants:
		c.temps = float(t)
		c._montrer()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join("%05.1f.png" % float(t)))
	quit()
