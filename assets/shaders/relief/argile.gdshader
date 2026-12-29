shader_type spatial;
render_mode cull_back;
// La matière de tout ce qui est modelé (personnages, bêtes, bâtiments, rochers, troncs) : couleur peinte dans les
// points, lumière en dégradé doux (« cartoon pour adultes »), ombres teintées de bleu, reflet et liseré de ciel.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"

uniform vec4 teinte : source_color = vec4(1.0);
uniform float vent = 0.0;           // souplesse au vent (UV.y des points)

varying float lustre;

void vertex() {
	lustre = UV.x;
	if (vent > 0.0) {
		vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.x += sin(TIME * 1.3 + q.x * 0.35 + q.z * 0.3) * vent * UV.y;
		VERTEX.z += cos(TIME * 1.1 + q.x * 0.3 - q.z * 0.35) * vent * 0.6 * UV.y;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * teinte.rgb;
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
