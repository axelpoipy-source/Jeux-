class_name Portrait
extends RefCounted
## Petit portrait rond d'un membre de la tribu : son visage de face, tel qu'il est dessiné dans le
## monde (silhouette, âge, tenue) avec les teintes choisies, dans un médaillon cerclé. Sert de repère
## sur la carte du monde (scripts/vue_atlas.gd). Réglages : data/carte/atlas.json « portraits ».

static var _faits := {}


static func reglages() -> Dictionary:
	return Donnees.atlas.get("portraits", {})


## Le portrait du personnage h (scripts/heros_carte.gd), ou null s'il n'est pas encore dessiné.
## cercle : couleur de palette ; pointe : la pointe du bas qui désigne l'endroit ; grand : pixels
## doublés, pour le téléphone.
static func de(h: Node, cercle: String, pointe: bool, grand: bool) -> Texture2D:
	if h == null or not is_instance_valid(h) or h.sprite == null or h.sprite.sprite_frames == null:
		return null
	var m := Etat.membre(h.membre_id)
	if Portrait3D.possible() and not m.is_empty():
		return Portrait3D.medaillon(m, cercle, pointe, grand)
	var enfant: bool = m.is_empty() or not Etat.est_adulte(m)
	var traits: Dictionary = {} if enfant else m.get("apparence", {})
	var tenue := Etat.vetement_porte(m) if not m.is_empty() else ""
	var epoque := TenuesEpoque.de_l_habit(tenue, TenuesEpoque.actuelle())
	traits = Apparence.habiller_traits(traits, tenue)
	var qui := int(m.get("id", 0))
	var cle := str([h.feuille(), qui, enfant, m.get("variante", 0), traits, cercle, pointe, grand])
	if not _faits.has(cle):
		if _faits.size() > 200:
			_faits.clear()
		_faits[cle] = _dessiner(_visage(h.sprite.sprite_frames, int(m.get("variante", 0)), traits, epoque, qui), cercle, pointe, grand)
	return _faits[cle]


## La tête, découpée dans la première image de repos vue de face.
static func _visage(sf: SpriteFrames, variante: int, traits: Dictionary, epoque := "", qui := 0) -> Image:
	var anim := "idle_face" if sf.has_animation("idle_face") else ("idle" if sf.has_animation("idle") else sf.get_animation_names()[0])
	var at := sf.get_frame_texture(anim, 0) as AtlasTexture
	# les textures du jeu annoncent leur taille en unités du monde ; leurs pixels sont plus fins
	var feuille := Donnees.image_de(at.atlas)
	var e := roundi(feuille.get_width() / at.atlas.get_size().x)
	var img := feuille.get_region(Rect2i(Vector2i(at.region.position) * e, Vector2i(at.region.size) * e))
	img.convert(Image.FORMAT_RGBA8)
	var c := int(reglages().get("visage_px", 20))
	var haut := img.get_used_rect().position.y
	# le milieu de la tête, pas celui du corps : un bras écarté ne la décale pas
	var tete := img.get_region(Rect2i(0, haut, img.get_width(), int(reglages().get("tete_px", 14)))).get_used_rect()
	var coin := Vector2i(tete.position.x + tete.size.x / 2 - c / 2, haut - int(reglages().get("au_dessus_px", 1)))
	var v := img.get_region(Rect2i(coin, Vector2i(c, c)))
	var teintes := Apparence.couleurs(variante, traits, epoque, qui) if not traits.is_empty() or epoque != "" else [[], []]
	var vers := {}
	for i in teintes[0].size():
		vers[_code(teintes[0][i])] = teintes[1][i]
	if not vers.is_empty():
		for y in c:
			for x in c:
				var p := v.get_pixel(x, y)
				var n = vers.get(_code(Vector3(p.r, p.g, p.b)))
				if n != null:
					v.set_pixel(x, y, Color(n.x, n.y, n.z, p.a))
	return v


static func _code(c: Vector3) -> int:
	return roundi(c.x * 255.0) << 16 | roundi(c.y * 255.0) << 8 | roundi(c.z * 255.0)


static func _dessiner(visage: Image, cercle: String, pointe: bool, grand: bool) -> Texture2D:
	var r := reglages()
	var encre := Donnees.couleur(str(r.get("encre", "terre_1")))
	var anneau := Donnees.couleur(cercle)
	var fond := Donnees.couleur(str(r.get("fond", "sable_3")))
	var c := visage.get_width()
	var bord := int(r.get("cercle_px", 2))
	var d := c + 2 * (bord + 1)
	var queue := int(r.get("pointe_px", 6)) if pointe else 0
	queue += (d + queue) % Donnees.ECHELLE_ART       # taille entière en unités : aucun pixel étiré
	var img := Image.create_empty(d, d + queue, false, Image.FORMAT_RGBA8)
	var o := d / 2.0
	# la pointe d'abord : le médaillon la recouvre
	for k in queue + 3:
		var y := d + queue - 1 - k
		var l := k + 1
		for x in range(int(o) - l, int(o) + l):
			img.set_pixel(x, y, encre if k == 0 or x == int(o) - l or x == int(o) + l - 1 else anneau)
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - o, y + 0.5 - o).length()
			if dist > o:
				continue
			var t := encre
			if dist <= o - 1.0 - bord:
				var p := visage.get_pixel(x - bord - 1, y - bord - 1)
				t = fond if p.a < 0.5 else Color(p, 1.0)
			elif dist <= o - 1.0:
				t = anneau
			img.set_pixel(x, y, t)
	var tex := ImageTexture.create_from_image(img)
	# un pixel fin fait une demi-unité ; le téléphone double le dessin
	tex.set_size_override(Vector2i(img.get_size()) * (2 if grand else 1) / Donnees.ECHELLE_ART)
	return tex
