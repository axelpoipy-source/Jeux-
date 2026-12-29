class_name ZonePose
extends Node2D
## Pendant qu'on place un bâtiment (demande d'Axel du 22/12) : le cercle en pointillé où il peut se
## poser autour du feu de la tribu et, si le plan est dehors, des points qui mènent jusqu'à ce cercle.
## Ce qui occupe la place, s'il y a quelque chose, se teinte de rouge et bat doucement.
## Couleurs et pas des points : data/camp.json, « placement ».

var _zone: Array = []             # [centre, distance min, distance max] (camp.zone_de_pose)
var _plan := Vector2.ZERO
var _gene: Node2D = null
var cerne := false                # points plus gros, bordés de sombre : lisibles sur le sable comme sur l'herbe


func _ready() -> void:
	add_to_group("zones_pose")           # la vue 3D les trace à sa façon (scripts/vue3d/reperes_3d.gd)


func montrer(zone: Array, plan: Vector2) -> void:
	if zone == _zone and plan == _plan:
		return
	_zone = zone
	_plan = plan
	queue_redraw()


## Désigne ce qui empêche de poser ici (null : rien), même caché derrière un arbre.
func designer(o) -> void:
	_gene = o if is_instance_valid(o) else null
	queue_redraw()


func _process(_delta: float) -> void:
	if _gene != null:
		queue_redraw()


func _draw() -> void:
	_dessiner_gene()
	if _zone.is_empty():
		return
	var pl: Dictionary = Donnees.camp.get("placement", {})
	var pas := maxf(2.0, float(pl.get("pointille_px", 7)))
	var teinte := Donnees.couleur(str(pl.get("cercle_couleur", "ciel_4")))
	teinte.a = float(pl.get("cercle_opacite", 0.55))
	var centre: Vector2 = _zone[0]
	var rayon: float = _zone[2]
	var n := maxi(12, int(TAU * rayon / pas))
	for k in n:
		var q := centre + Vector2.from_angle(TAU * k / n) * rayon
		if cerne:
			_point(q - Vector2.ONE, 3.0, Color(Donnees.couleur("nuit_1"), 0.7))
			teinte.a = 1.0
		_point(q, 1.0, teinte)
	var ecart := centre - _plan
	if ecart.length() <= rayon:
		return
	teinte.a = 0.95
	var d := pas
	while d < ecart.length() - rayon:
		_point(_plan + ecart.normalized() * d, 2.0, teinte)
		d += pas


func _dessiner_gene() -> void:
	if not is_instance_valid(_gene) or _gene.is_queued_for_deletion():
		return
	var pl: Dictionary = Donnees.camp.get("placement", {})
	var c := Donnees.couleur(str(pl.get("gene_couleur", "ocre_rouge_4")))
	c.a = float(pl.get("gene_opacite", 0.75)) * (0.75 + 0.25 * sin(Time.get_ticks_msec() / 160.0))
	var s: AnimatedSprite2D = _gene.sprite
	var t: Texture2D = s.sprite_frames.get_frame_texture(s.animation, s.frame) if s != null and s.visible and s.sprite_frames else null
	if t == null or ("chantier" in _gene and not _gene.chantier.is_empty()):
		draw_rect(_gene.rect_clic(), c, false, 1.0)
		return
	# sa propre silhouette, à sa place exacte
	var q := s.offset - (t.get_size() / 2.0 if s.centered else Vector2.ZERO)
	draw_set_transform_matrix(global_transform.affine_inverse() * s.global_transform)
	var r := Rect2(q, t.get_size())
	if s.flip_h:
		r.size.x = -r.size.x
	draw_texture_rect(t, r, false, c)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _point(p: Vector2, cote: float, c: Color) -> void:
	draw_rect(Rect2(p.round(), Vector2(cote, cote)), c)
