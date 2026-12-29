shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Vapeur ou fumée : un voile qui monte, s'étale et se défait. Tourné vers la caméra.
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
uniform vec4 teinte : source_color = vec4(0.95, 0.97, 1.0, 1.0);
uniform float force = 0.5;
uniform float graine = 0.0;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 d = CAMERA_POSITION_WORLD - o;
	d.y = 0.0;
	d = normalize(d);
	vec3 x = vec3(d.z, 0.0, -d.x);
	vec3 q = o + x * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0);
}

void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME * 0.12 + graine;
	float a = texture(bruit_monde, vec2(u.x * 0.16 + graine, u.y * 0.20 - t)).r;
	float b = texture(bruit_monde, vec2(u.x * 0.42 - graine, u.y * 0.46 - t * 1.9)).r;
	float x = u.x + (a - 0.5) * 0.9 * u.y;
	float large = 0.26 + 0.55 * u.y;
	float d = smoothstep(large, large * 0.15, abs(x)) * smoothstep(1.0, 0.45, u.y) * smoothstep(0.0, 0.12, u.y);
	ALBEDO = teinte.rgb * (0.82 + 0.25 * b);
	ALPHA = d * smoothstep(0.28, 0.72, a * 0.55 + b * 0.45) * force * teinte.a;
}
