shader_type spatial;
render_mode cull_disabled;
// La couleur du sol au pied arrive par INSTANCE_CUSTOM (dans le jeu) ; sans elle, c'est la prairie du banc d'essai.
// Touffes d'herbe : elles prennent la couleur du sol à leur pied, s'éclaircissent à la pointe et ploient sous le vent.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/sol.gdshaderinc"

global uniform float souffle;              // 1 : brise ; plus : grand vent
uniform bool teinte_recue = false;
uniform float portee = 34.0;       // au-delà, l'herbe s'enfonce et le sol prend le relais
uniform float pres = 0.0;           // le tapis : d'ici là le modèle fin, au-delà le modèle simple (COLOR.a = 0,5)
uniform sampler2D couchee : filter_linear, repeat_enable, hint_default_black;   // où l'herbe est couchée (traces, bâtiments), autour du héros
uniform vec2 couchee_centre = vec2(1e6);
uniform float couchee_cote = 64.0;
uniform vec4 passants[4];                  // qui la foule en ce moment : place, rayon
varying vec3 fond;
varying float haut;
varying float clair;                       // l'ombre des nuages
varying vec2 propre;                       // un épi, un pétale gardent leur couleur (UV2.x) ; l'automne les sèche
varying float gel;                         // la neige sur les brins

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float loin = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	if (pres > 0.0 && (loin < pres) == (COLOR.a < 0.75)) {       // l'autre modèle est là : celui-ci ne coûte rien de plus
		VERTEX = vec3(0.0);
	} else {
		vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.y *= 1.0 - smoothstep(portee * 0.7, portee, loin);
		float v = texture(bruit_monde, q.xz * 0.012 + vec2(TIME * 0.03, TIME * 0.012)).r;
		float ploie = (v - 0.35) * 0.55 + sin(TIME * 2.4 + q.x * 1.7 + q.z) * 0.05;
		ploie = ploie * (0.4 + 0.6 * souffle) + (souffle - 1.0) * 0.28;
		VERTEX.x += ploie * UV.y * 0.55;
		VERTEX.z += ploie * UV.y * 0.25;
		vec2 du_centre = abs(o.xz - couchee_centre);
		float plat = max(du_centre.x, du_centre.y) < couchee_cote * 0.48 ? textureLod(couchee, o.xz / couchee_cote, 0.0).r : 0.0;
		VERTEX.y = VERTEX.y * (1.0 - plat) - 0.05 * plat;
		for (int k = 0; k < 4; k++) {              // les brins s'écartent devant les jambes et se relèvent derrière
			vec2 e = o.xz - passants[k].xz;
			float f = clamp(1.0 - length(e) / max(passants[k].w, 0.001), 0.0, 1.0);
			VERTEX.xz += normalize(e + 0.001) * f * UV.y * 0.30;
			VERTEX.y *= 1.0 - 0.45 * f;
		}
		fond = teinte_recue ? INSTANCE_CUSTOM.rgb : prairie(o.xz);
		haut = UV.y;
		clair = a_l_ombre(o);
		float froid = teinte_recue ? INSTANCE_CUSTOM.a : 1.0;
		fond = mix(fond, vec3(dot(fond, vec3(0.45, 0.50, 0.05))) * vec3(1.45, 1.02, 0.50), saison.x * 0.62 * froid);       // l'automne la jaunit
		propre = vec2(UV2.x, saison.x * froid);
		gel = smoothstep(0.25, 0.85, saison.z * froid);
		VERTEX.y *= 1.0 - 0.76 * gel;              // la neige monte : il n'en dépasse que les pointes
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
	}
}

void fragment() {
	// chaque brin a sa teinte et une nervure : on les distingue les uns des autres
	vec3 pointe = fond * mix(vec3(0.95, 1.06, 0.86), vec3(1.85, 1.68, 1.12), COLOR.g);
	ALBEDO = mix(fond * 0.42, pointe, smoothstep(0.0, 0.75, haut)) * mix(0.84, 1.12, step(0.5, UV.x));
	ALBEDO = mix(ALBEDO, mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.3, 0.5, 0.2))) * vec3(0.95, 0.70, 0.42) * 0.7 + vec3(0.04, 0.03, 0.015), smoothstep(0.1, 0.7, propre.y)), propre.x);
	ALBEDO = mix(ALBEDO, vec3(0.80, 0.87, 0.95), gel * (0.35 + 0.5 * smoothstep(0.1, 0.8, haut)));
	ALBEDO *= clair * (1.0 - 0.12 * propre.x);      // un pétale clair ne doit jamais s'allumer comme une braise
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.7;
	creux = mix(0.55, 1.0, smoothstep(0.0, 0.6, haut));
	AO = creux;
	reflet = 0.35 * haut * (1.0 - propre.x);
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	float dos = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 4.0) * 0.8;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * vec3(1.0, 1.0, 0.4) * dos * creux * (1.0 - 0.7 * propre.x) / PI;
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet) * 0.5;
}
