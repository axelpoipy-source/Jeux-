class_name Ouvrages
extends RefCounted
## Murs, portes et toits qu'on abat, tels qu'on les voit (Axel, 25/12 : « une animation qui casse la porte, que les
## murailles elles ont des points de vie ») : l'ouvrage tremble et perd des éclats, se fend, sa jauge baisse, puis il
## s'écroule et laisse ses débris jusqu'à la fin de la bataille. Les règles sont dans scripts/combat.gd, les dessins dans
## outils/assets_siege.py.

const Troupe := preload("res://scripts/troupe.gd")

var champ: Node2D
var _touches: Dictionary = {}                 # ouvrage -> instant du dernier coup
var _debris: Array = []
var vise := ""                                # celui que le joueur a désigné


func _init(c: Node2D) -> void:
	champ = c


func brancher(combat: Combat) -> void:
	combat.ouvrage_touche.connect(_sur_touche)
	combat.ouvrage_tombe.connect(_sur_tombe)
	for n in combat.b["murs"]:                # une partie rouverte retrouve ses murs fendus
		_carte().enceinte.abimer(str_to_var("Vector2i" + str(n)), combat.pv("m:" + str(n)))


func fermer() -> void:
	vise = ""
	_touches.clear()
	for n in _debris:
		if is_instance_valid(n):
			var t: Tween = n.create_tween()
			t.tween_property(n, "modulate:a", 0.0, 1.2)
			t.tween_callback(n.queue_free)
	_debris.clear()


## Le calme revenu, les gens de la place redressent ce qui est tombé et réparent le reste.
func relever(combat: Combat) -> void:
	var en: Enceinte = _carte().enceinte
	for k in en.murs:
		if float(en.murs[k].get("pv", 1.0)) < 1.0:
			en.abimer(k, 1.0)
	if combat.chez() != 0 or combat.b["a_relever"].is_empty():
		return
	for x in combat.b["a_relever"]:
		var k := Vector2i(int(x[0]), int(x[1]))
		var f := Enceinte.famille(str(x[3]))
		if en.a(k).is_empty():
			_carte().placer_objet(str(f["porte" if x[2] else "section"]), Enceinte.centre_de(k))
			en.plantee(Enceinte.centre_de(k))
	var ou: Array = combat.b["a_relever"][0]
	combat.b["a_relever"] = []
	champ.diplo.partie.hud.phrase_au_point(str(Combat.conf()["textes"]["relevee"]), Enceinte.centre_de(Vector2i(int(ou[0]), int(ou[1]))))


func _carte() -> Node2D:
	return champ.diplo.cite.carte


func _objet(cle: String) -> Node2D:
	if cle.begins_with("m:"):
		return _carte().enceinte.murs.get(str_to_var("Vector2i" + cle.substr(2)), {}).get("o")
	var liste: Array = _carte().vivant.batiments(str(champ.attaque().get("v", "")))
	return liste[int(cle.substr(2))] if int(cle.substr(2)) < liste.size() else null


func _sur_touche(cle: String, p: Vector2, reste: float, lourd: bool) -> void:
	_touches[cle] = champ._t
	if cle.begins_with("m:"):
		_carte().enceinte.abimer(str_to_var("Vector2i" + cle.substr(2)), reste)
	var o := _objet(cle)
	if is_instance_valid(o):                  # il tremble sur son pied
		var f := 0.035 if lourd else 0.012
		var t := o.create_tween()
		for a in [f, -f * 0.7, f * 0.4, 0.0]:
			t.tween_property(o, "rotation", a, 0.05)
	_copeaux(p + Vector2(0, -12), 9 if lourd else 3, lourd)
	Sons.moment("belier" if lourd else "coup_bois", p)


func _copeaux(p: Vector2, n: int, lourd: bool) -> void:
	var c := Copeaux.new()
	c.position = p
	c.z_index = 2
	_carte().objets.add_child(c)
	c.jaillir(n, hash([p, champ._t]), 1.5 if lourd else 1.0)


func _sur_tombe(cle: String, p: Vector2) -> void:
	_touches.erase(cle)
	if vise == cle:
		vise = ""
	_copeaux(p + Vector2(0, -14), 16, true)
	for i in 3:
		var e := Troupe.Eclat.new()
		e.position = p + Vector2(i * 9 - 9, 2)
		_carte().objets.add_child(e)
		e.jaillir(true, hash([cle, i]))
	Sons.moment("maison_brisee", p)
	if cle.begins_with("m:"):
		var k: Vector2i = str_to_var("Vector2i" + cle.substr(2))
		var m: Dictionary = _carte().enceinte.murs[k]
		if m["porte"]:
			_abattre_la_porte(m, p)
		else:
			_abattre_la_section(k, m, p)
	champ.annoncer_chute("toit" if cle.begins_with("t:") else "porte" if _carte().enceinte.murs[str_to_var("Vector2i" + cle.substr(2))]["porte"] else "section", p)


## Elle bascule sur ses gonds, puis il n'en reste que des planches et un montant rompu.
func _abattre_la_porte(m: Dictionary, p: Vector2) -> void:
	if not Enceinte.famille(m["famille"]).has("vues_siege"):
		return
	var base := 0 if m["axe"] == "face" else Enceinte.VUES_SIEGE
	var s := _poser(Enceinte.dessin_porte(m["famille"], base + 5, false, "vues_siege"), p)
	s.set_meta("modele3d", ["debris_porte", 0.0 if m["axe"] == "face" else PI / 2.0])
	var t := s.create_tween()
	for i in [6, 7, 8]:
		t.tween_interval(0.16)
		t.tween_callback(func(): s.texture = Enceinte.dessin_porte(m["famille"], base + i, false, "vues_siege")["texture"])


## Les pieux brisés tombent ; il en reste des moignons.
func _abattre_la_section(k: Vector2i, m: Dictionary, p: Vector2) -> void:
	var bras: Array = _carte().enceinte._bras(k, m["liens"])
	var variante := absi(hash([Etat.graine, "pieux", k])) % 6
	_poser(Enceinte.dessin_section(m["famille"], bras, variante, false, 3), p).set_meta("modele3d", ["debris_pieux", 0.0 if m["axe"] == "face" else PI / 2.0])
	var s := _poser(Enceinte.dessin_section(m["famille"], bras, variante, false, 2), p)
	_debris.erase(s)
	var t := s.create_tween()
	t.tween_property(s, "scale:y", -0.35, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_interval(1.2)
	t.tween_property(s, "modulate:a", 0.0, 0.8)
	t.tween_callback(s.queue_free)


func _poser(d: Dictionary, p: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.texture = d["texture"]
	s.offset = -d["pied"]
	s.position = p
	_carte().objets.add_child(s)
	_debris.append(s)
	return s


## Quatre coins autour de ce qu'on attaque.
func dessiner(ou: Node2D, combat: Combat) -> void:
	var r := cadre(combat)
	if not r.has_area():
		return
	for q in coins(r, 7.0):
		ou.draw_polyline(q, Donnees.couleur("fruit_2"), 1.5)


## La place de l'ouvrage désigné, ou rien.
func cadre(combat: Combat) -> Rect2:
	var q := combat.ouvrage(vise) if vise != "" else {}
	return Rect2() if q.is_empty() or not champ.connu(q["p"]) else Rect2(q["a"], Vector2.ZERO).expand(q["z"]).grow_individual(5, 46, 5, 5)


static func coins(r: Rect2, l: float) -> Array:
	var tous: Array = []
	for x in [r.position.x, r.end.x]:
		for y in [r.position.y, r.end.y]:
			var s := Vector2(l if x == r.position.x else -l, l if y == r.position.y else -l)
			tous.append(PackedVector2Array([Vector2(x + s.x, y), Vector2(x, y), Vector2(x, y + s.y)]))
	return tous


## Les jauges de ce qu'on frappe, de ce qui brûle et de ce qu'on a désigné : [pied, hauteur, ce qui reste, largeur, ""].
func jauges(combat: Combat) -> Array:
	var l: Array = []
	for f in combat.b["feux"]:                # un toit qui brûle s'en va aussi
		var dure := float(Combat.conf()["loin" if combat.chez() == 1 else "ennemi"]["brule_s"])
		var u := 1.0 - (float(combat.b["t"]) - float(f["t"])) / dure
		if u > 0.0:
			l.append([Vector2(float(f["x"]), float(f["y"])), 34.0 if f["champ"] else 58.0, u, 34.0, ""])
	for cle in _touches.keys() + ([vise] if vise != "" and not _touches.has(vise) else []):
		if cle != vise and champ._t - float(_touches[cle]) > 6.0:
			_touches.erase(cle)
			continue
		var q := combat.ouvrage(cle)
		if q.is_empty() or not champ.connu(q["p"]):
			continue
		var mur: bool = cle.begins_with("m:")
		l.append([q["p"], 56.0 if mur else 64.0, combat.pv(cle), 26.0 if mur and q["max"] > 600.0 else 40.0, ""])
	return l


static func couleur_de(u: float) -> String:
	return "vegetation_5" if u > 0.6 else "sable_3" if u > 0.3 else "fruit_2"


static func _jauge(ou: Node2D, p: Vector2, u: float, large: float) -> void:
	p = (p - Vector2(large / 2.0, 0)).round()
	ou.draw_rect(Rect2(p, Vector2(large, 4)), Donnees.couleur("nuit_1"))
	ou.draw_rect(Rect2(p + Vector2(0.5, 0.5), Vector2(maxf(1.0, (large - 1.0) * u), 3)), Donnees.couleur(couleur_de(u)))


## Des éclats de bois qui sautent et retombent.
class Copeaux extends Node2D:
	var _grains: Array = []              # [vitesse, longueur, tourne, teinte]
	var _t := 0.0

	func jaillir(n: int, graine: int, force: float) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = graine
		for i in n:
			_grains.append([Vector2(rng.randf_range(-42, 42), rng.randf_range(-70, -20)) * force, rng.randf_range(2.0, 5.0), rng.randf_range(-9, 9),
				Donnees.couleur(["sable_2", "terre_4", "terre_3"][i % 3])])

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > 0.75:
			queue_free()

	func _draw() -> void:
		for g in _grains:
			var p: Vector2 = (g[0] * _t + Vector2(0, 150.0 * _t * _t)).round()
			var d := Vector2.from_angle(g[2] * _t) * float(g[1]) * 0.5
			draw_line(p - d, p + d, Color(g[3], minf(1.0, (0.75 - _t) * 5.0)), 1.5)
