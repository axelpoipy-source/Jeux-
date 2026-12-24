shader_type canvas_item;
// Crue et digue (scripts/crue.gd). champ : rouge, distance à l'eau qui coule ; vert, distance aux bâtiments
// que garde la digue (255 unités au plus) ; bleu, l'eau dormante d'un lac, où la boue se perd. Pixels fins : une demi-unité du monde.

uniform sampler2D champ : filter_linear, repeat_disable;
uniform vec4 zone = vec4(0.0, 0.0, 1.0, 1.0);   // origine et taille, en unités du monde
uniform float eau = 0.0;                         // jusqu'où l'eau s'étend depuis la rive
uniform float trouble = 0.0;                     // la rivière elle-même se charge de boue
uniform float digue_l = 0.0;                     // distance de la digue à l'eau
uniform float digue_n = 0.0;                     // part de la digue déjà levée
uniform float autour = 90.0;
uniform float etendue_max = 120.0;              // plus loin, aucune crue ne vient : pas de digue
uniform int couche = 0;                         // 0 : la nappe ; 1 : ce qui trempe d'un objet ; 2 : son reflet ; 3 : son sillage
uniform float creux = 8.0;                       // hauteur d'un pied noyé, au plus
uniform vec2 courant = vec2(0.0, 1.0);           // vers où court l'eau
uniform float vitesse = 38.0;                    // unités par seconde
uniform float rempart = 7.0;                     // hauteur du front d'eau qui avance, vu de face
uniform vec4 boue : source_color;
uniform vec4 eau_claire : source_color;
uniform vec4 eau_sombre : source_color;
uniform vec4 sombre : source_color;
uniform vec4 ecume : source_color;
uniform vec4 talus : source_color;
uniform vec4 talus_clair : source_color;

varying vec2 lieu;
varying float force;                            // champs noyés : on les devine sous l'eau
varying float haut;                             // hauteur sous (positif) ou sur le pied de l'objet
varying float cote;                             // écart au milieu de son pied, de -1 à 1
varying flat vec2 pied;
varying flat float demi;                        // demi-largeur de ce pied
varying flat float fond;                        // eau autour de son pied, en unités

float grain(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x), mix(grain(i + vec2(0.0, 1.0)), grain(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 lire(vec2 p) {
	vec2 taille = vec2(textureSize(champ, 0));
	return textureLod(champ, ((p - zone.xy) / (zone.zw / taille) + 0.5) / taille, 0.0).rgb * 255.0;
}

float marge_a(vec2 p) {                          // la crue se perd avant le bord de la région calculée
	vec2 b = min(p - zone.xy, zone.xy + zone.zw - p);
	return smoothstep(20.0, 150.0, min(b.x, b.y));
}

float garde_a(vec2 p, vec3 c) {                  // positif : derrière la digue
	return min(c.r - digue_l + (bruit(p / 9.0) - 0.5) * 3.0, autour - c.g);
}

// Eau au-dessus du sol, comptée en unités depuis son bord : positif sous la crue.
float crue_a(vec2 p, vec3 c, float t) {
	if (digue_n >= 1.0 && garde_a(p, c) > 0.0) { return -99.0; }
	float rive = c.r + (bruit(p / 21.0) - 0.5) * 14.0 * smoothstep(4.0, 24.0, c.r) + (bruit(p / 6.0) - 0.5) * 4.0;
	return eau * marge_a(p) - rive + sin(t * 1.7 + p.x * 0.11 + p.y * 0.07) * 1.6;      // le bord bat
}

// Hauteur des vagues, dans le sens du courant (x) et en travers (y).
float houle(vec2 q) {
	return bruit(vec2(q.x / 30.0, q.y / 8.0 + 11.0)) * 0.6 + bruit(vec2(q.x / 12.0 + 7.0, q.y / 3.6)) * 0.4;
}

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	force = COLOR.a;
	if (couche > 0) {
		pied = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
		haut = VERTEX.y;
		demi = max(1.0, COLOR.r * 128.0);          // donnée par scripts/crue.gd
		cote = VERTEX.x / demi;
		vec3 c = lire(pied);
		bool sec = digue_n >= 1.0 && min(c.r - digue_l, autour - c.g) > 0.0;
		// l'eau monte vite derrière son front, puis reste haute
		fond = sec ? 0.0 : creux * smoothstep(-6.0, 14.0, eau * marge_a(pied) - c.r);
	}
}

void fragment() {
	vec2 uv = UV;
	if (couche == 2) { uv.x += floor(sin(lieu.y * 0.9 + TIME * 3.0) * 1.6 + 0.5) * TEXTURE_PIXEL_SIZE.x; }
	vec4 dessin = texture(TEXTURE, uv);
	vec2 p = floor(lieu * 2.0) / 2.0;
	vec3 c = lire(p);
	float lac = smoothstep(0.35, 0.65, c.b / 255.0);
	float marge = marge_a(p);
	float garde = garde_a(p, c);
	float mur = 5.0 * digue_n * (1.0 - smoothstep(etendue_max - 14.0, etendue_max, c.r)) * (1.0 - lac);
	COLOR = vec4(0.0);
	float profond = c.r > eau + 40.0 ? -99.0 : crue_a(p, c, TIME);      // loin au sec, rien à calculer
	bool inonde = couche == 1 || couche == 2 || (profond > 0.0 && c.r > 5.0);      // un pied noyé l'est sur toute sa largeur
	if (couche == 0 && mur > 0.2 && garde > -mur && garde < mur && c.r > 7.0) {
		// la digue : le contour de ce qu'elle garde
		float g = grain(p * 2.0);
		vec3 t = garde > mur * 0.1 ? talus.rgb : talus_clair.rgb;
		if (abs(garde) > mur - 1.0) { t = sombre.rgb; }
		if (g > 0.86) { t = ecume.rgb * 0.8; }
		COLOR = vec4(t, 1.0);
	} else {
		float lit = (1.0 - smoothstep(4.0, 9.0, c.r)) * trouble * marge;
		if (inonde || lit > 0.02) {
			// le courant : de longues traînées qui filent toutes dans le même sens
			vec2 q = p - zone.xy;
			float a = dot(q, courant) - TIME * vitesse;
			float b = dot(q, vec2(-courant.y, courant.x)) + sin(TIME * 0.9 + dot(q, courant) * 0.03) * 3.0;
			// la houle : éclairée sur sa pente, sombre dans son creux
			float h = houle(vec2(a, b));
			float pente = h - houle(vec2(a - 1.5, b - 1.5));
			float fil = bruit(vec2(a / 34.0 + 3.0, b / 2.2));
			vec3 e = mix(eau_sombre.rgb, boue.rgb, 0.62) * 1.12;
			if (pente > 0.06) { e = mix(eau_claire.rgb, boue.rgb, 0.62) * 1.12; }
			if (pente < -0.06) { e = mix(eau_sombre.rgb, boue.rgb, 0.56) * 0.96; }
			if (pente < -0.15) { e = mix(eau_sombre.rgb, boue.rgb, 0.5) * 0.8; }
			if (pente > 0.16 && h > 0.6 && grain(floor(vec2(a / 2.0, b))) > 0.25) { e = ecume.rgb; }
			else if (fil > 0.88) { e = mix(ecume.rgb, boue.rgb, 0.5) * 1.05; }
			float o = inonde ? 0.97 : 0.9 * lit;
			if (lac > 0.3) { o *= mix(1.0, smoothstep(0.0, 26.0, profond) * 0.94, lac); }
			else if (couche == 0 && c.r > 9.0) {
				if (profond < 3.0) { e = ecume.rgb; }
				else if (profond < 5.5 && grain(floor(p) + floor(TIME * 6.0)) > 0.4) { e = mix(eau_claire.rgb, ecume.rgb, 0.6); }
			}
			COLOR = vec4(e, o * force);
		} else if (couche == 0 && c.r > 5.0 && lac < 0.3 && profond > -30.0) {
			// le front d'eau vu de face : un rempart sombre sous sa crête, et son ombre sur le sol
			float h = rempart * smoothstep(8.0, 60.0, eau);
			bool dessous = false;
			for (int k = 1; k <= 4; k++) {
				vec2 r = p - vec2(0.0, h * float(k) / 4.0);
				if (crue_a(r, lire(r), TIME) > 0.0) { dessous = true; break; }
			}
			if (h > 1.0 && dessous) {
				float n = bruit(vec2(p.x / 2.2, p.y / 5.0 - TIME * 5.0));
				COLOR = vec4(mix(eau_sombre.rgb, boue.rgb, 0.45) * (n > 0.6 ? 0.85 : 0.6), 1.0);
				if (n > 0.8) { COLOR.rgb = mix(eau_claire.rgb, ecume.rgb, 0.4); }
			} else if (profond > -10.0 && eau > 8.0) {
				COLOR = vec4(sombre.rgb * 0.55, profond > -4.0 ? 0.45 : 0.22);      // la terre déjà mouillée
			}
		}
	}
	if (couche == 3) {
		// l'eau bute contre l'obstacle et s'ouvre derrière lui en deux lames d'écume
		vec2 r = p - (pied - vec2(0.0, fond * 0.8));
		float a = dot(r, courant);
		float b = abs(dot(r, vec2(-courant.y, courant.x)));
		float l = demi * 0.75;
		bool lame = a > -l * 0.3 && a < l + 34.0 && abs(b - l * 0.8 - max(a, 0.0) * 0.32) < 1.3 && bruit(vec2(a / 5.0 - TIME * 7.0, 3.0)) > 0.32 + max(a, 0.0) / 70.0;
		bool bourrelet = a < 0.0 && abs(length(vec2(a, b)) - l - 1.5) < 1.4 + sin(TIME * 5.0) * 0.5;
		COLOR = vec4(ecume.rgb, inonde && fond > 3.0 && (lame || bourrelet) ? 0.85 : 0.0);
	} else if (couche > 0) {
		// la surface fait le tour du pied : plus basse devant, au milieu, et elle clapote
		float h = floor(haut * 2.0) / 2.0;
		float ligne = -fond + min(3.0, fond) * (1.0 - min(1.0, cote * cote)) + 0.5 * floor(sin(TIME * 4.0 + p.x * 0.5) * 1.5 + 0.5);
		if (couche == 2) {
			// le reflet tremble et se perd à quelques unités du pied
			COLOR = vec4(mix(dessin.rgb, eau_sombre.rgb, 0.6), dessin.a * 0.4 * step(0.5, fond) * step(0.01, COLOR.a) * smoothstep(-fond - 34.0, -fond, haut) * step(haut, -fond));
		} else if (dessin.a < 0.5 || fond < 0.5 || h < ligne) {
			COLOR.a = 0.0;
		} else if (h < ligne + 1.5) {
			COLOR = vec4(ecume.rgb, 0.95);                // l'écume contre le tronc
		} else {
			COLOR.a = smoothstep(0.0, 5.0, h - ligne) * 0.2 + 0.8;
		}
	}
}
