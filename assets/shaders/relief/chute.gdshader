shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Une chute d'eau : des filets qui tombent de plus en plus vite, blancs d'écume au pied.
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
varying vec3 ici;

void vertex() {
	ici = VERTEX;
}

void fragment() {
	float bas = clamp(1.0 - ici.y / 4.6, 0.0, 1.0);
	float v = ici.y * (0.16 - 0.05 * bas) + TIME * 0.62;
	float a = texture(bruit_monde, vec2(ici.x * 0.55, v)).r;
	float b = texture(bruit_monde, vec2(ici.x * 1.40 + 0.3, v * 1.7)).r;
	float ecume = smoothstep(0.42, 0.66, a * 0.6 + b * 0.4 + bas * bas * 0.22);
	ALBEDO = mix(vec3(0.10, 0.30, 0.36), vec3(0.88, 0.96, 0.97), ecume);
	ROUGHNESS = mix(0.08, 0.6, ecume);
	EMISSION = vec3(0.10, 0.14, 0.15) * ecume;
	float bord = smoothstep(0.62, 0.40, abs(ici.x) / (0.95 + bas * 0.4) + (b - 0.5) * 0.35);
	ALPHA = clamp(bord * (0.80 + 0.2 * ecume), 0.0, 1.0);
}
