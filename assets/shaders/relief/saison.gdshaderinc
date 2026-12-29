// Les saisons de la 3D (posées par scripts/vue3d/vue_3d.gd). saison : x l'automne, y les feuilles tombées, z la neige,
// w le sol mouillé par la pluie ; toutes de 0 à 1.
global uniform vec4 saison;
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;

// Un bruit posé sur les trois faces : il ne s'étire jamais sur une paroi.
float grain(vec3 p, vec3 n, float f) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(bruit_monde, p.zy * f).r * w.x + texture(bruit_monde, p.xz * f).r * w.y + texture(bruit_monde, p.xy * f).r * w.z;
}

float neige_ici(vec3 monde, vec3 normale, float chaud) {
	float b = texture(bruit_monde, monde.xz * 0.35 + monde.y * 0.21).r;
	return smoothstep(0.42, 0.62, normale.y * 0.75 + b * 0.35 - (1.0 - saison.z) * 0.9) * step(0.01, saison.z) * (1.0 - chaud);
}

// Ce qui se met entre la caméra et le personnage s'efface en rond autour de lui, d'un grain très fin : on le voit toujours.
global uniform vec3 heros_vu;
global uniform vec3 oeil_vu;

// Franc, jamais en semis de points (Axel : « aucun pixel ») : une feuille s'efface entière, un tronc se coupe net.
bool devant_heros(vec3 p) {
	vec3 d = heros_vu - oeil_vu;
	float l = length(d);
	d /= l;
	float t = dot(p - oeil_vu, d);
	float pres = 1.0 - smoothstep(1.5, 3.0, length(p - oeil_vu));        // le nez dans un feuillage : il s'écarte
	if (t > l - 0.9 || t < -0.5) { return false; }
	float r = length(p - oeil_vu - d * t) / (0.35 + 1.25 * max(t, 0.0) / l);
	float voile = 1.0 * (1.0 - smoothstep(0.55, 1.0, r)) * smoothstep(l - 0.9, l - 1.7, t);
	voile = max(voile, pres);
	return voile > 0.5;
}
