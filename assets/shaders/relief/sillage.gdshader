shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// L'écume d'un navire : le liseré contre sa coque, les deux moustaches de la proue, la traînée qui s'efface derrière.
// La proue est en haut de la nappe (UV.y = 0 au bout de +z).
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
uniform vec2 coque = vec2(0.35, 0.47);    // demi-largeur de la coque et sa longueur, en part de la nappe
uniform float force = 0.5;                // 0,25 à l'ancre, 1 à pleine allure

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float s = 1.0 - UV.y;                  // 0 à la proue, 1 au bout de la traînée
	float n = texture(bruit_monde, vec2(UV.x * 1.3, s * 2.4 - TIME * 0.10 * force)).r;
	float m = texture(bruit_monde, vec2(UV.x * 4.1, s * 7.3 - TIME * 0.24 * force)).r;
	float t = clamp((s - 0.02) / coque.y, 0.0, 1.0);
	float flanc = coque.x * pow(max(sin(3.14159 * clamp(t * 0.93 + 0.04, 0.0, 1.0)), 0.0), 0.55);
	float bord = exp(-pow((x - flanc) / 0.035, 2.0)) * step(s, coque.y + 0.02);
	float v = coque.x * 0.45 + s * 0.50;    // les moustaches s'écartent
	float mous = exp(-pow((x - v) / (0.022 + s * 0.035), 2.0)) * smoothstep(1.0, 0.15, s) * smoothstep(0.0, 0.08, s);
	float derr = smoothstep(coque.y * 0.92, coque.y * 1.05, s) * smoothstep(1.0, 0.45, s) * smoothstep(coque.x * (0.85 + s * 0.5), coque.x * 0.1, x);
	float va = smoothstep(0.25, 0.9, force);
	float a = bord * (0.45 + 0.5 * force) + (mous * 0.8 + derr * 0.6) * va;
	a *= smoothstep(0.42, 0.62, n * 0.45 + m * 0.55 + a * 0.14);
	ALBEDO = vec3(0.93, 0.97, 0.98);
	ALPHA = clamp(a, 0.0, 0.92);
}
