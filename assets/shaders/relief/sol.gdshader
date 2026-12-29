shader_type spatial;
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/sol.gdshaderinc"
// COLOR.r : terre nue ; COLOR.g : rive mouillée ; COLOR.a : ombre du creux.
varying vec3 monde;

void vertex() { monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = monde.xz;
	float b = texture(bruit_monde, p * 0.16).r;
	float f = texture(bruit_monde, p * 0.8).r;
	vec3 c = mix(prairie(p), terre(p), smoothstep(0.35, 0.62, COLOR.r + (b - 0.5) * 0.45 + (f - 0.5) * 0.12));
	vec3 sable = lin(vec3(0.70, 0.60, 0.44)) * (0.92 + 0.16 * f);
	c = mix(c, sable, smoothstep(0.25, 0.55, COLOR.g + (b - 0.5) * 0.3));
	c *= mix(1.0, 0.55, smoothstep(0.62, 0.8, COLOR.g));
	ALBEDO = c;
	// relief peint : la lumière accroche les mottes
	vec2 e = vec2(0.06, 0.0);
	float h0 = texture(bruit_monde, p * 0.55).r;
	vec2 g = vec2(texture(bruit_monde, (p + e.xy) * 0.55).r, texture(bruit_monde, (p + e.yx) * 0.55).r) - h0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-g.x, 0.0, -g.y, 0.0)).xyz * 1.3);
	ROUGHNESS = 0.95;
	creux = COLOR.a;
	AO = COLOR.a;
	reflet = smoothstep(0.62, 0.8, COLOR.g) * 0.6;
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet);
}
