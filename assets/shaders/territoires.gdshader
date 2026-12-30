shader_type canvas_item;
render_mode unshaded;
// Les terres de chacun sur la carte du monde (scripts/vue_atlas.gd, data/territoires.json « influence ») : chaque
// cité et chaque borne pèse autour d'elle ; le plus fort l'emporte. Des hachures à sa teinture, un liseré le long
// de la frontière, rien sur l'eau ; plus pâle sur la peau nue, là où personne n'est encore allé. Peint quand la carte bouge, comme le fond.

uniform sampler2D cases : filter_nearest, repeat_disable;   // R rang, G lumière, A vue
uniform vec4 parts[16];          // par terrain : eau (0/1) d'abord
uniform vec4 sources[24];        // case x, case y (depuis le coin), rayon en cases, rang de la teinte
uniform int nombre = 0;
uniform vec4 couleurs[10] : source_color;
uniform vec4 encre : source_color;
uniform vec2 toile = vec2(880.0, 460.0);
uniform vec2 coin = vec2(0.0);
uniform float px = 4.0;
uniform int fin = 1;             // 2 pour la carte lisse, deux fois plus fine

float alea(ivec2 p) {
	uvec2 q = uvec2(p + ivec2(1048576)) * uvec2(1597334673u, 3812015801u);
	uint h = (q.x ^ q.y) * 1597334673u;
	h ^= h >> 15u;
	h *= 2246822519u;
	h ^= h >> 13u;
	return float(h & 65535u) / 65535.0;
}

float bruit(vec2 p) {
	vec2 b = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - b);
	ivec2 i = ivec2(b);
	return mix(mix(alea(i), alea(i + ivec2(1, 0)), f.x), mix(alea(i + ivec2(0, 1)), alea(i + ivec2(1, 1)), f.x), f.y);
}

// À qui est ce pixel : le rang de sa teinte, ou -1. La limite ondule, comme un pays qui suit ses vallons.
int maitre(vec2 p) {
	vec2 c = (p + 0.5) / px;
	c += (vec2(bruit(c * 0.13), bruit(c * 0.13 + 57.0)) - 0.5) * 9.0 + (vec2(bruit(c * 0.5), bruit(c * 0.5 + 31.0)) - 0.5) * 2.0;
	float mieux = 0.0;
	int qui = -1;
	for (int k = 0; k < nombre; k++) {
		float v = 1.0 - distance(c, sources[k].xy) / sources[k].z;
		if (v > mieux) {
			mieux = v;
			qui = int(sources[k].w + 0.5);
		}
	}
	return qui;
}

void fragment() {
	ivec2 e = ivec2(floor(UV * toile));
	ivec2 p = e - ivec2(coin);
	ivec2 i = ivec2(floor((vec2(p) + 0.5) / px + 0.5));
	ivec2 t = textureSize(cases, 0);
	COLOR = vec4(0.0);
	int m = maitre(vec2(p));
	if (m >= 0) {
		vec4 v = i.x >= 0 && i.y >= 0 && i.x < t.x && i.y < t.y ? texelFetch(cases, i, 0) : vec4(0.0);
		bool vue = v.a > 0.5;
		if (!vue || parts[int(v.r * 255.0 + 0.5)].x < 0.5) {
			bool lisiere = false;
			bool dehors = false;
			for (int k = 0; k < 4; k++) {
				vec2 d = k == 0 ? vec2(1.0, 0.0) : (k == 1 ? vec2(-1.0, 0.0) : (k == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0)));
				dehors = dehors || maitre(vec2(p) + d * float(fin)) != m;
				lisiere = lisiere || maitre(vec2(p) + d * 3.0 * float(fin)) != m;
			}
			int pas = 7 * fin;
			bool trait = ((p.x + p.y) % pas + pas) % pas < 2 * fin;
			if (dehors) {
				COLOR = encre;
			} else if (lisiere) {
				COLOR = couleurs[m];
			} else {
				COLOR = vec4(couleurs[m].rgb, (trait ? 0.62 : 0.26) * (vue ? 1.0 : 0.6));
			}
		}
	}
}
