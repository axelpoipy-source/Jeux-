extends Node2D
## L'électricité de la cité (docs/moderne.md, data/courant.json) : les centrales brûlent houille ou pétrole,
## les bâtiments branchés se servent d'abord, les logements ensuite. La nuit, tout ce qui a le courant
## s'allume : fenêtres des immeubles et des usines, réverbères le long des rues.
## État : Etat.cite["courant"] = {"part": habitants servis 0..1, "usines": vrai, "du": {ressource: fraction due}}.

const Fenetres := preload("res://assets/shaders/lumiere_nuit.gdshader")
const Halo := preload("res://assets/shaders/halo_nuit.gdshader")

var cite: Node2D = null
var partie: Node = null
var _fenetres := ShaderMaterial.new()      # un seul réglage pour toutes les lumières de la ville
var _halo := ShaderMaterial.new()
var _signes := Node2D.new()
var _fumees := Node2D.new()
var _cheminees: Array = []                 # [bout de la cheminée, décalage] de tout ce qui tourne
var _temps := 0.0
var _reverberes: Array = []
var _attente := 0.0
var _a_revoir := true


func configurer(c: Node2D, p: Node) -> void:
	cite = c
	partie = p
	_fenetres.shader = Fenetres
	_halo.shader = Halo
	_signes.z_index = 40
	_signes.draw.connect(_dessiner_signes)
	add_child(_signes)
	_fumees.z_index = 39
	_fumees.draw.connect(_dessiner_fumees)
	add_child(_fumees)
	cite.changee.connect(func(): _a_revoir = true)


func conf() -> Dictionary:
	return Donnees.courant


func etat() -> Dictionary:
	return Etat.cite.get("courant", {})


func connu() -> bool:
	return cite.existe() and Technologies.etat(str(conf()["savoir"])) == Technologies.MAITRISEE


## La part des habitants qui ont le courant.
func part() -> float:
	return float(etat().get("part", 0.0)) if connu() else 0.0


static func bloc(o: Node) -> Dictionary:
	var c = o.def.get("camp", {})
	return c.get("courant", {}) if c is Dictionary else {}


## Un bâtiment branché que rien n'alimente, ou un moteur sans pétrole.
func coupe(o: Node) -> bool:
	return a_sec(o) or bloc(o).has("demande") and not etat().get("usines", false) and not Etat.creatif


## Un moteur qui n'a plus de quoi tourner (« carburant »).
func a_sec(o: Node) -> bool:
	return bloc(o).has("carburant") and o.def["id"] in etat().get("a_sec", []) and not Etat.creatif


## Un bâtiment de l'électricité qui tourne en ce moment (ses cheminées fument).
func tourne(o: Node) -> bool:
	if not connu():
		return false
	var b := bloc(o)
	return (b.has("produit") and (part() > 0.0 or etat().get("usines", false))) or (b.has("demande") and not coupe(o))


## Ce que l'électricité ajoute à la cité, en proportion des habitants servis.
func effet(cle: String) -> float:
	return lerpf(1.0, float(conf()["effets"].get(cle, 1.0)), part())


# ------------------------------------------------------------------ le compte de la journée
func compter(dj: float) -> void:
	if not connu():
		return
	var e: Dictionary = Etat.cite.get_or_add("courant", {"part": 0.0, "usines": false, "du": {}})
	var produit := 0.0
	var demande := 0.0
	var centrales := 0
	var secs := []
	for o in partie.camp.batiments():
		var b := bloc(o)
		demande += float(b.get("demande", 0.0))
		if b.has("carburant") and not o.def["id"] in secs and not _bruler(b["carburant"], dj, e["du"]):
			secs.append(o.def["id"])
		if b.has("produit"):
			centrales += 1
			if _bruler(b.get("brule", []), dj, e["du"]):
				produit += float(b["produit"])
	e["a_sec"] = secs
	var servait: bool = float(e["part"]) > 0.0
	if Etat.creatif and centrales > 0:
		produit = INF
	e["usines"] = produit >= demande and produit > 0.0
	var reste := produit - (demande if e["usines"] else 0.0)
	e["part"] = clampf(reste / maxf(1.0, cite.population() * float(conf()["par_habitant"])), 0.0, 1.0)
	if centrales > 0 and servait != (float(e["part"]) > 0.0):
		cite.prevenir(str(conf()["textes"]["panne" if servait else "retour"]))


## Ce qu'une centrale brûle pendant dj : la première façon dont on a la matière. Vrai si elle tourne.
func _bruler(facons: Array, dj: float, du: Dictionary) -> bool:
	if facons.is_empty() or Etat.creatif:
		return true
	for f in facons:
		if not f.keys().all(func(id): return _en_stock(id) >= ceili(float(du.get(id, 0.0)) + float(f[id]) * dj)):
			continue
		for id in f:
			du[id] = float(du.get(id, 0.0)) + float(f[id]) * dj
			var n := int(du[id])
			if n > 0:
				du[id] = float(du[id]) - n
				_prendre(id, n)
		return true
	return false


func _en_stock(id: String) -> int:
	return cite.stock(id) + int(Etat.reserve.get(id, 0))


## Dans les matières de la cité d'abord, puis dans la réserve de la tribu.
func _prendre(id: String, n: int) -> void:
	var ici: int = mini(n, cite.stock(id))
	if ici > 0:
		Etat.cite["stock"][id] = float(Etat.cite["stock"][id]) - ici
	if n > ici:
		var avant: String = Etat.portee_stock
		Etat.portee_stock = "tout"
		Etat.retirer({id: n - ici})
		Etat.portee_stock = avant


# ------------------------------------------------------------------ la ville la nuit
func _process(delta: float) -> void:
	_temps += delta
	if not _cheminees.is_empty():
		_fumees.queue_redraw()
	_attente -= delta
	if _attente > 0.0 or cite == null or cite.carte.cycle == null:
		return
	_attente = 0.5
	var force := 0.0
	if part() > 0.0:
		var ciel: Color = cite.carte.cycle.ciel_a(Etat.heure())["teinte"]
		var s: Array = conf()["nuit"]["seuil"]
		force = 1.0 - smoothstep(float(s[0]), float(s[1]), (ciel.r + ciel.g + ciel.b) / 3.0)
	_fenetres.set_shader_parameter("force", force)
	_halo.set_shader_parameter("force", force * float(conf()["reverberes"]["halo_force"]))
	var fumait := not _cheminees.is_empty()
	_cheminees.clear()
	for o in partie.camp.batiments():
		if tourne(o):
			for c in bloc(o).get("fumees", []):
				_cheminees.append([o.position + Vector2(float(c[0]), float(c[1])), 1.7 * _cheminees.size()])
		var nuit := str(o.def.get("sprite", {}).get("nuit", ""))
		if nuit != "" and o.sprite != null:
			eclairer(o.sprite, nuit)
	if fumait and _cheminees.is_empty():
		_fumees.queue_redraw()
	if _a_revoir:
		_a_revoir = false
		_planter()
	_signes.queue_redraw()


## Pose sur un bâtiment le dessin de ses fenêtres allumées ("" l'enlève).
func eclairer(s: Node2D, nuit: String) -> void:
	var f: Sprite2D = s.get_node_or_null("nuit")
	if nuit == "" or not connu():
		if f != null:
			f.free()
		return
	if f == null:
		f = Sprite2D.new()
		f.name = "nuit"
		f.material = _fenetres
		s.add_child(f)
	f.texture = Donnees.texture(nuit)
	f.centered = s.centered
	f.offset = s.offset
	f.flip_h = s.flip_h


## Des réverbères le long des rues habitées, d'un côté puis de l'autre, jamais contre un mur ni dans l'eau.
func _planter() -> void:
	for r in _reverberes:
		r.queue_free()
	_reverberes.clear()
	if not connu():
		return
	var c: Dictionary = conf()["reverberes"]
	for q in Etat.cite["quartiers"]:
		var rue: Node2D = cite.rue_de(int(q["k"]))
		if rue == null or rue.trait_.size() < 2:
			continue
		var fait := float(c["pas_u"]) * 0.5
		var cote := 1.0
		for i in range(maxi(1, rue._bornes.x), rue._bornes.y + 1):
			var a: Vector2 = rue.trait_[i - 1]
			var b: Vector2 = rue.trait_[i]
			fait += a.distance_to(b)
			if fait < float(c["pas_u"]) or _reverberes.size() >= int(c["max"]):
				continue
			var p := (b + (b - a).normalized().orthogonal() * cote * float(c["bord_u"])).round()
			if cite.carte.eau_a(p) != 0 or cite.bloque(p, 3.0) or not partie.monde.libre(p, 2.0):
				continue
			fait = 0.0
			cote = -cote
			_reverberes.append(_reverbere(p, c))


func _reverbere(p: Vector2, c: Dictionary) -> Node2D:
	var s: Sprite2D = cite._pied(cite.carte.objets, str(c["dessin"]), p)
	if cite.carte.cycle:
		s.material = cite.carte.cycle.materiau_saison
	eclairer(s, str(c["dessin"]).trim_suffix(".png") + "_nuit.png")
	var h := Sprite2D.new()
	h.texture = Lueur._halo(int(c["halo_u"]), [[0.0, 1.0], [0.45, 0.45], [1.0, 0.0]])
	h.modulate = Donnees.couleur(str(c["halo_couleur"]))
	h.scale = Vector2(1.0, 0.6)
	h.material = _halo
	h.z_as_relative = false
	h.z_index = int(Donnees.carte.get("assises", {}).get("z", -7)) + 1
	s.add_child(h)
	return s


func _dessiner_fumees() -> void:
	var f: Dictionary = conf()["fumee"]
	var vue := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(70.0)
	var vers := Vector2(f["vers"][0], f["vers"][1])
	var planche := Donnees.texture(str(f["dessin"]))
	var c := planche.get_height()
	var tailles := int(float(planche.get_width()) / c)
	var u_px := 1.0 / Donnees.ECHELLE_ART
	for ch in _cheminees:
		if not vue.has_point(ch[0]):
			continue
		for i in int(f["bouffees"]):
			var u := fposmod(_temps / float(f["vie_s"]) + float(i) / float(f["bouffees"]) + float(ch[1]), 1.0)
			var p: Vector2 = ch[0] + Vector2(vers.x * u * u + sin(u * 6.0 + i) * 3.0 * u, vers.y * pow(u, 0.85))
			var force := float(f["force"]) * smoothstep(0.0, 0.02, u) * (1.0 - u * u)
			_fumees.draw_texture_rect_region(planche, Rect2((p / u_px).round() * u_px - Vector2.ONE * c * u_px / 2.0, Vector2.ONE * c * u_px),
				Rect2(mini(int(u * tailles), tailles - 1) * c, 0, c, c), Color(1, 1, 1, force))


## Une ampoule barrée au-dessus de ce qui attend le courant.
func _dessiner_signes() -> void:
	for o in partie.camp.batiments():
		if o.sprite != null and coupe(o):
			var t := Donnees.texture(str(conf()["signe_sec" if a_sec(o) else "signe"]))
			_signes.draw_texture(t, (o.position - Vector2(t.get_width() / 2.0, float(o.def["sprite"]["cadre"][1]) + t.get_height() + 2.0)).round())
