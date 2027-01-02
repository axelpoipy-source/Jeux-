class_name Outillage
extends RefCounted
## Le geste propre à chaque outil (demande d'Axel du 23/12 : la lance et tous les outils ont leur
## animation) : on pique avec la lance, on bande l'arc, on lance le filet, on abat le pic…
## Tout est décrit dans data/outils_en_main.json :
##  - « animations » : pour un geste du personnage, le mouvement de l'outil tenu ;
##  - « mouvements » : des clés dans le temps (attitude du corps, angle de l'outil, avancée…) que ce
##    script relie image par image ;
##  - « poses » : où sont, dans la feuille du personnage, l'image et la main de chaque attitude
##    (calculées par outils/outils_en_main.py).
## Sert au personnage du joueur et à sa tribu (scripts/heros_carte.gd) et aux tribus voisines
## (scripts/habitant_carte.gd).

const Vol := preload("res://scripts/humain.gd").Lance
const VUES := ["", "face", "dos"]


static func _oem() -> Dictionary:
	return Donnees.outils_en_main


static func dessin(id: String) -> Dictionary:
	return _oem().get("outils", {}).get(id, _oem().get("objets_tenus", {}).get(id, {}))


static func reglages(nom: String) -> Dictionary:
	var m = _oem().get("mouvements", {}).get(nom, {})
	return m if m is Dictionary else {}


## Mouvement de l'outil id pour une animation de geste (« lancer », « abattre »…), "" s'il n'en a pas.
static func mouvement(anim: String, id: String) -> String:
	var cfg = _oem().get("animations", {}).get(anim)
	if not (cfg is Dictionary) or dessin(id).is_empty():
		return ""
	return str(cfg.get("par_outil", {}).get(id, cfg.get("mouvement", "")))


## Nom de l'animation d'un mouvement dans une vue ; et l'inverse : [mouvement, vue].
static func nom_anim(mvt: String, vue: String) -> String:
	return "outil_" + mvt + ("" if vue == "" else "_" + vue)


static func lire_nom(anim: String) -> Array:
	var n := anim.trim_prefix("outil_")
	for v in ["face", "dos"]:
		if n.ends_with("_" + v):
			return [n.trim_suffix("_" + v), v]
	return [n, ""]


## Ajoute au sprite l'animation du mouvement dans cette vue et renvoie ses images : pour chacune
## {x, y, angle} de l'outil, « corps » (décalage du personnage), « corde », « ligne », « trait »,
## « cache ». Vide si la feuille du personnage n'a pas les attitudes.
static func preparer(sprite: AnimatedSprite2D, feuille: String, mvt: String, vue: String) -> Array:
	var m := reglages(mvt)
	var poses: Dictionary = _oem().get("poses", {}).get(TenuesEpoque.origine(feuille), {})
	if m.is_empty() or poses.is_empty():
		return []
	var cadence := float(_oem()["reglages"].get("cadence", 20.0))
	var cles: Array = m["cles"]
	var n := maxi(2, int(round(float(m["duree"]) * cadence)))
	var images := []
	for i in n:
		images.append(_image(cles, float(m["duree"]) * i / n, poses, vue))
	var nom := nom_anim(mvt, vue)
	var sf := sprite.sprite_frames
	if not sf.has_animation(nom):
		sf.add_animation(nom)
		sf.set_animation_speed(nom, cadence)
		sf.set_animation_loop(nom, true)
		var base := sf.get_frame_texture(sprite.animation, 0) as AtlasTexture
		var atlas: Texture2D = Donnees.texture_du_monde(feuille)
		for im in images:
			var at := AtlasTexture.new()
			at.atlas = atlas
			var t := base.region.size
			at.region = Rect2(Vector2(im["colonne"], im["rangee"]) * t, t)
			sf.add_frame(nom, at)
	return images


## Vers où l'on travaille dans une vue : à droite de profil (l'image se retourne pour la gauche),
## vers le bas de face, vers le haut de dos.
static func sens(vue: String) -> Vector2:
	return {"face": Vector2(0, 1), "dos": Vector2(0, -1)}.get(vue, Vector2(1, 0))


static func _selon_vue(v, vue: String) -> float:
	return float(v[VUES.find(vue)]) if v is Array else float(v)


## L'image du mouvement à l'instant t : l'attitude de la clé en cours ; angle, avancée et le reste
## glissent vers la clé suivante.
static func _image(cles: Array, t: float, poses: Dictionary, vue: String) -> Dictionary:
	var k := 0
	while k + 1 < cles.size() and float(cles[k + 1]["t"]) <= t + 0.0001:
		k += 1
	var a: Dictionary = cles[k]
	var b: Dictionary = cles[mini(k + 1, cles.size() - 1)]
	var ecart := float(b["t"]) - float(a["t"])
	var u := 0.0 if ecart <= 0.0 else clampf((t - float(a["t"])) / ecart, 0.0, 1.0)
	var val := func(cle: String) -> float:
		return lerpf(_selon_vue(a.get(cle, 0.0), vue), _selon_vue(b.get(cle, 0.0), vue), u)
	var nom_pose: String = a["pose"][VUES.find(vue)] if a["pose"] is Array else a["pose"]
	var pose: Array = poses.get(nom_pose, poses["repos"])
	var pas := sens(vue)
	var corps: Vector2 = pas * val.call("corps") * (1.0 if vue == "" else 0.7)
	var angle: float = val.call("angle")
	var da: Array = a.get("ecart", [0, 0])
	var db: Array = b.get("ecart", [0, 0])
	var ec := Vector2(da[0], da[1]).lerp(Vector2(db[0], db[1]), u)
	var p := Vector2(pose[2], pose[3])
	if a.has("tenu_a"):                  # l'outil ne suit pas la main (le panier, à la hanche)
		p = Vector2(a["tenu_a"][0], a["tenu_a"][1])
	p += corps + ec + Vector2.from_angle(deg_to_rad(angle)) * val.call("avance")
	return {"rangee": int(pose[0]), "colonne": int(pose[1]), "x": p.x, "y": p.y, "angle": angle, "corps": corps,
		"corde": val.call("corde"), "ligne": val.call("ligne"), "trait": _selon_vue(a["trait"], vue) if a.has("trait") else NAN,
		"cache": a.get("cache", false)}


## Pose l'image de l'outil : la case de sa bande la plus proche de l'angle.
static func orienter(s: Sprite2D, id: String, angle: float, flip: bool) -> void:
	var c := float(dessin(id).get("case", 32)) / 2.0          # taille d'une case en unités du monde
	var n := int(_oem().get("reglages", {}).get("angles", 16))
	if s.texture is AtlasTexture:
		(s.texture as AtlasTexture).region = Rect2(posmod(int(round(angle / (360.0 / n))), n) * c, 0, c, c)
	s.flip_h = flip


## Ce qui part de la main : flèche, sagaie (elles se plantent) ou filet (il s'étale puis revient).
static func envoyer(parent: Node, quoi: String, a: Vector2, b: Vector2) -> void:
	var pr: Dictionary = _oem().get("projectiles", {}).get(quoi, {})
	if pr.is_empty() or parent == null:
		return
	var v: Node2D = FiletLance.new() if pr.has("feuille") else Vol.new()
	v.preparer(pr, a, b)
	v.set_meta("trait", quoi)
	v.add_to_group("traits")
	parent.add_child(v)


## Corde de l'arc, trait encoché et ligne à pêcher : dessinés au pixel près, par-dessus l'outil.
class Fils extends Node2D:
	var _im: Dictionary = {}
	var _bouts: Array = []
	var _trait: Dictionary = {}
	var _but := Vector2.ZERO
	var _miroir := false

	## im : image du mouvement ; main et but : la main et le point visé, dans le repère du personnage.
	func montrer(id: String, im: Dictionary, main: Vector2, but: Vector2, miroir: bool, traits: Dictionary) -> void:
		position = main
		_im = im
		_bouts = Donnees.outils_en_main["reglages"].get("cordes", {}).get(id, [])
		_trait = traits
		_but = but - main
		_miroir = miroir
		visible = not _bouts.is_empty() or im["ligne"] > 0.0 or not is_nan(im["trait"])
		queue_redraw()

	func _p(v: Vector2) -> Vector2:
		return Vector2(-v.x if _miroir else v.x, v.y)

	func _draw() -> void:
		if _im.is_empty():
			return
		var cs: Dictionary = Donnees.outils_en_main["reglages"]["couleurs_fils"]
		var ang := deg_to_rad(float(_im["angle"]))
		var encoche := Vector2.ZERO
		if _bouts.size() == 2:
			var h := Vector2(_bouts[0][0], _bouts[0][1]).rotated(ang)
			var b := Vector2(_bouts[1][0], _bouts[1][1]).rotated(ang)
			encoche = (h + b) / 2.0 - Vector2.from_angle(ang) * float(_im["corde"])
			draw_polyline(PackedVector2Array([_p(h), _p(encoche), _p(b)]), Donnees.couleur(cs["corde"]), 0.5)
		if not is_nan(_im["trait"]) and not _trait.is_empty():
			var d := Vector2.from_angle(deg_to_rad(float(_im["trait"])))
			var l := float(_trait.get("longueur", 14))
			# encoché sur la corde, ou tenu par son milieu
			var q := encoche if _bouts.size() == 2 else encoche - d * l * 0.4
			var c: Dictionary = _trait["couleurs"]
			draw_line(_p(q), _p(q + d * l), Donnees.couleur(c["contour"]), 1.5)
			draw_line(_p(q), _p(q + d * (l - 2.0)), Donnees.couleur(c["hampe"]), 0.5)
			draw_line(_p(q + d * (l - 2.5)), _p(q + d * l), Donnees.couleur(c["pointe"]), 1.0)
		if _im["ligne"] > 0.0:
			var u: float = _im["ligne"]
			var bout := _but * u + Vector2(0, -14.0 * u * (1.0 - u) * 4.0 * 0.5)
			var pts := PackedVector2Array()
			for i in 9:
				var s := i / 8.0
				pts.append(bout * s + Vector2(0, float(_im["corde"]) * 4.0 * s * (1.0 - s)))
			draw_polyline(pts, Donnees.couleur(cs["ligne"]), 0.5)
			draw_rect(Rect2(bout - Vector2(0.5, 0.5), Vector2(1, 1.5)), Donnees.couleur(cs["hamecon"]))


## Le filet jeté : il vole en s'ouvrant, se pose, puis revient à la main au bout de sa corde.
class FiletLance extends Node2D:
	var _a := Vector2.ZERO
	var _b := Vector2.ZERO
	var _t := 0.0
	var _pr: Dictionary = {}
	var _s := Sprite2D.new()

	func preparer(pr: Dictionary, a: Vector2, b: Vector2) -> void:
		_pr = pr
		_a = a
		_b = b
		_s.texture = Donnees.texture(str(pr["feuille"]))
		add_child(_s)
		z_index = 5
		_placer(0.0, 0.0)

	func _placer(u: float, haut: float) -> void:
		_s.position = (_a.lerp(_b, u) + Vector2(0, -float(_pr["fleche_max"]) * 4.0 * u * (1.0 - u) * haut)).round()

	## Combien il est ouvert (vue en 3D) : il s'étale en l'air, puis se referme quand on le ramène.
	func ouvert_3d() -> float:
		var fin := float(_pr["vol_s"]) + float(_pr["pose_s"])
		return clampf(_t / float(_pr["vol_s"]), 0.0, 1.0) if _t < fin else 1.0 - 0.6 * (_t - fin) / float(_pr["retour_s"])

	func _process(delta: float) -> void:
		_t += delta
		var vol := float(_pr["vol_s"])
		var pose := float(_pr["pose_s"])
		var retour := float(_pr["retour_s"])
		if _t < vol:
			_placer(_t / vol, 1.0)
		elif _t < vol + pose:
			_placer(1.0, 0.0)
		else:
			var u := (_t - vol - pose) / retour
			_placer(1.0 - u * 0.85, 0.0)
			if u >= 1.0:
				queue_free()
		queue_redraw()

	func _draw() -> void:
		draw_line(_a, _s.position, Donnees.couleur(str(_pr["corde"])), 0.5)
