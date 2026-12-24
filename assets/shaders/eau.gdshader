shader_type canvas_item;
// L'eau de la carte (scripts/carte.gd « _poser_eau », réglages data/carte/generation.json « rivage ») :
// rive arrondie qui suit le niveau de l'eau entre les sommets de la grille, terre mouillée et talus au
// bord, hauts-fonds où l'on devine le sol, écume qui respire, puis une eau qui fonce peu à peu.
// TEXTURE : un pixel par sommet ; rouge, niveau (0,5 à la rive) ; vert, profondeur ; bleu, la mer.
// Pixels fins : une demi-unité du monde.

uniform sampler2D bruit : filter_linear, repeat_enable;
uniform float case_u = 16.0;
uniform vec4 claire : source_color;
uniform vec4 moyenne : source_color;
uniform vec4 sombre : source_color;
uniform vec4 profonde : source_color;
uniform vec4 ecume : source_color;
uniform vec4 mouille : source_color;

varying vec2 lieu;

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float grain(vec2 p) {
	return texture(bruit, p / 128.0).r;
}

void fragment() {
	vec2 p = floor(lieu * 2.0) * 0.5 + 0.25;
	vec2 taille = vec2(textureSize(TEXTURE, 0));
	vec2 q = UV * taille - 0.5 + (p - lieu) / case_u;
	vec2 c = floor(q);
	vec2 f = q - c;
	ivec2 k = ivec2(c);
	vec3 a = texelFetch(TEXTURE, k, 0).rgb;
	vec3 b = texelFetch(TEXTURE, k + ivec2(1, 0), 0).rgb;
	vec3 d = texelFetch(TEXTURE, k + ivec2(0, 1), 0).rgb;
	vec3 e = texelFetch(TEXTURE, k + ivec2(1, 1), 0).rgb;
	vec3 s = mix(mix(a, b, f.x), mix(d, e, f.x), f.y);
	// distance à la rive, en unités du monde (positive dans l'eau) : niveau sur pente
	vec2 pente = vec2(mix(b.r - a.r, e.r - d.r, f.y), mix(d.r - a.r, e.r - b.r, f.x));
	float raide = max(length(pente), 0.02);
	float large = (s.r - 0.5) / raide * case_u;
	float n1 = grain(p * 1.7);
	float n2 = grain(p * 5.3 + 40.0);
	float r = large + ((n1 - 0.5) * 5.0 + (n2 - 0.5) * 2.2);
	float vers_bas = pente.y / raide;                // la terre au nord : on voit la tranche de la berge

	if (r < 0.0) {
		float talus = 1.0 + 2.0 * max(0.0, vers_bas);
		float humide = 5.0 + 5.0 * n1;
		if (r > -talus) {
			COLOR = vec4(mouille.rgb, 0.55);
		} else if (r > -humide) {
			COLOR = vec4(mouille.rgb, r > -humide * 0.6 ? 0.26 : 0.13);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		float mer = s.b;
		// du bord vers le large : par paliers aux bords irréguliers
		float t = smoothstep(0.5, 0.95, s.r) * 0.42 + s.g * mix(0.4, 0.62, mer);
		t = clamp(t + (n1 - 0.5) * 0.16 + (n2 - 0.5) * 0.05, 0.0, 1.0);
		t = floor(t * 11.0 + 0.5) / 11.0;
		vec3 eau = t < 0.33 ? mix(mix(claire.rgb, moyenne.rgb, 0.45), moyenne.rgb, t / 0.33)
			: t < 0.66 ? mix(moyenne.rgb, sombre.rgb, (t - 0.33) / 0.33)
			: mix(sombre.rgb, profonde.rgb, (t - 0.66) / 0.34);
		float opaque = r < 2.5 ? 0.62 : r < 5.0 ? 0.76 : r < 7.5 ? 0.89 : 1.0;
		// rides allongées qui dérivent, plus rares au large
		vec2 v = floor(vec2(p.x + TIME * 2.2, p.y) * 2.0) * 0.5;
		float ride = grain(vec2(v.x * 0.9, v.y * 4.6 + sin(TIME * 0.25) * 2.0));
		float creux = grain(vec2(v.x * 0.5 - TIME * 1.1, v.y * 1.9) + 17.0);
		if (ride > 0.70 && creux > 0.5) {
			eau = mix(eau, claire.rgb, 0.34);
		} else if (ride < 0.27 && creux < 0.5) {
			eau = mix(eau, profonde.rgb, 0.22);
		}
		// l'écume du bord, qui avance et recule ; en mer, une seconde vague vient mourir derrière
		float souffle = sin(TIME * 0.9 + n1 * 9.0);
		float bord = 1.1 + 0.6 * souffle + mer * 0.7;
		if (r < bord) {
			eau = mix(claire.rgb, ecume.rgb, 0.4 + 0.45 * mer);
			opaque = 0.92;
		} else if (mer > 0.4) {
			float vague = 11.0 - 8.5 * fract(TIME * 0.09 + n1 * 0.6);
			if (abs(r - vague) < 0.55 && n2 > 0.42) {
				eau = mix(eau, ecume.rgb, 0.55);
				opaque = 1.0;
			}
		}
		COLOR = vec4(eau, opaque);
	}
}
