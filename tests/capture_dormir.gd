extends SceneTree
## Film du sommeil (validation visuelle) : lits, sol et hutte, joueur, femme, homme et enfant.
## Usage (avec un affichage, ex. xvfb-run) :
##   godot --path . --resolution 960x540 -s tests/capture_dormir.gd -- dossier_de_sortie
## « vue3d » après le dossier : quatre images de la vue en 3D, de jour et de nuit (demande --fixed-fps 60).
## Sortie : dormir_000.png… (vingt-cinq images par seconde).

var _dossier := "user://"


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dossier = a[0]
	var E: Node = root.get_node("Etat")
	E.FICHIER_SAUVEGARDE = "user://sauvegarde_dormir_capture.json"
	E.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	for i in 3:
		await process_frame
	if "vue3d" in a:
		p.forcer_3d = true
		RenderingServer.render_loop_enabled = false      # rien ne se dessine entre deux images : --fixed-fps 60 obligatoire
	p.nouvelle_partie(7)
	for i in 3:
		await process_frame
	p.hud.fermer_panneau()
	for i in 5:
		E.ajouter_membre(-1 if i != 2 else 6.0)
	E.temps_jeu = 0.4 * float(E._tribu()["duree_jour_s"])
	for i in 20:
		await process_frame
	var h: Node2D = p.humain
	var km: Node = p.monde
	var centre: Vector2 = h.position
	for r in range(0, 800, 16):
		var trouve := false
		for k in 16:
			var q: Vector2 = h.position + Vector2(r, 0).rotated(TAU * k / 16.0)
			var libre := true
			for dx in range(-110, 111, 20):
				for dy in range(-50, 51, 20):
					if km.eau_a(q + Vector2(dx, dy)) != 0:
						libre = false
			if libre:
				centre = q
				trouve = true
				break
		if trouve:
			break
	h.position = centre
	for i in 60:
		await process_frame
	for o in km.find_children("*", "Node2D", true, false):
		if not ("membre_id" in o) and o.get_parent() != null and not ("membre_id" in o.get_parent()) and "def" in o \
				and o.global_position.distance_to(centre) < 200.0:
			o.visible = false
	var lits := ["lit_feuilles", "couche_feuilles", "couche_peaux", "litiere_herbes", "", "hutte_herbes"]
	if "hutte" in a:                    # le joueur dans la hutte
		lits = ["hutte_herbes", "", "", "", "", ""]
	var gens: Array = p.humains.values()
	gens.erase(h)
	gens.push_front(h)
	var scenes := []
	for i in lits.size():
		var ou := centre + Vector2([-6, -60, 44, -60, -6, 78][i], -14 if i < 3 else 40)
		var g: Node2D = gens[i]
		g.set_process(false)
		if g._lisere:
			g._lisere.visible = false
		g.position = ou
		var lit: Node2D = km.placer_objet(lits[i], ou) if lits[i] != "" else null
		g.geste(8.0, Callable(), lit.position if lit else null, "dormir")
		g._sommeil.set_process(false)
		scenes.append(g._sommeil)
	p._zoom_cible = 4.0
	for n in p.get_children():          # le monde seul, sans l'interface
		if n is CanvasLayer:
			n.visible = false
	p.hud.visible = false
	for i in 60:
		await process_frame
	if "vue3d" in a:
		p.hud.visible = true
		for k in 4:
			E.temps_jeu = [0.4, 0.4, 0.9, 0.9][k] * float(E._tribu()["duree_jour_s"])
			p._zoom_cible = [4.0, 2.0, 2.0, 1.3][k]
			for s in scenes:
				s._t = 4.0
				s._duree = INF
				s._montrer()
			for i in 150:
				await process_frame
			for s in scenes:
				s._t = 4.0
			RenderingServer.render_loop_enabled = true
			for i in 5:
				await process_frame
			root.get_texture().get_image().save_png(_dossier.path_join("dormir3d_%d.png" % k))
			RenderingServer.render_loop_enabled = false
		E.effacer_sauvegarde()
		quit()
		return
	for k in 200:
		for s in scenes:
			s._t = k * 0.04
			s._montrer()
			s.queue_redraw()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(_dossier.path_join("dormir_%03d.png" % k))
	E.effacer_sauvegarde()
	quit()
