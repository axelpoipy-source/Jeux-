shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Un faisceau de jour dans une grotte, et la poussière qui y danse. Tourné vers la caméra.
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
uniform float force = 0.3;
uniform float graine = 0.0;
uniform float penche = 0.0;
uniform float jour = 1.0;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 d = CAMERA_POSITION_WORLD - o;
	d.y = 0.0;
	d = normalize(d);
	vec3 x = vec3(d.z, 0.0, -d.x);
	vec3 q = o + x * (VERTEX.x * length(MODEL_MATRIX[0].xyz) * mix(1.0, 0.62, VERTEX.y) + penche * 6.0 * VERTEX.y) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float d = smoothstep(1.0, 0.15, abs(x)) * smoothstep(0.0, 0.18, y) * smoothstep(1.0, 0.55, y);
	float r = 0.65 + 0.7 * texture(bruit_monde, vec2(x * 0.35 + graine, TIME * 0.004)).r;
	vec2 p = vec2(x * 1.1 + graine, y * 2.2 + TIME * 0.012);
	float g = smoothstep(0.80, 0.90, texture(bruit_monde, p * 1.9).r) * 0.7;
	ALBEDO = vec3(0.74, 0.86, 1.0) * (r + g) * jour * jour;
	ALPHA = d * force;
}
