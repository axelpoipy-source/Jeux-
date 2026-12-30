shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Une luciole : un point vert doré qui erre et bat doucement, tourné vers l'œil. INSTANCE_CUSTOM.x : son hasard.
uniform float force = 0.0;
varying float bat;

void vertex() {
	float h = INSTANCE_CUSTOM.x * 6.2831;
	vec3 p = MODEL_MATRIX[3].xyz + vec3(sin(TIME * 0.31 + h * 7.0) * 1.3 + sin(TIME * 0.83 + h * 3.0) * 0.35, sin(TIME * 0.47 + h * 5.0) * 0.42, cos(TIME * 0.27 + h * 9.0) * 1.3);
	bat = smoothstep(-0.1, 0.75, sin(TIME * (1.1 + INSTANCE_CUSTOM.x) + h * 11.0));
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	float taille = max(0.13, 0.0125 * -v.z);          // de loin, elle garde assez de corps pour ne pas scintiller
	v.xy += VERTEX.xy * taille;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 3.0) + smoothstep(0.28, 0.12, d);
	ALBEDO = vec3(0.62, 0.95, 0.30) * a * bat * force;
	FOG = vec4(0.0);
}
