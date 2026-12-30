class_name Coiffe
extends Sprite2D
## Ce qu'une personne a sur la tête (demande d'Axel, 24/12), posé image par image sur son crâne : bonnet,
## chapka, chapeau… data/coiffes.json dit où est la tête dans chaque image (outils/assets_vetements.py).
## Enfant du personnage : il le suit, change d'échelle et disparaît avec lui.

var id := ""                        # la coiffe portée (la version 3D pose son modèle)
var _corps: AnimatedSprite2D
var _sources: Dictionary = {}
var _place: Vector2                  # décalage habituel du dessin du corps


static func poser(corps: AnimatedSprite2D, decl: Dictionary, quoi: String) -> void:
	var conf: Dictionary = Donnees.coiffes
	if not conf.get("coiffes", {}).has(quoi):
		return
	var c := Coiffe.new()
	c.name = "Coiffe"
	c.id = quoi
	c.texture = Donnees.texture(str(conf["coiffes"][quoi]))
	c.hframes = 3
	c.centered = false
	c._corps = corps
	c._sources = FabriqueSprites.sources(decl)
	c._place = corps.offset
	corps.add_child(c)
	corps.frame_changed.connect(c._suivre)
	corps.animation_changed.connect(c._suivre)
	c._suivre()


func _process(_delta: float) -> void:
	_suivre()                  # le demi-tour et l'élan du corps n'ont pas de signal


func _suivre() -> void:
	var anim := String(_corps.animation)
	var src: Array = _sources.get(anim, [])
	var image := _corps.frame
	var geste := Outillage.lire_nom(anim)
	if src.is_empty() and anim.begins_with("outil_"):      # un coup d'outil : sa planche dit quelle attitude est montrée
		var vue := str(geste[1])
		var pose := _corps.sprite_frames.get_frame_texture(anim, image) as AtlasTexture
		src = _sources.get("idle" if vue == "" else "idle_" + vue, []).duplicate()
		if pose != null and not src.is_empty():
			src[1] = int(pose.region.position.y / pose.region.size.y)
			image = int(pose.region.position.x / pose.region.size.x)
	var suivi: Array = [] if src.is_empty() else Donnees.coiffes["tetes"].get(TenuesEpoque.origine(src[0]), {}).get(str(src[1]), [])
	visible = image < suivi.size()
	if not visible:
		return
	var p: Array = suivi[image]
	var prise: Array = Donnees.coiffes["prise"]
	var large := float(Donnees.coiffes["case"][0])
	frame = 1 if anim.ends_with("_face") else (2 if anim.ends_with("_dos") else 0)
	flip_h = _corps.flip_h
	offset = -Vector2(large - float(prise[0]) if flip_h else float(prise[0]), float(prise[1])) / Donnees.ECHELLE_ART
	position = Vector2(-float(p[0]) if flip_h else float(p[0]), float(p[1])) + _corps.offset - _place
