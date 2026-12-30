shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Une bouffée de fumée, de poussière ou d'embrun : une boule floue rongée par le bruit, claire dessus, sombre dessous.
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
uniform float clair = 1.0;
uniform float plein = 0.35;               // part du rayon qui reste pleine
varying float g;
global uniform float nuit;

void vertex() {
	g = fract(float(INSTANCE_ID) * 0.6180339);
	mat4 m = MODEL_MATRIX;
	vec3 e = vec3(length(m[0].xyz), length(m[1].xyz), length(m[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * e.x, INV_VIEW_MATRIX[1] * e.y, INV_VIEW_MATRIX[2] * e.z, m[3]);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float a = texture(bruit_monde, u * 0.13 + vec2(g * 7.3, g * 3.1 - TIME * 0.02)).r;
	float b = texture(bruit_monde, u * 0.34 + vec2(g * 2.7, g * 9.1)).r;
	float r = length(u) + (a - 0.5) * 0.75 + (b - 0.5) * 0.35;
	float d = 1.0 - smoothstep(plein, 0.92, r);
	d *= 1.0 - smoothstep(0.80, 1.0, length(u));
	ALBEDO = COLOR.rgb * mix(0.72, 1.12, clamp(0.5 - u.y * 0.5 + (b - 0.5) * 0.5, 0.0, 1.0)) * mix(1.0, 0.26, nuit) * clair;
	ALPHA = d * COLOR.a;
}
