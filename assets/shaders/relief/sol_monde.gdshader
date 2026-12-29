shader_type spatial;
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/sol.gdshaderinc"
// Le sol du monde. COLOR.rgb : matière du sol en ce point ; COLOR.a : part mouillée (rive) ; UV.x : part d'herbe.
varying vec3 monde;

void vertex() { monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = monde.xz;
	float a = texture(bruit_monde, p * 0.011).r;
	float b = texture(bruit_monde, p * 0.16).r;
	float f = texture(bruit_monde, p * 0.8).r;
	vec3 c = COLOR.rgb;
	c *= mix(0.86 + 0.28 * a, 0.80 + 0.40 * a, UV.x) * (0.88 + 0.24 * mix(f, b, 0.5));
	c = mix(c, c * vec3(1.18, 1.08, 0.80), smoothstep(0.5, 0.75, b) * 0.5 * UV.x);
	c *= mix(1.0, 0.55, smoothstep(0.45, 0.7, COLOR.a + (b - 0.5) * 0.2));
	ALBEDO = c;
	float h0 = texture(bruit_monde, p * 0.55).r;
	vec2 g = vec2(texture(bruit_monde, (p + vec2(0.06, 0.0)) * 0.55).r, texture(bruit_monde, (p + vec2(0.0, 0.06)) * 0.55).r) - h0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-g.x, 0.0, -g.y, 0.0)).xyz * 1.3);
	ROUGHNESS = 0.95;
	creux = 1.0;
	reflet = smoothstep(0.5, 0.75, COLOR.a) * 0.6;
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet);
}
