shader_type spatial;
render_mode cull_back;
// La matière de tout ce qui est modelé (personnages, bêtes, bâtiments, rochers, troncs) : couleur peinte dans les
// points, lumière en dégradé doux (« cartoon pour adultes »), ombres teintées de bleu, reflet et liseré de ciel.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/saison.gdshaderinc"

global uniform float souffle;              // 1 : brise ; plus : grand vent
uniform vec4 teinte : source_color = vec4(1.0);
uniform float vent = 0.0;           // souplesse au vent (UV.y des points)

// La pierre et l'écorce ont leur matière dessinée (outils/modeles3d/sols_peints.py), projetée des trois côtés : nette de près.
uniform bool peinte = false;
uniform sampler2D peinture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 peinture_ech = vec2(0.5);
uniform float peinture_force = 1.0;
uniform float monte = 100000.0;       // ce qu'on bâtit monte du sol : rien au-dessus de cette hauteur (m)
uniform bool coupe = false;          // les murs d'une pièce : ce qui se dresse entre l'oeil et le personnage s'efface
uniform bool dehors = false;         // ce qui reste sur place prend la neige

uniform sampler2D feuilles : filter_linear_mipmap_anisotropic, repeat_disable;   // les feuilles d'un tas ou d'un lierre (feuilles_peintes.py)

uniform sampler2D pelage : filter_linear_mipmap_anisotropic, repeat_enable;     // le poil des bêtes (pelage_peint.py) : UV2 négatif, en mètres le long du poil

uniform vec3 teint_peau = vec3(1.0);     // les gens : peau, cheveux et habit choisis (UV2.x : -0.1, -0.2, -0.3 ; le poil peint est un habit)
uniform vec3 teint_cheveux = vec3(1.0);
uniform vec3 teint_vetement = vec3(1.0);
uniform vec3 teint_etoffe = vec3(1.0);   // les habits d'époque, deux étoffes (UV2.x < -99 : laquelle, son dessin, et la place au repos ; habits_epoques.py)
uniform vec3 teint_seconde = vec3(1.0);

// Un trait net à toute distance : large de l (m), tous les pas (m) ; il se fond dans la moyenne quand il devient trop fin.
float trait(float x, float pas, float l) {
	float q = x / pas;
	float w = fwidth(q);
	float d = abs(fract(q) - 0.5) - 0.5 + l / pas * 0.5;
	return mix(smoothstep(-w, w, d), l / pas, smoothstep(0.35, 0.9, w));
}

// Le tissage d'une étoffe et ses dessins, d'après la place p du point sur le corps au repos.
vec3 tisse(vec3 p, int quoi, int dessin) {
	vec3 n = pow(abs(normalize(cross(dFdx(p), dFdy(p)) + vec3(1e-9))), vec3(4.0));
	n /= n.x + n.y + n.z;
	vec3 c = quoi == 0 ? teint_etoffe : teint_seconde;
	float cote = n.x > n.z ? p.z : p.x;
	if (dessin == 1) {                       // carreaux
		float a = trait(p.y + 0.012, 0.092, 0.020);
		float b = trait(cote + 0.010, 0.080, 0.018);
		float f = trait(p.y + 0.058, 0.092, 0.0045) + trait(cote + 0.050, 0.080, 0.0045);
		vec3 s = teint_seconde * vec3(0.663, 0.635, 0.580) / vec3(0.796, 0.749, 0.627);
		c = mix(c, s, clamp((a + b) * 0.5, 0.0, 1.0) * 0.85);
		c = mix(c, s * 0.55 + vec3(0.25, 0.20, 0.08), clamp(f, 0.0, 1.0) * 0.55);
	} else if (dessin == 3) {                // fines rayures
		c *= mix(1.0, 1.55, trait(cote, 0.021, 0.0022));
	}
	if (dessin != 4) {                       // les fils
		float e = dessin == 2 ? 0.0075 : 0.0046;
		float fil = sin((p.y + (dessin == 5 ? cote : 0.0)) / e * 6.2832) * 0.6 + sin(cote / e * 6.2832) * 0.4;
		float loin = smoothstep(0.55, 0.15, length(fwidth(p)) / e);
		c *= 1.0 + fil * loin * (dessin == 2 ? 0.16 : 0.10);
	}
	return c;
}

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
		VERTEX.x += sin(TIME * 1.3 + q.x * 0.35 + q.z * 0.3) * souffle * vent * UV.y;
		VERTEX.z += cos(TIME * 1.1 + q.x * 0.3 - q.z * 0.35) * souffle * vent * 0.6 * UV.y;
	}
}

void fragment() {
	if (monde.y > monte) { discard; }
	if (coupe && COLOR.a < 0.24) { discard; }
	if (coupe) {
		vec3 v = oeil_vu - heros_vu;
		float d = dot(monde.xz - heros_vu.xz, normalize(v.xz));
		if (d > 0.35 && monde.y > heros_vu.y - 0.85 + d * v.y / max(length(v.xz), 0.1) * 0.55) { discard; }
	}
	ALBEDO = COLOR.rgb * teinte.rgb;
	float luit = 0.0;
	if (UV2.x < -99.0) {
		float k = floor(-UV2.x / 10.0);
		int quoi = int(k / 10.0) - 1;
		if (quoi > 1) { luit = 1.0; }
		else { ALBEDO *= tisse(vec3(-UV2.x - k * 10.0 - 5.0, UV2.y, UV.y * 2.0 - 1.0), quoi, int(mod(k, 10.0))); }
	} else if (UV2.x < -0.05) { ALBEDO *= UV2.x > -0.15 ? teint_peau : (UV2.x > -0.25 ? teint_cheveux : teint_vetement); }
	bool feuille = UV2.x > 0.0;
	if (feuille) {
		vec4 f = texture(feuilles, UV2);
		if (f.a < 0.45) { discard; }
		ALBEDO *= f.r * 2.0;
	}
	if (UV2.x < -0.5 && UV2.x > -99.0) {
		float p = texture(pelage, UV2 * vec2(2.6, 3.4)).r;
		float g = texture(pelage, UV2 * vec2(0.55, 0.80) + 0.3).r;     // de grandes mèches, qu'on lit encore de loin
		ALBEDO *= mix(1.0, (0.36 + 1.28 * p) * (0.52 + 0.96 * g), smoothstep(0.42, 0.18, lustre));
	}
	if (dehors) {
		float g = grain(monde, normalize(debout), 1.1);          // le grain de la pierre et du bois
		ALBEDO *= feuille ? 1.0 : 0.80 + 0.40 * g;
		if (peinte && !feuille) {
			vec3 w = pow(abs(normalize(debout)), vec3(6.0));
			w /= w.x + w.y + w.z;
			vec2 e = peinture_ech;
			float q = texture(peinture, vec2(monde.z, -monde.y) * e).r * w.x + texture(peinture, vec2(monde.x, -monde.y) * e).r * w.z + texture(peinture, monde.xz * e.x).r * w.y;
			ALBEDO *= mix(1.0, 0.30 + 1.45 * q, peinture_force);
		}
		ALBEDO = mix(ALBEDO, vec3(0.80, 0.87, 0.95), neige_ici(monde, normalize(debout), chaud));
	}
	if (dehors) { ALBEDO = mix(ALBEDO, vec3(0.012, 0.010, 0.009), 0.94 * roussi(monde)); }
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = mix(0.95, 0.12, lustre);
	SPECULAR = 0.5;
	reflet = lustre;
	creux = COLOR.a;
	EMISSION = lisere(NORMAL, VIEW, ALBEDO, COLOR.a) + ALBEDO * luit * 1.6;
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet);
}
