extends SkeletonModifier3D
## Plie l'échine d'une bête par-dessus son animation : dans un virage, la tête part la première, l'encolure et le dos
## suivent, la croupe ferme la courbe. courbe et tete en radians, vers la gauche de la bête.

const PARTS := {"torse": [0.55, 0.0], "cou1": [0.30, 0.34], "cou2": [0.20, 0.30], "tete": [0.10, 0.36], "queue": [-0.5, 0.0]}
var courbe := 0.0
var tete := 0.0
var _os: Dictionary = {}


func _process_modification() -> void:
	var s := get_skeleton()
	if s == null:
		return
	if _os.is_empty():
		for i in s.get_bone_count():
			var n := s.get_bone_name(i)
			if PARTS.has(n):
				_os[i] = PARTS[n]
			elif n.begins_with("queue"):
				_os[i] = [-0.25, 0.0]
	if absf(courbe) + absf(tete) < 0.004:
		return
	for i in _os:
		var a: float = courbe * _os[i][0] + tete * _os[i][1]
		# autour de la verticale de la bête, quelle que soit la pose de l'os
		var pere := s.get_bone_parent(i)
		var haut := (s.get_bone_global_pose(pere).basis.inverse() * Vector3.UP).normalized() if pere >= 0 else Vector3.UP
		s.set_bone_pose_rotation(i, Quaternion(haut, a) * s.get_bone_pose_rotation(i))
