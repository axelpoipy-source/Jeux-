shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
// Les petites choses qui volent quand on travaille : éclats, copeaux, feuilles, gouttes, poussière, étincelles.
// Une seule nappe d'instances. INSTANCE_CUSTOM : forme, hasard, part de vie écoulée, tour (radians).
varying vec4 perso;
varying vec4 teinte;

void vertex() {
	perso = INSTANCE_CUSTOM;
	teinte = COLOR;
	float c = cos(perso.w), s = sin(perso.w);
	float taille = length(MODEL_MATRIX[0].xyz);
	vec2 p = VERTEX.xy;
	p.x *= perso.x < 1.5 ? 0.35 + 0.65 * abs(cos(perso.w * 1.7 + perso.y * 9.0)) : 1.0;   // il se retourne en volant
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y) * taille;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), MODEL_MATRIX[3]);
	vec3 vue = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + vec3(p, 0.0);
	VERTEX = vue;
	POSITION = PROJECTION_MATRIX * vec4(vue, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.5));
}

float bruit(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(0.0, 57.0, 1.0, 58.0) + dot(i, vec2(1.0, 57.0))) * 43758.5453);
	return mix(mix(h.x, h.z, f.x), mix(h.y, h.w, f.x), f.y);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float h = perso.y;
	float a;
	vec3 c = teinte.rgb;
	if (perso.x < 0.5) {                                     // éclat : un polygone irrégulier, une face claire
		float an = atan(u.y, u.x);
		float cote = 5.0;
		float k = 6.2832 / cote;
		float e = floor(an / k + h) + 0.5 - h;
		float r = cos(an - e * k) * length(u * vec2(0.75 + h * 0.4, 1.35 - h * 0.3)) / 0.62;
		a = 1.0 - smoothstep(1.0 - fwidth(r) * 1.5, 1.0, r);
		c *= 0.72 + 0.62 * step(0.0, u.x * 0.6 + u.y + h - 0.5);
	} else if (perso.x < 1.5) {                              // feuille : son limbe et sa nervure
		float t = u.x * 0.5 + 0.5;
		float l = 0.62 * pow(sin(3.1416 * pow(t, 0.8)), 0.8);
		float d = abs(u.y) / max(l, 0.001);
		a = 1.0 - smoothstep(1.0 - fwidth(d) * 1.5, 1.0, d);
		c *= 0.82 + 0.3 * step(0.0, u.y) + 0.35 * smoothstep(0.07, 0.0, abs(u.y));
	} else if (perso.x < 2.5) {                              // goutte : une perle au reflet clair
		float r = length(u);
		a = (1.0 - smoothstep(0.9 - fwidth(r), 0.95, r)) * (0.45 + 0.4 * r * r);
		float eclat = smoothstep(0.42, 0.0, length(u - vec2(-0.3, -0.35)));
		c = mix(c, vec3(1.0), 0.25 + 0.75 * eclat);
		a = max(a, eclat);
	} else if (perso.x < 3.5) {                              // poussière ou souffle : une bouffée douce
		float r = length(u);
		float n = bruit(u * 1.8 + h * 31.0) * 0.6 + bruit(u * 4.1 - h * 17.0) * 0.4;
		a = smoothstep(1.0, 0.1, r + (n - 0.5) * 0.7) * 0.34;
		c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))), 0.55) * 0.75;
	} else {                                                 // étincelle : un cœur vif et son halo
		float r = length(u);
		a = smoothstep(0.3, 0.12, r) + 0.45 * pow(max(0.0, 1.0 - r), 2.5);
		EMISSION = c * 3.2 * mix(1.0, 1.8, smoothstep(0.3, 0.0, r));
		c = vec3(0.0);
	}
	ALBEDO = c;
	ROUGHNESS = 0.8;
	ALPHA = clamp(a, 0.0, 1.0) * teinte.a;
}
