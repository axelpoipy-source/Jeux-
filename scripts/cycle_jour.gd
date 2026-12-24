extends Node2D
## Cycle du temps : jour et nuit (teinte ambiante, étoiles, lucioles près de l'eau) et
## saisons (échange de couleurs de la palette sur les plantes et le sol, par un shader).
## Réglages : data/ambiance/ et data/saisons.json ; l'heure vient d'Etat (temps de jeu).

const ShaderSaison := preload("res://assets/shaders/saison.gdshader")

var monde: Node
var _modulation: CanvasModulate
var _etoiles: Sprite2D
var _cycle: Array = []
var _lucioles: Dictionary = {}
var _etait_nuit := false
var _ambiance: Dictionary = {}
var materiau_saison: ShaderMaterial
var _saison_id := ""
var cle_couleurs := "couleurs"   # « couleurs_carte » sur la carte vue de dessus (data/saisons.json)
var teinte_meteo := Color.WHITE   # réglée par la météo (ciel couvert)
var obscurite = null              # sous terre : teinte (Color) qui remplace celle du ciel, sinon null
var eclair := 0.0                 # éclair d'orage, 0..1
var vent := 0.0                   # réglé par la météo : < 0 vers la gauche, > 0 vers la droite
var _materiaux_sol: Dictionary = {}    # part du sol couverte de neige -> ShaderMaterial (−1 : petit décor enfoui)
var _materiau_toit: ShaderMaterial = null
var _materiaux_vent: Dictionary = {}   # souplesse -> ShaderMaterial (mêmes couleurs de saison)


func configurer(m: Node, ambiance: Dictionary, modulation: CanvasModulate, etoiles: Sprite2D) -> void:
	monde = m
	_ambiance = ambiance
	_cycle = ambiance.get("cycle", [])
	_lucioles = ambiance.get("lucioles", {})
	_modulation = modulation
	_etoiles = etoiles
	z_index = 6
	materiau_saison = ShaderMaterial.new()
	materiau_saison.shader = ShaderSaison
	for c in Donnees.saisons.get("neige", {}).get("couleurs", {}):
		materiau_saison.set_shader_parameter(c, Donnees.couleur(str(Donnees.saisons["neige"]["couleurs"][c])))
	if monde.has_method("zones_chaudes"):
		maj_zones(monde.zones_chaudes())
	_saison_id = Etat.saison().get("id", "")
	_appliquer()


## Zones chaudes (désert) passées au shader : il n'en prend que 8, on garde les plus proches du camp.
func maj_zones(toutes: Array) -> void:
	if not ("desc" in monde):
		return            # carte vue de dessus : les zones chaudes passent par maj_masque
	var camp := float(monde.desc.get("camp_x", 0))
	var zones := toutes.duplicate()
	zones.sort_custom(func(a, b): return absf((a.x + a.y) / 2.0 - camp) < absf((b.x + b.y) / 2.0 - camp))
	zones = zones.slice(0, 8)
	var zv := PackedVector2Array(zones)
	while zv.size() < 8:
		zv.append(Vector2(-1, -1))
	_param("zones", zv)
	_param("nz", zones.size())


## Carte vue de dessus : masque des zones chaudes (une case par pixel) sur le rectangle donné.
func maj_masque(texture: Texture2D, rect: Rect2) -> void:
	_param("masque_actif", true)
	_param("masque_chaud", texture)
	_param("masque_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))


## Nœud ajouté après coup (continent généré en route) : il hérite des matériaux de saison.
func teinter_enfant(n: Node) -> void:
	_heriter(n)


## Pose le matériau de saison sur un nœud ; ses descendants l'héritent. Un nœud marqué
## « souplesse » (plantes) reçoit un matériau qui le fait aussi plier au vent.
func teinter(n: Node) -> void:
	if n is CanvasItem:
		n.material = materiau_saison
	for c in n.get_children():
		_heriter(c)


func _heriter(n: Node) -> void:
	if n is CanvasItem:
		var s := float(n.get_meta("souplesse", 0.0))
		if s > 0.0:
			n.material = materiau_vent(s)
		else:
			n.use_parent_material = true
	for c in n.get_children():
		_heriter(c)


func materiau_vent(s: float) -> ShaderMaterial:
	if not _materiaux_vent.has(s):
		var m: ShaderMaterial = materiau_saison.duplicate()
		m.set_shader_parameter("souplesse", s)
		_materiaux_vent[s] = m
	return _materiaux_vent[s]


## Matériau d'un calque du sol : la neige de l'hiver le couvre en tapis (part de 0 à 1), ou enfouit son
## petit décor (part −1).
func materiau_sol(part: float) -> ShaderMaterial:
	if part == 0.0:
		return materiau_saison
	if not _materiaux_sol.has(part):
		var m: ShaderMaterial = materiau_saison.duplicate()
		m.set_shader_parameter("tapis", absf(part))
		m.set_shader_parameter("enfoui", part < 0.0)
		_materiaux_sol[part] = m
	return _materiaux_sol[part]


## Matériau d'un bâtiment ou d'un rocher (data/saisons.json « neige » « toits ») : la neige se pose dessus.
func materiau_toit() -> ShaderMaterial:
	if _materiau_toit == null:
		_materiau_toit = materiau_saison.duplicate()
		_materiau_toit.set_shader_parameter("toit", true)
	return _materiau_toit


func _param(nom: String, valeur) -> void:
	materiau_saison.set_shader_parameter(nom, valeur)
	for s in _materiaux_sol:
		_materiaux_sol[s].set_shader_parameter(nom, valeur)
	for s in _materiaux_vent:
		_materiaux_vent[s].set_shader_parameter(nom, valeur)
	if _materiau_toit:
		_materiau_toit.set_shader_parameter(nom, valeur)


func _regler_saison() -> void:
	var s := Etat.saison()
	if s.is_empty():
		return
	if s["id"] != _saison_id:
		_saison_id = s["id"]
		if Etat.en_cours and Etat.temps_jeu > 1.0:
			Etat.dire(s.get("message", s["nom"]))
		Etat.signaler("saison_" + s["id"])
	var av := Etat.avancement_saison()
	var regle: Dictionary = s
	var force := av
	if s.get(cle_couleurs, s.get("couleurs", {})).is_empty() and av < 1.0:
		regle = Etat.saison_precedente()  # on efface doucement la saison passée
		force = 1.0 - av
	var cs: Dictionary = regle.get(cle_couleurs, regle.get("couleurs", {}))
	var chaud: Dictionary = regle.get("couleurs_chaud", {})
	var src := PackedColorArray()
	var dst := PackedColorArray()
	var dch := PackedColorArray()
	for k in cs:
		src.append(Donnees.couleur(k))
		dst.append(Donnees.couleur(cs[k]))
		dch.append(Donnees.couleur(chaud.get(k, k)))
	var n := src.size()
	while src.size() < 8:
		src.append(Color.BLACK)
		dst.append(Color.BLACK)
		dch.append(Color.BLACK)
	_param("n", n)
	_param("src", src)
	_param("dst", dst)
	_param("dst_chaud", dch)
	_param("force", force)
	# la neige tombe au début de l'hiver, et fond de même au printemps
	var neige := av if s.get("neige", false) else (1.0 - av if Etat.saison_precedente().get("neige", false) else 0.0)
	_param("neige", neige if cle_couleurs == "couleurs_carte" else 0.0)


## État du ciel à une heure donnée (0..1) : {teinte: Color, etoiles: float}.
func ciel_a(h: float) -> Dictionary:
	if _cycle.is_empty():
		return {"teinte": Color.WHITE, "etoiles": 0.0}
	for i in range(_cycle.size() - 1):
		var a: Dictionary = _cycle[i]
		var b: Dictionary = _cycle[i + 1]
		if h >= float(a["heure"]) and h <= float(b["heure"]):
			var t: float = (h - float(a["heure"])) / max(0.0001, float(b["heure"]) - float(a["heure"]))
			return {
				"teinte": Color.html("#" + a["teinte"]).lerp(Color.html("#" + b["teinte"]), t),
				"etoiles": lerp(float(a["etoiles"]), float(b["etoiles"]), t),
			}
	return {"teinte": Color.html("#" + _cycle[-1]["teinte"]), "etoiles": float(_cycle[-1]["etoiles"])}


## Force de la lumière d'un feu à cette heure : entière le soir, la nuit et sous terre, douce en plein
## jour où elle délavait l'herbe, un peu moins sous un ciel couvert (data/flammes.json « plein_jour »).
func force_des_feux() -> float:
	var c: Dictionary = Donnees.flammes.get("plein_jour", {})
	if obscurite != null or c.is_empty():
		return 1.0
	# l'heure seule dit s'il fait jour : une pluie de midi est aussi sombre qu'un soir clair
	var ciel: Color = ciel_a(Etat.heure())["teinte"]
	var clarte := (ciel.r + ciel.g + ciel.b) / 3.0
	var couvert := 1.0 - (teinte_meteo.r + teinte_meteo.g + teinte_meteo.b) / 3.0
	var part := lerpf(float(c["part"]), float(c["part_orage"]), clampf(couvert / float(c["couvert_orage"]), 0.0, 1.0))
	return lerpf(1.0, part, smoothstep(float(c["clarte"][0]), float(c["clarte"][1]), clarte))


var _lucioles_dessinees := false


func _process(_delta: float) -> void:
	_appliquer()
	# les lucioles ne se redessinent que la nuit (et une fois à l'aube pour s'effacer)
	var nuit_lucioles: bool = not _lucioles.is_empty() and ciel_a(Etat.heure())["etoiles"] >= float(_lucioles.get("seuil_nuit", 0.5))
	if nuit_lucioles or _lucioles_dessinees:
		queue_redraw()
	_lucioles_dessinees = nuit_lucioles


func _appliquer() -> void:
	if materiau_saison:
		_regler_saison()
		_param("vent", vent)
	var c := ciel_a(Etat.heure())
	if _modulation:
		var teinte: Color = c["teinte"] * teinte_meteo
		_modulation.color = teinte.lerp(Color(1.5, 1.5, 1.6), eclair) if obscurite == null else obscurite
	if _etoiles:
		# les nuages cachent les étoiles
		_etoiles.modulate.a = c["etoiles"] * teinte_meteo.v
	var nuit := Etat.est_nuit()
	if nuit != _etait_nuit:
		_etait_nuit = nuit
		var msg: Dictionary = _ambiance.get("messages", {})
		if Etat.en_cours and Etat.temps_jeu > 1.0 and obscurite == null:
			Etat.dire(msg.get("crepuscule" if nuit else "aube", ""))
		Etat.signaler("nuit_tombee" if nuit else "aube_levee")


## Lucioles : quelques points qui clignotent au-dessus de l'eau, seulement la nuit.
func _draw() -> void:
	if _lucioles.is_empty() or monde == null:
		return
	var force: float = ciel_a(Etat.heure())["etoiles"]
	if force < float(_lucioles.get("seuil_nuit", 0.5)):
		return
	var couleurs: Array = _lucioles.get("couleurs", ["vegetation_4"])
	var t: float = Etat.temps_jeu
	var r := float(_lucioles.get("rayon_px", 60))
	var hmin := float(_lucioles["hauteur_px"][0])
	var hmax := float(_lucioles["hauteur_px"][1])
	var vue: Rect2 = monde._vue().grow(r + 8.0)
	for o in monde.tous_les_objets():
		if not is_instance_valid(o) or o.position.x < vue.position.x or o.position.x > vue.end.x \
				or o.def.get("id", "") != "point_eau":
			continue
		for k in int(_lucioles.get("par_point_eau", 6)):
			var g := hash([monde.desc["graine"], int(o.position.x), k])
			var phase := float(g % 1000) / 1000.0 * TAU
			var x: float = o.position.x + sin(t * 0.4 + phase) * r * (0.4 + 0.6 * float(g % 7) / 7.0)
			var y: float = monde.hauteur_sol(x) - lerp(hmin, hmax, 0.5 + 0.5 * sin(t * 0.7 + phase * 2.0))
			if sin(t * 3.0 + phase * 3.0) > -0.2:
				draw_rect(Rect2(round(x), round(y), 1, 1), Donnees.couleur(couleurs[k % couleurs.size()]))
