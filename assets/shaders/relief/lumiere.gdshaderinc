// Lumière commune à toute la 3D. Le passage du clair à l'ombre est court et net, sans être un aplat ; il rougit un
// peu à la limite, comme une peinture.
varying float reflet;
varying float creux;

global uniform vec4 ciel_haut : source_color;      // couleur du liseré : le ciel du moment

vec3 eclaire(vec3 n, vec3 l, float a, vec3 c, float ao) {
	float d = dot(n, l);
	float w = d * 0.82 + 0.18;
	float s = smoothstep(0.02, 0.42, w) * 0.72 + smoothstep(0.35, 0.95, w) * 0.28;
	float bord = smoothstep(0.0, 0.25, w) * (1.0 - smoothstep(0.25, 0.6, w));
	vec3 chaud = mix(vec3(1.0), vec3(1.10, 0.97, 0.90), bord * 0.7);
	return c * a * s * chaud / PI * mix(0.65, 1.0, ao);
}

vec3 brille(vec3 n, vec3 l, vec3 v, float a, vec3 c, float g) {
	float h = max(dot(n, normalize(l + v)), 0.0);
	float p = mix(6.0, 160.0, g * g);
	return c * a * pow(h, p) * g * mix(0.10, 0.9, g) * step(0.0, dot(n, l)) / PI;
}

vec3 lisere(vec3 n, vec3 v, vec3 albedo, float ao) {
	float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	return ciel_haut.rgb * f * (albedo + 0.06) * 0.55 * ao;
}
