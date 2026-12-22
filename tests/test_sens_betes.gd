extends SceneTree
## Un animal avance toujours tête la première (Axel, 22/12 : corbeau et poissons à reculons). Toutes
## les bêtes, tous les oiseaux (au sol et en vol) et tous les poissons vont dans tous les sens : l'image
## se tourne du côté du déplacement, et une bête dessinée seulement de profil ne monte ni ne descend
## jamais tout droit. Vérifie aussi que les poissons sont dessinés la tête à droite, comme les autres.
## Usage : godot --headless --path . -s tests/test_sens_betes.gd

var ok := true
var D: Node


func _initialize() -> void:
	D = root.get_node("Donnees")
	root.get_node("Etat").FICHIER_SAUVEGARDE = "user://sauvegarde_sens_test.json"
	_jouer()


func verifier(cond: bool, texte: String) -> void:
	print(("ok " if cond else "ÉCHEC ") + texte)
	if not cond:
		ok = false


func _jouer() -> void:
	_tetes_a_droite()
	var p: Node = load("res://scenes/carte.tscn").instantiate()
	root.add_child(p)
	await process_frame
	p.nouvelle_partie(7)
	for _i in 20:
		await process_frame
	var monde: Node = p.monde
	var eau := _eau_large(monde)
	var depart: Vector2 = p.humain.position
	for id in D.objets:
		var d: Dictionary = D.objets[id]
		if not d.has("sprite") or not (d.has("comportement") or d.has("aquatique")) or d.get("comportement", {}).has("voler"):
			continue
		var pas := 0
		var recule := 0
		var raide := 0
		var profil: bool = not d["sprite"].has("directions")
		for essai in 4:
			var o: Node = monde._creer(id, "sens%d" % essai, eau if d.has("aquatique") else depart + Vector2(60 * (essai % 2 * 2 - 1), 60 * (essai / 2 * 2 - 1)))
			o.set_process(false)
			o.visible = true      # les marchands n'existent qu'à partir du bronze
			for _i in 500:
				var avant: Vector2 = o.position
				if d.has("aquatique"):
					o._nager(0.1)
				else:
					o._bouger(0.1)
				var v: Vector2 = o.position - avant
				if not o.visible or v.length() < 0.05 or v.length() > 40.0:
					continue
				pas += 1
				var anim := String(o.sprite.animation)
				if not (anim.ends_with("_face") or anim.ends_with("_dos")):
					recule += int(absf(v.x) > 0.01 and (v.x < 0.0) != o.sprite.flip_h)
				raide += int(profil and absf(v.y) > absf(v.x) * 1.3)
			o.free()
		# l'envol, dans seize directions
		if d.get("comportement", {}).get("craintif", {}).get("envol", false):
			for k in 16:
				var o: Node = monde._creer(id, "vol%d" % k, depart + Vector2.RIGHT.rotated(TAU * k / 16.0) * 12.0)
				o.set_process(false)
				for _i in 12:
					var avant: Vector2 = o.position
					o._bouger(0.1)
					var v: Vector2 = o.position - avant
					if v.length() > 0.05 and o._peur == "envol":
						pas += 1
						recule += int((v.x < 0.0) != o.sprite.flip_h)
						raide += int(absf(v.y) > absf(v.x) * 1.3)
				o.free()
		verifier(pas > 20 and recule == 0 and raide == 0, "%s : %d pas, %d à reculons, %d de côté" % [id, pas, recule, raide])
	# un poisson échoué retourne à l'eau tout seul
	var rive := eau
	while monde.eau_a(rive) != 0:
		rive.x += 4.0
	var f: Node = monde._creer("poisson", "echoue", rive + Vector2(8, 0))
	f._nager(0.1)
	verifier(f.visible and f.dans_l_eau_entier(f.position), "un poisson échoué retourne à l'eau")
	print("RÉUSSI" if ok else "ÉCHOUÉ")
	quit(0 if ok else 1)


## Le milieu d'une eau assez large pour nager.
func _eau_large(monde: Node) -> Vector2:
	for r in range(0, 6000, 32):
		for k in 32:
			var q: Vector2 = (Vector2.RIGHT.rotated(TAU * k / 32.0) * r).snapped(Vector2(16, 16))
			var libre := true
			for dx in range(-48, 49, 16):
				for dy in range(-32, 33, 16):
					libre = libre and monde.eau_a(q + Vector2(dx, dy)) != 0
			if libre:
				return q
	return Vector2.ZERO


## La queue d'un poisson finit large, son museau en pointe : la queue doit être à gauche.
func _tetes_a_droite() -> void:
	for id in D.objets:
		var d: Dictionary = D.objets[id]
		if not d.has("aquatique"):
			continue
		var c := Vector2i(int(d["sprite"]["cadre"][0]) * 2, int(d["sprite"]["cadre"][1]) * 2)
		var im: Image = D.texture(d["sprite"]["feuille"]).get_image().get_region(Rect2i(Vector2i.ZERO, c))
		var u := im.get_used_rect()
		var bouts := [0, 0]
		for y in range(u.position.y, u.end.y):
			for k in 2:
				bouts[0] += int(im.get_pixel(u.position.x + k, y).a > 0.5)
				bouts[1] += int(im.get_pixel(u.end.x - 1 - k, y).a > 0.5)
		verifier(bouts[0] > bouts[1], "%s : dessiné la tête à droite" % id)
