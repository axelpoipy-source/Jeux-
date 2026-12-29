shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// L'éclair : un trait brisé, blanc au cœur, bleuté autour.
uniform float force = 1.0;

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	ALBEDO = mix(vec3(0.35, 0.45, 1.0), vec3(1.0), smoothstep(0.35, 0.05, x)) * 2.2;
	ALPHA = (smoothstep(0.30, 0.05, x) + 0.30 * pow(1.0 - x, 2.0)) * force * COLOR.r;
}
