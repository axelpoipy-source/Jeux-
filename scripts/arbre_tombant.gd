class_name ArbreTombant
extends Node2D
## L'arbre qu'on vient d'abattre : son image bascule autour de la souche, touche terre, puis s'efface
## (data/effets.json « chute »). Rien que du visible : le bois est déjà au sac et la souche déjà posée
## (objet_carte._epuiser).

var _conf: Dictionary = {}
var _image: AnimatedSprite2D = null
var _effets: Node = null
var _sens := 1.0
var _t := 0.0
var _a_terre := false
var _long := 40.0
var arbre: Dictionary = {}          # en 3D, le modèle lui-même bascule (scripts/vue3d/decor_3d.gd)
var ou := Vector2.ZERO
var vers := Vector2.RIGHT           # où il tombe : à l'opposé du bûcheron
var plein := false                  # il porte encore ses fruits


## o : l'objet abattu, encore affiché ; bucheron : celui qui l'a coupé, ou null.
static func faire_tomber(o: Node2D, bucheron: Node2D) -> void:
	var conf: Dictionary = Donnees.effets.get("chute", {})
	if o.sprite == null or not (o.def.get("categorie", "") in conf.get("categories", [])) or not o.carte.en_vue(o.position):
		return
	var a := ArbreTombant.new()
	a._conf = conf
	a._effets = o.carte.effets
	# à l'opposé du bûcheron ; s'il est juste devant ou derrière, un côté propre à cet arbre
	var dx: float = o.position.x - bucheron.position.x if bucheron != null else 0.0
	a._sens = signf(dx) if absf(dx) > 3.0 else (1.0 if hash([Etat.graine, o.position]) % 2 == 0 else -1.0)
	a.position = o.position
	a.arbre = o.def
	a.ou = o.position
	a.vers = Vector2.from_angle(float(hash([Etat.graine, o.position, "chute"]) % 628) / 100.0)
	if bucheron != null and bucheron.position.distance_to(o.position) > 1.0:
		a.vers = (o.position - bucheron.position).normalized()
	a.add_to_group("arbres_tombants")
	a._image = o.sprite.duplicate()
	a.add_child(a._image)
	a._long = FabriqueSprites.taille(o.def["sprite"]).y * 0.8
	o.get_parent().add_child(a)


## De combien il penche, en degrés.
func penche() -> float:
	return _angle(_t)


func _process(delta: float) -> void:
	_t += delta
	_image.modulate.a = move_toward(_image.modulate.a, 1.0, delta * 3.0)
	rotation = deg_to_rad(_angle(_t)) * _sens
	var chute := float(_conf["craque_s"]) + float(_conf["tombe_s"])
	if _t >= chute and not _a_terre:
		_a_terre = true
		_toucher_terre()
	var reste := _t - chute - float(_conf["rebond_s"]) - float(_conf["repos_s"])
	if reste > 0.0:
		modulate.a = 1.0 - reste / float(_conf["fondu_s"])
		if modulate.a <= 0.0:
			queue_free()


## Inclinaison (degrés) à l'instant t : il craque, part lentement puis de plus en plus vite, rebondit.
func _angle(t: float) -> float:
	var craque := float(_conf["craque_s"])
	var tombe := float(_conf["tombe_s"])
	var penche := float(_conf["craque_deg"])
	var couche := float(_conf["couche_deg"])
	if t < craque:
		return penche * t / craque
	t -= craque
	if t < tombe:
		return lerpf(penche, couche, pow(t / tombe, 2.2))
	var u := minf(1.0, (t - tombe) / float(_conf["rebond_s"]))
	return couche - float(_conf["rebond_deg"]) * 4.0 * u * (1.0 - u)


func _toucher_terre() -> void:
	if _effets == null:
		return
	if Donnees.lisse and _effets.carte.en_3d():
		_effets.carte.vue3d.physique.gerbe("arbre_couche", ou + vers * _long * 0.7, vers)      # ses branches cassent et rebondissent
	var d := float(_conf["effet_px"])
	while d < _long:
		for e in _conf["effet"]:
			if Donnees.lisse:
				_effets.emettre(str(e), ou + vers * d, vers)
			else:
				_effets.emettre(str(e), position + Vector2(d * _sens, -2.0), Vector2(_sens, 0))
		d += float(_conf["effet_px"])
