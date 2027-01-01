shader_type spatial;
render_mode cull_disabled;
// Feuilles : la lumière passe au travers (contre-jour doré) et le vent les remue.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/saison.gdshaderinc"

global uniform float souffle;              // 1 : brise ; plus : grand vent
uniform vec4 teinte : source_color = vec4(1.0);
uniform float vent = 1.0;
uniform bool houppe = false;         // une masse lointaine : des feuilles peintes, un bord découpé
uniform bool caduc = false;          // les feuilles qui roussissent en automne et tombent en hiver

uniform sampler2D feuilles : filter_linear_mipmap_anisotropic, repeat_disable;   // les rameaux peints (outils/modeles3d/feuilles_peintes.py)

uniform sampler2D masse : filter_linear_mipmap, repeat_enable;            // les feuilles serrées des masses lointaines (masses_peintes.py)

uniform float monte = 100000.0;
global uniform float devant_l_oeil;         // mètres : plus près de l'œil, pas de feuilles
varying vec3 monde;
varying vec3 place;
varying flat vec3 feuille;           // la même valeur sur toute une facette : une feuille reste ou s'en va entière
varying flat vec3 feuille_ici;
varying vec3 debout;
varying vec3 cote;
varying float chaud;
varying float tirage;
varying float pied;                  // mètres, de l'œil au pied de l'arbre

void vertex() {
	vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	monde = q;
	place = VERTEX;
	cote = NORMAL;
	feuille = q;
	feuille_ici = VERTEX;
	debout = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	chaud = INSTANCE_CUSTOM.x;
	tirage = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 437.5);
	pied = distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz);
	float t = TIME;
	float grand = sin(t * 0.9 + q.x * 0.25 + q.z * 0.2) + 0.5 * sin(t * 1.7 + q.x * 0.4);
	float fin = sin(t * 3.1 + q.x * 3.0 + q.y * 2.0) * 0.35;
	grand = (grand + (souffle - 1.0) * 0.9) * souffle;                     // le vent secoue, et penche d'un côté
	fin *= souffle;
	VERTEX.x += (grand + fin) * UV.y * vent;
	VERTEX.z += (0.6 * grand - fin) * UV.y * vent;
	VERTEX.y += fin * UV.y * 0.6 * vent;
}

void fragment() {
	if (feuille.y > monte) { discard; }
	if (PROJECTION_MATRIX[3][3] < 0.5) {   // ni feuille collée à l'œil, ni branche d'un arbre qui est contre lui
		if (UV2.x < -0.5 ? pied < (4.0 - 1.6 * UV2.y) * min(devant_l_oeil / 2.6, 1.0) : distance(feuille, CAMERA_POSITION_WORLD) < devant_l_oeil * (UV2.x > 0.0 || houppe ? 0.7 + 0.6 * fract(feuille_ici.x * 7.7) : 2.2)) { discard; }
		if (devant_heros(feuille)) { discard; }
	}
	ALBEDO = COLOR.rgb * teinte.rgb;
	float h = fract(sin(dot(floor(feuille_ici * 23.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float bois = 0.0;
	float coupe = 1.0;
	bool branche = UV2.x < -0.5;                                            // une vraie petite branche (flore.py, ramilles)
	if (branche) { bois = 1.0; }
	if (UV2.x > 0.0) {
		vec4 f = texture(feuilles, UV2);
		vec2 g = UV2 * 2048.0;
		float loin = max(0.0, 0.5 * log2(max(dot(dFdx(g), dFdx(g)), dot(dFdy(g), dFdy(g)))));
		coupe = f.a * (1.0 + loin * 0.28);                                 // au loin, les feuilles ne maigrissent pas
		coupe = clamp((coupe - 0.5) / max(fwidth(coupe), 0.0001) + 0.5, 0.0, 1.0);
		if (coupe < 0.05) { discard; }
		bois = f.b;
		h = fract(h + f.g * 3.7);                                          // chaque feuille du rameau a sa teinte, et tombe à son heure
		vec3 verte = ALBEDO * vec3(0.86, 0.92, 0.70) * (f.r * 2.0) * mix(vec3(0.86, 0.90, 1.0), vec3(1.16, 1.08, 0.82), f.g);
		ALBEDO = mix(verte, vec3(0.17, 0.10, 0.055) * (f.r * 2.0), bois);
	}
	if (houppe) {
		// la face la plus tournée vers nous choisit d'où l'on peint ; les creux s'ouvrent au bord, la silhouette devient feuillue
		vec3 c = abs(cote);
		vec3 k = place * 0.34 + tirage;
		vec3 kx = dFdx(place) * 0.34;
		vec3 ky = dFdy(place) * 0.34;
		vec4 f = c.y > c.x && c.y > c.z ? textureGrad(masse, k.xz, kx.xz, ky.xz) : c.x > c.z ? textureGrad(masse, k.zy, kx.zy, ky.zy) : textureGrad(masse, k.xy, kx.xy, ky.xy);
		float face = abs(dot(normalize(NORMAL), VIEW));
		if (f.a < 1.02 - 1.25 * face) { discard; }
		h = fract(h * 0.2 + f.g);
		ALBEDO *= (f.r * f.r * 3.6 + f.r * 0.75) * mix(vec3(0.86, 0.90, 1.0), vec3(1.16, 1.08, 0.82), f.g);
	}
	if (caduc && !branche && (bois < 0.5 ? h : tirage * 0.3 + 0.35) < saison.y * 1.02 - chaud * 2.0) { discard; }   // la tige peinte tombe aussi : l'hiver, restent les vraies branches
	if (caduc && bois < 0.5) {
		float l = dot(ALBEDO, vec3(0.3, 0.6, 0.1));
		vec3 roux = mix(vec3(0.62, 0.40, 0.09), vec3(0.42, 0.17, 0.07), smoothstep(0.25, 0.95, tirage));
		roux *= (l * 5.0 + 0.12) / (1.0 + 0.8 * l * 5.0);                  // au grand soleil, l'or reste de l'or
		ALBEDO = mix(ALBEDO, roux, clamp(saison.x * 1.5 - h * 0.5, 0.0, 1.0) * (1.0 - chaud) * 0.85);
	}
	ALBEDO /= 1.0 + 0.8 * max(0.0, dot(ALBEDO, vec3(0.3, 0.6, 0.1)) - 0.24);   // les feuilles claires gardent leur vert au soleil
	float brule = roussi(feuille);
	if (brule > 0.0) {
		if (bois < 0.5 && h < brule * 1.15 - 0.2) { discard; }           // les feuilles partent en fumée, une à une
		ALBEDO = mix(ALBEDO, vec3(0.03, 0.018, 0.010), brule * 0.92);
	}
	ALBEDO = mix(ALBEDO, vec3(0.80, 0.87, 0.95), neige_ici(monde, normalize(debout), chaud) * 0.9);
	ALBEDO *= a_l_ombre(monde);
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) { n = -n; }
	NORMAL = n;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = 0.8;
	ALPHA = coupe;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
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
