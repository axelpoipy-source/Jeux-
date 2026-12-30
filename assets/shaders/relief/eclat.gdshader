shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Un éclat de bois, une goutte, une étincelle : un grain qui vole.
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.7;
	ALPHA = COLOR.a;
}
