shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// La lumière d'un réverbère : une nappe douce au sol (UV2.x = 0) et un éclat autour du verre (UV2.x = 1, tourné vers l'œil).
uniform float force = 0.0;
uniform vec3 teinte : source_color = vec3(1.0, 0.80, 0.50);

void vertex() {
	if (UV2.x > 0.5) {
		vec3 c = (MODEL_MATRIX * vec4(0.0, VERTEX.z, 0.0, 1.0)).xyz;
		vec3 v = (VIEW_MATRIX * vec4(c, 1.0)).xyz + vec3(VERTEX.xy, 0.25);
		POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	}
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), UV2.x > 0.5 ? 2.6 : 1.7);
	ALBEDO = teinte * a * force * (UV2.x > 0.5 ? 0.75 : 0.42);
	FOG = vec4(0.0);
}
