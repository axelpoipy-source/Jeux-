// Les vagues de la mer (Axel, 02/01/2027), partagées par l'eau et par le sable qu'elles mouillent. Tout se lit sur la
// distance à la ligne d'eau (d, en mètres, positive vers le large) : une crête avance vers la plage, se dresse, se brise,
// puis monte en nappe sur le sable et se retire. scripts/vue3d/houle_3d.gd refait le même calcul pour ce qui flotte :
// toute retouche ici se fait aussi là-bas. À inclure après la déclaration de bruit_monde.
global uniform vec2 houle;              // x : secondes ; y : force (1 par temps calme, plus sous l'orage)
const float VAGUE_S = 6.5;

// Une vague n'arrive pas partout en même temps : son retard le long de la côte, en vagues.
float retard(vec2 p) {
	return 0.50 * sin(p.x * 0.047 + p.y * 0.019 + 0.8) + 0.38 * sin(p.y * 0.061 - p.x * 0.031 + 2.1);
}

float cycle(vec2 p) { return houle.x / VAGUE_S + retard(p); }

// Chaque vague a sa taille, qui varie le long de sa crête.
float ampleur(float k, vec2 p) { return 0.70 + 0.30 * sin(k * 2.4 + p.x * 0.11 + p.y * 0.083); }

// x : hauteur de la vague (m) ; y : ce qui s'est écoulé depuis la crête (0 à 1, près de 1 juste devant elle) ; z : son rang.
vec3 vague_mer(vec2 p, float d) {
	float u = cycle(p) + 2.6 * log(1.0 + max(d, 0.0) / 22.0);
	float f = fract(u), k = floor(u + 0.5);
	float front = mix(0.17, 0.44, smoothstep(8.0, 26.0, d));
	float s = max(f < 0.5 ? 1.0 - f / 0.56 : 1.0 - (1.0 - f) / front, 0.0);
	s = mix(s * s, s * s * (3.0 - 2.0 * s), smoothstep(8.0, 20.0, d));
	float b = (d - 8.0) / 5.5;
	float haut = (0.17 + 0.38 * exp(-b * b)) * smoothstep(0.0, 5.0, d) * (1.0 - 0.45 * smoothstep(40.0, 90.0, d));
	return vec3(s * haut * ampleur(k, p) * houle.y, f, k);
}

float portee(float k, vec2 p) { return (1.3 + 2.9 * (ampleur(k, p) - 0.4) / 0.6) * (0.75 + 0.25 * houle.y); }

// La nappe sur le sable : x, jusqu'où elle monte en ce moment (m depuis la ligne d'eau, vers la terre) ; y, jusqu'où le
// sable est encore mouillé ; z, où elle en est (0 elle arrive, 0,3 elle est en haut, 1 elle est repartie).
vec3 nappe(vec2 p) {
	float w = cycle(p), k = floor(w), c = fract(w);
	float doigts = (texture(bruit_monde, p * 0.11).r - 0.5) * 2.2;
	float haut = portee(k, p) + doigts, avant = portee(k - 1.0, p) + doigts;
	float m = c < 0.3 ? 1.0 - (1.0 - c / 0.3) * (1.0 - c / 0.3) : 1.0 - smoothstep(0.34, 1.0, c);
	float r = mix(-1.3, haut, m);
	return vec3(r, max(c < 0.3 ? r : haut, mix(avant, -1.3, c)), c);
}

// La dentelle de l'écume : des mailles claires, percées de trous.
float dentelle(vec2 p) {
	float a = texture(bruit_monde, p * 0.31).r, b = texture(bruit_monde, p * 0.83 + 0.37).r;
	float m = 1.0 - min(abs(a - 0.5) * 7.0, 1.0), n = 1.0 - min(abs(b - 0.5) * 6.0, 1.0);
	return clamp(0.55 * m + 0.45 * n + (a - 0.5) * 0.3, 0.0, 1.0);
}
