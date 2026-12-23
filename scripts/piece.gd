extends Node2D
## La pièce où se tient le personnage dirigé (demande d'Axel du 23/12 : « rentrer à l'intérieur ») : son
## dessin (outils/assets_interieurs.py), le noir tout autour, et le jour qui entre par la porte.
## Formes, tailles et lumières : data/carte/interieurs.json. Elle n'a aucune logique : le sol et les
## murs sont ceux de GenerateurCarte.sol_piece, ce qu'on y pose est dans carte.places.

var rang := -1
var id := ""
var carte: Node2D = null
var _clarte: Sprite2D = null
const VIDE := 900.0       # au-delà de tout écran


func preparer(k: Node2D, r: int, ident: String) -> void:
	carte = k
	rang = r
	id = ident
	position = k.gen.porte(r)
	z_index = -8           # sous tout ce qu'on pose et sous les personnages
	var conf: Dictionary = Donnees.interieurs
	var d: Dictionary = conf["dessin"]
	var s := Sprite2D.new()
	s.texture = Donnees.texture("%s%s.png" % [d["dossier"], ident])
	s.centered = false
	s.scale = Vector2.ONE * (float(taille().x) / s.texture.get_width())
	s.position = Vector2(-taille().x / 2.0, float(d["bas"]) - taille().y)
	add_child(s)
	_clarte = _creer_clarte(conf["lumiere"]["porte"])
	add_child(_clarte)


## Place que prend le dessin de la pièce, en unités.
func taille() -> Vector2:
	var c: Dictionary = Donnees.interieurs["batiments"][id]
	var d: Dictionary = Donnees.interieurs["dessin"]
	return Vector2(float(c["largeur"]) + 2.0 * float(d["marge_x"]), float(c["hauteur"]) + float(c["mur"]) + float(d["bas"]))


## Milieu de la pièce, pour la caméra.
func milieu() -> Vector2:
	return position + Vector2(0, float(Donnees.interieurs["dessin"]["bas"]) - taille().y / 2.0)


func _nuit() -> float:
	return float(carte.cycle.ciel_a(Etat.heure())["etoiles"]) if carte.cycle != null else 0.0


## Teinte de la pièce à cette heure, à la place de celle du ciel.
func teinte() -> Color:
	var l: Dictionary = Donnees.interieurs["lumiere"]
	return Color.html("#" + str(l["jour"])).lerp(Color.html("#" + str(l["nuit"])), _nuit())


func _process(_delta: float) -> void:
	var p: Dictionary = Donnees.interieurs["lumiere"]["porte"]
	var n := _nuit()
	var c := Donnees.couleur(str(p["couleur"])).lerp(Donnees.couleur(str(p["couleur_nuit"])), n)
	c.a = lerpf(float(p["force"]), float(p["force_nuit"]), n)
	_clarte.modulate = c


func _draw() -> void:
	draw_rect(Rect2(-VIDE, -VIDE, 2.0 * VIDE, 2.0 * VIDE), Donnees.couleur(str(Donnees.interieurs["lumiere"]["vide"])))


## Le jour étalé sur le sol depuis la porte : un éventail doux, par paliers comme le reste du dessin,
## qui ne déborde pas sur les murs.
func _creer_clarte(p: Dictionary) -> Sprite2D:
	var e := Donnees.ECHELLE_ART
	var l := int(p["longueur"]) * e
	var w := int(p["largeur"]) * 2 * e
	var porte := float(Donnees.interieurs["porte"]["demi_largeur"]) * e
	var img := Image.create(w, l, false, Image.FORMAT_RGBA8)
	for y in l:
		var t := 1.0 - (y + 0.5) / l              # 0 à la porte, 1 au bout
		var demi := lerpf(porte, w / 2.0, t)
		for x in w:
			var dx := x + 0.5 - w / 2.0
			var v := clampf(1.3 * (1.0 - pow(absf(dx) / demi, 2.0)), 0.0, 1.0) * pow(1.0 - t, 1.2)
			v = roundf(v * 10.0) / 10.0
			if v > 0.0 and carte.gen.sol_piece(position + Vector2(dx, y - l) / e, 0.5):
				img.set_pixel(x, y, Color(1, 1, 1, v))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.scale = Vector2.ONE / e
	s.position = Vector2(-w / 2.0, -l) / e
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	s.material = m
	return s
