shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Les feuilles d'automne qui tombent une à une, en se balançant. INSTANCE_CUSTOM : hasard, teinte, taille, humeur.
global uniform float souffle;
uniform float force = 0.0;
varying vec3 teinte;

void vertex() {
	float h = INSTANCE_CUSTOM.x * 6.2831;
	float t = fract(TIME * mix(0.06, 0.11, INSTANCE_CUSTOM.w) + INSTANCE_CUSTOM.x);
	vec3 p = MODEL_MATRIX[3].xyz;
	float chute = mix(4.5, 7.5, INSTANCE_CUSTOM.y);
	p += vec3(sin(t * 19.0 + h) * 0.45 + (t - 0.5) * 2.2 * souffle, chute * (1.0 - t) + 0.02, cos(t * 15.0 + h * 2.0) * 0.40 + (t - 0.5) * 0.9 * souffle);
	float pose = smoothstep(0.96, 1.0, t);
	float a = sin(t * 19.0 + h) * 1.1 * (1.0 - pose), b = TIME * 1.3 * (1.0 - pose) + h;
	vec3 x = vec3(cos(b), sin(a) * 0.7, sin(b)), y = normalize(vec3(-sin(b), cos(a * 1.3) * 0.5 * (1.0 - pose), cos(b)));
	float taille = mix(0.13, 0.21, INSTANCE_CUSTOM.z) * smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(0.985, 1.0, t)) * step(INSTANCE_CUSTOM.y * 0.9, force);
	vec3 q = p + (normalize(x) * VERTEX.x + y * VERTEX.y) * taille;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	teinte = mix(vec3(0.66, 0.43, 0.10), vec3(0.45, 0.17, 0.07), INSTANCE_CUSTOM.y);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float bord = abs(u.x) - 0.62 * (1.0 - u.y * u.y) * (0.9 + 0.1 * sin(u.y * 26.0));
	if (bord > 0.0) { discard; }
	ALBEDO = teinte * (0.8 + 0.5 * (1.0 - smoothstep(0.0, 0.06, abs(u.x))));
	ROUGHNESS = 0.9;
}
