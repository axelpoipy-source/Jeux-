shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
// Le brouillard de guerre en 3D (scripts/vue3d/bataille_3d.gd) : posé sur l'image entière, il retrouve où se tient chaque
// chose vue et la couvre selon ce que voient nos hommes. Mêmes cartes que le jeu à plat (scripts/brouillard.gd).
uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
uniform sampler2D vu_avant : filter_linear, repeat_disable;
uniform sampler2D vu_apres : filter_linear, repeat_disable;
uniform sampler2D connu_avant : filter_linear, repeat_disable;
uniform sampler2D connu_apres : filter_linear, repeat_disable;
uniform vec4 zone = vec4(0.0, 0.0, 1.0, 1.0);   // en unités du monde
uniform vec2 origine = vec2(0.0);
uniform float mele = 1.0;
uniform float force = 1.0;
uniform float noir = 0.95;
uniform float pale = 0.45;
uniform vec4 ombre : source_color = vec4(0.05, 0.06, 0.10, 1.0);
uniform vec4 nappe : source_color = vec4(0.12, 0.14, 0.22, 1.0);

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

float doux(sampler2D t, vec2 uv, vec2 r) {
	return (texture(t, uv).r * 2.0 + texture(t, uv + r).r + texture(t, uv - r).r + texture(t, uv + vec2(r.x, -r.y)).r + texture(t, uv - vec2(r.x, -r.y)).r) / 6.0;
}

void fragment() {
	float d = texture(profondeur, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
	vec3 v = w.xyz / w.w;
	float loin = length(v);
	vec3 m = (INV_VIEW_MATRIX * vec4(v, 1.0)).xyz;
	vec2 a = texture(bruit_monde, m.xz * 0.045 + vec2(TIME * 0.010, 0.0)).rg - 0.5;
	vec2 p = m.xz * 16.0 + origine + a * 34.0;
	vec2 uv = (p - zone.xy) / zone.zw;
	vec2 r = 12.0 / zone.zw;
	float vu = smoothstep(0.15, 0.85, mix(doux(vu_avant, uv, r), doux(vu_apres, uv, r), mele));
	float connu = smoothstep(0.15, 0.85, mix(doux(connu_avant, uv, r), doux(connu_apres, uv, r), mele));
	float volute = texture(bruit_monde, m.xz * 0.030 + vec2(TIME * 0.006, TIME * 0.003)).r * 0.6 + texture(bruit_monde, m.xz * 0.11 - vec2(TIME * 0.012, 0.0)).r * 0.4;
	volute = smoothstep(0.30, 0.72, volute);
	float al = mix(noir, pale * (0.80 + 0.40 * volute), connu) * (1.0 - vu);
	// le ciel et les lointains, hors du champ de bataille, gardent leur jour
	vec2 dehors = max(abs(uv - 0.5) - 0.5, vec2(0.0)) * zone.zw;
	al *= 1.0 - smoothstep(200.0, 900.0, length(dehors));
	al *= 1.0 - smoothstep(150.0, 260.0, loin);
	ALBEDO = mix(ombre.rgb, nappe.rgb, volute * 0.8);
	ALPHA = al * force;
}
