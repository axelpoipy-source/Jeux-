shader_type spatial;
render_mode cull_disabled;
// Ce qui tourne sans fin : la courroie de cuir et ses laçages (COLOR.r = 0 ; UV.x en mètres, UV2.x : d'un laçage à l'autre),
// l'arbre de fer et sa rainure (COLOR.r = 1 ; UV.y : le tour). « avance » : mètres de courroie passés depuis le début.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
uniform float avance = 0.0;
uniform float rayon = 0.3;          // de la poulie : ce que la courroie fait tourner l'arbre
uniform vec3 cuir : source_color = vec3(0.36, 0.22, 0.13);
uniform vec3 fil : source_color = vec3(0.80, 0.70, 0.50);
uniform vec3 fer : source_color = vec3(0.42, 0.42, 0.41);

void fragment() {
	vec3 c;
	float g;
	if (COLOR.r < 0.5) {
		float s = (fract((UV.x - avance) / UV2.x) - 0.5) * UV2.x;
		float w = max(fwidth(UV.x), 1e-4);
		float bord = smoothstep(0.5, 0.40, abs(UV.y - 0.5));
		c = cuir * (0.70 + 0.36 * bord) * (0.94 + 0.10 * sin((UV.x - avance) * 9.0));
		float la = smoothstep(0.050 + w, 0.050 - w, abs(s));
		float maille = smoothstep(0.34, 0.20, abs(fract(UV.y * 5.0) - 0.5));
		c = mix(c, mix(cuir * 0.45, fil, maille), la);
		g = 0.35;
	} else {
		float t = fract(UV.y - avance / (6.28318 * rayon));
		float w = max(fwidth(UV.y), 1e-4);
		float r = smoothstep(0.07 + w, 0.07 - w, abs(t - 0.5));
		c = fer * mix(1.0, 0.30, r) * (0.92 + 0.08 * sin(t * 37.0));
		g = 0.75;
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.12, g);
	SPECULAR = 0.5;
	reflet = g;
	creux = 1.0;
	EMISSION = lisere(NORMAL, VIEW, ALBEDO, 1.0);
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet);
}
