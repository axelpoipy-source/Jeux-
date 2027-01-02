extends Node3D
## Tout le décor immobile de la 3D (arbres, plantes, rochers…). Une même espèce se dessine d'un seul trait pour tout le
## paysage : de près le modèle entier, plus loin sa version légère, au fond une silhouette ; l'ombre vient toujours de la
## version légère. Les listes se refont en tournant, un petit bout par image : rien ne saccade.

const BUDGET_US := 1100
const CARRE := 8.0
const TOURNE := 0.16                   # ce que l'œil tourne avant que les silhouettes d'autour s'allument (radians)
const TAS := 7                         # six listes pour l'image, une pour ce qui attend autour
var vue: Node3D
var _par_nom: Dictionary = {}          # modèle -> {morceau: [[milieu, rayon, places, 20 nombres par place], …]}, un par carré de 8 m
var _traits: Dictionary = {}           # modèle -> [près, moyen, loin, ombre, ombre au loin, horizon] (MultiMeshInstance3D)
var _blocs: Dictionary = {}            # modèle -> {morceau: [milieu, rayon, nombres]} : les mêmes, tout le morceau ensemble
var _tailles: Dictionary = {}          # modèle -> ce que le plus grand dépasse de son pied (mètres)
var _portees: Dictionary = {}          # modèle -> [près, moyen, plus rien] (mètres)
var _file: Array = []
var _av := Vector3.FORWARD
var _vire := 0.0
var _coin := 1.0                       # l'angle du coin de l'image, un tour de tête compris
var _vu_de := Vector3.INF
var _vu_vers := Vector3.ZERO


func configurer(v: Node3D) -> void:
	vue = v


func vider() -> void:
	for c in _tombes.values():
		c["corps"].queue_free()
	_tombes.clear()
	for nom in _effaces:
		for e in _effaces[nom].values():
			e["corps"].queue_free()
	_effaces.clear()
	for t in _traits.values():
		for mi in t:
			if mi:
				mi.queue_free()
	for l in _rouages.values():
		for r in l:
			r.queue_free()
	_rouages.clear()
	_par_nom.clear()
	_blocs.clear()
	_traits.clear()
	_file.clear()
	_tries.clear()


## Ce que le morceau m montre : {modèle: [[Transform3D, chaleur du pays], …]}.
func poser(m: Vector2i, quoi: Dictionary) -> void:
	for nom in _par_nom:
		_blocs[nom].erase(m)
		if _par_nom[nom].erase(m) and not quoi.has(nom):
			_presser(nom)
	for r in _rouages.get(m, []):
		r.queue_free()
	_rouages.erase(m)
	for nom in quoi:
		for e in quoi[nom]:
			if e.size() > 3 and vue.Rouage.vaut(vue, nom, e[3], e[2]):
				var r: Node3D = vue.Rouage.monter(vue, nom, e[3], e[2])
				r.transform = e[0]
				add_child(r)
				if not _rouages.has(m):
					_rouages[m] = []
				_rouages[m].append(r)
	for nom in quoi:
		var carres := {}
		var long := 0.0
		for e in quoi[nom]:
			var t: Transform3D = e[0]
			var b := t.basis
			long = maxf(long, maxf(b.x.length_squared(), maxf(b.y.length_squared(), b.z.length_squared())))
			var k := Vector2i((Vector2(t.origin.x, t.origin.z) / CARRE).floor())
			if not carres.has(k):
				carres[k] = [Vector3.ZERO, 0.0, PackedVector3Array(), PackedFloat32Array()]
			carres[k][2].append(t.origin)
			carres[k][3].append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z, 1.0, 1.0, 1.0, 1.0, e[1], e[4] if e.size() > 4 else 0.0, 0.0, 0.0]))
		for c in carres.values():
			for q in c[2]:
				c[0] += q / c[2].size()
			for q in c[2]:
				c[1] = maxf(c[1], c[0].distance_to(q))
		var l := carres.values()
		if not _par_nom.has(nom):
			_par_nom[nom] = {}
			_blocs[nom] = {}
			_creer(nom)
		_par_nom[nom][m] = l
		var boite: AABB = vue.maillage(nom).get_aabb().merge(vue.maillage(nom + _suffixe(nom, 5)).get_aabb())
		_tailles[nom] = maxf(_tailles.get(nom, 0.0), boite.position.abs().max(boite.end.abs()).length() * sqrt(long))
		_blocs[nom].erase(m)
		if l.size() > 1:
			var bas: Vector3 = Vector3.INF
			var haut: Vector3 = -Vector3.INF
			var tout := PackedFloat32Array()
			for c in l:
				tout.append_array(c[3])
				for q in c[2]:
					bas = bas.min(q)
					haut = haut.max(q)
			_blocs[nom][m] = [(bas + haut) * 0.5, bas.distance_to(haut) * 0.5, tout]
		_presser(nom)


var _rouages: Dictionary = {}          # morceau -> ailes, roues et balanciers de ce qu'il montre


func oublier(m: Vector2i) -> void:
	poser(m, {})


var _tries: Dictionary = {}            # modèle -> [place de l'œil, son cap] quand sa liste a été faite


func _presser(nom: String) -> void:
	_tries.erase(nom)
	_file.erase(nom)
	_file.push_front(nom)


## Le modèle de chaque liste : de près, à mi-distance, au loin, les deux ombres (près, loin), l'horizon, puis les
## silhouettes qui attendent hors de l'image : elles ne s'allument que si l'œil a bougé depuis ce tri (_attendre).
func _suffixe(nom: String, k: int) -> String:
	var leger: bool = vue.finesse < 0.75               # un appareil modeste : des ombres plus simples
	for suf in [[""], ["_moyen"], ["_loin"], ["_loin" if leger else "_moyen"], ["_fond", "_loin"] if leger else ["_loin"], ["_fond", "_loin"]][mini(k, 5)]:
		if suf == "" or ResourceLoader.exists("res://assets/modeles/%s%s.glb" % [nom, suf]):
			return suf
	return ""


func _creer(nom: String) -> void:
	var fruits := nom.ends_with("_f")
	var t := []
	_mesurer(nom)
	for k in TAS:
		var suf := _suffixe(nom, k)
		if fruits and k > 0:
			t.append(null)
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true                     # sans elles, ce rendu multiplie les couleurs du modèle par zéro
		mm.use_custom_data = true
		mm.mesh = vue.maillage(nom + suf)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-4000, -500, -4000), Vector3(8000, 1000, 8000))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if k == 3 or k == 4 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		t.append(mi)
	_traits[nom] = t


## Jusqu'où chaque espèce garde son modèle entier, puis sa version légère.
func _mesurer(nom: String) -> void:
	var fruits := nom.ends_with("_f")
	var haut: float = vue.maillage(nom).get_aabb().size.y
	var large: float = maxf(haut, vue.maillage(nom).get_aabb().size.x)
	var c: Dictionary = vue.conf["decor"]
	_portees[nom] = [clampf(large * float(c["pres_par_m"]), c["pres_m"][0], c["pres_m"][1]) * vue.finesse, clampf(large * float(c["moyen_par_m"]), c["moyen_m"][0], c["moyen_m"][1]) * vue.finesse * vue.portee_haute,
		float(c["loin_petit_m"]) * sqrt(vue.finesse) * vue.portee_haute if large < 1.0 else (float(c["loin_moyen_m"]) * sqrt(vue.finesse) * maxf(1.0, vue.portee_haute) if large < 2.4 else 1000.0)]
	if fruits:
		_portees[nom] = [float(c["fruits_m"]), 0.0, float(c["fruits_m"])]


func revoir_les_portees() -> void:
	_tries.clear()
	for nom in _portees:
		_mesurer(nom)
	for nom in _traits:
		for k in [3, 4]:
			if _traits[nom][k] != null:
				_traits[nom][k].multimesh.mesh = vue.maillage(nom + _suffixe(nom, k))


## L'arbre qu'on vient d'abattre bascule pour de bon : il craque, pivote au bord de sa souche, se couche sur le terrain
## tel qu'il est, puis s'efface (scripts/arbre_tombant.gd donne l'instant et le côté).
const ArbreCoupe := preload("res://scripts/arbre_tombant.gd")
const COUPE_M := 0.34
var _tombes: Dictionary = {}           # ArbreTombant -> {corps, pose, axe, pivot, part}


func _suivre_les_chutes() -> void:
	for a in get_tree().get_nodes_in_group("arbres_tombants"):
		if not _tombes.has(a):
			var nom: String = vue.modele_de(a.arbre, a.ou)
			if nom != "":
				_tombes[a] = _coucher(a, nom)
	for a in _tombes.keys():
		var c: Dictionary = _tombes[a]
		if not is_instance_valid(a) or a.is_queued_for_deletion():
			c["corps"].queue_free()
			_tombes.erase(a)
			continue
		var pied: Vector3 = vue.vers3(a.ou)
		var tour := Basis(c["axe"], deg_to_rad(a.penche()) * float(c["part"]))
		c["corps"].transform = Transform3D(tour * c["base"], pied + c["pivot"] - tour * c["pivot"])
		if a.modulate.a < 1.0:
			if c["matieres"].is_empty():
				for mi in c["corps"].find_children("*", "MeshInstance3D", true, false) + [c["corps"]]:
					for k in mi.mesh.get_surface_count():
						var mt := _pali(mi.get_surface_override_material(k) if mi.get_surface_override_material(k) != null else mi.mesh.surface_get_material(k))
						if mt != null:
							mi.set_surface_override_material(k, mt)
							c["matieres"].append(mt)
			for mt in c["matieres"]:
				mt.set_shader_parameter("efface", maxf(a.modulate.a, 0.0))


func _coucher(a: ArbreCoupe, nom: String) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = vue.maillage(nom)
	var base: Basis = vue.pose_de(a.arbre, nom, a.ou, Vector3.ZERO).basis
	var e := base.get_scale().y
	var r: float = float(Formes.de(nom).get("r", 0.25)) * 0.8
	for k in mi.mesh.get_surface_count():                # coupé au-dessus de la souche, son bois clair se voit
		var mt: Material = mi.mesh.surface_get_material(k)
		if mt is ShaderMaterial and mt.shader == (vue.matiere("argile") as ShaderMaterial).shader:
			var m2: ShaderMaterial = mt.duplicate()
			m2.set_shader_parameter("coupe_bas", COUPE_M / e)
			mi.set_surface_override_material(k, m2)
	var bout := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r
	cy.bottom_radius = r
	cy.height = 0.04
	cy.radial_segments = 20
	var bois := StandardMaterial3D.new()
	bois.albedo_color = Color("b98f5e")
	bois.roughness = 0.9
	cy.material = bois
	bout.mesh = cy
	bout.position = Vector3(0, COUPE_M / e + 0.02, 0)
	mi.add_child(bout)
	add_child(mi)
	var long: float = mi.mesh.get_aabb().size.y * e
	a.vers = _ou_la_place_est_libre(a.ou, a.vers, long)
	var v := Vector3(a.vers.x, 0, a.vers.y)
	# il se couche sur le terrain, qu'il monte ou qu'il descende
	var pente := atan2(vue.hauteur(a.ou + a.vers * long * 12.0) - vue.hauteur(a.ou), long * 0.75)
	return {"corps": mi, "base": base, "axe": Vector3.UP.cross(v).normalized(), "pivot": v * r * 0.7 + Vector3.UP * COUPE_M,
		"part": clampf(1.0 - rad_to_deg(pente) / 84.0, 0.7, 1.25), "matieres": []}


## Le bûcheron choisit son côté : le plus près de ce qu'il voulait, sans rocher, tronc ni maison sous l'arbre.
func _ou_la_place_est_libre(ou: Vector2, vers: Vector2, long: float) -> Vector2:
	var mieux := vers
	var note := INF
	for tour in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4, 1.8, -1.8]:
		var q := vers.rotated(tour)
		var n := absf(tour) * 0.8
		for k in range(1, 9):
			if not vue.formes.libre(ou + q * long * 2.0 * k, 8.0 if k > 3 else 4.0):
				n += 1.0
		if n < note:
			note = n
			mieux = q
	return mieux


func _process(d: float) -> void:
	if not vue.active or _par_nom.is_empty():
		return
	_suivre_les_chutes()
	_degager_la_vue(d)
	var t0 := Time.get_ticks_usec()
	var cam: Camera3D = vue.camera
	var o := cam.global_position
	var av := -cam.global_basis.z
	var bord := _ouvrir()
	# la caméra tourne : tout se retrie plus vite, pour que rien n'apparaisse en silhouette au bord de l'image
	_vire = maxf(_vire * 0.9, av.angle_to(_av))
	_av = av
	var budget := BUDGET_US * (4 if _vire > 0.01 else 1)
	for _k in _par_nom.size():
		if _file.is_empty():
			_file = _par_nom.keys()
		var nom: String = _file.pop_front()
		var vu: Array = _tries.get(nom, [])
		if not vu.is_empty() and o.distance_squared_to(vu[0]) < 1.4 and av.angle_to(vu[1]) < 0.12:
			continue                                 # l'œil n'a pas bougé : la même liste sert encore
		_trier(nom, o, av, bord)
		if Time.get_ticks_usec() - t0 > budget:
			break
	if not (o == _vu_de and av == _vu_vers):
		_attendre(o, av, bord)
	_vu_de = o
	_vu_vers = av


## Un tour complet des espèces, sans attendre que chacune ait son image.
func trier_tout() -> void:
	for nom in _par_nom.keys():
		if _par_nom.has(nom):
			_trier_ici(nom)
		if Souffle.trop():
			await get_tree().process_frame


## Ce que l'image embrasse : le cosinus de l'angle où l'on trie encore tout (rendu), et le coin de l'image (_coin).
func _ouvrir() -> float:
	var cam: Camera3D = vue.camera
	var cote := get_viewport().get_visible_rect().size.aspect()
	_coin = atan(tan(deg_to_rad(cam.fov * 0.5)) * Vector2(1.0, cote).length()) + TOURNE
	return cos(deg_to_rad(cam.fov * 0.5 * maxf(1.0, cote)) + 0.4)


func _trier(nom: String, o: Vector3, av: Vector3, bord: float) -> void:
	_tries[nom] = [o, av, bord]
	var p: Array = _portees[nom]
	var a2: float = p[0] * p[0]
	var b2: float = p[1] * p[1]
	var c2: float = p[2] * p[2]
	var portee_ombre := minf(float(vue.conf["decor"]["ombre_m"]), vue._ombre_m + 4.0)
	var f2: float = maxf(p[1], vue.fond_m * vue.portee_haute)
	f2 *= f2
	var sobre: bool = vue.finesse < 0.65 and not vue.partie.vue_haute       # un téléphone ne dessine que ce qui est devant lui
	var ombre2 := portee_ombre * portee_ombre
	var ombre_nette2 := pow(float(vue.conf["decor"]["ombre_nette_m"]) * vue.finesse, 2.0)      # au-delà, l'ombre d'une silhouette
	# ce qui peut s'éteindre d'ici au prochain tri : hors du coin de l'image, sa taille, un pas et un tour de tête compris
	var grand: float = _tailles.get(nom, 2.0) + 1.3
	var hors := _hors(grand, 12.0)          # de plus près que 12 m, toujours allumé
	var hors_loin := _hors(grand, maxf(12.0, maxf(p[1], portee_ombre)))
	var l := []
	for k in TAS:
		l.append(PackedFloat32Array())
	var a_part: Dictionary = _effaces.get(nom, {})
	var blocs: Dictionary = _blocs[nom]
	for m in _par_nom[nom]:
		if blocs.has(m) and a_part.is_empty():  # tout le morceau attend hors de l'image, trop loin pour y jeter son ombre : d'un bloc
			var x: Array = blocs[m]
			var v: Vector3 = x[0] - o
			var d := v.length()
			var r: float = x[1]
			if d - r > p[2]:
				continue
			if d - r > portee_ombre and d - r > 12.0 and d + r < p[2] and v.dot(av) + r < minf(bord, hors) * (d - r):
				if not sobre:
					l[6].append_array(x[2])
				continue
		for e in _par_nom[nom][m]:
			var v: Vector3 = e[0] - o
			var d := v.length()
			var r: float = e[1]
			if d - r > p[2]:
				continue
			if d - r > p[1] and d - r > portee_ombre and d + r < p[2]:       # tout le carré est loin
				var derriere := d > r * 2.0 + 6.0 and v.dot(av) < (bord * d if sobre else 0.0) - r
				if not derriere:
					l[5 if d * d > f2 else 2].append_array(e[3])
				elif not sobre:
					l[6 if d - r > 12.0 and v.dot(av) + r < hors_loin * (d - r) else 5].append_array(e[3])
				continue
			var places: PackedVector3Array = e[2]
			var nombres: PackedFloat32Array = e[3]
			# tout le carré attend hors de l'image : d'un bloc, et seules les ombres se comptent une à une
			if d - r > 12.0 and d + r < p[2] and a_part.is_empty() and v.dot(av) + r < minf(bord, hors) * (d - r):
				if not sobre:
					l[6].append_array(nombres)
				if d - r >= portee_ombre:
					continue
				for i in places.size():
					var q := places[i].distance_squared_to(o)
					if q < ombre_nette2 and not vue.partie.vue_haute:
						l[3].append_array(nombres.slice(i * 20, i * 20 + 20))
					elif q < ombre2:
						l[4].append_array(nombres.slice(i * 20, i * 20 + 20))
				continue
			for i in places.size():
				var w := places[i] - o
				var q := w.length_squared()
				if q > c2:
					continue
				if q < 8100.0 and not a_part.is_empty() and a_part.has(places[i]):
					if q < ombre2 and not vue.partie.vue_haute:
						l[3].append_array(nombres.slice(i * 20, i * 20 + 20))       # il ne se montre plus ici, mais son ombre reste (pas sur une mêlée)
					continue
				var un := nombres.slice(i * 20, i * 20 + 20)
				# hors de l'image, une silhouette suffit : elle est déjà là si la caméra tourne
				if q > 36.0 and w.dot(av) < bord * sqrt(q):
					if not sobre:
						l[6 if q > 144.0 and w.dot(av) < hors * sqrt(q) else 5].append_array(un)
				elif q > f2:
					l[5].append_array(un)
				elif q >= b2:
					l[2].append_array(un)
				elif q < a2:
					l[0].append_array(un)
				else:
					l[1].append_array(un)
				if q < ombre_nette2 and not vue.partie.vue_haute:
					l[3].append_array(un)
				elif q < ombre2:
					l[4].append_array(un)
	for k in TAS:
		var n: int = l[k].size() / 20
		var mi: MultiMeshInstance3D = _traits[nom][k]
		if mi == null or n == 0 and not mi.visible and k < 6:
			continue
		mi.visible = n > 0 and k < 6
		if k == 6:
			mi.set_meta("combien", n)
		if n == 0:
			continue
		var mm := mi.multimesh             # de la place d'avance : changer la taille de la liste coûte cher au téléphone
		if mm.instance_count < n or mm.instance_count > n * 3 + 64:
			mm.instance_count = n + n / 4 + 8
		l[k].resize(mm.instance_count * 20)
		mm.buffer = l[k]
		mm.visible_instance_count = n


## À cette distance au moins, le cosinus de l'angle au-delà duquel rien de cette taille n'entre dans l'image.
func _hors(grand: float, d: float) -> float:
	return cos(minf(PI, _coin + asin(grand / d))) if d > grand else -2.0


## Les silhouettes hors de l'image ne se dessinent que le temps qu'on refasse la liste, quand l'œil a pu les rejoindre :
## d'ici là, la marge du tri (_hors) suffit.
func _attendre(o: Vector3, av: Vector3, bord: float) -> void:
	for nom in _traits:
		var mi: MultiMeshInstance3D = _traits[nom][6]
		if mi == null:
			continue
		var vu: Array = _tries.get(nom, [])
		mi.visible = mi.get_meta("combien", 0) > 0 and (vu.is_empty() or absf(vu[2] - bord) > 0.02 or o.distance_squared_to(vu[0]) > 1.5 or av.angle_to(vu[1]) > TOURNE)


# ------------------------------------------------------------------ ce qui passe devant
## Un rocher, un tronc qui vient entre la caméra et le personnage pâlit en douceur, sans jamais disparaître (« reste »), puis
## revient ; les feuilles, elles, s'écartent toutes seules (saison.gdshaderinc « devant_heros »). Il quitte pour cela la liste de son espèce et se dessine seul, avec une matière qui sait pâlir.
var _effaces: Dictionary = {}          # modèle -> {place: {corps, matieres, part, voulu}}
var _palis: Dictionary = {}            # shader -> sa version qui pâlit


func _degager_la_vue(d: float) -> void:
	var c: Dictionary = vue.conf["decor"]["devant"]
	var oeil: Vector3 = vue.camera.global_position
	var lui: Vector3 = vue.vise_vu
	var long := oeil.distance_to(lui)
	if (long < 0.5 or vue.regard.part > 0.5 and not vue.partie.vue_haute) and _effaces.is_empty():
		return
	# rien n'a bougé depuis un tour complet : ce qui cachait le personnage le cache toujours
	if vue.partie.vue_haute or oeil.distance_squared_to(_vu_d_ici[0]) + lui.distance_squared_to(_vu_d_ici[1]) > 0.02:
		_vu_d_ici = [oeil, lui]
		_calme = 0
	_calme += 1
	_coup = (_coup + 1) % 12           # chercher coûte : un tiers des espèces par image ; pâlir se fait à chaque image
	var gens: PackedVector3Array = vue.bataille.a_montrer() if vue.partie.vue_haute else PackedVector3Array()
	if vue.regard.part > 0.5 and not vue.partie.vue_haute:      # par ses yeux, rien ne le cache : le tronc qu'il entaille reste plein
		for nom in _effaces:
			for e in _effaces[nom].values():
				e["voulu"] = false
	elif _coup % 2 == 1 or _calme > 14 and _calme % 120 > 12:
		pass
	elif vue.partie.vue_haute:
		_chercher_au_dessus(gens, oeil, lui)
	else:
		_chercher_devant(c, oeil, lui, long)
	var reste := 0.14 if vue.partie.vue_haute else float(c["reste"])
	for nom in _effaces.keys():
		for p in _effaces[nom].keys():
			var e: Dictionary = _effaces[nom][p]
			e["part"] = move_toward(e["part"], reste if e["voulu"] else 1.0, d / float(c["fondu_s"]))
			if e["part"] >= 1.0:
				e["corps"].queue_free()
				_effaces[nom].erase(p)
				if _par_nom.has(nom):
					_trier_ici(nom)
				continue
			e["corps"].visible = e["part"] > 0.01
			var f := float(e["part"])
			for mt in e["matieres"]:
				mt.set_shader_parameter("efface", f)
		if _effaces[nom].is_empty():
			_effaces.erase(nom)


## D'en haut, une bataille se lit : les arbres pâlissent au-dessus des combattants, jamais au point qu'on oublie le bois.
func _chercher_au_dessus(gens: PackedVector3Array, oeil: Vector3, lui: Vector3) -> void:
	var tour := 0
	var vers := oeil - lui
	var couche := Vector2(vers.x, vers.z) / maxf(vers.y, 0.5)       # de combien l'œil se décale quand on monte d'un mètre
	for nom in _par_nom:
		tour += 1
		if tour % 6 * 2 != _coup or nom.ends_with("_f"):
			continue
		var pris: Dictionary = _effaces.get(nom, {})
		for e in pris.values():
			e["voulu"] = false
		var boite: AABB = vue.maillage(nom).get_aabb()
		if gens.is_empty() or boite.size.y < 2.6:
			continue
		var r := maxf(boite.size.x, boite.size.z) * 0.5 + 0.6
		var glisse := couche * boite.get_center().y
		var cases := {}
		var n := ceili(r / 1.5)
		for g in gens:
			var q := Vector2(g.x, g.z) + glisse
			for j in range(-n, n + 1):
				for i in range(-n, n + 1):
					if Vector2(i, j).length() * 1.5 <= r:
						cases[Vector2i((q / 1.5).round()) + Vector2i(i, j)] = true
		for m in _par_nom[nom]:
			for e in _par_nom[nom][m]:
				if e[0].distance_to(lui) > e[1] + 70.0:
					continue
				var places: PackedVector3Array = e[2]
				for i in places.size():
					var p := places[i]
					if not cases.has(Vector2i((Vector2(p.x, p.z) / 1.5).round())):
						continue
					if not pris.has(p):
						_mettre_a_part(nom, p, e[3].slice(i * 20, i * 20 + 20))
						pris = _effaces[nom]
					pris[p]["voulu"] = true
	_fruits_avec_l_arbre()


func _chercher_devant(c: Dictionary, oeil: Vector3, lui: Vector3, long: float) -> void:
	var tour := 0
	for nom in _par_nom:
		tour += 1
		if tour % 3 != _coup / 2 % 3 and not nom.ends_with("_f"):
			continue
		var pris: Dictionary = _effaces.get(nom, {})
		for e in pris.values():
			e["voulu"] = false
		var boite: AABB = vue.maillage(nom).get_aabb()
		if boite.size.y < float(c["haut_m"]) or nom.ends_with("_f"):
			continue
		# la ramure est un œuf aux mesures du modèle : s'il coupe la ligne qui va de l'œil au personnage, il le cache
		var rayons := boite.size * 0.5 * float(c["large"]) + Vector3.ONE * float(c["marge_m"])
		if _feuillu(nom):                                       # ses feuilles s'écartent déjà : il ne reste que le tronc
			if boite.size.y < float(c["arbre_m"]):
				continue
			rayons.x = clampf(float(Formes.de(nom).get("r", 0.2)), 0.1, 0.9) + 0.05
			rayons.z = rayons.x
			rayons.y = boite.size.y * 0.6
		var bout := lui if boite.size.y > float(c["arbre_m"]) else lui.move_toward(oeil, float(c["pres_de_lui_m"]))
		var ampleur := boite.size.length()
		var antre: bool = nom.begins_with("grotte")            # qui se tient sur le seuil, ou en sort, n'est pas caché par sa grotte
		var loin := (lui - oeil) * Vector3(1, 0, 1)
		for m in _par_nom[nom]:
			for e in _par_nom[nom][m]:
				if Geometry3D.get_closest_point_to_segment(e[0], oeil, lui).distance_to(e[0]) > e[1] + ampleur:
					continue
				var places: PackedVector3Array = e[2]
				for i in places.size():
					var p := places[i]
					if absf(p.x - oeil.x) > long + rayons.x or absf(p.z - oeil.z) > long + rayons.z:
						continue
					if antre and (lui - p).dot(loin) < 0.0:
						continue
					var deja := pris.has(p)
					var r := rayons * (1.15 if deja else 1.0)    # il ne revient pas dès qu'il est au bord
					var coeur := p + Vector3(0.0, boite.get_center().y, 0.0)
					if Geometry3D.get_closest_point_to_segment(Vector3.ZERO, (oeil - coeur) / r, (bout - coeur) / r).length() > 1.0:
						continue
					if not deja:
						_mettre_a_part(nom, p, e[3].slice(i * 20, i * 20 + 20))
						pris = _effaces[nom]
					pris[p]["voulu"] = true
	_fruits_avec_l_arbre()


## Les fruits s'en vont avec leur arbre.
func _fruits_avec_l_arbre() -> void:
	for nom in _par_nom:
		if not nom.ends_with("_f"):
			continue
		var arbre: Dictionary = _effaces.get(nom.trim_suffix("_f"), {})
		for p in arbre:
			if not arbre[p]["voulu"]:
				continue
			if not _effaces.get(nom, {}).has(p):
				for m in _par_nom[nom]:
					for e in _par_nom[nom][m]:
						var i: int = e[2].find(p)
						if i >= 0:
							_mettre_a_part(nom, p, e[3].slice(i * 20, i * 20 + 20))
			if _effaces.get(nom, {}).has(p):
				_effaces[nom][p]["voulu"] = true


const Formes := preload("res://scripts/vue3d/formes_3d.gd")
var _feuillus: Dictionary = {}


func _feuillu(nom: String) -> bool:
	if not _feuillus.has(nom):
		var m: Mesh = vue.maillage(nom)
		var oui := false
		for k in m.get_surface_count():
			var mt := m.surface_get_material(k)
			oui = oui or mt is ShaderMaterial and mt.shader == (vue.matiere("feuillage") as ShaderMaterial).shader
		_feuillus[nom] = oui
	return _feuillus[nom]


var _coup := 0
var _calme := 0
var _vu_d_ici := [Vector3.INF, Vector3.INF]


func _mettre_a_part(nom: String, p: Vector3, n: PackedFloat32Array) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = vue.maillage(nom)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(Vector3(n[0], n[4], n[8]), Vector3(n[1], n[5], n[9]), Vector3(n[2], n[6], n[10])), p)
	var l: Array = []
	for k in mi.mesh.get_surface_count():
		var mt := _pali(mi.mesh.surface_get_material(k))
		if mt != null:
			mt.set_shader_parameter("chaud_ici", n[16])
			mi.set_surface_override_material(k, mt)
			if vue.partie.vue_haute or mi.mesh.surface_get_material(k).shader != (vue.matiere("feuillage") as ShaderMaterial).shader:
				l.append(mt)
	add_child(mi)
	if not _effaces.has(nom):
		_effaces[nom] = {}
	_effaces[nom][p] = {"corps": mi, "matieres": l, "part": 1.0, "voulu": true}
	_trier_ici(nom)


func _trier_ici(nom: String) -> void:
	var cam: Camera3D = vue.camera
	_trier(nom, cam.global_position, -cam.global_basis.z, _ouvrir())


## Chaque matière qui pâlit se prépare d'avance, un grain devant l'objectif : la première fois qu'un arbre s'efface, la
## carte graphique n'a plus rien à apprendre et l'image ne s'arrête pas.
func chauffer() -> void:
	var grains: Array = []
	for nom in ["feuillage", "aiguilles", "houppes", "houppes_vertes", "houppes_aiguilles", "argile", "vivant", "roche", "ecorce", "mur"]:
		var mt := _pali(vue.matiere(nom))
		if mt == null:
			continue
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3.ONE * 0.002
		mi.mesh = b
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = vue.camera.global_position - vue.camera.global_basis.z * 2.0
		grains.append(mi)
		await get_tree().process_frame
	for mi in grains:
		mi.queue_free()


const BATI := "res://assets/shaders/relief/bati.gdshaderinc"


## La même matière, mais qui sait pâlir (« efface » : 1 pleine, 0 disparue).
func _pali(de: Material) -> ShaderMaterial:
	if not de is ShaderMaterial:
		return null
	var sh: Shader = de.shader
	if not _palis.has(sh):
		var code := sh.code.replace("#include \"%s\"" % BATI, (load(BATI) as ShaderInclude).code)      # le corps du bâti est dans son fichier
		code = code.replace("	ALPHA = coupe;\n	ALPHA_SCISSOR_THRESHOLD = 0.5;\n", "	if (coupe < 0.5) { discard; }\n")
		var fin := code.find("void light()")
		fin = code.rfind("}", fin if fin > 0 else code.length())
		code = code.substr(0, fin) + "	ALPHA = efface;\n}" + code.substr(fin + 1)
		code = code.replace("INSTANCE_CUSTOM.x", "chaud_ici")
		var ici := code.find("void vertex()")
		code = code.substr(0, ici) + "uniform float efface = 1.0;\nuniform float chaud_ici = 0.0;\n" + code.substr(ici)
		for m in [", depth_draw_never", "depth_draw_never, ", ", depth_draw_opaque", "depth_draw_opaque, "]:
			code = code.replace(m, "")          # un seul réglage de profondeur à la fois
		code = code.replace("render_mode ", "render_mode depth_draw_always, ") if "render_mode " in code else code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode depth_draw_always;")
		var n := Shader.new()
		n.code = code
		_palis[sh] = n
	var mt: ShaderMaterial = de.duplicate()
	mt.shader = _palis[sh]
	mt.render_priority = 8             # après l'eau et les fumées, sinon elles disparaîtraient derrière ce qui pâlit
	return mt
