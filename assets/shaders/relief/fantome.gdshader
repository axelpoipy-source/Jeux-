shader_type spatial;
render_mode cull_back, unshaded, depth_draw_always, shadows_disabled;
// Ce qui n'est encore qu'un projet : une forme claire, translucide, au bord lumineux. Rouge là où ça ne tient pas.
uniform vec4 teinte : source_color = vec4(0.72, 0.88, 1.0, 1.0);

void fragment() {
	float bord = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float l = dot(COLOR.rgb, vec3(0.3, 0.6, 0.1));
	ALBEDO = teinte.rgb * (0.45 + 0.7 * sqrt(l)) + bord * 0.45;
	ALPHA = 0.34 + 0.5 * bord;
}
