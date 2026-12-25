shader_type canvas_item;
render_mode unshaded;
// Le brouillard de guerre (scripts/voile_de_guerre.gd). avant, apres : rouge, sous nos yeux ; vert, déjà vu. Une case vaut
// plusieurs pas : ses bords s'arrondissent et s'effilochent, au pixel fin (une demi-unité du monde).

uniform sampler2D avant : filter_linear, repeat_disable;
uniform sampler2D apres : filter_linear, repeat_disable;
uniform vec4 zone = vec4(0.0, 0.0, 1.0, 1.0);
uniform float mele = 1.0;
uniform float force = 1.0;
uniform float noir = 0.9;
uniform float pale = 0.45;
uniform vec4 ombre : source_color;
uniform vec4 nappe : source_color;

varying vec2 lieu;

float alea(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float bruit(vec2 p) {
	vec2 b = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - b);
	return mix(mix(alea(b), alea(b + vec2(1.0, 0.0)), f.x), mix(alea(b + vec2(0.0, 1.0)), alea(b + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	lieu = VERTEX;
}

void fragment() {
	vec2 p = (floor(lieu * 2.0) + 0.5) / 2.0;
	vec2 q = p + (vec2(bruit(p / 13.0), bruit(p / 13.0 + 40.0)) - 0.5) * 26.0;
	vec2 uv = (q - zone.xy) / zone.zw;
	vec2 v = mix(texture(avant, uv).rg, texture(apres, uv).rg, mele);
	float vu = smoothstep(0.25, 0.75, v.r);
	float connu = smoothstep(0.25, 0.75, v.g);
	float a = mix(noir, pale, connu) * (1.0 - vu);
	float volute = bruit(p / 46.0 + vec2(TIME * 0.05, TIME * 0.02)) * 0.65 + bruit(p / 17.0 - vec2(TIME * 0.04, 0.0)) * 0.35;
	volute = floor(volute * 6.0) / 6.0;
	COLOR = vec4(mix(ombre.rgb, nappe.rgb, volute * 0.7), floor(a * 14.0 + 0.5) / 14.0 * force);
}
