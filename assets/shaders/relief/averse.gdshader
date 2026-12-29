shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Pluie et neige : chaque goutte ou flocon tourne sans fin dans une boîte autour de la vue. Rien ne se calcule hors d'ici.
global uniform vec4 ciel_bas : source_color;
global uniform float nuit;
uniform vec3 centre = vec3(0.0);          // milieu de la boîte
uniform vec3 boite = vec3(26.0, 14.0, 26.0);
uniform vec3 chute = vec3(0.0);           // chemin parcouru depuis le début de l'averse
uniform vec3 sens = vec3(0.0, -1.0, 0.0);
uniform vec2 taille = vec2(0.010, 0.55);  // demi-largeur, longueur (m)
uniform float force = 0.4;
uniform bool neige = false;
uniform float flash = 0.0;
varying float pale;

float tire(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float n = float(INSTANCE_ID) + 1.0;
	vec3 r = vec3(tire(n), tire(n + 0.37), tire(n + 0.71));
	float vif = 0.8 + 0.4 * tire(n + 0.13);
	vec3 p = r * boite + chute * vif;
	if (neige) {
		p.x += sin(TIME * (0.5 + r.y) + r.z * 40.0) * 0.35;
		p.z += cos(TIME * (0.4 + r.x) + r.y * 40.0) * 0.30;
	}
	vec3 ici = mod(p - centre + boite * 0.5, boite) - boite * 0.5;
	vec3 monde = centre + ici;
	vec3 vers = CAMERA_POSITION_WORLD - monde;
	float loin = length(vers);
	vers /= max(loin, 0.001);
	vec3 q;
	if (neige) {
		vec3 x = INV_VIEW_MATRIX[0].xyz;
		vec3 y = INV_VIEW_MATRIX[1].xyz;
		q = monde + (x * VERTEX.x + y * (VERTEX.y - 0.5) * 2.0) * taille.x * (0.6 + 0.9 * r.x);
	} else {
		vec3 x = normalize(cross(sens, vers));
		q = monde + x * VERTEX.x * taille.x * (0.75 + loin * 0.055) - sens * VERTEX.y * taille.y * (0.6 + 0.8 * r.z);
	}
	vec3 bord = abs(ici) / (boite * 0.5);
	pale = (1.0 - smoothstep(0.75, 1.0, max(bord.x, max(bord.y, bord.z)))) * smoothstep(1.2, 5.0, loin);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float a = neige ? smoothstep(1.0, 0.25, length(u)) : (1.0 - u.x * u.x) * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.75, UV.y);
	ALBEDO = mix(ciel_bas.rgb * 0.7 + 0.32, vec3(1.0), neige ? 0.55 : 0.10) * mix(1.0, 0.55, nuit) + flash * 0.5;
	ALPHA = a * pale * force;
}
