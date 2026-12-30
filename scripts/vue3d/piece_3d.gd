extends "res://scripts/vue3d/terrain_3d.gd"
## Le morceau de monde où se tiennent les pièces des habitations : un sol plat, que la pièce elle-même habille
## (outils/modeles3d/interieurs.py, posée par vue_3d._suivre_piece). Rien ne se voit au-delà des murs.


func batir(v: Node3D, ou: Vector2i, d: Dictionary) -> void:
	vue = v
	m = ou
	donnees = d
	n = vue.carte.n
	set_meta("sans_herbe", true)
	var q := n * FIN + 1
	hauts.resize(q * q)
	niveaux.resize(q * q)
	niveaux.fill(-2.0)
	_eau_y.resize(q * q)
	_eau_y.fill(-100.0)
	pret = true
	position = vue.vers3_plat(Vector2(m) * n * vue.carte.case_u)
	visible = true


func herbe_a(_p: Vector2) -> float:
	return 0.0


func herber(_oui: bool) -> void:
	pass
