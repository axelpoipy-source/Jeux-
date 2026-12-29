shader_type spatial;
render_mode cull_back;
// La matière de tout ce qui est modelé (personnages, bêtes, bâtiments, rochers, troncs) : couleur peinte dans les
// points, lumière en dégradé doux (« cartoon pour adultes »), ombres teintées de bleu, reflet et liseré de ciel.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/saison.gdshaderinc"

uniform vec4 teinte : source_color = vec4(1.0);
uniform float vent = 0.0;           // souplesse au vent (UV.y des points)

// La pierre et l'écorce ont leur matière dessinée (outils/modeles3d/sols_peints.py), projetée des trois côtés : nette de près.
uniform bool peinte = false;
uniform sampler2D peinture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 peinture_ech = vec2(0.5);
uniform float peinture_force = 1.0;
uniform float monte = 100000.0;       // ce qu'on bâtit monte du sol : rien au-dessus de cette hauteur (m)
uniform bool dehors = false;         // ce qui reste sur place prend la neige

varying float lustre;
varying vec3 monde;
varying vec3 debout;
varying float chaud;

void vertex() {
	lustre = UV.x;
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	debout = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	chaud = INSTANCE_CUSTOM.x;
	if (vent > 0.0) {
		vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.x += sin(TIME * 1.3 + q.x * 0.35 + q.z * 0.3) * vent * UV.y;
		VERTEX.z += cos(TIME * 1.1 + q.x * 0.3 - q.z * 0.35) * vent * 0.6 * UV.y;
	}
}

void fragment() {
	if (monde.y > monte) { discard; }
	ALBEDO = COLOR.rgb * teinte.rgb;
	if (dehors) {
		if (PROJECTION_MATRIX[3][3] < 0.5 && devant_heros(monde)) { discard; }
		float g = grain(monde, normalize(debout), 1.1);          // le grain de la pierre et du bois
		ALBEDO *= 0.80 + 0.40 * g;
		if (peinte) {
			vec3 w = pow(abs(normalize(debout)), vec3(6.0));
			w /= w.x + w.y + w.z;
			vec2 e = peinture_ech;
			float q = texture(peinture, vec2(monde.z, -monde.y) * e).r * w.x + texture(peinture, vec2(monde.x, -monde.y) * e).r * w.z + texture(peinture, monde.xz * e.x).r * w.y;
			ALBEDO *= mix(1.0, 0.30 + 1.45 * q, peinture_force);
		}
		ALBEDO = mix(ALBEDO, vec3(0.80, 0.87, 0.95), neige_ici(monde, normalize(debout), chaud));
	}
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = mix(0.95, 0.12, lustre);
	SPECULAR = 0.5;
	reflet = lustre;
	creux = COLOR.a;
	EMISSION = lisere(NORMAL, VIEW, ALBEDO, COLOR.a);
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet);
}
