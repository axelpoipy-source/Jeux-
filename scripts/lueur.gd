class_name Lueur
extends RefCounted
## Lumière d'un feu ou d'une lampe (bloc « lumiere » des objets). Celle des feux suit un réglage commun
## (data/flammes.json « lueur ») : orangée, douce au centre, étalée.

static var _halos: Dictionary = {}      # [rayon, feu ?] -> texture, partagée


static func creer(l: Dictionary) -> PointLight2D:
	var c: Dictionary = Donnees.flammes.get("lueur", {})
	var feu: bool = str(l["couleur"]) in c.get("couleurs", [])
	var lampe := PointLight2D.new()
	lampe.texture = _halo(roundi(float(l["rayon_px"]) * (float(c["etale"]) if feu else 1.0)), c["halo"] if feu else [[0.0, 1.0], [1.0, 0.0]])
	lampe.color = Donnees.couleur(str(c["couleur"]) if feu else str(l["couleur"]))
	lampe.energy = float(l["energie"]) * (float(c["energie"]) if feu else 1.0)
	if feu:
		lampe.add_to_group("lueurs")
	return lampe


## Part de nuit laissée en p par les feux allumés : 1 loin d'eux, 0 à leur pied.
static func ombre_en(p: Vector2, arbre: SceneTree) -> float:
	var res := 1.0
	for l in arbre.get_nodes_in_group("lueurs"):
		if l.is_visible_in_tree() and l.energy > 0.05:
			res = minf(res, smoothstep(0.1, 0.8, p.distance_to(l.global_position) / (l.texture.get_width() * 0.5)))
	return res


static func _halo(rayon: int, paliers: Array) -> GradientTexture2D:
	var cle := [rayon, paliers.size()]
	if _halos.has(cle):
		return _halos[cle]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(paliers.map(func(q): return q[0]))
	g.colors = PackedColorArray(paliers.map(func(q): return Color(1, 1, 1, q[1])))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = rayon * 2
	tex.height = rayon * 2
	_halos[cle] = tex
	return tex
