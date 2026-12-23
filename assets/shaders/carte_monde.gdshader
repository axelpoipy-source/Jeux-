shader_type canvas_item;
render_mode unshaded;
// Le fond de la carte du monde (scripts/vue_atlas.gd) : la peau nue, et ce que la tribu a vu peint au
// pixel fin. Chaque case du monde n'est qu'un point de « cases » (rang du terrain, lumière du relief,
// vue ou non) ; ici ses bords s'arrondissent, le relief s'ombre, les rives et le bord de l'inconnu se
// tracent à l'encre. Peint une seule fois par déplacement : rien à payer quand la carte ne bouge pas.

uniform sampler2D cases : filter_nearest, repeat_disable;   // R rang, G lumière, A vue
uniform sampler2D teintes : filter_nearest, repeat_disable; // une ligne par terrain : base, clair, sombre, touche
uniform vec4 parts[16];          // par terrain : eau (0/1), part de touches, force du relief
uniform vec2 toile = vec2(880.0, 460.0);
uniform vec2 coin = vec2(0.0);   // pixel de la toile où commence la première case
uniform float px = 4.0;          // pixels fins par case
uniform vec4 fond : source_color;
uniform vec4 grain_sombre : source_color;
uniform vec4 grain_clair : source_color;
uniform float grain_part = 0.04;
uniform vec4 encre : source_color;
uniform vec4 encre_berge : source_color;
uniform vec4 hachure : source_color;

float alea(ivec2 p, uint sel) {
	uvec2 q = uvec2(p + ivec2(1048576)) * uvec2(1597334673u, 3812015801u);
	uint h = (q.x ^ q.y ^ (sel * 2654435761u)) * 1597334673u;
	h ^= h >> 15u;
	h *= 2246822519u;
	h ^= h >> 13u;
	return float(h & 65535u) / 65535.0;
}

float bruit(vec2 p, uint sel) {
	vec2 b = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - b);
	ivec2 i = ivec2(b);
	return mix(mix(alea(i, sel), alea(i + ivec2(1, 0), sel), f.x),
		mix(alea(i + ivec2(0, 1), sel), alea(i + ivec2(1, 1), sel), f.x), f.y);
}

vec4 lire(ivec2 c) {
	ivec2 t = textureSize(cases, 0);
	if (c.x < 0 || c.y < 0 || c.x >= t.x || c.y >= t.y) {
		return vec4(0.0);
	}
	return texelFetch(cases, c, 0);
}

int rang(vec4 v) {
	return int(v.r * 255.0 + 0.5);
}

// Le terrain sous ce pixel : celui qui pèse le plus parmi les quatre points voisins (-1 : jamais vu).
int terrain(ivec2 p, out float lumiere) {
	vec2 c = (vec2(p) + 0.5) / px;
	if (px > 1.5) {
		c += (vec2(bruit(c * 0.8, 1u), bruit(c * 0.8, 2u)) - 0.5) * 0.9;
	}
	vec2 b = floor(c);
	vec2 f = c - b;
	ivec2 i = ivec2(b);
	vec4 v[4];
	v[0] = lire(i);
	v[1] = lire(i + ivec2(1, 0));
	v[2] = lire(i + ivec2(0, 1));
	v[3] = lire(i + ivec2(1, 1));
	float w[4];
	w[0] = (1.0 - f.x) * (1.0 - f.y);
	w[1] = f.x * (1.0 - f.y);
	w[2] = (1.0 - f.x) * f.y;
	w[3] = f.x * f.y;
	float vue = 0.0;
	float mouille = 0.0;
	lumiere = 0.0;
	for (int k = 0; k < 4; k++) {
		w[k] *= step(0.5, v[k].a);
		vue += w[k];
		lumiere += w[k] * v[k].g;
		mouille += w[k] * parts[rang(v[k])].x;
	}
	if (vue < 0.5) {
		return -1;
	}
	lumiere /= vue;
	bool dans_l_eau = mouille > vue * 0.5;
	int mieux = 0;
	float poids = -1.0;
	for (int k = 0; k < 4; k++) {
		int r = rang(v[k]);
		if (w[k] <= 0.0 || (parts[r].x > 0.5) != dans_l_eau) {
			continue;
		}
		float s = 0.0;
		for (int l = 0; l < 4; l++) {
			if (rang(v[l]) == r) {
				s += w[l];
			}
		}
		// deux terres voisines se mêlent en pointillé
		s += (alea(p, 3u + uint(r)) - 0.5) * 0.35;
		if (s > poids) {
			poids = s;
			mieux = r;
		}
	}
	return mieux;
}

// Y a-t-il, à cette distance (en cases), une case de ce genre ? eau : 1 eau, 0 terre, -1 jamais vue
bool pres(ivec2 p, float d, int genre) {
	vec2 c = (vec2(p) + 0.5) / px;
	for (int k = 0; k < 8; k++) {
		float a = float(k) * 0.785398;
		vec4 v = lire(ivec2(floor(c + vec2(cos(a), sin(a)) * d + 0.5)));
		if (genre < 0 ? v.a > 0.5 : (v.a > 0.5 && int(parts[rang(v)].x + 0.5) == genre)) {
			return true;
		}
	}
	return false;
}

void fragment() {
	ivec2 e = ivec2(floor(UV * toile));
	ivec2 p = e - ivec2(coin);
	float lum;
	int t = terrain(p, lum);
	vec3 c;
	if (t < 0) {
		// la peau nue, son grain, et quelques hachures là où le connu s'arrête
		float g = alea(ivec2(e.x / 2, e.y), 5u);
		c = g < grain_part ? grain_sombre.rgb : (g > 1.0 - grain_part / 3.0 ? grain_clair.rgb : fond.rgb);
		if (px > 1.5) {
			int pas = max(3, int(px) - 1);
			bool trait = ((p.x + p.y) % pas + pas) % pas == 0;
			if (trait && pres(p, 0.9 + bruit(vec2(p) / px * 0.7, 6u) * 1.4, -1)) {
				c = hachure.rgb;
			}
		}
	} else {
		bool eau = parts[t].x > 0.5;
		bool bord = false;
		bool rive = false;
		float jeter;
		ivec2 d[4];
		d[0] = ivec2(1, 0);
		d[1] = ivec2(-1, 0);
		d[2] = ivec2(0, 1);
		d[3] = ivec2(0, -1);
		for (int k = 0; k < 4; k++) {
			int v = terrain(p + d[k], jeter);
			bord = bord || v < 0;
			rive = rive || (v >= 0 && !eau && parts[v].x > 0.5);
		}
		// relief et grandes taches : clair ou sombre, en pointillé
		float a = alea(p, 7u);
		float n = bruit(vec2(p) / (px * 5.0), 8u) * 0.6 + bruit(vec2(p) / (px * 1.6), 9u) * 0.4 - 0.5;
		float l = (lum - 0.5) * parts[t].z + n * 0.55 + (a - 0.5) * 0.22;
		int col = l > 0.17 ? 1 : (l < -0.17 ? 2 : 0);
		if (alea(p, 10u) < parts[t].y) {
			col = 3;
		}
		if (eau) {
			// l'eau pâlit contre la terre, puis un trait clair, interrompu, suit le rivage
			col = l < -0.17 ? 2 : 0;
			if (px > 1.5 && (pres(p, 0.8, 0) || (!pres(p, 1.35, 0) && pres(p, 1.35 + 1.0 / px, 0) && alea(p / ivec2(int(px)), 11u) < 0.7))) {
				col = 1;
			}
		}
		c = texelFetch(teintes, ivec2(col, t), 0).rgb;
		if (rive) {
			c = encre_berge.rgb;
		}
		if (bord) {
			c = encre.rgb;
		}
	}
	COLOR = vec4(c, 1.0);
}
