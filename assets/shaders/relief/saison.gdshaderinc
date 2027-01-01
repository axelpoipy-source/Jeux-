// Les saisons de la 3D (posées par scripts/vue3d/vue_3d.gd). saison : x l'automne, y les feuilles tombées, z la neige,
// w le sol mouillé par la pluie ; toutes de 0 à 1.
global uniform vec4 saison;
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;

// L'ombre des nuages qui passe sur le pays (scripts/vue3d/ambiance_3d.gd). nuee : décalage, force, échelle.
global uniform vec4 nuee;
float a_l_ombre(vec3 p) {
	if (nuee.z <= 0.0) { return 1.0; }
	float n = textureLod(bruit_monde, p.xz * nuee.w + nuee.xy, 2.5).r;
	return 1.0 - nuee.z * smoothstep(0.48, 0.60, n);
}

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
// L'arbre reste là, tronc et ramure (Axel, 1er janvier : « les arbres disparaissent quand on est proche, je vois pas si je
// peux les couper ») : seules s'écartent les feuilles juste entre l'œil et lui, au bord irrégulier comme une trouée.
bool devant_heros(vec3 p) {
	float pres = length(p - oeil_vu);
	vec3 v = heros_vu - oeil_vu;
	float l = max(length(v), 0.01);
	if (l > 45.0) { return pres < 0.35; }    // on voit par ses yeux : rien ne le cache
	if (pres < 1.7) { return true; }        // le nez dans un feuillage : il s'écarte
	float t = dot(p - oeil_vu, v) / (l * l);
	if (t <= 0.0 || t > 0.96) { return false; }
	float bord = 0.78 + 0.44 * fract(sin(dot(p.xz + p.y, vec2(12.99, 78.23))) * 437.5);
	return length(p - oeil_vu - v * t) < (0.35 + 1.05 * t) * bord;
}

// Le feu (scripts/vue3d/incendie_3d.gd) : pied et rayon de ce qui brûle, avancée de 0 à 1. Rend à quel point p est charbonné.
global uniform vec4 feu_ici;
global uniform float feu_part;

float roussi(vec3 p) {
	if (feu_part <= 0.0) { return 0.0; }
	float d = length(p.xz - feu_ici.xz);
	float w = feu_ici.w > 0.0 ? feu_ici.w : min(-feu_ici.w, 0.9 + max(p.y - feu_ici.y - 0.8, 0.0) * 1.3);      // un arbre : son pied, puis sa couronne
	if (d > w || p.y < feu_ici.y - 0.5) { return 0.0; }
	float b = texture(bruit_monde, p.xz * 0.22 + p.y * 0.19).r;
	return smoothstep(0.0, 0.22, feu_part * 1.5 - (p.y - feu_ici.y) * 0.10 - b * 0.75) * smoothstep(w, w * 0.9, d);
}
