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
// Neige de l'hiver (critique du 24/12 : elle était beige, et des arbres restaient vert vif) : elle prend tous
// les verts selon leur clarté, quelle que soit leur teinte, et couvre le sol d'un tapis blanc bleuté.
// tapis : part du sol couverte ; 0 pour un objet. enfoui : petit décor que ce tapis cache.
uniform float neige = 0.0;
uniform float tapis = 0.0;
uniform bool enfoui = false;
// toit : bâtiment ou rocher, où la neige se pose en haut de la silhouette puis s'éparpille en descendant.
uniform bool toit = false;
uniform vec4 neige_vive : source_color = vec4(1.0);
uniform vec4 neige_douce : source_color = vec4(1.0);
uniform vec4 neige_creuse : source_color = vec4(1.0);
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
			if (neige > 0.0 && !chaud) { break; }
			vec3 cible = chaud ? dst_chaud[i].rgb : dst[i].rgb;
			c.rgb = mix(c.rgb, cible, force);
			break;
		}
	}
	if (neige > 0.0 && !chaud) {
		if (enfoui || tapis > 0.0) {
			// le même tapis d'un sol à l'autre : il tombe et fond par plaques, ourlé d'une ombre à son bord
			float reste = mix(0.98, 0.80, neige) - tapis * neige * 0.80 - plaques(monde_pos);
			if (enfoui) {
				c.a = reste < 0.0 ? 0.0 : c.a;
			} else if (reste < 0.0) {
				float creux = plaques(monde_pos * vec2(0.37, 0.61) + 91.0);
				vec3 blanc = creux < 0.34 ? neige_douce.rgb : neige_vive.rgb;
				float grain = hasard(floor(monde_pos * 2.0) + 7.0);
				if (grain > 0.975) { blanc = neige_douce.rgb; }
				if (reste > -0.035) { blanc = neige_creuse.rgb; }
				else if (reste > -0.075) { blanc = neige_douce.rgb; }
				c.rgb = blanc;
			}
		} else if (toit) {
			// à combien de pixels d'art sous le ciel est ce point ?
			vec2 pas = vec2(0.0, 1.0 / float(textureSize(TEXTURE, 0).y));
			float sous = 99.0;
			for (int i = 1; i <= 16; i++) {
				float d = i <= 8 ? float(i) : 8.0 + 4.5 * float(i - 8);
				vec2 q = UV - pas * d;
				if (q.y < 0.0 || texture(TEXTURE, q).a < 0.5) {
					sous = d;
					break;
				}
			}
			float bosse = plaques(vec2(monde_pos.x * 1.7, monde_pos.y * 0.3) + 13.0);
			float epais = (2.5 + 4.5 * bosse) * neige;
			float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
			if (sous <= 2.0 && l < 0.24) {
				// le trait sombre du contour reste : le toit se détache sur le sol blanc
			} else if (sous <= epais) {
				c.rgb = sous > epais - 1.0 ? neige_creuse.rgb : sous > epais - 2.0 ? neige_douce.rgb : neige_vive.rgb;
			} else if (sous < 45.0 && l > 0.2 && plaques(monde_pos * 1.6 + 40.0) > 1.0 - neige * (0.62 - sous * 0.009)) {
				c.rgb = l > 0.5 ? neige_vive.rgb : l > 0.36 ? neige_douce.rgb : neige_creuse.rgb;
			}
		} else if (c.g > c.r * 0.93 && c.b < c.g * 1.02 && c.g > max(c.r, c.b) * 0.93 && c.g - min(c.r, c.b) > 0.035) {
			// par touffes : du vert reste visible entre elles, même chez les essences claires (Axel, 24/12)
			float l = dot(c.rgb, vec3(0.299, 0.587, 0.114)) + (plaques(monde_pos * 2.1 + 70.0) - 0.5) * 0.5;
			vec3 blanc = l > 0.52 ? neige_vive.rgb : l > 0.44 ? neige_douce.rgb : l > 0.36 ? neige_creuse.rgb
				: mix(c.rgb, neige_creuse.rgb, l > 0.24 ? 0.22 : 0.08);
			c.rgb = mix(c.rgb, blanc, neige);
		}
	}
	COLOR = c;
}
