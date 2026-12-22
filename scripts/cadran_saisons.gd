class_name CadranSaisons
extends Control
## Cadran des saisons (demande d'Axel, 22/12 : « une montre avec une aiguille, et le temps passe, plus
## les saisons passent »). L'aiguille fait un tour par an, sans à-coup ; le quartier de la saison en
## cours est éclairé ; un petit soleil (la nuit, une lune) fait le tour du cercle en une journée, levé
## à gauche, au plus haut à midi. Dessins : outils/assets_cadran.py ; réglages : data/saisons.json
## « cadran ». dessiner() sert au HUD ; posé comme contrôle, il se redessine seul (fenêtre Tribu).

const TAILLE := 24.0           # côté, en unités d'interface

static var _aiguille: ImageTexture
static var _angle_dessine := -1


func _init() -> void:
	custom_minimum_size = Vector2(TAILLE, TAILLE)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 6 == 0:
		queue_redraw()


func _draw() -> void:
	dessiner(self, Vector2.ZERO)


## Dessine le cadran sur ci, coin haut gauche en pos.
static func dessiner(ci: CanvasItem, pos: Vector2) -> void:
	var conf: Dictionary = Donnees.saisons.get("cadran", {})
	var t := Donnees.texture(str(conf.get("image", "")))
	if t == null:
		return
	var cote := Vector2(TAILLE, TAILLE)
	ci.draw_texture_rect_region(t, Rect2(pos, cote), Rect2(Vector2.ZERO, cote))
	# le quartier de la saison en cours, pris dans le disque éclairé (à droite dans l'image)
	var demi := cote / 2.0
	var coin: Vector2 = [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)][int(Etat.avancement_annee() * 4.0) % 4] * demi
	ci.draw_texture_rect_region(t, Rect2(pos + coin, demi), Rect2(coin + Vector2(TAILLE, 0), demi))
	_astre(ci, pos + demi, conf)
	ci.draw_texture(_texture_aiguille(conf), pos)


## Le soleil ou la lune, glissé sur le cercle : l'aube à gauche, midi en haut.
static func _astre(ci: CanvasItem, centre: Vector2, conf: Dictionary) -> void:
	var a := Etat.heure() * TAU - PI / 2.0
	var p := centre + Vector2(sin(a), -cos(a)) * float(conf.get("rayon_astre", 10.0))
	p = (p * 2.0).round() / 2.0       # au pixel fin
	var teintes: Array = conf.get("lune" if Etat.est_nuit() else "soleil", ["nuit_1", "ciel_3", "ciel_4"])
	var bord := Donnees.couleur(str(teintes[0]))
	var corps := Donnees.couleur(str(teintes[1]))
	for couche in [[2.0, bord], [1.5, corps]]:       # deux disques de pixels : le bord, puis le corps
		var r: float = couche[0]
		ci.draw_rect(Rect2(p - Vector2(r, r - 1.0), Vector2(2.0 * r, 2.0 * r - 2.0)), couche[1])
		ci.draw_rect(Rect2(p - Vector2(r - 0.5, r - 0.5), Vector2(2.0 * r - 1.0, 2.0 * r - 1.0)), couche[1])
		ci.draw_rect(Rect2(p - Vector2(r - 1.0, r), Vector2(2.0 * r - 2.0, 2.0 * r)), couche[1])
	ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(1, 1)), Donnees.couleur(str(teintes[2])))


## L'aiguille, retracée pixel par pixel à chaque degré : tournée comme une image, elle baverait.
static func _texture_aiguille(conf: Dictionary) -> ImageTexture:
	var angle := int(Etat.avancement_annee() * 360.0) % 360
	if _aiguille != null and angle == _angle_dessine:
		return _aiguille
	_angle_dessine = angle
	var teintes: Array = conf.get("aiguille", ["brun_1", "ocre_rouge_3", "ocre_rouge_4"])
	var bord := Donnees.couleur(str(teintes[0]))
	var ombre := Donnees.couleur(str(teintes[1]))
	var clair := Donnees.couleur(str(teintes[2]))
	var n := int(TAILLE) * Donnees.ECHELLE_ART
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var axe := Vector2.UP.rotated(deg_to_rad(angle))
	var cote := axe.orthogonal()
	var bout := float(conf.get("longueur", 8.0)) * Donnees.ECHELLE_ART
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5) - Vector2(n, n) / 2.0
			var l := d.dot(axe)
			var e := d.dot(cote)
			var demi := lerpf(2.0, 0.6, clampf(l / bout, 0.0, 1.0))     # effilée vers la pointe
			var moyeu := d.length()
			if (l > -5.0 and l < bout and absf(e) < demi) or moyeu < 2.6:
				img.set_pixel(x, y, clair if (e > 0.0 and moyeu >= 2.6) or moyeu < 1.2 else ombre)
			elif (l > -6.0 and l < bout + 1.2 and absf(e) < demi + 1.0) or moyeu < 3.7:
				img.set_pixel(x, y, bord)
	_aiguille = ImageTexture.create_from_image(img)
	_aiguille.set_size_override(Vector2i(int(TAILLE), int(TAILLE)))
	return _aiguille
