shader_type spatial;
render_mode cull_disabled;
// Feuilles : la lumière passe au travers (contre-jour doré) et le vent les remue.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/saison.gdshaderinc"

uniform vec4 teinte : source_color = vec4(1.0);
uniform float vent = 1.0;
uniform bool houppe = false;         // une masse lointaine : des feuilles peintes, un bord découpé
uniform bool caduc = false;          // les feuilles qui roussissent en automne et tombent en hiver

uniform float monte = 100000.0;
varying vec3 monde;
varying vec3 place;
varying flat vec3 feuille;           // la même valeur sur toute une facette : une feuille reste ou s'en va entière
varying flat vec3 feuille_ici;
varying vec3 debout;
varying float chaud;
varying float tirage;

void vertex() {
	vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	monde = q;
	place = VERTEX;
	feuille = q;
	feuille_ici = VERTEX;
	debout = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	chaud = INSTANCE_CUSTOM.x;
	tirage = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 437.5);
	float t = TIME;
	float grand = sin(t * 0.9 + q.x * 0.25 + q.z * 0.2) + 0.5 * sin(t * 1.7 + q.x * 0.4);
	float fin = sin(t * 3.1 + q.x * 3.0 + q.y * 2.0) * 0.35;
	VERTEX.x += (grand + fin) * UV.y * vent;
	VERTEX.z += (0.6 * grand - fin) * UV.y * vent;
	VERTEX.y += fin * UV.y * 0.6 * vent;
}

void fragment() {
	if (feuille.y > monte) { discard; }
	if (PROJECTION_MATRIX[3][3] < 0.5 && devant_heros(feuille)) { discard; }
	ALBEDO = COLOR.rgb * teinte.rgb;
	if (caduc) {
		float h = fract(sin(dot(floor(feuille_ici * 23.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		if (h < saison.y * 1.02 - chaud * 2.0) { discard; }
		float l = dot(ALBEDO, vec3(0.3, 0.6, 0.1));
		vec3 roux = mix(vec3(0.62, 0.40, 0.09), vec3(0.42, 0.17, 0.07), smoothstep(0.25, 0.95, tirage)) * (l * 5.0 + 0.12);
		ALBEDO = mix(ALBEDO, roux, clamp(saison.x * 1.5 - h * 0.5, 0.0, 1.0) * (1.0 - chaud) * 0.85);
	}
	if (houppe) {
		vec3 k = place * 0.42;
		float g = texture(bruit_monde, k.xy + k.z * 0.37).r * 0.5 + texture(bruit_monde, k.zy * 1.7 + k.x * 0.53).r * 0.5;
		g = smoothstep(0.30, 0.70, g);
		if (abs(dot(normalize(NORMAL), VIEW)) < 0.12 + 0.45 * (1.0 - g)) { discard; }
		ALBEDO *= mix(vec3(0.42, 0.50, 0.50), vec3(1.45, 1.40, 1.10), g);
	}
	ALBEDO = mix(ALBEDO, vec3(0.80, 0.87, 0.95), neige_ici(monde, normalize(debout), chaud) * 0.9);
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
