shader_type canvas_item;
// Teinte de saison par échange de couleurs de la palette : chaque couleur source (src) est
// remplacée par sa couleur de saison (dst), ou par dst_chaud dans les zones chaudes (désert),
// où il ne neige pas. force : 0 = couleurs d'origine, 1 = saison pleinement installée.

uniform int n = 0;
uniform vec4 src[8];
uniform vec4 dst[8];
uniform vec4 dst_chaud[8];
uniform int nz = 0;
uniform vec2 zones[8];
uniform float force = 1.0;
// Carte vue de dessus : les zones chaudes sont un masque (une case de carte par pixel, rouge =
// biome chaud, lissé près de la lisière) posé sur le rectangle masque_rect (x, y, largeur, hauteur en unités du monde).
uniform bool masque_actif = false;
uniform sampler2D masque_chaud : filter_linear;
uniform vec4 masque_rect = vec4(0.0, 0.0, 1.0, 1.0);
// Vent : la cime se déplace de vent * souplesse px par px de hauteur, le pied reste fixe.
// L'origine des sprites est en bas au centre : la hauteur est -VERTEX.y.
uniform float vent = 0.0;
uniform float souplesse = 0.0;

varying vec2 monde_pos;

float hasard(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

// Bruit doux (0 à 1) de plaques d'une vingtaine d'unités, aux bords effrangés, au pixel d'art près.
float plaques(vec2 p) {
	p = floor(p * 2.0) * 0.5;
	float somme = 0.0;
	float poids = 0.65;
	for (int k = 0; k < 2; k++) {
		vec2 q = p / (k == 0 ? 22.0 : 6.0);
		vec2 c = floor(q);
		vec2 f = q - c;
		f = f * f * (3.0 - 2.0 * f);
		somme += poids * mix(mix(hasard(c), hasard(c + vec2(1.0, 0.0)), f.x),
			mix(hasard(c + vec2(0.0, 1.0)), hasard(c + vec2(1.0, 1.0)), f.x), f.y);
		poids = 0.35;
	}
	return somme;
}

void vertex() {
	monde_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	if (souplesse > 0.0) {
		// chaque plante est un peu décalée : la rafale traverse le paysage
		float local_v = vent * (0.8 + 0.2 * sin(monde_pos.x * 0.05 - TIME * 1.7));
		VERTEX.x += local_v * souplesse * max(0.0, -VERTEX.y);
	}
}

void fragment() {
	vec4 c = COLOR;
	bool chaud = false;
	for (int i = 0; i < nz; i++) {
		if (monde_pos.x >= zones[i].x && monde_pos.x < zones[i].y) {
			chaud = true;
		}
	}
	if (masque_actif) {
		vec2 uv = (monde_pos - masque_rect.xy) / masque_rect.zw;
		if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x < 1.0 && uv.y < 1.0) {
			float part = texture(masque_chaud, uv).r;
			chaud = part > 0.5;
			if (part > 0.06 && part < 0.94) {
				chaud = part > 0.06 + 0.88 * plaques(monde_pos);
			}
		}
	}
	for (int i = 0; i < n; i++) {
		if (distance(c.rgb, src[i].rgb) < 0.02) {
			vec3 cible = chaud ? dst_chaud[i].rgb : dst[i].rgb;
			c.rgb = mix(c.rgb, cible, force);
			break;
		}
	}
	COLOR = c;
}
