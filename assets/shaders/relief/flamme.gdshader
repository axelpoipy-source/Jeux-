shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Une flamme souple, en tons fondus (rouge, orange, jaune), tournée vers la caméra.
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
uniform float force = 1.0;
uniform float graine = 0.0;
uniform float leche = 0.0;            // 1 : elle lèche ce qui brûle, son pied se fond dans la matière

varying flat float ici;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	ici = graine + fract(o.x * 1.37 + o.y * 2.11 + o.z * 0.73) * 7.0;       // chaque flamme danse à sa façon
	vec3 d = CAMERA_POSITION_WORLD - o;
	d.y = 0.0;
	d = normalize(d);
	vec3 x = vec3(d.z, 0.0, -d.x);
	float l = length(MODEL_MATRIX[0].xyz), h = length(MODEL_MATRIX[1].xyz);
	vec3 q = o + x * VERTEX.x * l + vec3(0.0, VERTEX.y * h, 0.0) + d * VERTEX.z;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0);
}

void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME + ici;
	float a = texture(bruit_monde, vec2(u.x * 0.10 + ici, u.y * 0.13 - t * 0.40)).r - 0.5;
	float b = texture(bruit_monde, vec2(u.x * 0.42 - ici, u.y * 0.24 - t * 0.62)).r - 0.5;
	float c0 = texture(bruit_monde, vec2(u.x * 0.95 + ici, u.y * 0.55 - t * 1.10)).r - 0.5;
	float x = u.x + (a * 0.9 + b * 0.35) * u.y;
	// des langues qui montent : la hauteur change d'un point à l'autre de la largeur
	float haut = 0.82 + b * 0.8 - abs(x) * 0.55;
	float w = 0.60 * pow(max(1.0 - u.y / max(haut, 0.05), 0.0), 0.62) * smoothstep(-0.06, 0.14, u.y);
	float d = (w - abs(x)) / 0.60 + c0 * 0.18 * u.y;
	float f1 = smoothstep(0.0, 0.16, d), f2 = smoothstep(0.10, 0.42, d), f3 = smoothstep(0.36, 0.80, d + 0.18 - u.y * 0.55);
	vec3 c = mix(vec3(1.25, 0.34, 0.03), vec3(2.2, 0.92, 0.10), f2);
	c = mix(c, vec3(3.0, 2.0, 0.75), f3);
	c = mix(c, mix(vec3(1.5, 0.42, 0.04), c, smoothstep(0.1, 0.5, u.y + c0 * 0.5)), leche);
	ALPHA = f1 * mix(0.75, 0.97, f2) * mix(1.0, smoothstep(0.02, 0.30, u.y + (b + c0) * 0.35 - abs(u.x) * 0.10), leche);
	ALBEDO = c * force;
}
