shader_type spatial;
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/sol.gdshaderinc"
// Le sol du monde. COLOR.rgb : matière du sol en ce point ; COLOR.a : part mouillée (rive) ; UV.x : part d'herbe.
varying vec3 monde;
varying vec3 debout;

void vertex() { debout = NORMAL; monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = monde.xz;
	float a = texture(bruit_monde, p * 0.011).r;
	float b = texture(bruit_monde, p * 0.16).r;
	float f = texture(bruit_monde, p * 0.8).r;
	vec3 c = lin(COLOR.rgb);
	c *= mix(0.86 + 0.28 * a, 0.80 + 0.40 * a, UV.x) * (0.88 + 0.24 * mix(f, b, 0.5));
	float raide = smoothstep(0.80, 0.60, normalize(debout).y);                        // la paroi : des bancs de roche
	if (raide > 0.0) {
		float s = grain(monde * vec3(0.35, 1.6, 0.35), normalize(debout), 0.45);
		float r = grain(monde, normalize(debout), 0.5);
		c = mix(c, c * (0.45 + 1.1 * (0.55 * s + 0.45 * r)), raide);
	}
	c = mix(c, c * vec3(1.18, 1.08, 0.80), smoothstep(0.5, 0.75, b) * 0.5 * UV.x);
	c *= mix(1.0, 0.55, smoothstep(0.45, 0.7, COLOR.a + (b - 0.5) * 0.2));
	c = mix(c, c * vec3(1.06, 0.95, 0.72), saison.x * 0.7 * UV.x * (1.0 - UV.y));       // l'herbe jaunit
	c *= 1.0 - 0.35 * saison.w;
	float ng = saison.z * (1.0 - UV.y) * (1.0 - smoothstep(0.35, 0.7, COLOR.a));
	c = mix(c, vec3(0.80, 0.87, 0.95) * (0.93 + 0.07 * b), smoothstep(0.30, 0.55, ng * 0.95 - (b - 0.5) * 0.7));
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
