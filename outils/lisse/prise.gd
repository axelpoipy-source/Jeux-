extends Node
## Tient l'œil de la vue 3D où l'on veut, sans interface, et garde l'image en version lisse (assets/lisse/<nom>.lisse).

var vue: Node3D
var _de := Transform3D()
var _fov := 26.0


func _ready() -> void:
	process_priority = 1 << 20                 # après la vue elle-même
	for x in [vue.partie.hud, vue.partie.get("guide")]:
		if x is CanvasLayer or x is CanvasItem:
			x.visible = false


## Regarde ce point depuis ce côté ; large : ce que l'image montre de mètres en largeur.
func viser(ou: Vector3, cote: Vector3, large: float) -> void:
	var taille: Vector2 = get_viewport().get_visible_rect().size
	var d := large * taille.y / taille.x * 0.5 / tan(deg_to_rad(_fov * 0.5))
	_de = Transform3D(Basis(), ou + cote.normalized() * d).looking_at(ou, Vector3.UP)


func _process(_delta: float) -> void:
	vue._env.fog_enabled = false             # tout près : la brume du lointain n’a rien à y faire, et la lumière qu’elle ajoute se rend ici
	vue._env.tonemap_exposure = 1.75
	vue.camera.fov = _fov
	vue.camera.global_transform = _de


func prendre(nom: String, taille: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	var k := minf(float(im.get_width()) / taille.x, float(im.get_height()) / taille.y)
	var r := Vector2i(Vector2(taille) * k)
	im = im.get_region(Rect2i((im.get_size() - r) / 2, r))
	im.resize(taille.x, taille.y, Image.INTERPOLATE_LANCZOS)
	var f := "res://assets/lisse/%s.lisse" % nom
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(f.get_base_dir()))
	var fi := FileAccess.open(f, FileAccess.WRITE)
	fi.store_buffer(im.save_webp_to_buffer(true, 0.88))
	fi.close()
	print(nom)
