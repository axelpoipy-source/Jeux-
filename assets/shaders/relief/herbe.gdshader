shader_type spatial;
render_mode cull_disabled;
// La couleur du sol au pied arrive par INSTANCE_CUSTOM (dans le jeu) ; sans elle, c'est la prairie du banc d'essai.
// Touffes d'herbe : elles prennent la couleur du sol à leur pied, s'éclaircissent à la pointe et ploient sous le vent.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/sol.gdshaderinc"

global uniform float souffle;              // 1 : brise ; plus : grand vent
uniform bool teinte_recue = false;
uniform float portee = 34.0;       // au-delà, l'herbe s'enfonce et le sol prend le relais
varying vec3 fond;
varying float haut;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loin = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	VERTEX.y *= 1.0 - smoothstep(portee * 0.7, portee, loin);
	float v = texture(bruit_monde, q.xz * 0.012 + vec2(TIME * 0.03, TIME * 0.012)).r;
	float ploie = (v - 0.35) * 0.55 + sin(TIME * 2.4 + q.x * 1.7 + q.z) * 0.05;
	ploie = ploie * (0.4 + 0.6 * souffle) + (souffle - 1.0) * 0.28;
	VERTEX.x += ploie * UV.y * 0.55;
	VERTEX.z += ploie * UV.y * 0.25;
	fond = teinte_recue ? INSTANCE_CUSTOM.rgb : prairie(o.xz);
	haut = UV.y;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
}

void fragment() {
	// chaque brin a sa teinte et une nervure : on les distingue les uns des autres
	vec3 pointe = fond * mix(vec3(0.95, 1.06, 0.86), vec3(1.85, 1.68, 1.12), COLOR.g);
	ALBEDO = mix(fond * 0.42, pointe, smoothstep(0.0, 0.75, haut)) * mix(0.84, 1.12, step(0.5, UV.x));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.7;
	creux = mix(0.55, 1.0, smoothstep(0.0, 0.6, haut));
	AO = creux;
	reflet = 0.35 * haut;
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	float dos = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 4.0) * 0.8;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * vec3(1.0, 1.0, 0.4) * dos * creux / PI;
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet) * 0.5;
}
