extends Node3D
## Ce qu'on projette d'en haut, en 3D (scripts/vue_cite.gd) : la rue ou la voie qu'on tire, les bâtiments qui la
## borderaient, ceux qui attendent leurs bâtisseurs, celui qu'on déplace ou qu'on va retirer. Rien n'est gardé ici.

var vue: Node3D
var _corps: Dictionary = {}            # clé -> {"noeud", "signe"}
var _ruban: MeshInstance3D
var _signe := 0
var _mt: StandardMaterial3D


func _ready() -> void:
	_mt = StandardMaterial3D.new()
	_mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mt.vertex_color_use_as_albedo = true
	_mt.vertex_color_is_srgb = true
	_mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mt.no_depth_test = true
	_ruban = MeshInstance3D.new()
	_ruban.material_override = _mt
	_ruban.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ruban)


func vider() -> void:
	for e in _corps.values():
		e["noeud"].queue_free()
	_corps.clear()
	_ruban.mesh = null
	_signe = 0


func _process(_delta: float) -> void:
	if not vue.active or not vue.partie.vue_haute or vue.carte.cite == null:
		if not _corps.is_empty() or _ruban.mesh != null:
			vider()
		return
	var vc: Node = vue.partie.hud.vue_cite
	var cite: Node = vue.carte.cite
	var vus := {}
	for l in cite.lots():
		if int(l["k"]) == vc._a_retirer:
			_fantome("retrait%d" % l["k"], l, cite._pos(l), true, vus)
		elif not cite.bati(l) and not cite.en_chantier(l) and not cite.perils.en_ruine(int(l["k"])) and l != vc._porte_lot:
			_fantome("lot%d" % l["k"], l, cite._pos(l), false, vus)
	if not vc._porte_lot.is_empty():
		_fantome("porte", vc._porte_lot, vc._porte_ou, vc._porte_refus != "", vus)
	var k := int(Etat.cite["prochain"]) + 1
	for i in vc._parcelles.size():
		var c: Dictionary = vc._parcelles[i]
		_fantome("parcelle%d" % i, {"t": vc.outil, "k": k + i}, c["p"], not c["ok"], vus)
		if c["ok"] and vc._inondable(c["p"]):
			_signaler("crue%d" % i, c["p"], vus)
	if vc.outil in ["arbre_transmission", "ligne_electrique"] and vc._route.get("pts", PackedVector2Array()).size() > 1:
		var l: Node2D = vc._lignes()           # le signe de la force sur tout ce que la ligne servirait
		var servis: Array = l.touche(vc._route["pts"])
		for x in l.reseau.clients():
			if x["cle"] in servis:
				_signaler("force" + x["cle"], Vector2(x["r"].get_center().x, x["r"].end.y), vus, str(l.reseau.conf()["icone"]), 4.5)
	for cle in _corps.keys():
		if not vus.has(cle):
			_corps[cle]["noeud"].queue_free()
			_corps.erase(cle)
	_tirer(vc, cite)


func _fantome(cle: String, l: Dictionary, p: Vector2, refus: bool, vus: Dictionary) -> void:
	vus[cle] = true
	var cite: Node = vue.carte.cite
	var recette := str(l.get("v", "")) if str(l.get("r", "")) == "" else str(l["r"])
	if recette == "":
		recette = cite._mieux(l) if l.has("r") or l.has("t") else ""
	if recette == "":
		recette = str(cite.quartier(l["t"])["batiments"][-1]["recette"])
	var signe := "%s%s%s%s%s" % [recette, l["k"], refus, vue.origine, vue.pret_a(p)]
	if not _corps.has(cle) or _corps[cle]["signe"] != signe:
		if _corps.has(cle):
			_corps[cle]["noeud"].queue_free()
		var n := MeshInstance3D.new()
		if l["t"] == "champs":
			var z: Vector2 = cite.boite(cite.quartier("champs"), Vector2.ZERO).size / vue.U
			var b := BoxMesh.new()
			b.size = Vector3(z.x, 0.3, z.y)
			n.mesh = b
			n.set_meta("recul", Vector3(0, 0.1, -z.y / 2.0))
		else:
			var nom: String = vue.cite.modele(l, recette)
			if nom != "":
				n.mesh = vue.maillage(nom + ("_moyen" if vue.existe(nom + "_moyen") else ""))
		add_child(n)
		vue.palir(n, refus)
		_corps[cle] = {"noeud": n, "signe": signe}
	var m: MeshInstance3D = _corps[cle]["noeud"]
	var a: float = cite.tour(l) if l.has("x") else 0.0
	if a != 0.0:                                 # il tourne autour du milieu de ses murs
		var c: Vector2 = cite.boite(cite.quartier(l["t"]), p, false).get_center()
		p = c + (p - c).rotated(a)
	m.rotation.y = -a
	m.position = vue.vers3(p) + m.get_meta("recul", Vector3.ZERO)


## Une rivière peut venir jusqu'ici : la petite vague flotte au-dessus.
func _signaler(cle: String, p: Vector2, vus: Dictionary, image := "ui/perils/crue_petit.png", haut := 7.0) -> void:
	vus[cle] = true
	if not _corps.has(cle):
		var s := Sprite3D.new()
		s.texture = Donnees.texture(image)
		s.pixel_size = 1.6 / s.texture.get_width()
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.no_depth_test = true
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(s)
		_corps[cle] = {"noeud": s, "signe": ""}
	_corps[cle]["noeud"].position = vue.vers3(p, haut)


# ------------------------------------------------------------------ le trait au sol
func _tirer(vc: Node, cite: Node) -> void:
	var route: PackedVector2Array = vc._route.get("pts", PackedVector2Array()) if vc.outil in vc.LIGNES else PackedVector2Array()
	var h := hash([vc._rue, vc._place, route, vc._route.get("arret", ""), vue.origine, vc.outil])
	if h == _signe:
		return
	_signe = h
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plein := false
	if route.size() > 1:
		var demi := float(vc._lignes().conf()["demi_u"])
		_bande(st, route, demi, Donnees.couleur("sable_3" if vc.outil == "route" else "gris_4"))
		for bout in [0, 1]:
			_rond(st, route[-bout], demi + 3.0, Donnees.couleur("brun_1"))
			_rond(st, route[-bout], demi + 1.0, Donnees.couleur("vegetation_5" if vc._route["accroches"][bout] != Vector2.INF else "sable_3"))
		if vc._route["arret"] != "":
			_rond(st, route[-1], demi, Donnees.couleur("ocre_rouge_4"))
		plein = true
	elif vc._rue.size() > 2 and not vc._parcelles.is_empty():
		_bande(st, vc._rue, cite._demi_rue(vc.outil), Donnees.couleur("sable_3"))
		if vc._place.has_area():
			var z: Rect2 = vc._place
			var c := Color(Donnees.couleur("sable_3"), 0.6)
			for j in 6:
				_bande(st, PackedVector2Array([z.position + Vector2(0, z.size.y * (j + 0.5) / 6.0), z.position + Vector2(z.size.x * 0.5, z.size.y * (j + 0.5) / 6.0), z.position + Vector2(z.size.x, z.size.y * (j + 0.5) / 6.0)]), z.size.y / 12.0, c, false)
		plein = true
	_ruban.mesh = st.commit() if plein else null


func _bande(st: SurfaceTool, pts: PackedVector2Array, demi: float, teinte: Color, bord := true) -> void:
	for tour in 2 if bord else 1:
		var l := demi + (1.5 if tour == 0 and bord else -0.5 if bord else 0.0)
		var c := Color(Donnees.couleur("brun_1"), 0.7) if tour == 0 and bord else Color(teinte, minf(teinte.a, 0.85))
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * l
			var a1: Vector3 = vue.vers3(pts[i] + d, 0.12)
			var b1: Vector3 = vue.vers3(pts[i] - d, 0.12)
			if i > 0:
				for q in [a, b, a1, b, b1, a1]:
					st.set_color(c)
					st.add_vertex(q)
			a = a1
			b = b1


func _rond(st: SurfaceTool, p: Vector2, r: float, c: Color) -> void:
	for k in 24:
		for q in [p, p + Vector2.from_angle(TAU * k / 24.0) * r, p + Vector2.from_angle(TAU * (k + 1) / 24.0) * r]:
			st.set_color(c)
			st.add_vertex(vue.vers3(q, 0.12))
