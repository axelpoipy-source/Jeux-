shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Les montagnes de l'horizon : elles bleuissent avec la distance sans se dissoudre dans la brume du sol.
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
global uniform vec4 ciel_bas : source_color;
varying float bas;
void vertex() { bas = VERTEX.y; }
void fragment() {
	vec3 air = mix(ciel_bas.rgb, ciel_haut.rgb, 0.35);
	float d = clamp(length(VERTEX) / 520.0, 0.0, 1.0);
	float k = clamp(d * 0.58 + (1.0 - smoothstep(0.0, 70.0, bas)) * 0.16, 0.0, 0.80);
	ALBEDO = COLOR.rgb * (1.0 - k);
	EMISSION = air * k * 0.85;
	creux = 1.0;
	reflet = 0.0;
	ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, 1.0); }
