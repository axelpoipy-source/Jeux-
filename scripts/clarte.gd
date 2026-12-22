extends Sprite2D
## Le jour qui entre dans une grotte (Axel, 22/12 : « que ce soit juste de la lumière qui sort de la
## paroi »). Aucun dessin : la brèche ouverte dans la roche est pleine de clarté, qui s'étale en
## éventail sur le sol et s'efface. Elle épouse la roche telle qu'elle est creusée à cet endroit et
## le noir de la grotte ne l'éteint pas. Réglages : bloc « clarte » de l'objet (data/objets/grotte.json) ; teinte selon
## l'heure : objet_carte.gd.

var zone := Rect2()             # ce qui se touche, autour de l'objet


## conf : bloc « clarte » ; p : place de l'objet, au fond de la brèche ; carte : pour la roche.
func preparer(conf: Dictionary, p: Vector2, carte: Node) -> void:
	var l := int(conf["largeur"])
	var h := int(conf["hauteur"])
	var dessous := int(conf["dessous"])
	var seuil := float(conf["seuil"])
	var demi: Array = conf["demi_largeur"]
	var halo: Array = conf["halo"]
	var paliers := float(conf["paliers"])
	var fond := h - dessous - seuil              # longueur de l'éventail
	var img := Image.create(l, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var haut := float(h - dessous - y) - seuil      # au-dessus du bord de la salle
		var t := clampf(haut / fond, 0.0, 1.0)
		for x in l:
			var dx := x + 0.5 - l / 2.0
			var u := absf(dx) / lerpf(float(demi[0]), float(demi[1]), t)
			# le plein jour, au creux de la brèche, qui déborde tout autour en s'adoucissant
			var d := Vector2(dx / float(halo[0]), (haut + 12.0) / float(halo[1])).length()
			var v := pow(clampf((1.0 - d) / 0.62, 0.0, 1.0), 1.5)
			if haut > 0.0:
				# l'éventail sur le sol, doux sur les bords, traversé de quelques rais
				var rais := 1.0 + 0.10 * sin(dx / lerpf(1.0, 3.2, t) * 0.55 + 1.0)
				v = maxf(v, float(conf["force"]) * clampf(1.35 * (1.0 - u * u), 0.0, 1.0) * pow(1.0 - t, 1.3) * rais)
			v = roundf(clampf(v, 0.0, 1.0) * paliers) / paliers
			if v > 0.0 and not carte.roche_en(p + Vector2(dx, y + 0.5 - (h - dessous))):
				img.set_pixel(x, y, Color(1, 1, 1, v))
	texture = ImageTexture.create_from_image(img)
	centered = false
	offset = Vector2(-l / 2.0, dessous - h)
	zone = Rect2(-float(demi[0]) - 6.0, -seuil - 30.0, float(demi[0]) * 2.0 + 12.0, seuil + 30.0 + dessous)
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
