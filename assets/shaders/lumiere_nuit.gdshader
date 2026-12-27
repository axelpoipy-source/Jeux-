shader_type canvas_item;
// Fenêtres et lampes allumées la nuit (scripts/courant.gd) : la teinte de la nuit ne les assombrit pas.
render_mode unshaded;

uniform float force : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.a *= force;
}
