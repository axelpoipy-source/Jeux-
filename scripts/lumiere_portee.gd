extends Node2D
## Lumière que porte le personnage dirigé (data/carte/grottes.json « obscurite ») : sa torche ou sa
## lampe à graisse, tant qu'elle est en main ; les mains vides, la faible clarté à laquelle l'œil
## s'habitue au fond d'une grotte. La nuit, dehors, la torche éclaire aussi.

var carte: Node2D = null
var _lampe: PointLight2D
var _source := {}               # source affichée (bloc de données), {} : aucune
var _t := 0.0
var _halos: Dictionary = {}      # rayon -> texture


func _ready() -> void:
	_lampe = PointLight2D.new()
	_lampe.position = Vector2(0, -10)
	_lampe.enabled = false
	add_child(_lampe)


## Ce qui éclaire en ce moment : la source en main, sinon les yeux : la faible
## clarté d'une grotte, ou la lune dehors, pour ne pas perdre le personnage la nuit.
func source() -> Dictionary:
	var o: Dictionary = Donnees.grottes.get("obscurite", {})
	for s in o.get("sources", []):
		if Etat.est_en_main(str(s["ressource"])):
			return s
	return o.get("mains_vides" if carte.sous_terre(carte.heros.position) else "clair_de_lune", {})


## Part de l'énergie selon le lieu : pleine sous terre, celle de la nuit dehors.
func _part() -> float:
	if carte.sous_terre(carte.heros.position):
		return 1.0
	if carte.cycle == null:
		return 0.0
	return float(carte.cycle.ciel_a(Etat.heure())["etoiles"]) * float(Donnees.grottes["obscurite"].get("nuit", 0.7))


func _process(delta: float) -> void:
	if carte == null or carte.heros == null or not is_instance_valid(carte.heros):
		_lampe.enabled = false
		return
	position = carte.heros.position
	var s := source()
	var part := _part() if not s.is_empty() else 0.0
	_lampe.enabled = part > 0.01
	if not _lampe.enabled:
		return
	if s != _source:
		_source = s
		var rayon := int(s["rayon_px"])
		# gardés : on change souvent ce qu'on a en main (molette de la barre d'inventaire)
		if not _halos.has(rayon):
			_halos[rayon] = _halo(rayon)
		_lampe.texture = _halos[rayon]
		_lampe.color = Donnees.couleur(str(s["couleur"]))
	_t += delta
	if not s.has("ressource"):
		part *= Lueur.ombre_en(position, get_tree())      # près d'un feu, l'œil n'a pas besoin de la lune
	var v := float(s.get("scintillement", 0.0))
	_lampe.energy = float(s["energie"]) * part * (1.0 + v * (0.6 * sin(_t * 9.0) + 0.4 * sin(_t * 5.3)))


## Halo rond qui s'éteint en douceur : plein au centre, nul au bord.
static func _halo(rayon: int) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = rayon * 2
	tex.height = rayon * 2
	return tex
