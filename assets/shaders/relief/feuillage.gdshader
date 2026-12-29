shader_type spatial;
render_mode cull_disabled;
// Feuilles : la lumière passe au travers (contre-jour doré) et le vent les remue.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"

uniform vec4 teinte : source_color = vec4(1.0);
uniform float vent = 1.0;

void vertex() {
	vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	float grand = sin(t * 0.9 + q.x * 0.25 + q.z * 0.2) + 0.5 * sin(t * 1.7 + q.x * 0.4);
	float fin = sin(t * 3.1 + q.x * 3.0 + q.y * 2.0) * 0.35;
	VERTEX.x += (grand + fin) * UV.y * vent;
	VERTEX.z += (0.6 * grand - fin) * UV.y * vent;
	VERTEX.y += fin * UV.y * 0.6 * vent;
}

void fragment() {
	ALBEDO = COLOR.rgb * teinte.rgb;
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) { n = -n; }
	NORMAL = n;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = 0.8;
	reflet = UV.x;
	creux = COLOR.a;
	EMISSION = lisere(n, VIEW, ALBEDO, COLOR.a) * 0.5;
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	// contre-jour : le soleil derrière la feuille
	float dos = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 3.0) * 0.55;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * vec3(1.05, 1.0, 0.45) * dos * creux / PI;
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet) * 0.6;
}
