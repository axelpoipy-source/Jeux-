shader_type spatial;
render_mode cull_disabled;
// Le bâti vu de l'intérieur des grands bâtiments : il s'efface entre l'oeil et le personnage, et ses lampes sont allumées.
#define DEDANS
#include "res://assets/shaders/relief/bati.gdshaderinc"
