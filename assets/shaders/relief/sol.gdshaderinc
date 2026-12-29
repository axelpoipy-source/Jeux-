// Couleur du sol en un point du monde, partagée par le sol et par l'herbe qui y pousse (elle s'y fond).
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;

vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }

vec3 prairie(vec2 p) {
	float a = texture(bruit_monde, p * 0.011).r;
	float b = texture(bruit_monde, p * 0.047 + 0.3).r;
	float c = texture(bruit_monde, p * 0.21 + 0.7).r;
	vec3 x = mix(lin(vec3(0.35, 0.46, 0.25)), lin(vec3(0.53, 0.60, 0.32)), smoothstep(0.32, 0.66, a));
	x = mix(x, lin(vec3(0.68, 0.67, 0.42)), smoothstep(0.52, 0.78, b) * 0.6);
	return x * (0.82 + 0.36 * c);
}

vec3 terre(vec2 p) {
	float a = texture(bruit_monde, p * 0.05).r;
	float b = texture(bruit_monde, p * 0.31 + 0.2).r;
	return mix(lin(vec3(0.56, 0.49, 0.40)), lin(vec3(0.72, 0.64, 0.52)), smoothstep(0.3, 0.7, a * 0.6 + b * 0.4)) * (0.9 + 0.2 * b);
}
