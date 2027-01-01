extends Node3D
## La cité en 3D : ses maisons, ses chantiers, ses cours et ses places, ses champs, ses rails et ses poteaux. Tout se lit
## dans la partie (scripts/cite.gd, voies_ferrees.gd) ; les rues, elles, sont peintes dans le sol (chemins_3d.gd).

const BLOC := 384.0                    # unités : les terrains rangés par carrés, pour ne refaire que ce qui change
const LOTS := 1 << 26                  # clés de ces carrés dans le décor
const RAILS := 1 << 27
var vue: Node3D
var _faits: Dictionary = {}            # clé -> signature
var _formes: Dictionary = {}           # lot -> [modèle, place] dont le contour est posé
var _chantiers: Dictionary = {}        # lot -> {"noeud", "monte", "haut", "signe"}
var _fumees: Dictionary = {}           # lot -> nœud
var lignes: Node3D                     # arbres de transmission et lignes électriques (scripts/vue3d/lignes_3d.gd)
var _fils: MeshInstance3D = null
var _signe_fils := 0
var _parvis := {}                      # clé -> [signature, tableau de points] : la terre tassée autour des murs
var _sous_les_rails: Dictionary = {}
var _t := 0.0


func _ready() -> void:
	lignes = preload("res://scripts/vue3d/lignes_3d.gd").new()
	lignes.vue = vue
	add_child(lignes)


func vider() -> void:
	lignes.vider()
	for e in _chantiers.values():
		e["noeud"].queue_free()
	for n in _fumees.values():
		n.queue_free()
	_chantiers.clear()
	_fumees.clear()
	_faits.clear()
	_formes.clear()
	_parvis.clear()
	_signe_fils = 0


func tout_refaire() -> void:
	_t = 0.0
	_signe_fils = 0


func _process(delta: float) -> void:
	if not vue.active or vue.carte == null or vue.carte.cite == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.35
	_batir()
	_poser_les_rails()
	_tendre_les_fils()


# ------------------------------------------------------------------ les terrains
## Le modèle d'un bâtiment de la cité : le lot a toujours la même allure.
func modele(l: Dictionary, recette: String) -> String:
	var cite: Node = vue.carte.cite
	if not cite._recettes.has(recette):
		return ""
	var def: Dictionary = Donnees.objets.get(str(cite._recettes[recette]["place_objet"]), {})
	var id := str(def.get("id", ""))
	var l_: Array = vue.conf["modeles"].get(id, [])
	if l_.is_empty():
		return vue.modele_de(def, Vector2(l["x"], l["y"]))
	return l_[cite._allure(l, l_.size())]


func _batir() -> void:
	var cite: Node = vue.carte.cite
	var par := {}
	var chantiers := {}
	var debout := {}
	for l in cite.lots():
		var k := int(l["k"])
		var s: Node = cite._noeuds.get(k)
		if s == null or not is_instance_valid(s):
			continue
		if cite.bati(l):
			var b := Vector2i((s.position / BLOC).floor())
			if not par.has(b):
				par[b] = []
			par[b].append([l, s])
			debout[k] = true
		elif cite.en_chantier(l):
			chantiers[k] = [l, s]
	for k in cite._places:
		for s in cite._places[k]:
			if is_instance_valid(s):
				var b := Vector2i((s.position / BLOC).floor())
				if not par.has(b):
					par[b] = []
				par[b].append([null, s])
	var voulues := {}
	for b in par:
		var cle: Vector2i = b + Vector2i(LOTS, 0)
		voulues[cle] = true
		var signe := "%s%s%d;" % [vue.origine, _pousse() if par[b].any(func(e): return e[0] != null and e[0]["t"] == "champs") else 0, par[b].filter(func(e): return vue.pret_a(e[1].position)).size()]
		for e in par[b]:
			signe += "%s%s;" % [e[1].position, str(e[0]["r"]) + str(_noir(e[0])) + str(e[0].get("a", "")) if e[0] != null else "p"]
		if _faits.get(cle, "") == signe:
			continue
		_faits[cle] = signe
		var quoi := {}
		for e in par[b]:
			if e[0] == null:
				_ranger(quoi, _nom_du_dessin(e[1]), e[1].position, "place%s" % e[1].position)
			elif e[0]["t"] == "champs":
				_semer(quoi, e[0])
			else:
				_dresser(quoi, e[0], e[1])
		vue.decor.poser(cle, quoi)
	for cle in _faits.keys():
		if absi(cle.x - LOTS) < 1 << 22 and not voulues.has(cle):
			_faits.erase(cle)
			vue.decor.oublier(cle)
	for k in _formes.keys():
		if not k is String and not debout.has(k) and not chantiers.has(k):
			for x in ["", "cour", "devant"]:
				vue.formes.retirer("lot%s%s" % [k, x])
			_formes.erase(k)
			_retirer_fumee(k)
	_suivre_chantiers(chantiers)
	_tasser(par)


func _nom_du_dessin(s: Sprite2D) -> String:
	var ch = Donnees._textures.find_key(s.texture)
	return str(ch).get_file().get_basename() if ch != null else ""


## Range un modèle posé en p, et son contour vrai.
func _ranger(quoi: Dictionary, nom: String, p: Vector2, qui: String, base := Basis.IDENTITY, noir := 0.0) -> void:
	if nom == "" or not vue.existe(nom):
		return
	if not quoi.has(nom):
		quoi[nom] = []
	quoi[nom].append([Transform3D(base, vue.vers3(p)), 0.0, null, absi(hash(qui)), noir])
	vue.formes.retirer(qui)
	vue.formes.poser(qui, nom, p, base)


## Jamais deux façades au cordeau.
func tour_de(l: Dictionary, nom: String) -> Basis:
	var k := int(l["k"])
	var base := Basis(Vector3.UP, float(absi(hash([k, "tour"])) % 100 - 50) * 0.0012 - vue.carte.cite.tour(l))
	if nom in ["hutte_herbes", "maison_torchis"]:
		base = base.scaled(Vector3.ONE * (0.94 + 0.12 * float(absi(hash([k, "taille"])) % 100) / 100.0))
	return base


func _dresser(quoi: Dictionary, l: Dictionary, s: Sprite2D) -> void:
	var cite: Node = vue.carte.cite
	var k := int(l["k"])
	var nom := modele(l, str(l["r"]))
	var base := tour_de(l, nom)
	_ranger(quoi, nom, cite.tourne(l, s.position), "lot%d" % k, base, _noir(l))
	_formes[k] = true
	if s.has_node("vie"):                # sa cour, et ce que ses gens posent dehors
		for v in s.get_node("vie").get_children():
			if v is Sprite2D:
				var n := _nom_du_dessin(v)
				_ranger(quoi, n, cite.tourne(l, s.position + v.position), "lot%d%s" % [k, "cour" if n.begins_with("cour") else "devant"], Basis(Vector3.UP, -cite.tour(l)))
	_fumer(l, s, nom, base)


## 1 : un bâtiment à l'électricité dont la rue n'a pas de courant. Avant elle, on s'éclaire à la flamme.
func _noir(l: Dictionary) -> float:
	var c: Node = vue.carte.cite.courant
	return 1.0 if c.connu() and vue.carte.cite._nuit_de(l) != "" and not c.rue_eclairee(int(l["q"])) else 0.0


# ------------------------------------------------------------------ les champs de la cité
## Où en est la culture : semée au printemps, haute l'été, moissonnée à la fin de l'automne.
func _pousse() -> int:
	return {"printemps": 1, "ete": 3, "automne": 4}.get(str(Etat.saison().get("id", "")), 5)


func _semer(quoi: Dictionary, l: Dictionary) -> void:
	var z: Rect2 = vue.carte.cite.zone_de(l)
	var nx := maxi(1, roundi(z.size.x / 16.0))
	var ny := maxi(1, roundi(z.size.y / 16.0))
	var k := int(l["k"])
	var cultures: Array = Champs.conf()["cultures"].keys()
	var nom := str(vue.conf["cultures"].get(cultures[absi(hash([k, "culture"])) % cultures.size()], "engrain_sauvage"))
	if not vue.existe(nom):
		nom = "engrain_sauvage"
	if not quoi.has("sillons"):
		quoi["sillons"] = []
	if not quoi.has(nom):
		quoi[nom] = []
	var t: float = [0.14, 0.32, 0.6, 0.85, 1.0, 0.16][_pousse()]
	var pas := z.size / Vector2(nx, ny)
	for j in ny:
		for i in nx:
			var p := z.position + (Vector2(i, j) + Vector2(0.5, 0.5)) * pas
			var o: Vector3 = vue.vers3(p)
			var x: Vector3 = vue.vers3(p + Vector2(pas.x / 2.0, 0)) - vue.vers3(p - Vector2(pas.x / 2.0, 0))
			var y: Vector3 = vue.vers3(p + Vector2(0, pas.y / 2.0)) - vue.vers3(p - Vector2(0, pas.y / 2.0))
			quoi["sillons"].append([Transform3D(Basis(x, Vector3.UP, y), o), 0.0])
			for n in 5:
				var h := absi(hash([k, i, j, n]))
				var g := Vector2((n % 2 - 0.5) * 0.5 + (h % 100 - 50) * 0.003, [-0.3, -0.1, 0.1, 0.3, 0.0][n] + (h / 100 % 100 - 50) * 0.001)
				var e := t * (0.82 + 0.36 * float(h / 10000 % 100) / 100.0)
				quoi[nom].append([Transform3D(Basis(Vector3.UP, float(h % 6283) / 1000.0).scaled(Vector3(minf(1.0, e * 1.5), e, minf(1.0, e * 1.5))), o + x * g.x + y * g.y + Vector3(0, 0.09, 0)), 0.0])


# ------------------------------------------------------------------ les chantiers
func _suivre_chantiers(voulus: Dictionary) -> void:
	var cite: Node = vue.carte.cite
	for k in _chantiers.keys():
		if not voulus.has(k) or _chantiers[k]["signe"] != str(voulus[k][0]["v"]) + str(vue.origine) + str(voulus[k][1].position) + str(voulus[k][0].get("a", "")):
			_chantiers[k]["noeud"].queue_free()
			vue.formes.retirer("lot%d" % k)
			_chantiers.erase(k)
	for k in voulus:
		var l: Dictionary = voulus[k][0]
		var s: Node2D = voulus[k][1]
		if not _chantiers.has(k):
			if not vue.pret_a(s.position):
				continue
			var nom := modele(l, str(l["v"]))
			var e := {"noeud": Node3D.new(), "monte": [], "haut": 0.1, "signe": str(l["v"]) + str(vue.origine) + str(s.position) + str(l.get("a", ""))}
			_chantiers[k] = e
			add_child(e["noeud"])
			e["noeud"].position = vue.vers3(cite.tourne(l, s.position))
			e["noeud"].rotation.y = -cite.tour(l)
			if nom != "":
				var pale: Node3D = vue.scene(nom)
				vue.palir(pale)
				e["noeud"].add_child(pale)
				var vrai: Node3D = vue.scene(nom)
				e["noeud"].add_child(vrai)
				for mi in vrai.find_children("*", "MeshInstance3D", true, false):
					e["haut"] = maxf(e["haut"], mi.mesh.get_aabb().end.y)
					for i in mi.mesh.get_surface_count():
						var mt: Material = mi.mesh.surface_get_material(i)
						if mt is ShaderMaterial:
							mt = mt.duplicate()
							mi.set_surface_override_material(i, mt)
							e["monte"].append(mt)
				vue.formes.poser("lot%d" % k, nom, cite.tourne(l, s.position), Basis(Vector3.UP, -cite.tour(l)))
				_formes[k] = true
		var e: Dictionary = _chantiers[k]
		var part := float(l["n"]) / maxf(1.0, cite._matieres(l["t"], str(l["v"])).size())
		for mt in e["monte"]:
			mt.set_shader_parameter("monte", e["noeud"].position.y + e["haut"] * part)


# ------------------------------------------------------------------ les cheminées
func _retirer_fumee(k: int) -> void:
	if _fumees.has(k):
		_fumees[k].queue_free()
		_fumees.erase(k)


func _fumer(l: Dictionary, s: Sprite2D, nom: String, base: Basis) -> void:
	var k := int(l["k"])
	_retirer_fumee(k)
	var f: Array = vue.carte.cite._batiment(l["t"], l["r"]).get("fumees", [])
	if f.is_empty() or nom == "":
		return
	var n := Node3D.new()
	n.position = vue.vers3(vue.carte.cite.tourne(l, s.position))
	add_child(n)
	_fumees[k] = n
	for p in f:
		var q: Node3D = vue.fumee("usine", k)
		q.position = base * vue.bouche(nom, float(p[0]) / vue.U)
		n.add_child(q)


# ------------------------------------------------------------------ la terre tassée au pied des murs
## Pour chemins_3d.gd : [clé, tableau (le même tant que rien ne change), points (x, y, rayon)].
func parvis() -> Array:
	var res := []
	for k in _parvis:
		res.append([k, _parvis[k][1], _parvis[k][1]])
	return res


func _tasser(par: Dictionary) -> void:
	var vus := {}
	for b in par:
		var pts := []
		for e in par[b]:
			if e[0] == null:
				pts.append(Vector3(e[1].position.x, e[1].position.y - 6.0, 30.0))
			elif e[0]["t"] != "champs":
				var z: Rect2 = vue.carte.cite.zone_de(e[0])
				var r := minf(z.size.y, z.size.x) * 0.46
				var n := maxi(1, ceili(z.size.x / (r * 1.2)))
				for i in n:
					pts.append(Vector3(z.position.x + z.size.x * (i + 0.5) / n, z.get_center().y + 3.0, r + float(absi(hash([e[1].position, i])) % 6)))
		_noter(b, pts, vus)
	# ce qu'on a bâti à la main, chez nous et chez les voisins
	var libres := {}
	for a in vue._acteurs.values():
		var o = a.double
		if is_instance_valid(o) and "def" in o and o.has_meta("assise") and o.chantier.is_empty():
			var b := Vector2i((o.position / BLOC).floor())
			if not libres.has(b):
				libres[b] = []
			for f in vue.formes._par.get(o.get_instance_id(), []):
				for q in f["f"]:
					var c := Vector2.ZERO
					for v in q:
						c += v / q.size()
					var r := 0.0
					for v in q:
						r += c.distance_to(v) / q.size()
					libres[b].append(Vector3(c.x, c.y, r * 0.95 + 7.0))
	for b in libres:
		libres[b].sort()
		_noter(["main", b], libres[b], vus)
	for b in _sous_les_rails:              # l'herbe ne pousse pas entre les traverses
		_noter(["rails", b], _sous_les_rails[b].map(func(e): return Vector3((e[0].x + e[1].x) / 2.0, (e[0].y + e[1].y) / 2.0, 19.0)), vus)
	for k in _parvis.keys():
		if not vus.has(k):
			_parvis.erase(k)


func _noter(cle: Variant, pts: Array, vus: Dictionary) -> void:
	vus[cle] = true
	var h := pts.hash()
	if not _parvis.has(cle) or _parvis[cle][0] != h:
		_parvis[cle] = [h, pts]


# ------------------------------------------------------------------ les rails, le télégraphe
func _poser_les_rails() -> void:
	var v: Node = vue.carte.cite.voies
	var par := {}
	for r in v.toutes():
		if int(r["fait"]) < 2:
			continue
		var pts: PackedVector2Array = vue.carte.cite.trait_de(r).slice(0, maxi(2, int(r["fait"])))
		var cumul := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			cumul.append(cumul[-1] + pts[i].distance_to(pts[i - 1]))
		var n := maxi(1, roundi(cumul[-1] / 16.0))
		var avant: Vector2 = pts[0]
		for i in n:
			var apres: Vector2 = v.place(pts, cumul, cumul[-1] * (i + 1) / n)
			var b := Vector2i(((avant + apres) / 2.0 / BLOC).floor())
			if not par.has(b):
				par[b] = []
			par[b].append([avant, apres])
			avant = apres
	_sous_les_rails = par
	var traits := {}                       # les traits blancs au milieu du goudron
	for r in vue.carte.cite.routes._dessins.values():
		for q in r._goudron:
			if q[2] % 4 == 0:
				var b := Vector2i((q[0] / BLOC).floor())
				if not traits.has(b):
					traits[b] = []
				traits[b].append(q)
				if not par.has(b):
					par[b] = []
	var voulues := {}
	for b in par:
		var cle: Vector2i = b + Vector2i(RAILS, 0)
		voulues[cle] = true
		var signe := "%s%d%d" % [vue.origine, par[b].filter(func(e): return vue.pret_a(e[0])).size() + traits.get(b, []).filter(func(q): return vue.pret_a(q[0])).size(), hash([par[b], traits.get(b, [])])]
		if _faits.get(cle, "") == signe:
			continue
		_faits[cle] = signe
		var quoi := {"piece_voie": []}
		for e in par[b]:
			var p0: Vector3 = vue.vers3(e[0])
			var p1: Vector3 = vue.vers3(e[1])
			p0.y = vue.voie_a(e[0])
			p1.y = vue.voie_a(e[1])
			var z := p1 - p0
			var x := Vector3(z.z, 0, -z.x).normalized()
			quoi["piece_voie"].append([Transform3D(Basis(x, Vector3.UP, z * 1.02), (p0 + p1) / 2.0), 0.0])
		for q in traits.get(b, []):
			var d := Vector2.from_angle(PI * float(q[1]) / float(Donnees.trains["route"]["caps"])) * 7.0
			var p0: Vector3 = vue.vers3(q[0] - d)
			var z: Vector3 = vue.vers3(q[0] + d) - p0
			if not quoi.has("piece_trait"):
				quoi["piece_trait"] = []
			quoi["piece_trait"].append([Transform3D(Basis(Vector3(z.z, 0, -z.x).normalized(), Vector3.UP, z), p0 + z / 2.0), 0.0])
		for p in v._poteaux:
			if is_instance_valid(p) and Vector2i((p.position / BLOC).floor()) == b:
				_ranger(quoi, "poteau_telegraphe", p.position, "poteau%s" % p.position, _face_au_fil(p))
		vue.decor.poser(cle, quoi)
	for cle in _faits.keys():
		if absi(cle.x - RAILS) < 1 << 22 and not voulues.has(cle):
			_faits.erase(cle)
			vue.decor.oublier(cle)


func _face_au_fil(p: Node2D) -> Basis:
	var d := Vector2(1, 0)
	if p.vers != null and is_instance_valid(p.vers):
		d = p.vers.position - p.position
	return Basis(Vector3.UP, atan2(d.x, d.y))


## Les fils du télégraphe, qui pendent d'un poteau à l'autre.
func _tendre_les_fils() -> void:
	var v: Node = vue.carte.cite.voies
	var h := hash([v._plantes, vue.origine, v._poteaux.filter(func(p): return is_instance_valid(p) and vue.pret_a(p.position)).size()])
	if h == _signe_fils:
		return
	_signe_fils = h
	if _fils != null:
		_fils.queue_free()
		_fils = null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rien := true
	for p in v._poteaux:
		if not is_instance_valid(p) or p.vers == null or not is_instance_valid(p.vers):
			continue
		rien = false
		var a: Vector3 = vue.vers3(p.position)
		var b: Vector3 = vue.vers3(p.vers.position)
		var cote := (b - a).cross(Vector3.UP).normalized()
		for w in vue.conf["telegraphe"]["fils_m"]:
			var a1: Vector3 = a + cote * float(w[0]) + Vector3.UP * float(w[1])
			var b1: Vector3 = b + cote * float(w[0]) + Vector3.UP * float(w[1])
			var avant := a1
			for i in range(1, 9):
				var t := i / 8.0
				var q := a1.lerp(b1, t) - Vector3.UP * 4.0 * t * (1.0 - t) * float(vue.conf["telegraphe"]["creux_m"])
				for d in [Vector3.UP * 0.008, cote * 0.008]:
					for x in [avant - d, avant + d, q + d, avant - d, q + d, q - d]:
						st.set_color(Color(0.10, 0.10, 0.11))
						st.set_normal(Vector3.UP)
						st.add_vertex(x)
				avant = q
	if rien:
		return
	_fils = MeshInstance3D.new()
	_fils.mesh = st.commit()
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fils.material_override = mt
	_fils.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fils)
