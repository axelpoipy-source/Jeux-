extends SceneTree
## Vue d'ensemble de la carte d'une graine (un pixel par sommet, pas de pas cases), pour régler
## les seuils de data/carte/generation.json. Usage :
##   godot --headless --path . -s tests/apercu_carte.gd -- sortie.png [graine] [rayon_cases] [pas]

func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var g := int(a[1]) if a.size() > 1 else 7
	var r := int(a[2]) if a.size() > 2 else 600
	var pas := int(a[3]) if a.size() > 3 else 4
	var gen = load("res://scripts/generateur_carte.gd").new(g)
	var d: Node = root.get_node("Donnees")
	var couleurs := {"eau_profonde": "ciel_1", "eau": "eau_1", "sable": "sable_2", "rive": "terre_3",
		"marais": "vegetation_1", "steppe": "vegetation_4", "herbe": "vegetation_3", "foret": "vegetation_0",
		"toundra": "pierre_2", "roche": "pierre_1", "neige": "ciel_4"}
	var n := 2 * r / pas
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var s: Array = gen.sommet_brut(-r + x * pas, -r + y * pas)
			img.set_pixel(x, y, d.couleur(couleurs[gen.terrains[s[0]]["id"]]))
	img.save_png(a[0])
	quit()
