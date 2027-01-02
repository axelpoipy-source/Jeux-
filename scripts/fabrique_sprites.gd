class_name FabriqueSprites
extends RefCounted
## Construit un AnimatedSprite2D à partir d'une déclaration de sprite en JSON :
## {"feuille": chemin, "cadre": [l, h], "animations": {nom: {ligne, frames, fps}}}
## (« debut » : première colonne lue, 0 sinon).
## L'origine est placée en bas au centre du cadre : le sprite se pose sur le sol.
## Bloc facultatif « directions » (personnages de la carte vue de dessus) : pour chaque vue
## (« face », « dos »), une feuille et ses animations, ajoutées sous le nom « animation_vue »
## (marche_face, idle_dos…) ; « equivalents » nomme l'animation de la vue qui remplace un geste de
## profil (abattre -> frapper). Voir vue() et nom().


## du_monde : il ne vit que sur la carte à plat (Donnees.texture_du_monde).
static func creer(decl: Dictionary, du_monde := false) -> AnimatedSprite2D:
	var sp := AnimatedSprite2D.new()
	var tex: Texture2D = Donnees.texture_du_monde(decl["feuille"]) if du_monde else Donnees.texture(decl["feuille"])
	var w := int(decl["cadre"][0])
	var h := int(decl["cadre"][1])
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var premiere := ""
	for nom in decl["animations"]:
		_ajouter(frames, nom, decl["animations"][nom], tex, w, h)
		if premiere == "":
			premiere = nom
	var dirs: Dictionary = decl.get("directions", {})
	for v in dirs:
		var d: Dictionary = dirs[v]
		var tv: Texture2D = tex if not d.has("feuille") else Donnees.texture_du_monde(d["feuille"]) if du_monde else Donnees.texture(d["feuille"])
		var anims: Dictionary = d.get("animations", {})
		for nom in anims:
			_ajouter(frames, "%s_%s" % [nom, v], anims[nom], tv, w, h)
		var eq: Dictionary = d.get("equivalents", {})
		for geste in eq:
			if not anims.has(geste) and anims.has(eq[geste]):
				_ajouter(frames, "%s_%s" % [geste, v], anims[eq[geste]], tv, w, h)
	sp.sprite_frames = frames
	sp.centered = false
	sp.offset = Vector2(-w / 2, -h + int(decl.get("pied", 0)))
	sp.animation = premiere
	sp.play()
	return sp


static func _ajouter(frames: SpriteFrames, nom: String, a: Dictionary, tex: Texture2D, w: int, h: int) -> void:
	frames.add_animation(nom)
	frames.set_animation_speed(nom, float(a.get("fps", 1)))
	frames.set_animation_loop(nom, a.get("boucle", true))
	for i in int(a["frames"]):
		var at := AtlasTexture.new()
		at.atlas = tex
		var par: int = int(a.get("par", 100000))            # images par rangée : les suivantes passent à la rangée du dessous
		at.region = Rect2((int(a.get("debut", 0)) + i % par) * w, (int(a["ligne"]) + i / par) * h, w, h)
		frames.add_frame(nom, at)


## Vue d'un personnage qui va (ou regarde) dans la direction d sur la carte : « face » vers le
## bas de l'écran, « dos » vers le haut, « » (profil) en travers. Un peu d'hystérésis autour des
## diagonales pour ne pas clignoter entre deux vues. actuelle : vue en cours.
static func vue(d: Vector2, actuelle: String) -> String:
	if d.length() < 0.01:
		return actuelle
	var ax := absf(d.x)
	var ay := absf(d.y)
	var seuil := 0.8 if actuelle != "" else 1.25
	if ay > ax * seuil:
		return "face" if d.y > 0.0 else "dos"
	return ""


## Nom de l'animation base dans la vue v si la feuille l'a, sinon celui du profil.
static func nom(sp: AnimatedSprite2D, base: String, v: String) -> String:
	if v != "" and sp != null and sp.sprite_frames.has_animation(base + "_" + v):
		return base + "_" + v
	return base


## Cadence de chaque animation qui déclare « pas_px » : {nom: [images par unité parcourue, fps]},
## pour caler les pas sur la vitesse réelle (vues comprises).
static func cadences(decl: Dictionary) -> Dictionary:
	var out := {}
	var listes := [["", decl.get("animations", {})]]
	var dirs: Dictionary = decl.get("directions", {})
	for v in dirs:
		listes.append(["_" + v, dirs[v].get("animations", {})])
	for l in listes:
		for n in l[1]:
			var a: Dictionary = l[1][n]
			if a.has("pas_px"):
				out[n + l[0]] = [float(a.get("frames", 1)) / float(a["pas_px"]), float(a.get("fps", 1))]
	return out


## D'où vient chaque animation : {nom: [feuille, ligne]} (vues comprises, sous « nom_vue »), pour
## retrouver ce qui a été calculé sur la feuille (suivi de la main, data/outils_en_main.json).
static func sources(decl: Dictionary) -> Dictionary:
	var out := {}
	var anims: Dictionary = decl.get("animations", {})
	for n in anims:
		out[n] = [str(decl["feuille"]), int(anims[n]["ligne"])]
	var dirs: Dictionary = decl.get("directions", {})
	for v in dirs:
		var d: Dictionary = dirs[v]
		var f: String = str(d.get("feuille", decl["feuille"]))
		var av: Dictionary = d.get("animations", {})
		for n in av:
			out["%s_%s" % [n, v]] = [f, int(av[n]["ligne"])]
		var eq: Dictionary = d.get("equivalents", {})
		for g in eq:
			if not av.has(g) and av.has(eq[g]):
				out["%s_%s" % [g, v]] = [f, int(av[eq[g]]["ligne"])]
	return out


static var _pleins: Dictionary = {}      # feuille (texture) -> BitMap de ses pixels peints


## Le point p (coordonnées du monde) tombe-t-il sur un pixel peint de l'image montrée, à « marge »
## unités près ? Le cadre d'un arbre est bien plus large que son dessin : l'herbe d'à côté n'en est pas.
static func peint(sp: AnimatedSprite2D, p: Vector2, marge := 0.0) -> bool:
	var at := sp.sprite_frames.get_frame_texture(sp.animation, sp.frame) as AtlasTexture
	if at == null or at.atlas == null:
		return true
	if not _pleins.has(at.atlas):
		var img := Donnees.image_de(at.atlas)
		if img == null:
			return true
		if img.is_compressed():
			img.decompress()
		var bm := BitMap.new()
		bm.create_from_image_alpha(img, 0.3)
		_pleins[at.atlas] = bm
	var plein: BitMap = _pleins[at.atlas]
	var q := sp.to_local(p) - sp.offset
	if sp.flip_h:
		q.x = at.region.size.x - q.x
	var ech := float(plein.get_size().x) / at.atlas.get_width()
	for d in ([Vector2.ZERO] if marge <= 0.0 else [Vector2.ZERO, Vector2(marge, 0), Vector2(-marge, 0), Vector2(0, marge), Vector2(0, -marge)]):
		var r: Vector2 = q + d
		if r.x < 0 or r.y < 0 or r.x >= at.region.size.x or r.y >= at.region.size.y:
			continue
		if plein.get_bitv(Vector2i((at.region.position + r) * ech)):
			return true
	return false


static func taille(decl: Dictionary) -> Vector2:
	return Vector2(decl["cadre"][0], decl["cadre"][1])
