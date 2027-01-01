shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Un papillon : deux ailes qui battent, un vol qui hésite. INSTANCE_CUSTOM : hasard, teinte, taille, humeur.
uniform float force = 0.0;
varying vec3 teinte;

void vertex() {
	float h = INSTANCE_CUSTOM.x * 6.2831;
	float t = TIME * (0.8 + 0.4 * INSTANCE_CUSTOM.w);
	vec3 p = MODEL_MATRIX[3].xyz;
	vec2 a = vec2(sin(t * 0.43 + h * 3.0) * 1.5 + sin(t * 1.27 + h * 7.0) * 0.45, cos(t * 0.37 + h * 5.0) * 1.5 + sin(t * 1.49 + h * 2.0) * 0.45);
	vec2 v = vec2(cos(t * 0.43 + h * 3.0) * 0.65 + cos(t * 1.27 + h * 7.0) * 0.57, -sin(t * 0.37 + h * 5.0) * 0.56 + cos(t * 1.49 + h * 2.0) * 0.67);
	v = normalize(v + 0.0001);
	p += vec3(a.x, 0.75 + 0.35 * sin(t * 0.9 + h) + 0.10 * sin(t * 5.3 + h * 2.0), a.y);
	float taille = mix(0.035, 0.06, INSTANCE_CUSTOM.z) * smoothstep(0.0, 0.4, force);
	float bat = 0.35 + 0.95 * abs(sin(t * 11.0 + h));
	vec3 q = vec3(VERTEX.x * cos(bat), abs(VERTEX.x) * sin(bat), VERTEX.z) * taille;
	vec3 monde = p + vec3(v.y, 0.0, -v.x) * q.x + vec3(0.0, 1.0, 0.0) * q.y - vec3(v.x, 0.0, v.y) * q.z;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(monde, 1.0);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float k = INSTANCE_CUSTOM.y;
	teinte = k < 0.35 ? vec3(0.86, 0.86, 0.80) : (k < 0.65 ? vec3(0.82, 0.70, 0.22) : (k < 0.85 ? vec3(0.28, 0.42, 0.78) : vec3(0.42, 0.20, 0.14)));
}

void fragment() {
	float bord = smoothstep(0.70, 0.92, UV.x);
	float tache = (1.0 - smoothstep(0.06, 0.10, distance(UV, vec2(0.62, 0.30))));
	ALBEDO = mix(teinte, teinte * 0.18, max(bord * 0.8, tache * 0.8)) * (0.6 + 0.4 * smoothstep(0.0, 0.25, UV.x));
	ROUGHNESS = 0.9;
}
