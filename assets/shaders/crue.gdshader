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
uniform int couche = 0;                         // 0 : la nappe ; 1 : ce qui trempe d'un objet ; 2 : son reflet
uniform float creux = 8.0;                       // hauteur d'un pied noyé, au plus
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
varying flat float fond;                        // eau autour de son pied, en unités

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	force = COLOR.a;
	if (couche > 0) {
		vec2 pied = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
		haut = VERTEX.y;
		cote = VERTEX.x / max(1.0, COLOR.r * 128.0);      // demi-largeur du pied, donnée par scripts/crue.gd
		vec3 c = texture(champ, ((pied - zone.xy) / (zone.zw / vec2(textureSize(champ, 0))) + 0.5) / vec2(textureSize(champ, 0))).rgb * 255.0;
		vec2 b = min(pied - zone.xy, zone.xy + zone.zw - pied);
		bool sec = digue_n >= 1.0 && min(c.r - digue_l, autour - c.g) > 0.0;
		fond = sec ? 0.0 : clamp((eau * smoothstep(20.0, 150.0, min(b.x, b.y)) - c.r) * 0.4, 0.0, creux);
	}
}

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

void fragment() {
	vec2 uv = UV;
	if (couche == 2) { uv.x += floor(sin(lieu.y * 0.9 + TIME * 2.0) * 1.4 + 0.5) * TEXTURE_PIXEL_SIZE.x; }
	vec4 dessin = texture(TEXTURE, uv);
	vec2 p = floor(lieu * 2.0) / 2.0;
	vec2 pas = zone.zw / vec2(textureSize(champ, 0));
	vec2 dans = p - zone.xy;
	vec3 c = texture(champ, (dans / pas + 0.5) / vec2(textureSize(champ, 0))).rgb * 255.0;
	float lac = smoothstep(0.35, 0.65, c.b / 255.0);
	// la crue se perd avant le bord de la région calculée
	vec2 b = min(dans, zone.zw - dans);
	float marge = smoothstep(20.0, 150.0, min(b.x, b.y));
	float rive = c.r + (bruit(p / 21.0) - 0.5) * 14.0 * smoothstep(4.0, 24.0, c.r) + (bruit(p / 6.0) - 0.5) * 4.0;
	// la digue : le contour de ce qu'elle garde
	float garde = min(c.r - digue_l + (bruit(p / 9.0) - 0.5) * 3.0, autour - c.g);
	float mur = 5.0 * digue_n * (1.0 - smoothstep(etendue_max - 14.0, etendue_max, c.r)) * (1.0 - lac);
	COLOR = vec4(0.0);
	if (mur > 0.2 && garde > -mur && garde < mur && c.r > 7.0) {
		float g = grain(p * 2.0);
		vec3 t = garde > mur * 0.1 ? talus.rgb : talus_clair.rgb;
		if (abs(garde) > mur - 1.0) { t = sombre.rgb; }
		if (g > 0.86) { t = ecume.rgb * 0.8; }
		COLOR = vec4(t, 1.0);
	} else {
		bool sec = digue_n >= 1.0 && garde > 0.0;
		float portee = eau * marge;
		float profond = portee - rive;                 // positif : sous l'eau
		bool inonde = profond > 0.0 && !sec && rive > 5.0;
		float lit = (1.0 - smoothstep(4.0, 9.0, c.r)) * trouble * marge;
		if (inonde || lit > 0.02) {
			vec2 v = p / vec2(13.0, 5.0) + vec2(TIME * 0.35, sin(TIME * 0.4 + p.x * 0.03) * 0.3);
			float n = bruit(v) * 0.65 + bruit(v * 2.3 + 7.0) * 0.35;
			// l'eau garde sa couleur, chargée de terre
			vec3 e = mix(eau_sombre.rgb, boue.rgb, 0.42);
			if (n > 0.66) { e = mix(eau_claire.rgb, boue.rgb, 0.4); }
			if (n < 0.3) { e = mix(eau_sombre.rgb, boue.rgb, 0.2) * 0.88; }
			float a = inonde ? 0.9 : 0.75 * lit;
			if (lac > 0.3) { a *= mix(1.0, smoothstep(0.0, 60.0, profond) * 0.8, lac); }
			else if (inonde && profond < 2.5) { e = ecume.rgb; a = 0.75; }
			else if (inonde && profond < 7.0) { a = 0.7; }
			COLOR = vec4(e, a * force);
		}
	}
	if (couche > 0) {
		vec4 vue = dessin;
		// la surface fait le tour du pied : plus basse devant, au milieu, et elle clapote
		float h = floor(haut * 2.0) / 2.0;
		float ligne = -fond + 2.5 * (1.0 - min(1.0, cote * cote)) + 0.5 * step(0.0, sin(TIME * 2.2 + p.x * 0.7));
		if (couche == 2) {
			// le reflet tremble et se perd à quelques unités du pied
			COLOR = vec4(mix(vue.rgb, eau_sombre.rgb, 0.55), vue.a * 0.5 * step(0.5, fond) * step(0.01, COLOR.a) * smoothstep(-38.0, -4.0, haut));
		} else if (vue.a < 0.5 || fond < 0.5 || h < ligne) {
			COLOR.a = 0.0;
		} else if (h < ligne + 1.0) {
			COLOR = vec4(ecume.rgb, 0.8);                 // l'écume contre le tronc
		} else {
			COLOR.a = smoothstep(0.0, 6.0, h - ligne) * 0.25 + 0.75;
		}
	}
}
