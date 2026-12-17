class_name FabriqueSprites
extends RefCounted
## Construit un AnimatedSprite2D à partir d'une déclaration de sprite en JSON :
## {"feuille": chemin, "cadre": [l, h], "animations": {nom: {ligne, frames, fps}}}.
## L'origine est placée en bas au centre du cadre : le sprite se pose sur le sol.


static func creer(decl: Dictionary) -> AnimatedSprite2D:
	var sp := AnimatedSprite2D.new()
	var tex: Texture2D = Donnees.texture(decl["feuille"])
	var w := int(decl["cadre"][0])
	var h := int(decl["cadre"][1])
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var premiere := ""
	for nom in decl["animations"]:
		var a: Dictionary = decl["animations"][nom]
		frames.add_animation(nom)
		frames.set_animation_speed(nom, float(a.get("fps", 1)))
		frames.set_animation_loop(nom, a.get("boucle", true))
		for i in int(a["frames"]):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * w, int(a["ligne"]) * h, w, h)
			frames.add_frame(nom, at)
		if premiere == "":
			premiere = nom
	sp.sprite_frames = frames
	sp.centered = false
	sp.offset = Vector2(-w / 2, -h)
	sp.animation = premiere
	sp.play()
	return sp


static func taille(decl: Dictionary) -> Vector2:
	return Vector2(decl["cadre"][0], decl["cadre"][1])
