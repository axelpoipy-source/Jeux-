extends SceneTree
## Où passe la mémoire des images dans la version 3D : ce que chaque étape ajoute, puis les images gardées, par dossier.
## xvfb-run -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/mesure_memoire.gd -- [fenetres]

var _avant := 0.0


func _dire(quoi: String) -> void:
	var t := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6
	print("%-34s images %7.1f Mo (%+.1f), modèles %.1f, calcul %.1f" % [quoi, t, t - _avant, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6, Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6])
	_avant = t


func _dessiner() -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	RenderingServer.render_loop_enabled = false          # rien à dessiner en attendant (demande --fixed-fps 60)


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	_dire("au lancement")
	var etat := root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://mesure_memoire.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	_dire("la scène posée")
	for i in 3:
		await process_frame
	await _dessiner()
	_dire("première image")
	await p.nouvelle_partie(42)
	p.hud.fermer_panneau()
	_dire("la partie créée")
	var n := 0
	while n < 1500 and (n < 90 or not p.vue3d.complet()):
		await process_frame
		n += 1
	_dire("le paysage bâti")
	await _dessiner()
	_dire("et dessiné")
	var d := root.get_node("Donnees")
	var par := {}
	var somme := 0
	var l := []
	for c in d._textures:
		var t: Texture2D = d._textures[c]
		if t == null:
			continue
		var o: int = t.get_image().get_data_size()
		var k: String = c.get_base_dir()
		par[k] = par.get(k, 0) + o
		somme += o
		l.append([o, c])
	print("images gardées par Donnees : %d, %.1f Mo" % [d._textures.size(), somme / 1e6])
	var cles := par.keys()
	cles.sort_custom(func(a, b): return par[a] > par[b])
	for k in cles.slice(0, 25):
		print("  %7.1f Mo  %s" % [par[k] / 1e6, k])
	l.sort_custom(func(a, b): return a[0] > b[0])
	for x in l.slice(0, 25):
		print("    %6.2f Mo %s" % [x[0] / 1e6, x[1]])
	quit()
