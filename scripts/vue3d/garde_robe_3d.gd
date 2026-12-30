extends RefCounted
## Ce que chacun porte en 3D : l'habit, ce qu'il a sur les épaules, sur la tête et au cou, avec la peau et les cheveux
## choisis au départ. Le corps est en morceaux (outils/modeles3d/humain.py « morceaux ») : on retire ceux que l'habit
## cache, il ne perce donc jamais. Tout est cousu en un seul maillage par tenue, gardé pour tous ceux qui la portent.
## Réglages : data/vue3d.json « habits ».

var vue: Node3D
var _cousus: Dictionary = {}           # « corps|habits » -> [de près, de loin]
var _teints: Dictionary = {}           # « peau|cheveux|habit » -> matière


func _init(v: Node3D) -> void:
	vue = v


## Ce que porte le double du jeu à plat, ou le membre {"m": …} dont on fait le portrait : {corps, dessus, tete, cou, peau, cheveux, vetement, qui}.
func lire(o: Variant, qui: String) -> Dictionary:
	var c: Dictionary = vue.conf["habits"]
	var r := {"qui": qui, "corps": "", "dessus": "", "tete": "", "cou": "", "peau": "halee", "cheveux": "", "vetement": "cuir"}
	var traits := {}
	if o is Dictionary or "membre_id" in o:
		var m: Dictionary = o["m"] if o is Dictionary else Etat.membre(o.membre_id)
		if m.is_empty():
			return r
		var t: Dictionary = Etat.tenue_de(m)
		r["corps"] = str(t.get("corps", ""))
		r["dessus"] = str(t.get("epaules", ""))
		r["cou"] = str(t.get("cou", ""))
		r["tete"] = Etat.coiffe_portee(m)
		if t.is_empty():
			var v: String = Etat.vetement_porte(m)
			r["dessus" if str(Donnees.ressources.get(v, {}).get("se_porte", "")) == "epaules" else "corps"] = v
		traits = m.get("apparence", {})
		var porte: String = Etat.vetement_porte(m)
		_a_l_epoque(r, TenuesEpoque.de_l_habit(porte, TenuesEpoque.actuelle()), TenuesEpoque.coupe(porte),
			TenuesEpoque.teinture(porte if TenuesEpoque.conf()["habits"].has(porte) else str(traits.get("vetement", "")), int(m["id"])), int(m["id"]))
		r["cheveux"] = str(Apparence.silhouette_de_variante(int(m.get("variante", 0))).get("cheveux_origine", ""))
	else:                                  # un voisin, un passant : ce que montre son dessin, et des traits à lui
		var f := str(o.feuille_portee) if "feuille_portee" in o and str(o.feuille_portee) != "" else str(o._decl.get("feuille", "")) if "_decl" in o and o._decl is Dictionary else (str(o.def.get("id", "")) if "def" in o else "")
		r["corps"] = "vetement_chaud" if f.contains("chaud") or f.contains("_fourrure") and not f.contains("cape") else ("vetement_leger" if f.contains("leger") else "")
		r["dessus"] = "cape_fourrure" if f.contains("cape_fourrure") else ""
		var n := absi(hash([o.position.round() if not "_decl" in o else Vector2.ZERO, o.get_instance_id() if "_decl" in o else 0]))
		for k in ["peau", "cheveux", "vetement"]:
			var l: Array = c["hasard"][k]
			traits[k] = l[n % l.size()]
			n /= 7
		if f.contains("/epoques/"):
			for e in TenuesEpoque.conf()["epoques"]:
				if f.contains("_%s_" % e["id"]):
					_a_l_epoque(r, e["id"], "chaud" if f.contains("_chaud") else "leger", TenuesEpoque.teinture("", n), n / 7)
		if "sprite" in o and o.sprite != null:
			for q in o.sprite.get_children():
				if q is Coiffe:
					r["plastron" if q.id.begins_with("cuirasse") else ("panache" if q.id.begins_with("panache") else "tete")] = q.id
		var camp := str(o._voulu.get("couleur", "")) if "_voulu" in o else ""
		if camp != "":                       # à la bataille, chaque camp porte sa couleur
			traits["vetement"] = camp
			if r.has("etoffe"):
				r["etoffe"] = str(c["teintes"]["vetement"][camp])
	for k in ["peau", "cheveux", "vetement"]:
		if str(traits.get(k, "")) != "":
			r[k] = str(traits[k])
	return r


## Quelqu'un d'ici et d'aujourd'hui, tiré au sort par n.
func quelconque(qui: String, n: int) -> Dictionary:
	var c: Dictionary = vue.conf["habits"]
	n = absi(n)
	var r := {"qui": qui, "corps": "vetement_leger", "dessus": "", "tete": "", "cou": "", "peau": "halee", "cheveux": "", "vetement": "cuir"}
	for k in ["peau", "cheveux", "vetement"]:
		var l: Array = c["hasard"][k]
		r[k] = l[n % l.size()]
		n /= 7
	_a_l_epoque(r, TenuesEpoque.actuelle(), "leger", TenuesEpoque.teinture("", n), n / 7)
	return r


## L'habit d'une époque remplace les peaux : sa coupe, et la teinture de ses deux étoffes (data/tenues_epoque.json).
func _a_l_epoque(r: Dictionary, epoque: String, coupe: String, teinture: Dictionary, n: int) -> void:
	if epoque == "":
		return
	r["corps"] = "%s_%s" % [epoque, coupe]
	var l: Array = vue.conf["habits"]["coiffures"][epoque][r["qui"]]
	r["coiffure"] = str(l[absi(n) % l.size()])
	r["dessus"] = ""
	r["etoffe"] = str(teinture["etoffe"][3])
	r["seconde"] = str(teinture["seconde"][2])


## Habille ce corps (homme, femme ou enfant posé dans la scène) ; loin : le maillage allégé.
func vetir(corps: Node3D, p: Dictionary, loin := false) -> void:
	var mi: MeshInstance3D = corps.find_children("*", "MeshInstance3D", true, false)[0]
	var k := "|".join([p["qui"], p["corps"], p["dessus"], p["tete"], p["cou"], p.get("coiffure", ""), p.get("plastron", ""), p.get("panache", "")])
	if not _cousus.has(k):
		_cousus[k] = _coudre(p)
	mi.mesh = _cousus[k][1 if loin else 0]
	mi.material_override = _teindre(p)


func _teindre(p: Dictionary) -> ShaderMaterial:
	var k := "|".join([p["peau"], p["cheveux"], p["vetement"], str(p["qui"] == "femme"), p.get("etoffe", ""), p.get("seconde", "")])
	if not _teints.has(k):
		var c: Dictionary = vue.conf["habits"]
		var mt: ShaderMaterial = vue.matiere("vivant").duplicate()
		for t in ["peau", "cheveux", "vetement"]:
			var base := Color(str(c["base_femme" if p["qui"] == "femme" else "base"][t]))
			var veut := Color(str(c["teintes"][t].get(p[t], c["base"][t])))
			if str(p[t]) in c["d_origine"] or p[t] == "":
				veut = base
			mt.set_shader_parameter("teint_" + t, Vector3(veut.r / base.r, veut.g / base.g, veut.b / base.b))
		for t in ["etoffe", "seconde"]:
			if p.has(t):
				var neutre := Color(str(c["etoffes"][t]))
				var veut := Color(p[t])
				mt.set_shader_parameter("teint_" + t, Vector3(veut.r / neutre.r, veut.g / neutre.g, veut.b / neutre.b) * 0.66)
		_teints[k] = mt
	return _teints[k]


func _coudre(p: Dictionary) -> Array:
	var c: Dictionary = vue.conf["habits"]
	var porte: Array = []
	for k in ["corps", "dessus", "plastron", "tete", "panache", "cou"]:
		if vue.existe("habit_%s_%s" % [p.get(k, ""), p["qui"]]):
			porte.append(p[k])
	var cache: Array = []
	for id in porte:
		cache += c["cache"].get("%s_femme" % id if p["qui"] != "homme" and c["cache"].has("%s_femme" % id) else id, [])
	var nu: bool = p["corps"] == "" or not p["corps"] in porte     # rien d'autre : la peau de bête
	if nu:
		cache += c["cache"]["peau_de_bete"]
	else:
		cache.append("peau_de_bete")
	var sources: Array = [[_maillage(p["qui"]), cache, false]]
	for id in porte:
		sources.append([_maillage("habit_%s_%s" % [id, p["qui"]]), [], id == p["corps"]])
	var cuir := AABB()                                        # ce que la cuirasse couvre
	if p.get("plastron", "") in porte:
		cuir = _maillage("habit_%s_%s" % [p["plastron"], p["qui"]]).get_aabb()
	var coupe := "habit_coiffure_%s_%s" % [p.get("coiffure", ""), p["qui"]]
	if vue.existe(coupe):                                     # d'autres cheveux ; un chapeau en cache toujours le dessus
		sources.append([_maillage(coupe), cache.duplicate(), false])
		cache.append_array(["cheveux", "dessus"])
	var res: Array = []
	for loin in [false, true]:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		var n := 0
		for s in sources:
			var me: ArrayMesh = s[0]
			for k in me.get_surface_count():
				var nom: String = me.surface_get_name(k)
				if nom.ends_with("~") != loin or nom.trim_suffix("~") in s[1]:
					continue
				var b := me.surface_get_arrays(k)
				var idx: PackedInt32Array = b[Mesh.ARRAY_INDEX]
				if p.get("plastron", "") in porte and s[2]:
					idx = _sous_la_cuirasse(idx, b[Mesh.ARRAY_VERTEX], cuir)
				if n > 0:
					for i in idx.size():
						idx[i] += n
				b[Mesh.ARRAY_INDEX] = idx
				for t in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
					if a[t] == null:
						a[t] = b[t]
					else:
						a[t].append_array(b[t])
				n = a[Mesh.ARRAY_VERTEX].size()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		res.append(m)
	return res


## L'étoffe que la cuirasse couvre s'en va : elle ne la traverse donc jamais.
func _sous_la_cuirasse(idx: PackedInt32Array, v: PackedVector3Array, c: AABB) -> PackedInt32Array:
	var r := PackedInt32Array()
	var bas := c.position.y + 0.012
	var haut := c.end.y - 0.02
	var large := c.size.x * 0.5
	for i in range(0, idx.size(), 3):
		var m := (v[idx[i]] + v[idx[i + 1]] + v[idx[i + 2]]) / 3.0
		if m.y > bas and m.y < haut and absf(m.x) < large:
			continue
		r.append_array([idx[i], idx[i + 1], idx[i + 2]])
	return r


func _maillage(nom: String) -> ArrayMesh:
	var s: Node = load("res://assets/modeles/%s.glb" % nom).instantiate()
	var m: ArrayMesh = s.find_children("*", "MeshInstance3D", true, false)[0].mesh
	s.free()
	return m
