// Le ciel, peint une fois pour toutes : la voûte, l'horizon, le soleil et les nuages. Servi au fond et aux reflets.
global uniform vec4 ciel_haut : source_color;
global uniform vec4 ciel_bas : source_color;
global uniform vec4 soleil_teinte : source_color;
global uniform vec3 soleil_dir;           // vers le soleil
global uniform float nuages;              // 0 dégagé, 1 couvert
global uniform float nuit;
global uniform sampler2D bruit_ciel : filter_linear_mipmap, repeat_enable;

vec3 peindre_ciel(vec3 d, float t, bool detail) {
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(ciel_bas.rgb, ciel_haut.rgb, 1.0 - pow(1.0 - h, 3.2));
	float s = max(dot(d, soleil_dir), 0.0);
	c += soleil_teinte.rgb * (pow(s, 6.0) * 0.16 + pow(s, 48.0) * 0.35);
	if (detail) {
		c += soleil_teinte.rgb * smoothstep(0.9990, 0.9995, s) * 9.0;
		if (nuit > 0.01 && d.y > 0.0) {
			vec2 q = d.xz / (0.35 + d.y) * 26.0;
			vec2 i = floor(q);
			float r = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5);
			float e = length(fract(q) - 0.5 - (vec2(r, fract(r * 57.0)) - 0.5) * 0.6);
			c += vec3(0.9, 0.95, 1.0) * smoothstep(0.09, 0.0, e) * step(0.82, r) * nuit * (0.6 + 0.4 * sin(t * 2.0 + r * 60.0)) * smoothstep(0.02, 0.25, d.y);
		}
	}
	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.16) * 0.115 + vec2(t * 0.0016, t * 0.0005);
		float n = texture(bruit_ciel, p).r * 0.62 + texture(bruit_ciel, p * 2.7 + 0.2).r * 0.26 + texture(bruit_ciel, p * 7.3 + 0.6).r * 0.12;
		vec2 v = soleil_dir.xz * 0.018 / (abs(soleil_dir.y) + 0.35);
		float m = texture(bruit_ciel, p + v).r * 0.62 + texture(bruit_ciel, (p + v) * 2.7 + 0.2).r * 0.26 + texture(bruit_ciel, (p + v) * 7.3 + 0.6).r * 0.12;
		float seuil = mix(0.60, 0.30, nuages);
		float a = smoothstep(seuil, seuil + 0.10, n);
		float epais = clamp((m - seuil) * 4.2, 0.0, 1.0);
		vec3 clair = ciel_bas.rgb * 0.35 + soleil_teinte.rgb * 1.05;
		vec3 ombre = mix(ciel_haut.rgb, ciel_bas.rgb, 0.55) * 0.85;
		vec3 nu = mix(clair, ombre, epais * 0.85) + soleil_teinte.rgb * pow(s, 10.0) * (1.0 - epais) * 0.5;
		c = mix(c, nu, a * smoothstep(0.01, 0.16, d.y) * 0.96);
	}
	return c;
}
