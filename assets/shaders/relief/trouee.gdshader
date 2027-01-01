shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Le soleil bas qui perce entre les feuilles : un faisceau posé sur le sol, tendu vers le soleil, tourné vers l'œil.
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
global uniform vec4 soleil_teinte : source_color;
uniform float force = 0.0;
uniform vec3 vers_soleil = vec3(0.3, 0.8, 0.5);
varying float hasard;
varying float pres;

void vertex() {
	hasard = INSTANCE_CUSTOM.x;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 s = normalize(vers_soleil);
	float t = VERTEX.y + 0.5;
	vec3 q = o + s * (t * mix(7.0, 12.0, INSTANCE_CUSTOM.y));
	vec3 x = normalize(cross(s, CAMERA_POSITION_WORLD - q));
	q += x * VERTEX.x * mix(0.7, 2.1, INSTANCE_CUSTOM.z) * mix(1.15, 0.7, t);
	pres = smoothstep(6.0, 13.0, distance(q, CAMERA_POSITION_WORLD)) * (1.0 - smoothstep(26.0, 34.0, distance(q, CAMERA_POSITION_WORLD)));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float d = pow(1.0 - smoothstep(0.0, 1.0, abs(x)), 1.5) * smoothstep(0.0, 0.22, y) * (1.0 - smoothstep(0.35, 1.0, y));
	float r = 0.55 + 0.7 * smoothstep(0.30, 0.70, texture(bruit_monde, vec2(x * 0.09 + hasard * 9.0, hasard * 5.0 + TIME * 0.006)).r);   // des brins de lumière, que le vent déplace
	float g = smoothstep(0.66, 0.74, texture(bruit_monde, vec2(x * 0.9 + hasard * 3.0, y * 4.0 + TIME * 0.010) * 1.7).r) * 0.25;             // la poussière qui y danse
	ALBEDO = soleil_teinte.rgb * (r + g);
	ALPHA = d * pres * force * 0.45;
	FOG = vec4(0.0);
}
