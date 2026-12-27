shader_type canvas_item;
// Halo des réverbères sur le sol (scripts/courant.gd) : la teinte de la nuit ne les assombrit pas.
render_mode unshaded, blend_add;

uniform float force : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.a *= force;
}
