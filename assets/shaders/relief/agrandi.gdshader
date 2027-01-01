shader_type canvas_item;
render_mode unshaded;
// Quand l'appareil dessine le paysage sur moins de points que l'écran n'en a, le moteur les étale en carrés : on ne voit
// que des pixels (Axel, 1er janvier : « tout est trop pixelisé »). Ici, chaque point de l'écran se recompose à partir des
// douze points dessinés qui l'entourent, le long du bord qui passe par là : des contours continus, sans flou (principe
// du FSR 1 d'AMD, licence MIT).
uniform sampler2D image : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 dessines = vec2(960.0, 540.0);

float clair(vec3 c) { return c.r * 0.5 + c.g + c.b * 0.5; }

void sens(inout vec2 dir, inout float len, float w, float a, float b, float c, float d, float e) {
	float dc = d - c, cb = c - b;
	float lx = clamp(abs(d - b) / max(max(abs(dc), abs(cb)), 1e-4), 0.0, 1.0);
	dir.x += (d - b) * w;
	len += lx * lx * w;
	float ec = e - c, ca = c - a;
	float ly = clamp(abs(e - a) / max(max(abs(ec), abs(ca)), 1e-4), 0.0, 1.0);
	dir.y += (e - a) * w;
	len += ly * ly * w;
}

void ajoute(inout vec3 somme, inout float poids, vec2 o, vec2 dir, vec2 etire, float lobe, float borne, vec3 c) {
	vec2 v = vec2(dot(o, dir), dot(o, vec2(-dir.y, dir.x))) * etire;
	float d2 = min(dot(v, v), borne);
	float b = 0.4 * d2 - 1.0;
	float a = lobe * d2 - 1.0;
	float w = (1.5625 * b * b - 0.5625) * a * a;
	somme += c * w;
	poids += w;
}

void fragment() {
	vec2 q = SCREEN_UV * dessines - 0.5;
	vec2 f = floor(q);
	vec2 k = q - f;
	vec2 p = 1.0 / dessines;
	vec2 o = (f + 0.5) * p;
	vec3 B = textureLod(image, o + p * vec2(0.0, -1.0), 0.0).rgb;
	vec3 C = textureLod(image, o + p * vec2(1.0, -1.0), 0.0).rgb;
	vec3 E0 = textureLod(image, o + p * vec2(-1.0, 0.0), 0.0).rgb;
	vec3 F = textureLod(image, o, 0.0).rgb;
	vec3 G = textureLod(image, o + p * vec2(1.0, 0.0), 0.0).rgb;
	vec3 H = textureLod(image, o + p * vec2(2.0, 0.0), 0.0).rgb;
	vec3 I = textureLod(image, o + p * vec2(-1.0, 1.0), 0.0).rgb;
	vec3 J = textureLod(image, o + p * vec2(0.0, 1.0), 0.0).rgb;
	vec3 K = textureLod(image, o + p * vec2(1.0, 1.0), 0.0).rgb;
	vec3 L = textureLod(image, o + p * vec2(2.0, 1.0), 0.0).rgb;
	vec3 N = textureLod(image, o + p * vec2(0.0, 2.0), 0.0).rgb;
	vec3 O = textureLod(image, o + p * vec2(1.0, 2.0), 0.0).rgb;
	float b = clair(B), c = clair(C), e = clair(E0), g0 = clair(F), g = clair(G), h = clair(H);
	float i = clair(I), j = clair(J), m = clair(K), l = clair(L), n = clair(N), r = clair(O);
	vec2 dir = vec2(0.0);
	float len = 0.0;
	sens(dir, len, (1.0 - k.x) * (1.0 - k.y), b, e, g0, g, j);
	sens(dir, len, k.x * (1.0 - k.y), c, g0, g, h, m);
	sens(dir, len, (1.0 - k.x) * k.y, g0, i, j, m, n);
	sens(dir, len, k.x * k.y, g, j, m, l, r);
	float d2 = dot(dir, dir);
	dir = d2 < 1.0 / 32768.0 ? vec2(1.0, 0.0) : dir / sqrt(d2);
	len *= 0.5;
	len *= len;
	float etire = 1.0 / max(abs(dir.x), abs(dir.y));
	vec2 l2 = vec2(1.0 + (etire - 1.0) * len, 1.0 - 0.5 * len);
	float lobe = 0.5 + (0.21 - 0.5) * len;
	float borne = 1.0 / lobe;
	vec3 s = vec3(0.0);
	float w = 0.0;
	ajoute(s, w, vec2(0.0, -1.0) - k, dir, l2, lobe, borne, B);
	ajoute(s, w, vec2(1.0, -1.0) - k, dir, l2, lobe, borne, C);
	ajoute(s, w, vec2(-1.0, 1.0) - k, dir, l2, lobe, borne, I);
	ajoute(s, w, vec2(0.0, 1.0) - k, dir, l2, lobe, borne, J);
	ajoute(s, w, -k, dir, l2, lobe, borne, F);
	ajoute(s, w, vec2(-1.0, 0.0) - k, dir, l2, lobe, borne, E0);
	ajoute(s, w, vec2(1.0, 1.0) - k, dir, l2, lobe, borne, K);
	ajoute(s, w, vec2(2.0, 1.0) - k, dir, l2, lobe, borne, L);
	ajoute(s, w, vec2(2.0, 0.0) - k, dir, l2, lobe, borne, H);
	ajoute(s, w, vec2(1.0, 0.0) - k, dir, l2, lobe, borne, G);
	ajoute(s, w, vec2(1.0, 2.0) - k, dir, l2, lobe, borne, O);
	ajoute(s, w, vec2(0.0, 2.0) - k, dir, l2, lobe, borne, N);
	COLOR = vec4(clamp(s / w, min(min(F, G), min(J, K)), max(max(F, G), max(J, K))), 1.0);
}
