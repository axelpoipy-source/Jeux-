extends "res://scripts/objet_carte.gd"
## Habitant du monde vivant (scripts/monde_vivant.gd) : un voisin qui va et vient autour du feu de
## son établissement, un ouvrier qui abat les arbres proches avec l'outil de son temps (dessiné dans
## sa main, comme celui du joueur : data/outils_en_main.json), ou un marchand (et ses chevaux de bât)
## qui va et vient sur une route d'un village à l'autre et s'arrête quand on approche.

# ouvrier
var outil := ""                  # outil en main pendant le travail ("" : pas d'ouvrier)
var _ouv: Dictionary = {}
var _arbre: Node = null
var _travail := 0.0
var _envie := 0.0                # temps avant de chercher un arbre
var _anim_outil := ""
var _suivi: Array = []
var _main: Sprite2D = null

# convoi
var convoi: Dictionary = {}      # partagé par le marchand et ses chevaux : chemin, s, sens, arrêt
var rang := 0
var ecart := 15.0
var _i_chemin := 0


func devenir_ouvrier(id_outil: String, conf_ouvriers: Dictionary) -> void:
	outil = id_outil
	_ouv = conf_ouvriers
	_envie = _rng.randf_range(1.0, 6.0)


func suivre_convoi(c: Dictionary, r: int, e: float) -> void:
	convoi = c
	rang = r
	ecart = e


## Point à la distance s le long du chemin (polyligne).
static func point_sur(chemin: PackedVector2Array, s: float) -> Vector2:
	if chemin.is_empty():
		return Vector2.ZERO
	var reste := s
	for i in chemin.size() - 1:
		var l := chemin[i].distance_to(chemin[i + 1])
		if reste <= l:
			return chemin[i].lerp(chemin[i + 1], reste / maxf(l, 0.001))
		reste -= l
	return chemin[chemin.size() - 1]


func _bouger(delta: float) -> void:
	if not convoi.is_empty():
		_suivre_route(delta)
		return
	if outil != "" and _ouvrer(delta):
		return
	super._bouger(delta)


# ------------------------------------------------------------------ marchands sur la route
func _suivre_route(delta: float) -> void:
	var c: Dictionary = def.get("comportement", {})
	var h: Node2D = carte.heros
	var l := float(convoi["longueur"])
	if rang == 0:
		var arret := float(c.get("curieux", {}).get("arret_px", 56))
		convoi["arret"] = h != null and position.distance_to(h.position) < arret
		if convoi["arret"]:
			_animer("idle", h.position - position)
			return
		if float(convoi["pause"]) > 0.0:
			# arrivé au bout : on souffle un moment au village avant de repartir
			convoi["pause"] = float(convoi["pause"]) - delta
			_animer("idle", Vector2.ZERO)
			return
		var s := float(convoi["s"]) + float(convoi["sens"]) * float(c.get("vitesse_px_s", 10)) * delta
		if s >= l or s <= 0.0:
			s = clampf(s, 0.0, l)
			convoi["sens"] = -float(convoi["sens"])
			convoi["pause"] = _rng.randf_range(6.0, 14.0)
		convoi["s"] = s
	var cible := point_sur(convoi["chemin"], clampf(float(convoi["s"]) - float(convoi["sens"]) * ecart * rang, 0.0, l))
	var d := cible - position
	if d.length() < 0.3 or (rang > 0 and (convoi["arret"] or float(convoi["pause"]) > 0.0) and d.length() < 4.0):
		_animer("idle", Vector2.ZERO)
		return
	position += d.limit_length(float(c.get("vitesse_px_s", 10)) * 1.6 * delta) if rang > 0 else d
	_animer("marche", d)


# ------------------------------------------------------------------ ouvriers
## Vrai tant que l'ouvrier va vers son arbre ou l'abat (le reste du temps, il flâne au village).
func _ouvrer(delta: float) -> bool:
	var h: Node2D = carte.heros
	if _travail > 0.0:
		if _arbre == null or not is_instance_valid(_arbre):
			_finir_travail()
			return false
		_travail -= delta
		_maj_main()
		if _travail <= 0.0:
			_finir_travail()
		return true
	if _arbre != null:
		if not is_instance_valid(_arbre):
			_arbre = null
			return false
		var cote := -1.0 if position.x < _arbre.position.x else 1.0
		var place: Vector2 = _arbre.position + Vector2(cote * 11.0, 2.0)
		var v := place - position
		if v.length() < 2.0:
			_commencer_travail()
			return true
		var dd := _contourner(v.normalized(), minf(float(def.get("comportement", {}).get("vitesse_px_s", 9)) * delta, v.length()))
		if dd == Vector2.ZERO:
			_arbre = null
			return false
		_animer("marche", dd)
		return true
	_envie -= delta
	if _envie <= 0.0 and (h == null or position.distance_to(h.position) > 40.0):
		_envie = _rng.randf_range(8.0, 18.0)
		_arbre = _arbre_proche()
		return _arbre != null
	return false


func _arbre_proche() -> Node:
	var portee := float(_ouv.get("portee_u", 90))
	var meilleur: Node = null
	var dm := INF
	var m: Vector2i = carte.morceau_de(position)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var e = carte.morceaux.get(m + Vector2i(dx, dy))
			if e == null:
				continue
			for o in e["noeuds"]:
				if not is_instance_valid(o) or not ("def" in o) or not o.visible or o.def.get("action", "") != "abattre" or o.epuise:
					continue
				var d: float = o.position.distance_to(_origine)
				if d < portee and o.position.distance_to(position) < dm:
					dm = o.position.distance_to(position)
					meilleur = o
	return meilleur


func _commencer_travail() -> void:
	var ts: Array = _ouv.get("travail_s", [5.0, 10.0])
	_travail = _rng.randf_range(float(ts[0]), float(ts[1]))
	sprite.flip_h = _arbre.position.x < position.x
	_anim_outil = _preparer_outil()
	if _anim_outil != "":
		sprite.play(_anim_outil)
	elif sprite.sprite_frames.has_animation("frapper"):
		sprite.play("frapper")


func _finir_travail() -> void:
	_travail = 0.0
	_arbre = null
	if _main:
		_main.visible = false
	_pause = _rng.randf_range(2.0, 5.0)
	_cible = position
	_animer("idle", Vector2.ZERO)


## Animation du geste sans outil dessiné, réduite aux images où le bras travaille, et l'outil à
## dessiner dans la main (data/outils_en_main.json), comme pour le personnage du joueur. "" si la
## feuille de l'habitant n'a pas de suivi de la main.
func _preparer_outil() -> String:
	var oem: Dictionary = Donnees.outils_en_main
	var cfg = oem.get("animations", {}).get(str(_ouv.get("geste", "abattre")))
	var od: Dictionary = oem.get("outils", {}).get(outil, {})
	if not (cfg is Dictionary) or od.is_empty():
		return ""
	var sources := FabriqueSprites.sources(def["sprite"])
	for corps in cfg.get("corps", []):
		if not sprite.sprite_frames.has_animation(corps) or not sources.has(corps):
			continue
		var src: Array = sources[corps]
		var m: Dictionary = oem.get("mains", {}).get(src[0], {}).get(str(src[1]), {})
		if m.is_empty():
			continue
		var nom := "outil_" + str(corps)
		var sf := sprite.sprite_frames
		if not sf.has_animation(nom):
			sf.add_animation(nom)
			sf.set_animation_speed(nom, sf.get_animation_speed(corps) * float(cfg.get("vitesse", 1.0)))
			sf.set_animation_loop(nom, true)
			for i in m.get("images", []):
				sf.add_frame(nom, sf.get_frame_texture(corps, int(i)))
		_suivi = m.get("suivi", [])
		if _main == null:
			_main = Sprite2D.new()
			_main.z_index = 1
			add_child(_main)
			var at := AtlasTexture.new()
			at.atlas = Donnees.texture(str(od["feuille"]))
			_main.texture = at
		return nom
	return ""


func _maj_main() -> void:
	if _main == null:
		return
	var actif := _anim_outil != "" and sprite.animation == _anim_outil and sprite.frame < _suivi.size()
	_main.visible = actif
	if not actif:
		return
	var od: Dictionary = Donnees.outils_en_main.get("outils", {}).get(outil, {})
	var n := int(Donnees.outils_en_main.get("reglages", {}).get("angles", 16))
	var c := float(od.get("case", 32)) / 2.0
	var p: Array = _suivi[sprite.frame]
	var k := posmod(int(round(float(p[2]) / (360.0 / n))), n)
	(_main.texture as AtlasTexture).region = Rect2(k * c, 0, c, c)
	_main.flip_h = sprite.flip_h
	_main.position = sprite.position + Vector2(-float(p[0]) if sprite.flip_h else float(p[0]), float(p[1]))
