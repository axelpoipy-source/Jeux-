shader_type spatial;
render_mode cull_disabled, shadows_disabled, fog_disabled;      // sans la brume : sinon il se perd dans le ciel
// Un oiseau vu de loin, dans un vol (scripts/vue3d/vols_3d.gd) : il bat des ailes, puis plane un instant.
// UV.x : distance au corps le long de l'aile ; UV.y : 1 sous le ventre. INSTANCE_CUSTOM : instant de départ, clarté, entrain.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
uniform vec3 dos : source_color = vec3(0.3);
uniform vec3 ventre : source_color = vec3(0.6);
uniform float battements = 6.0;            // par seconde
uniform float plane = 0.3;                 // part du temps les ailes étendues
uniform float horloge = 0.0;
varying float aile;
varying float clarte;

void vertex() {
	float t = horloge * mix(0.85, 1.15, INSTANCE_CUSTOM.z) + INSTANCE_CUSTOM.x * 20.0;
	float glisse = smoothstep(1.0 - plane - 0.12, 1.0 - plane + 0.12, fract(t * 0.23 + INSTANCE_CUSTOM.x * 7.0));
	float bat = mix(sin(t * battements * 6.2831), 0.18, glisse);
	float bout = mix(sin(t * battements * 6.2831 - 0.9), 0.10, glisse);
	aile = UV.x;
	VERTEX.y += abs(VERTEX.x) * (bat * 0.55 + bout * 0.5 * smoothstep(0.35, 1.0, UV.x));
	VERTEX.x *= 1.0 - 0.18 * abs(bat) * UV.x;
	VERTEX.y -= bat * 0.05;
	clarte = mix(0.82, 1.15, INSTANCE_CUSTOM.y);
}

void fragment() {
	vec3 c = mix(dos, ventre, UV.y);
	ALBEDO = mix(c, c * 0.35, smoothstep(0.62, 0.95, aile)) * clarte;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.9;
	reflet = 0.05;
	creux = 1.0;
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
}
