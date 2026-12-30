shader_type canvas_item;
render_mode unshaded;
// La carte du monde de la version 3D : la même que carte_monde.gdshader, mêmes réglages, peinte à l'aquarelle au lieu
// du pixel fin. Terrains fondus, rives à l'encre, eau qui pâlit au bord, hachures là où le connu s'arrête.

uniform sampler2D cases : filter_nearest, repeat_disable;   // R rang, G lumière, A vue
uniform sampler2D teintes : filter_nearest, repeat_disable; // une ligne par terrain : base, clair, sombre, touche
uniform vec4 parts[16];          // par terrain : eau (0/1), part de touches, force du relief
uniform vec2 toile = vec2(880.0, 460.0);
uniform vec2 coin = vec2(0.0);
uniform float px = 4.0;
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
	vec2 f = p - b;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	ivec2 i = ivec2(b);
	return mix(mix(alea(i, sel), alea(i + ivec2(1, 0), sel), f.x),
		mix(alea(i + ivec2(0, 1), sel), alea(i + ivec2(1, 1), sel), f.x), f.y);
}

float nuage(vec2 p, uint sel) {
	return bruit(p, sel) * 0.55 + bruit(p * 2.1 + 7.3, sel) * 0.3 + bruit(p * 4.3 + 3.1, sel) * 0.15;
}

vec4 lire(ivec2 c) {
	ivec2 t = textureSize(cases, 0);
	if (c.x < 0 || c.y < 0 || c.x >= t.x || c.y >= t.y) {
		return vec4(0.0);
	}
	return texelFetch(cases, c, 0);
}

void fragment() {
	vec2 e = UV * toile;
	vec2 p = e - coin;
	vec2 c0 = p / px;
	vec2 c = c0 + (vec2(nuage(c0 * 0.55, 1u), nuage(c0 * 0.55, 2u)) - 0.5) * 1.3;
	vec2 q = floor(c + 0.5);
	vec2 d = c - q;
	vec3 wx = vec3(0.5 * (0.5 - d.x) * (0.5 - d.x), 0.75 - d.x * d.x, 0.5 * (0.5 + d.x) * (0.5 + d.x));
	vec3 wy = vec3(0.5 * (0.5 - d.y) * (0.5 - d.y), 0.75 - d.y * d.y, 0.5 * (0.5 + d.y) * (0.5 + d.y));
	float vue = 0.0;
	float eau = 0.0;
	float large = 0.0;           // ce qu'on connaît, vu de plus loin
	float eau_large = 0.0;
	float tout = 0.0;
	float n = nuage(c0 * 0.22, 8u) - 0.5;
	float fin = nuage(c0 * 0.9, 9u) - 0.5;
	vec3 terre = vec3(0.0);
	vec3 onde = vec3(0.0);
	float pt = 0.0;
	float po = 0.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec4 v = lire(ivec2(q) + ivec2(x, y));
			float su = step(0.5, v.a);
			float g = exp(-dot(vec2(float(x), float(y)) - d, vec2(float(x), float(y)) - d) * 0.42);
			tout += g;
			large += g * su;
			int r = int(v.r * 255.0 + 0.5);
			float mouille = parts[r].x;
			eau_large += g * su * mouille;
			if (x < -1 || x > 1 || y < -1 || y > 1 || su < 0.5) {
				continue;
			}
			float w = wx[x + 1] * wy[y + 1];
			vue += w;
			eau += w * mouille;
			float l = (v.g - 0.5) * parts[r].z * 1.1 + n * 0.75 + fin * 0.35;
			vec3 t = texelFetch(teintes, ivec2(0, r), 0).rgb;
			t = mix(t, texelFetch(teintes, ivec2(1, r), 0).rgb, smoothstep(0.02, 0.34, l) * 0.85);
			t = mix(t, texelFetch(teintes, ivec2(2, r), 0).rgb, smoothstep(0.02, 0.34, -l) * 0.85);
			float tache = nuage(c0 * 1.7 + float(r) * 11.0, 10u);
			t = mix(t, texelFetch(teintes, ivec2(3, r), 0).rgb, smoothstep(0.70 - parts[r].y, 0.80 - parts[r].y, tache) * 0.7);
			if (mouille > 0.5) {
				onde += t * w;
				po += w;
			} else {
				terre += t * w;
				pt += w;
			}
		}
	}
	large /= tout;
	eau_large /= max(large * tout, 0.001);
	// la peau : des fibres et des nuages, jamais un grain de pixel
	float peau = nuage(e * 0.012, 5u) * 0.6 + bruit(vec2(e.x * 0.02, e.y * 0.16), 6u) * 0.4;
	vec3 col = mix(fond.rgb, grain_sombre.rgb, smoothstep(0.45, 0.85, peau) * 0.45);
	col = mix(col, grain_clair.rgb, smoothstep(0.5, 0.1, peau) * 0.22);
	float pas = max(9.0, px * 0.9);
	float raie = abs(fract((p.x + p.y) / pas) - 0.5) * pas;
	float ou = smoothstep(0.02, 0.2, large + (bruit(c0 * 0.7, 6u) - 0.5) * 0.12);
	col = mix(col, hachure.rgb, (1.0 - smoothstep(0.7, 1.9, raie)) * ou * 0.75);
	if (vue > 0.001) {
		eau /= vue;
		vec3 sol = pt > 0.0 ? terre / pt : onde / max(po, 0.001);
		vec3 mer = po > 0.0 ? onde / po : sol;
		// l'eau pâlit contre la terre, une ride claire suit le rivage
		vec3 pale = mix(mer, vec3(0.86, 0.93, 0.95), 0.42);
		mer = mix(pale, mer, smoothstep(0.55, 0.97, eau_large));
		float ride = 1.0 - smoothstep(0.012, 0.035, abs(eau_large - 0.74 - fin * 0.05));
		mer = mix(mer, vec3(0.92, 0.96, 0.97), ride * 0.5 * smoothstep(0.42, 0.56, nuage(c0 * 0.6, 11u)));
		float bord = max(fwidth(eau), 0.0001);
		vec3 dedans = mix(sol, mer, smoothstep(-0.7, 0.7, (eau - 0.5) / bord));
		dedans = mix(dedans, encre_berge.rgb, (1.0 - smoothstep(0.6, 1.9, abs((eau - 0.5) / bord))) * 0.8 * step(0.001, po) * step(0.001, pt));
		float lisiere = max(fwidth(vue), 0.0001);
		float b = (vue - 0.5) / lisiere;
		dedans *= 1.0 - 0.18 * (1.0 - smoothstep(0.5, 0.95, vue));
		col = mix(col, dedans, smoothstep(-0.7, 0.7, b));
		col = mix(col, encre.rgb, (1.0 - smoothstep(0.7, 2.0, abs(b))) * 0.85);
	}
	COLOR = vec4(col, 1.0);
}
