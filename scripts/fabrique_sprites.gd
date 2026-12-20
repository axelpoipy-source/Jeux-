class_name FabriqueSprites
extends RefCounted
## Construit un AnimatedSprite2D à partir d'une déclaration de sprite en JSON :
## {"feuille": chemin, "cadre": [l, h], "animations": {nom: {ligne, frames, fps}}}.
## L'origine est placée en bas au centre du cadre : le sprite se pose sur le sol.
## Bloc facultatif « directions » (personnages de la carte vue de dessus) : pour chaque vue
## (« face », « dos »), une feuille et ses animations, ajoutées sous le nom « animation_vue »
## (marche_face, idle_dos…) ; « equivalents » nomme l'animation de la vue qui remplace un geste de
## profil (abattre -> frapper). Voir vue() et nom().


static func creer(decl: Dictionary) -> AnimatedSprite2D:
	var sp := AnimatedSprite2D.new()
	var tex: Texture2D = Donnees.texture(decl["feuille"])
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
		var tv: Texture2D = Donnees.texture(d["feuille"]) if d.has("feuille") else tex
		var anims: Dictionary = d.get("animations", {})
		for nom in anims:
			_ajouter(frames, "%s_%s" % [nom, v], anims[nom], tv, w, h)
		var eq: Dictionary = d.get("equivalents", {})
		for geste in eq:
			if not anims.has(geste) and anims.has(eq[geste]):
				_ajouter(frames, "%s_%s" % [geste, v], anims[eq[geste]], tv, w, h)
	sp.sprite_frames = frames
	sp.centered = false
	sp.offset = Vector2(-w / 2, -h)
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
		at.region = Rect2(i * w, int(a["ligne"]) * h, w, h)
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


static func taille(decl: Dictionary) -> Vector2:
	return Vector2(decl["cadre"][0], decl["cadre"][1])
