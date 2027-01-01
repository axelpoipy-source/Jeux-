shader_type spatial;
render_mode cull_disabled;
// L'eau : fond vu par transparence, vaguelettes, ciel et rives qui s'y reflètent, éclats du soleil, écume au bord.
// Une rivière coule : UV, son courant en m/s, COLOR.b, ses remous (terrain_3d._courants) ; mer et lacs n'ont que leur houle.
// COLOR.r : profondeur (0 rive, 1 profond) ; COLOR.g : distance à la rive (0 à 1 pour 3 m).
#include "res://assets/shaders/relief/ciel.gdshaderinc"
uniform sampler2D ecran : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
uniform vec4 claire : source_color = vec4(0.30, 0.62, 0.60, 1.0);
uniform vec4 sombre : source_color = vec4(0.05, 0.20, 0.29, 1.0);
uniform vec2 courant = vec2(0.35, 0.1);
uniform bool reflets_vrais = true;
varying vec3 monde;

// L'image de l'écran a déjà reçu le ton du film (AgX, vue_3d) : on le défait avant de s'en servir, sinon il passe deux
// fois et le bord de l'eau vire au noir. Courbe ajustée sur des aplats mesurés.
vec3 vrai(vec3 c) {
	c = max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 0.96), vec3(0.0));
	return 0.61 * pow(c, vec3(0.327)) / (1.0 - 0.82 * min(c, vec3(1.0)));
}

void vertex() { monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float vague(vec2 p, float t) {
	return texture(bruit_monde, p * 0.10 + courant * t * 0.05).r + 0.55 * texture(bruit_monde, p * 0.26 - courant.yx * t * 0.045 + 0.4).r
		+ 0.25 * texture(bruit_monde, p * 0.7 + courant * t * 0.11).r;
}

// Les rides qu'une rivière emporte, étirées dans le sens où elle va : x, leur hauteur ; y, les filets d'écume.
vec2 filet(vec2 p, vec2 f, vec2 sens) {
	vec2 a = p - f;
	float h = texture(bruit_monde, a * 0.21).r + 0.6 * texture(bruit_monde, a * 0.53 + 0.3).r;
	float s = 0.0;
	for (int i = -4; i <= 4; i++) { s += texture(bruit_monde, (a + sens * float(i) * 0.13) * 0.35 + 0.7).r * (1.0 - abs(float(i)) * 0.2); }
	return vec2(h * 0.75 + s * 0.14, s * 0.2);
}

// L'eau avance avec son courant : deux dessins décalés se relaient, aucun ne s'étire jamais longtemps.
vec2 coule(vec2 p, vec2 f, vec2 sens, float t) {
	float d = texture(bruit_monde, p * 0.03).r;
	float a = fract(t * 0.42 + d), b = fract(t * 0.42 + d + 0.5);
	return mix(filet(p, f * (a - 0.5) * 2.38, sens), filet(p + 7.3, f * (b - 0.5) * 2.38, sens), abs(a * 2.0 - 1.0));
}

void fragment() {
	float t = TIME;
	vec2 p = monde.xz;
	float e = 0.10;
	float allure = length(UV);
	float riv = smoothstep(0.04, 0.22, allure);
	float h = vague(p, t);
	vec2 g = vec2(vague(p + vec2(e, 0.0), t), vague(p + vec2(0.0, e), t)) - h;
	vec2 eaux = vec2(0.0);
	if (riv > 0.0) {
		vec2 sens = UV / max(allure, 0.001);
		eaux = coule(p, UV, sens, t);
		if (reflets_vrais) {
			vec2 gr = vec2(coule(p + vec2(e, 0.0), UV, sens, t).x, coule(p + vec2(0.0, e), UV, sens, t).x) - eaux.x;
			g = mix(g, gr * (0.35 + 0.45 * smoothstep(0.4, 2.4, allure)), riv);
		}
	}
	float loin = 1.0 / (1.0 + 0.055 * length(VERTEX));      // au loin les rides se fondent, sinon elles scintillent
	vec3 n = normalize(vec3(-g.x * 0.75 * loin, 1.0, -g.y * 0.75 * loin));
	vec3 v = normalize(CAMERA_POSITION_WORLD - monde);
	float prof = COLOR.r;
	// le fond, brisé par les vagues
	vec3 dessous = vrai(texture(ecran, SCREEN_UV + n.xz * 0.035 * prof).rgb);
	vec3 corps = mix(claire.rgb, sombre.rgb, smoothstep(0.1, 0.85, prof)) * (0.35 + 0.65 * clamp(ciel_bas.r + ciel_bas.g, 0.0, 1.0));
	// au bord, l'eau est claire : le sable se voit au travers et le jour y joue ; elle fonce avec le fond, jamais l'inverse
	float peu = smoothstep(0.0, 0.10, prof);
	vec3 c = mix(dessous * mix(vec3(1.0), claire.rgb * 1.5 + 0.35, 0.55 * peu) * (1.0 + 0.45 * peu), corps, max(smoothstep(0.0, 0.75, prof) * 0.88, 0.42 * peu));
	// ce qui se mire
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	vec3 mire = peindre_ciel(r, t, false);
	if (reflets_vrais) {
		// on cherche ce qui se mire sur une eau calme, puis la vague déforme l'image : chercher avec chaque ride
		// donnait un semis de pixels
		vec3 rc = reflect(-v, vec3(0.0, 1.0, 0.0));
		vec3 rv = (VIEW_MATRIX * vec4(rc, 0.0)).xyz;
		vec3 q = VERTEX;
		float pas = 0.35;
		for (int i = 0; i < 26; i++) {
			q += rv * pas;
			pas *= 1.16;
			vec4 k = PROJECTION_MATRIX * vec4(q, 1.0);
			vec2 u = k.xy / k.w * 0.5 + 0.5;
			if (u.x < 0.0 || u.x > 1.0 || u.y > 1.0 || u.y < 0.0) { break; }
			float d = texture(profondeur, u).r;
			vec4 w = INV_PROJECTION_MATRIX * vec4(vec3(u, d) * 2.0 - 1.0, 1.0);
			float z = w.z / w.w;
			if (z > q.z && z - q.z < pas * abs(rv.z) * 1.3 + 0.5) {
				vec3 bas = q - rv * pas / 1.16, haut = q;           // le bord exact de ce qui se mire, sans marches
				for (int e = 0; e < 5; e++) {
					vec3 mi = 0.5 * (bas + haut);
					vec4 km = PROJECTION_MATRIX * vec4(mi, 1.0);
					vec2 um = km.xy / km.w * 0.5 + 0.5;
					vec4 wm = INV_PROJECTION_MATRIX * vec4(vec3(um, texture(profondeur, um).r) * 2.0 - 1.0, 1.0);
					if (wm.z / wm.w > mi.z) { haut = mi; u = um; } else { bas = mi; }
				}
				vec2 b = smoothstep(vec2(0.0), vec2(0.08), u) * smoothstep(vec2(1.0), vec2(0.9), u);
				mire = mix(mire, vrai(textureLod(ecran, clamp(u + n.xz * vec2(0.10, 0.22), vec2(0.0), vec2(1.0)), 2.0).rgb), b.x * b.y);
				break;
			}
		}
	}
	float fr = 0.03 + 0.97 * pow(1.0 - max(dot(v, n), 0.0), 4.0);
	c = mix(c, mire, clamp(fr * 1.05, 0.0, 0.92) * smoothstep(0.0, 0.2, prof));
	// éclats du soleil
	float s = pow(max(dot(normalize(v + soleil_dir), n), 0.0), 420.0);
	c += soleil_teinte.rgb * smoothstep(0.25, 0.7, s) * 1.6;
	// écume : deux lisérés qui respirent
	float o = texture(bruit_monde, p * 0.33 + courant * t * 0.05).r;
	float bord = COLOR.g * 3.0 + (o - 0.5) * 0.55 + sin(t * 0.8 + o * 9.0) * 0.05;
	float ec = smoothstep(0.20, 0.08, bord) + 0.5 * (smoothstep(0.42, 0.47, bord) - smoothstep(0.50, 0.58, bord)) * smoothstep(0.45, 0.6, o);
	if (riv > 0.0) {             // des filets d'écume filent avec le courant ; où l'eau dévale, elle blanchit
		float amas = texture(bruit_monde, p * 0.06).r * 0.65 + texture(bruit_monde, p * 0.14 + 0.2).r * 0.35;
		float seuil = 0.585 - 0.10 * COLOR.b - 0.45 * (amas - 0.46);
		float fi = smoothstep(seuil, seuil + 0.17, eaux.y) * (0.20 + 0.55 * COLOR.b) * smoothstep(0.25, 0.8, allure);
		ec = max(ec * mix(1.0, 0.6, riv), fi * smoothstep(0.02, 0.10, prof));
	}
	c = mix(c, (ciel_bas.rgb * 0.45 + soleil_teinte.rgb * 0.5), clamp(ec, 0.0, 1.0) * 0.75);
	ALBEDO = vec3(0.0);
	EMISSION = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = smoothstep(0.0, 0.03, prof);
}
