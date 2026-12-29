shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Une goutte qui s'écrase : un rond qui s'ouvre et s'efface, et sa petite gerbe. Naissance dans INSTANCE_CUSTOM.x.
global uniform vec4 ciel_bas : source_color;
global uniform float nuit;
uniform float instant = 0.0;
uniform float force = 0.6;
varying float vie;

void vertex() {
	vie = clamp((instant - INSTANCE_CUSTOM.x) / INSTANCE_CUSTOM.y, 0.0, 1.0);
	if (COLOR.r > 0.5) {                       // la gerbe se tient debout
		VERTEX.y *= 0.5 + 1.5 * sin(vie * 3.14);
	} else {
		VERTEX.xz *= 0.25 + vie;
	}
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float r = length(u);
	float a;
	if (COLOR.r > 0.5) {
		float e = abs(abs(u.x) - (0.15 + 0.6 * (1.0 - UV.y)));
		a = smoothstep(0.22, 0.0, e) * smoothstep(0.0, 0.4, 1.0 - UV.y) * smoothstep(1.0, 0.6, 1.0 - UV.y);
	} else {
		a = smoothstep(0.18, 0.0, abs(r - 0.8));
	}
	ALBEDO = (ciel_bas.rgb * 0.7 + 0.35) * mix(1.0, 0.5, nuit);
	ALPHA = a * (1.0 - vie) * force * step(0.001, vie);
}
