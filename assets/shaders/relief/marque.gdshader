shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Une marque à même le sol : flaque où le ciel se mire, ou empreinte de pied. INSTANCE_CUSTOM n'existe que pour les
// empreintes (une seule nappe) ; COLOR y porte la teinte et la force.
#include "res://assets/shaders/relief/ciel.gdshaderinc"
uniform bool empreinte = false;
uniform bool terre = false;                // la terre remuée ou la cendre sous un éboulis, un front de taille, un feu mort
uniform vec4 couleur : source_color = vec4(0.3, 0.25, 0.2, 1.0);
uniform float force = 1.0;
uniform float graine = 0.0;
uniform float instant = 0.0;
uniform float pluie = 0.0;
varying vec4 teinte;
varying vec3 monde;
varying float gauche;

void vertex() {
	teinte = COLOR;
	gauche = INSTANCE_CUSTOM.x;
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(0.0, 57.0, 1.0, 58.0) + dot(i, vec2(1.0, 57.0))) * 43758.5453);
	return mix(mix(h.x, h.z, f.x), mix(h.y, h.w, f.x), f.y);
}

float ovale(vec2 p, vec2 c, vec2 r) {
	return length((p - c) / r) - 1.0;
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	if (empreinte) {
		u.x *= gauche > 0.5 ? -1.0 : 1.0;
		// le talon, le bord extérieur, l'avant du pied et les cinq orteils
		float d = min(ovale(u, vec2(0.0, 0.62), vec2(0.34, 0.30)), ovale(u, vec2(0.12, 0.18), vec2(0.22, 0.50)));
		d = min(d, ovale(u, vec2(0.0, -0.30), vec2(0.46, 0.32)));
		for (int i = 0; i < 5; i++) {
			float k = float(i);
			d = min(d, ovale(u, vec2(-0.34 + 0.18 * k, -0.76 + 0.018 * k * k + (i == 0 ? 0.0 : 0.02)), vec2(i == 0 ? 0.13 : 0.085, i == 0 ? 0.16 : 0.12)));
		}
		float creux = 1.0 - smoothstep(-0.28, 0.02, d);
		float bord = smoothstep(0.0, 0.10, d) * (1.0 - smoothstep(0.10, 0.34, d));
		ALBEDO = mix(teinte.rgb, vec3(1.0), 0.28 * bord);
		ALPHA = max(creux * 0.62, bord * 0.22) * teinte.a;
		ROUGHNESS = 0.9;
	} else if (terre) {
		float n = bruit(monde.xz * 2.3 + graine) * 0.55 + bruit(monde.xz * 6.1) * 0.3 + bruit(monde.xz * 17.0) * 0.15;
		float a = 1.0 - smoothstep(0.48, 0.80, length(u) + (n - 0.5) * 0.55);
		ALBEDO = couleur.rgb * (0.62 + 0.76 * bruit(monde.xz * 13.0) * 0.6 + 0.5 * bruit(monde.xz * 31.0));
		ROUGHNESS = 1.0;
		ALPHA = a * force;
	} else {
		float an = atan(u.y, u.x);
		float r = length(u) + (bruit(vec2(cos(an), sin(an)) * 1.7 + graine) - 0.5) * 0.62;
		float f = max(fwidth(r), 0.02);
		float eau = 1.0 - smoothstep(0.50 - f, 0.50 + f, r);
		float boue = 1.0 - smoothstep(0.50, 0.67, r);
		vec3 n = vec3(0.0, 1.0, 0.0);
		vec2 q = monde.xz * 5.0;
		n.xz += (vec2(bruit(q + instant * 0.9), bruit(q.yx - instant * 0.8)) - 0.5) * (0.05 + 0.22 * pluie);
		n = normalize(n);
		vec3 v = normalize(monde - CAMERA_POSITION_WORLD);
		float rase = 0.34 + 0.66 * pow(1.0 - max(0.0, dot(-v, n)), 3.0);
		vec3 reflet = mix(ciel_bas.rgb, ciel_haut.rgb, clamp(reflect(v, n).y, 0.0, 1.0) * 0.55);
		vec3 fond = vec3(0.10, 0.075, 0.05);
		ALBEDO = mix(fond * 1.3, fond * 0.7, eau);
		EMISSION = reflet * rase * eau;
		ROUGHNESS = mix(0.95, 0.05, eau);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALPHA = max(eau * 0.86, boue * 0.5) * force;
	}
}
