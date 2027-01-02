extends SceneTree
## Une bête en 3D bouge sans à-coup, près ou loin (Axel, 02/01/2027 : « les animations des animaux doivent être plus
## fluides », « des à-coups, comme des retours en arrière »). On suit, image par image, l'endroit où on la voit et la pose de
## ses pattes : ni bond, ni recul, ni pose figée, au pas comme à la fuite.
## Usage : godot --headless --fixed-fps 60 --path . -s tests/test_betes_fluides.gd

const PAR_S := 60.0
var _ko := 0


func _verifier(oui: bool, quoi: String) -> void:
	print(("ok " if oui else "ÉCHEC ") + quoi)
	_ko += int(not oui)


func _initialize() -> void:
	var etat = root.get_node("Etat")
	etat.FICHIER_SAUVEGARDE = "user://betes_fluides.json"
	etat.effacer_sauvegarde()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	p.forcer_3d = true
	root.add_child(p)
	for i in 3:
		await process_frame
	await p.nouvelle_partie(42)
	p.hud.fermer_panneau()
	etat.creatif = true
	var v: Node3D = p.vue3d
	v.regler_la_qualite(2)                # celle d'un ordinateur au départ
	var n := 0
	while n < 1500 and (n < 90 or not v.complet()):
		await process_frame
		n += 1
	var h: Vector2 = p.humain.position
	var vers := Vector2(-sin(v.lacet), -cos(v.lacet))      # devant la caméra
	var par_sorte: Array = ["biche", "cheval", "loup", "mammouth", "lapin", "corbeau"]
	var suivis: Array = []
	for m in [8.0, 20.0, 33.0, 46.0]:
		for k in par_sorte.size():
			var ou := Vector2.INF
			for essai in 200:             # un endroit sec et libre à cette distance
				var q: Vector2 = h + vers.rotated((k - 2.5) * 0.13 + essai * 0.37 * (1 if essai % 2 else -1) * 0.1) * (m + essai * 0.02) * 16.0
				if p.monde.eau_a(q) == 0 and p.monde.libre(q, 14.0):
					ou = q
					break
			if ou != Vector2.INF:
				suivis.append([p.monde._creer(par_sorte[k], "fluide_%d_%d" % [int(m), k], ou), m])
	for i in 90:
		await process_frame
	for acte in ["au calme", "en fuite"]:
		var releve := {}
		for i in (900 if acte == "au calme" else 240):
			for s in suivis:
				var o: Node2D = s[0]
				if not is_instance_valid(o):
					continue
				if acte == "en fuite" and i % 30 == 0 and o.def["comportement"].has("craintif"):
					o._fuite_blessee = etat.temps_jeu + 1.0
					o._menace = h
				if acte == "en fuite" and not o.def["comportement"].has("craintif"):
					continue
				var a = v._acteurs.get(o.get_instance_id())
				if a == null or not a.visible or a.rythme >= 10 or o.abattue:
					continue
				if not releve.has(o):
					releve[o] = [[], [], [], s[1], []]
				releve[o][0].append(Vector2(a.position.x, a.position.z))
				releve[o][1].append(a._cap)
				releve[o][2].append(_pose(a))
				releve[o][4].append(i)
			await process_frame
		var bilan := {}
		for o in releve:
			var r: Array = releve[o]
			var x: Array = _juger(r)
			var cle := "%s à %d m" % [o.def["id"] if is_instance_valid(o) else "?", r[3]]
			bilan[cle] = x
			print("   %-9s %-18s vitesse max %.1f m/s ; à-coup %.2f m/s d'une image à l'autre ; recul %.3f m ; images figées %d %% ; pose %.1f°" % ([acte, cle] + x))
		var pire := [0.0, 0.0, 0.0, 0.0]
		for x in bilan.values():
			for k in 4:
				pire[k] = maxf(pire[k], x[k + 1])
		_verifier(bilan.size() >= 12, "%s : %d bêtes suivies" % [acte, bilan.size()])
		_verifier(pire[0] < 0.75, "%s : jamais d'à-coup (au pire %.2f m/s d'une image à l'autre)" % [acte, pire[0]])
		_verifier(pire[1] < 0.03, "%s : jamais à reculons (au pire %.3f m)" % [acte, pire[1]])
		_verifier(pire[2] < 2.0, "%s : elle avance à chaque image (au pire %d %% figées)" % [acte, pire[2]])
	print("test_betes_fluides : ", "OK" if _ko == 0 else "%d échec(s)" % _ko)
	quit(1 if _ko else 0)


## Les angles des os tels qu'on les voit, pour savoir de combien la pose change d'une image à l'autre.
var _vues: Dictionary = {}


func _pose(a: Node3D) -> Array:
	var s: Skeleton3D = a._corps.find_children("*", "Skeleton3D", true, false)[0]
	if not _vues.has(s):
		_vues[s] = []
		s.skeleton_updated.connect(func(): _vues[s] = range(s.get_bone_count()).map(func(k): return s.get_bone_pose_rotation(k)))
	return _vues[s]


func _juger(r: Array) -> Array:
	var p: Array = r[0]
	var vmax := 0.0
	var coup := 0.0
	var recul := 0.0
	var figees := 0
	var marche := 0
	var saut := 0.0
	var long := 0.0                          # recul d'affilée
	var v0 := Vector2.ZERO
	var suite := 0                           # images d'affilée où on la voit
	for i in range(1, p.size()):
		if r[4][i] - r[4][i - 1] > 1:            # sortie de l'image un moment, puis revenue : ce n'est pas un bond
			suite = 0
			long = 0.0
			continue
		suite += 1
		var v: Vector2 = (p[i] - p[i - 1]) * PAR_S
		vmax = maxf(vmax, v.length())
		if suite > 1:
			coup = maxf(coup, v.distance_to(v0))
		v0 = v
		var cap := Vector2(sin(r[1][i]), cos(r[1][i]))
		long = long - v.dot(cap) / PAR_S if v.dot(cap) < -0.02 else 0.0
		recul = maxf(recul, long)
		if suite > 4 and p[i].distance_to(p[i - 4]) * PAR_S / 4.0 > 0.25:
			marche += 1
			figees += int(v.length() < 0.02)
		for k in mini(r[2][i].size(), r[2][i - 1].size()):
			saut = maxf(saut, rad_to_deg(r[2][i][k].angle_to(r[2][i - 1][k])))
	return [vmax, coup, recul, 100.0 * figees / maxi(1, marche), saut]
