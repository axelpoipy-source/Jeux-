extends SceneTree
## Images des gisements et des mines (data/gisements.json), dans le vrai jeu, à plat ou en 3D :
## xvfb-run -s "-screen 0 1920x1080x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 -s tests/capture_mines.gd -- \
##   dossier graine vue3d|plat "objet,coups,dx,dy,zoom,lacet,plongée[,dedans]" ["…" …]
## objet : identifiant (fosse_malachite, galerie_or…), le plus près du départ ; coups : ceux déjà donnés ; dx, dy : où se
## tient le personnage depuis le gisement ; dedans : entré dans la galerie, tant de tronçons ouverts.

var _p: Node


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://capture_mines_%d.json" % OS.get_process_id()
	etat.effacer_sauvegarde()
	_p = load("res://scenes/carte.tscn").instantiate()
	var en3d := a[2] == "vue3d"
	_p.forcer_3d = en3d
	root.add_child(_p)
	for i in 3:
		await process_frame
	await _p.nouvelle_partie(int(a[1]))
	for i in 4:
		await process_frame
	_p.hud.fermer_panneau()
	var tech = root.get_node("Technologies")
	for id in tech.etats:
		tech.etats[id]["etat"] = "maitrisee"
	tech.progression_changee.emit()
	for x in [_p.hud, _p.get("guide")]:
		if x is CanvasLayer or x is CanvasItem:
			x.visible = false
	etat.ajouter({"pic_andouiller": 1})
	etat.equiper("pic_andouiller")
	for k in range(3, a.size()):
		var v := a[k].split(",")
		var o: Dictionary = _trouver(v[0])
		if o.is_empty():
			print("rien : ", v[0])
			continue
		etat.temps_jeu = 0.35 * float(etat._tribu()["duree_jour_s"])
		_p.humain.position = o["pos"] + (Vector2(float(v[2]), float(v[3])) if v.size() <= 7 else Vector2(0, 30))
		if v.size() <= 7:
			_p.monde.etats[o["cle"]] = {"usages": int(v[1]), "epuise": false, "repousse": 0.0, "restes": 0, "vie": -1.0}
		_p.monde.suivre(_p.humain.position, true)
		await _attendre(40)
		var q := _noeud(o["cle"])
		for i in 40:
			if q == null:
				await _attendre(10)
				q = _noeud(o["cle"])
		if q and q.usages != int(v[1]) and v.size() <= 7:
			q.depuis_dict(_p.monde.etats[o["cle"]])
		if q and v.size() <= 7:
			for u in int(v[1]):               # ce qui poussait là s'en va avec la terre
				q.usages = u + 1
				load("res://scripts/gisements.gd").creuse(q)
		if v.size() > 7 and q:
			for i in 12:
				if str(q.def["action"]) == "miner":
					q._agir(_p.humain.membre_id, true)
			_p.passer(q)
			await _attendre(200)
			var gen = _p.monde.gen
			var rang: int = gen.rang_grotte(_p.humain.position)
			gen.grottes[rang]["creuse"] = int(v[7])
			_p.monde.refaire_la_galerie(rang)
			_p.humain.position += Vector2(float(v[2]), float(v[3]))
		_p.monde.suivre(_p.humain.position, true)
		_p._cadrer()
		_p._zoom_cible = float(v[4])
		if en3d:
			_p.vue3d.lacet = deg_to_rad(float(v[5]))
			_p.vue3d.plongee = deg_to_rad(float(v[6]))
		await _attendre(150)
		var n := 0
		while en3d and n < 1200 and not _p.vue3d.complet():
			await process_frame
			n += 1
		await _attendre(60)
		RenderingServer.render_loop_enabled = true
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [a[0], v[0], k - 3])
		RenderingServer.render_loop_enabled = false
		print("image ", k - 3, " ", v[0], " ", q.usages if is_instance_valid(q) else "?")
	quit()


func _attendre(n: int) -> void:
	for i in n:
		await process_frame


func _trouver(id: String) -> Dictionary:
	var c0: Vector2i = _p.monde.morceau_de(_p.humain.position)
	var mieux := {}
	for x in range(-11, 12):
		for y in range(-11, 12):
			for o in _p.monde.gen.morceau(x, y)["objets"]:
				if o["id"] == id and (mieux.is_empty() or Vector2(o["pos"]).length() < Vector2(mieux["pos"]).length()):
					mieux = o
	return mieux


func _noeud(cle: String) -> Node:
	for o in _p.monde.objets.get_children():
		if "cle" in o and o.cle == cle and not o.is_queued_for_deletion():
			return o
	return null
