shader_type spatial;
render_mode cull_back;
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/saison.gdshaderinc"
// La pierre des grottes, sol et parois (scripts/vue3d/galerie_3d.gd). UV.x : part mouillée ; UV.y : hauteur sur la
// paroi (0 : le sol) ; COLOR.a : ombre au pied. Ce qui se dresse entre l'oeil et le personnage s'efface au-dessus de sa vue.
uniform sampler2D roche_peinte : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terre_peinte : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 monde;
varying vec3 debout;

vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() { debout = NORMAL; monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	bool mur = UV.y > 0.0;
	float bout = 1.0;
	if (mur) {
		vec3 v = oeil_vu - heros_vu;
		float d = dot(monde.xz - heros_vu.xz, normalize(v.xz));
		float vue = heros_vu.y - 0.9 + max(d, 0.0) * v.y / max(length(v.xz), 0.1) * 0.92;
		if (d > 0.35 && monde.y > vue) { discard; }
		bout = d > 0.35 ? smoothstep(0.0, 0.5, vue - monde.y) : 1.0;
	}
	vec3 n = normalize(debout);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = monde;
	float r = texture(roche_peinte, vec2(p.z, -p.y) * 0.34).r * w.x + texture(roche_peinte, vec2(p.x, -p.y) * 0.34).r * w.z + texture(roche_peinte, p.xz * 0.34).r * w.y;
	float g = texture(roche_peinte, vec2(p.x + p.z, p.y * 1.7) * 0.09).r;
	float a = texture(bruit_monde, p.xz * 0.05 + p.y * 0.03).r;
	float b = texture(bruit_monde, p.xz * 0.23 + p.y * 0.11).r;
	vec3 c = mix(lin(vec3(0.68, 0.65, 0.60)), lin(vec3(0.75, 0.70, 0.62)), smoothstep(0.25, 0.75, a));
	c = mix(c, lin(vec3(0.70, 0.56, 0.42)), smoothstep(0.55, 0.75, b) * 0.20);                 // des coulures de fer
	if (mur) {
		c *= (0.30 + 1.35 * r) * (0.62 + 0.76 * g);
		c = mix(c, lin(vec3(0.80, 0.76, 0.68)) * (0.5 + r), smoothstep(0.60, 0.78, texture(bruit_monde, vec2(p.x + p.z, p.y * 0.12) * 0.35).r) * 0.35);   // la calcite coule
	} else {
		float t = texture(terre_peinte, p.xz * 0.30).r;
		c *= mix(vec3(0.97, 0.88, 0.78) * (0.84 + 0.55 * t), vec3(0.68 + 0.80 * r), smoothstep(0.25, 0.80, b));
		c *= mix(1.0, 0.45, COLOR.a);
	}
	c *= mix(1.0, 0.42, UV.x);
	float noir = 1.0 - smoothstep(0.42, 0.97, UV.y);
	ALBEDO = c * noir * mix(0.25, 1.0, bout);
	AO = noir;
	AO_LIGHT_AFFECT = 1.0;
	float e = 0.02;
	vec2 gr = vec2(texture(roche_peinte, (p.xz + vec2(e, 0.0) + p.y) * 0.34).r, texture(roche_peinte, (p.xz + vec2(0.0, e) + p.y) * 0.34).r) - texture(roche_peinte, (p.xz + p.y) * 0.34).r;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-gr.x, 0.0, -gr.y, 0.0)).xyz * 1.1);
	ROUGHNESS = 0.9;
	creux = noir;
	reflet = 0.18 + 0.5 * UV.x + 0.25 * smoothstep(0.55, 0.8, b);
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet) * creux;
}
