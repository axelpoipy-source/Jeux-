extends Node3D
## Les touffes du tapis (tapis_3d.gd) qui se voient d'ici, et pas une de plus : les fines autour de l'œil, les simples
## jusqu'où elles portent. Chaque plante se dessine d'un seul trait pour tous les morceaux. La liste se refait dès que l'œil a bougé d'un pas ou tourné
## un peu, dans la même image, avec assez de marge pour que rien ne manque au bord.

const PAS_M := [0.75, 2.0]             # de près, de loin : ce que l'œil avance avant qu'on refasse la liste
const TOUR := [0.12, 0.2]              # ce qu'il tourne (radians)
const Tapis := preload("res://scripts/vue3d/tapis_3d.gd")
var vue: Node3D
var perime := true                     # un tapis vient de pousser ou de changer
var _traits: Dictionary = {}           # plante -> MultiMeshInstance3D
var _bords: Array = []
var _vu: Array = [[], []]              # de près, de loin : [place de l'œil, son cap, son ouverture, l'origine] de la dernière liste


func suivre() -> void:
	_refaire(0)
	_refaire(1)
	perime = false


func _refaire(loin: int) -> void:
	var cam: Camera3D = vue.camera
	var oeil := cam.global_position
	var cap := cam.global_basis.get_rotation_quaternion()
	var vu: Array = _vu[loin]
	if not perime and not vu.is_empty() and oeil.distance_squared_to(vu[0]) < PAS_M[loin] * PAS_M[loin] and cap.angle_to(vu[1]) < TOUR[loin] and absf(cam.fov - vu[2]) < 0.5 and vue.origine == vu[3]:
		return
	_vu[loin] = [oeil, cap, cam.fov, vue.origine]
	var b := cam.get_frustum()
	_bords = [b[2], b[4], b[0], b[3], b[5]]      # les côtés d'abord : ce sont eux qui écartent le plus
	var l := {}
	var portee: float = Tapis.portee(vue) if loin else Tapis.pres(vue)
	for t in vue._terrains.values():
		if is_instance_valid(t.get("tapis")):
			_ramasser(l, t, oeil, portee, loin)
	for nom in _traits:
		if nom.ends_with("_loin") == (loin == 1):
			_traits[nom].visible = false
	for nom in l:
		if l[nom].is_empty():
			continue
		if not _traits.has(nom):
			_creer(nom)
		var mm: MultiMesh = _traits[nom].multimesh
		var n: int = l[nom].size() / 20
		if mm.instance_count < n or mm.instance_count > n * 4 + 64:
			mm.instance_count = n + n / 2 + 8
		l[nom].resize(mm.instance_count * 20)
		mm.buffer = l[nom]
		mm.visible_instance_count = n
		_traits[nom].visible = true


## Les touffes de ce morceau qui peuvent se voir d'ici, à cette portée.
func _ramasser(l: Dictionary, t: Node3D, oeil: Vector3, portee: float, loin: int) -> void:
	var d := Vector2(oeil.x - t.position.x - t.n * 0.5, oeil.z - t.position.z - t.n * 0.5).abs()
	if Vector2(maxf(0.0, d.x - t.n * 0.5), maxf(0.0, d.y - t.n * 0.5)).length() > portee + PAS_M[loin]:
		return
	var carreaux: Array = t.tapis.carreaux(loin == 1)
	if carreaux.is_empty() or _dehors(t.tapis.tour[loin == 1][0], t.tapis.tour[loin == 1][1] + PAS_M[loin] + oeil.distance_to(t.tapis.tour[loin == 1][0]) * (TOUR[loin] + 0.03)):
		return
	var part: float = t.tapis.part_de_loin(oeil) if loin else 1.0
	var demi := (Tapis.CARREAU_LOIN if loin else Tapis.CARREAU) * 0.7072
	for c in carreaux:
		var o: Vector3 = c[0]
		if Vector2(oeil.x - o.x, oeil.z - o.z).length() > portee + PAS_M[loin] + demi:
			continue
		if _dehors(o, demi + c[1] + PAS_M[loin] + oeil.distance_to(o) * (TOUR[loin] + 0.03)):
			continue
		for nom in c[2]:
			var x: Array = c[2][nom]
			if not l.has(nom):
				l[nom] = PackedFloat32Array()
			if loin and part < 1.0:
				l[nom].append_array(x[0].slice(0, x[1].bsearch(ceili(x[2] * part)) * 20))
			else:
				l[nom].append_array(x[0])


func _dehors(o: Vector3, rayon: float) -> bool:
	for b in _bords:
		if b.distance_to(o) > rayon:
			return true
	return false


func _creer(nom: String) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true                     # sans elles, ce rendu multiplie les couleurs du modèle par n'importe quoi
	mm.use_custom_data = true
	mm.mesh = vue.maillage(nom)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-4000, -500, -4000), Vector3(8000, 1000, 8000))      # le tri est déjà fait ici
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_traits[nom] = mi
