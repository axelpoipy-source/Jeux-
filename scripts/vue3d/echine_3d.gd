extends SkeletonModifier3D
## Plie l'échine d'une bête par-dessus son animation : dans un virage, la tête part la première, l'encolure et le dos
## suivent, la croupe ferme la courbe. courbe et tete en radians, vers la gauche de la bête.

const PARTS := {"torse": [0.55, 0.0], "cou1": [0.30, 0.34], "cou2": [0.20, 0.30], "tete": [0.10, 0.36], "queue": [-0.5, 0.0]}
var courbe := 0.0
var tete := 0.0
var _os: Dictionary = {}
# d'un geste à l'autre : l'écart entre la pose qu'on voyait et la nouvelle, qui fond en douceur (allure_3d.gd)
var _ecarts: Array = []                # une rotation par os, et le déplacement du bassin en dernier
var _tenues: Array = []
var _t := 1.0                          # de 0 à 1 : où en est le fondu
var _duree := 1.0


## Juste avant de changer de geste : la pose telle qu'on la voit.
func retenir() -> void:
	var s := get_skeleton()
	var w := _reste()
	_tenues = []
	for i in s.get_bone_count():
		var q := s.get_bone_pose_rotation(i)
		_tenues.append(Quaternion.IDENTITY.slerp(_ecarts[i], w) * q if w > 0.0 else q)
	_tenues.append(s.get_bone_pose_position(0) + (_ecarts[-1] * w if w > 0.0 else Vector3.ZERO))


## Juste après : ce qui sépare les deux poses s'efface en « duree » secondes.
func fondre(duree: float) -> void:
	var s := get_skeleton()
	_ecarts = []
	for i in s.get_bone_count():
		var e: Quaternion = (_tenues[i] * s.get_bone_pose_rotation(i).inverse()).normalized()
		_ecarts.append(-e if e.w < 0.0 else e)
	_ecarts.append(_tenues[-1] - s.get_bone_pose_position(0))
	_t = 0.0
	_duree = duree


func avancer(delta: float) -> void:
	_t = minf(1.0, _t + delta / _duree)


func _reste() -> float:
	return 1.0 - smoothstep(0.0, 1.0, _t) if _t < 1.0 and not _ecarts.is_empty() else 0.0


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
	var w := _reste()
	if w > 0.0:
		for i in _ecarts.size() - 1:
			s.set_bone_pose_rotation(i, Quaternion.IDENTITY.slerp(_ecarts[i], w) * s.get_bone_pose_rotation(i))
		s.set_bone_pose_position(0, s.get_bone_pose_position(0) + _ecarts[-1] * w)
	if absf(courbe) + absf(tete) < 0.004:
		return
	for i in _os:
		var a: float = courbe * _os[i][0] + tete * _os[i][1]
		# autour de la verticale de la bête, quelle que soit la pose de l'os
		var pere := s.get_bone_parent(i)
		var haut := (s.get_bone_global_pose(pere).basis.inverse() * Vector3.UP).normalized() if pere >= 0 else Vector3.UP
		s.set_bone_pose_rotation(i, Quaternion(haut, a) * s.get_bone_pose_rotation(i))
