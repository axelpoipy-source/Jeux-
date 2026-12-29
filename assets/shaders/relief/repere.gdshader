shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Ce que l'on trace au sol pour guider la main : un tiret aux bouts ronds, ou l'anneau qui désigne une chose.
uniform vec4 teinte : source_color = vec4(1.0);
uniform bool anneau = false;
uniform float finesse = 0.10;               // largeur du trait de l'anneau, en part du rayon

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float a;
	if (anneau) {
		float r = abs(length(u) - 0.86) / finesse;
		a = 1.0 - smoothstep(0.75, 1.0 + fwidth(r), r);
		a *= 0.80 + 0.20 * sin(TIME * 6.0);
		a += 0.22 * smoothstep(0.86, 0.2, length(u)) * step(length(u), 0.86);
	} else {
		vec2 d = vec2(max(abs(u.x) * 3.0 - 2.0, 0.0), u.y);       // un tiret trois fois plus long que large
		float r = length(d);
		a = 1.0 - smoothstep(0.8, 0.8 + max(fwidth(r), 0.15), r);
	}
	ALBEDO = teinte.rgb;
	ALPHA = a * teinte.a;
}
