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
	s.texture = Donnees.texture_du_monde("%s%s.png" % [d["dossier"], ident])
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
	var t := Color.html("#" + str(l["jour"])).lerp(Color.html("#" + str(l["nuit"])), _nuit())
	if _feu != null:
		t = t.lerp(Donnees.couleur(str(_conf_feu["rougeoie"])), 0.45 * _part_feu)
	return t


func _process(_delta: float) -> void:
	var p: Dictionary = Donnees.interieurs["lumiere"]["porte"]
	var n := _nuit()
	var c := Donnees.couleur(str(p["couleur"])).lerp(Donnees.couleur(str(p["couleur_nuit"])), n)
	c.a = lerpf(float(p["force"]), float(p["force_nuit"]), n)
	_clarte.modulate = c
	_suivre_feu()


# ------------------------------------------------------------------ la maison brûle
var _feu: AnimatedSprite2D = null
var _conf_feu: Dictionary = {}
var _part_feu := 0.0
var _constructeur: Incendie = null      # gardé ici : lâché, il s'arrêterait en plein calcul

## Quand l'habitation est en feu, le même feu que dehors (scripts/incendie.gd) gagne le mur du fond, tiré de
## son dessin, le temps qu'on peut encore rester dedans (« dedans_s »).
func _suivre_feu() -> void:
	var o: Node = carte.interieurs.maison(rang) if carte.interieurs != null else null
	if o == null or not o.en_feu():
		return
	_conf_feu = o._incendie
	_part_feu = clampf(o.part_brulee() * float(_conf_feu["duree_s"]) / float(_conf_feu["dedans_s"]), 0.0, 1.0)
	if _feu == null:
		_allumer()
	Incendie.jouer_etape(_feu, _conf_feu, _part_feu)


func _allumer() -> void:
	var c: Dictionary = Donnees.interieurs["batiments"][id]
	var marge := float(_conf_feu["marge"]) / Donnees.ECHELLE_ART
	_feu = AnimatedSprite2D.new()
	_feu.sprite_frames = SpriteFrames.new()
	_feu.sprite_frames.remove_animation("default")
	_feu.centered = false
	_feu.position = Vector2(-taille().x / 2.0, float(Donnees.interieurs["dessin"]["bas"]) - taille().y - marge)
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_feu.material = m
	add_child(_feu)
	if carte.sans_dessin:             # en 3D, le feu est celui de la vue (incendie_3d.gd)
		return
	var mur: Image = Donnees.image_art("%s%s.png" % [Donnees.interieurs["dessin"]["dossier"], id])
	mur = mur.get_region(Rect2i(0, 0, mur.get_width(), int(float(c["mur"]) * Donnees.ECHELLE_ART)))
	mur.convert(Image.FORMAT_RGBA8)
	var pret := func(k: int, images: Array): Incendie.ajouter_etape(_feu.sprite_frames, k, images, float(_conf_feu["fps"]))
	_constructeur = Incendie.new(self, float(_conf_feu["budget_ms"]))
	_constructeur.construire(mur, hash([Etat.graine, "incendie", id, rang]), _conf_feu, Incendie.couleurs(), pret)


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
