shader_type spatial;
render_mode cull_disabled;
// L'eau : fond vu par transparence, vaguelettes, ciel et rives qui s'y reflètent, éclats du soleil, écume au bord.
// Une rivière coule : UV, son courant en m/s, COLOR.b, ses remous (terrain_3d._courants) ; mer et lacs n'ont que leur houle.
// La mer a ses vagues : CUSTOM0, x : mètres de la ligne d'eau, vers le large ; y : hauteur du fond au-dessus de la mer ;
// zw : vers le large, d'autant plus court que l'on est dans une embouchure, où la houle se perd.
// COLOR.r : mètres d'eau, plus 0,4, sur 2,4 ; COLOR.a : 1 dans une rivière, dont le débit global « debit » (x : mètres, y :
// vitesse) fait monter et forcer l'eau ; COLOR.g : mètres de la rive, plus 0,75, sur 3,5 : là où
// il n'y a pas de vagues, c'est lui qui dessine le bord de l'eau, le sol est déjà dessous.
#include "res://assets/shaders/relief/ciel.gdshaderinc"
uniform sampler2D ecran : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;
global uniform sampler2D bruit_monde : filter_linear_mipmap, repeat_enable;
#include "res://assets/shaders/relief/vagues.gdshaderinc"
uniform bool plages = true;               // un monde d'avant les plages n'a pas de nappe sur son sable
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

global uniform vec2 debit;
varying vec4 mer;
varying vec2 versant;                     // la pente de l'eau, aux marches d'une cascade
varying float eau_m;
varying float creux;                      // mètres d'eau sous la vague

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mer = CUSTOM0;
	float part = length(CUSTOM0.zw);
	versant = NORMAL.xz / NORMAL.y * COLOR.a;
	eau_m = COLOR.r * 2.4 - 0.4;
	float monte = debit.x * COLOR.a * clamp((eau_m + 0.25) * 2.0, 0.0, 1.0);      // comme terrain_3d.riviere
	VERTEX.y += monte;
	monde.y += monte;
	eau_m += monte;
	creux = eau_m;                         // là où la vague s'éteint, le même fond : sinon un faux haut-fond court d'un sommet à l'autre
	if (part > 0.01) {
		float h = max(vague_mer(monde.xz, CUSTOM0.x).x * part, plages ? CUSTOM0.y + 0.03 : -9.0);      // la nappe court au ras du sable
		VERTEX.y += h;
		monde.y += h;
		creux = h - CUSTOM0.y;
	}
}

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
	vec2 flux = UV * mix(1.0, debit.y, COLOR.a);
	float allure = length(flux);
	float riv = smoothstep(0.04, 0.22, allure);
	float h = vague(p, t);
	vec2 g = vec2(vague(p + vec2(e, 0.0), t), vague(p + vec2(0.0, e), t)) - h;
	vec2 eaux = vec2(0.0);
	if (riv > 0.0) {
		vec2 sens = flux / max(allure, 0.001);
		eaux = coule(p, flux, sens, t);
		if (reflets_vrais) {
			vec2 gr = vec2(coule(p + vec2(e, 0.0), flux, sens, t).x, coule(p + vec2(0.0, e), flux, sens, t).x) - eaux.x;
			g = mix(g, gr * (0.35 + 0.45 * smoothstep(0.4, 2.4, allure)), riv);
		}
	}
	float part = length(mer.zw);
	vec3 va = vec3(0.0);
	if (part > 0.01) {                     // le dos et le front de la vague
		va = vague_mer(p, mer.x);
		float pente = (vague_mer(p, mer.x + 0.12).x - vague_mer(p, mer.x - 0.12).x) / 0.24;
		g += mer.zw * pente * 1.25;
	}
	float loin = 1.0 / (1.0 + 0.055 * length(VERTEX));      // au loin les rides se fondent, sinon elles scintillent
	vec3 n = normalize(vec3(-g.x * 0.75 * loin + versant.x, 1.0, -g.y * 0.75 * loin + versant.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - monde);
	float prof = mix(eau_m / 1.6, clamp(creux / 1.6, 0.0, 1.0), step(0.01, part));
	// le fond, brisé par les vagues
	vec3 dessous = vrai(texture(ecran, SCREEN_UV + n.xz * 0.035 * prof).rgb);
	vec3 corps = mix(claire.rgb, sombre.rgb, smoothstep(0.1, 0.85, prof)) * (0.35 + 0.65 * clamp(ciel_bas.r + ciel_bas.g, 0.0, 1.0));
	// au bord, l'eau est claire : le sable se voit au travers et le jour y joue ; elle fonce avec le fond, jamais l'inverse
	float peu = smoothstep(0.0, 0.10, prof);
	vec3 c = mix(dessous * mix(vec3(1.0), claire.rgb * 1.5 + 0.35, mix(0.55, 0.32, riv) * peu) * (1.0 + 0.45 * peu), corps, max(smoothstep(0.0, 0.75, prof) * 0.88, mix(0.42, 0.20, riv) * peu * (1.0 - 0.75 * min(part * 2.0, 1.0) * smoothstep(0.35, 0.05, prof))));
	if (plages && part > 0.01) {           // sur le sable, une eau claire : du blond au turquoise, à mesure que le fond s'en va
		float jour = 0.35 + 0.65 * clamp(ciel_bas.r + ciel_bas.g, 0.0, 1.0);
		vec3 blond = mix(vec3(0.66, 0.55, 0.34), claire.rgb * vec3(1.35, 1.30, 1.22), smoothstep(0.02, 0.26, prof)) * jour;
		c = mix(c, blond, min(part * 2.0, 1.0) * 0.72 * smoothstep(0.0, 0.03, prof) * smoothstep(0.55, 0.12, prof));
	}
	c = mix(c, claire.rgb * 1.25 * (0.35 + 0.65 * clamp(ciel_bas.r + ciel_bas.g, 0.0, 1.0)), clamp(va.x * 1.5, 0.0, 0.5) * part);      // le jour passe au travers de la crête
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
	float rive = COLOR.g * 3.5 - 0.75 + debit.x * COLOR.a * 1.3 + (texture(bruit_monde, p * 0.11).r - 0.5) * 0.5;
	float bord = rive + 0.12 + (o - 0.5) * 0.55 + sin(t * 0.8 + o * 9.0) * 0.05;
	float ec = smoothstep(0.20, 0.08, bord) + 0.5 * (smoothstep(0.42, 0.47, bord) - smoothstep(0.50, 0.58, bord)) * smoothstep(0.45, 0.6, o);
	ec *= mix(0.15 + 0.85 * smoothstep(0.47, 0.62, texture(bruit_monde, p * 0.19 + 0.3).r), 1.0, step(0.01, part));      // l'écume ne tient que par endroits
	float voile = 1.0;
	if (part > 0.01) {
		float d = mer.x, f = va.y;
		float n1 = texture(bruit_monde, p * 0.045 + va.z * 0.37).r - 0.5;
		float maille = dentelle(p + mer.zw * 0.25 * sin(t * 0.7 + p.x));
		// la crête se brise en approchant, par pans ; derrière elle, l'écume se défait en dentelle
		float brise = smoothstep(14.0 + 22.0 * n1, 7.0 + 14.0 * n1, d) * smoothstep(-0.5, 2.0, d);
		float front = mix(0.17, 0.44, smoothstep(8.0, 26.0, d));
		float cv = brise * (f < 0.5 ? 1.25 * exp(-f * 6.5) : smoothstep(1.0 - front * 0.75, 1.0 - front * 0.1, f) * 1.25);
		cv = max(cv, 0.30 * smoothstep(9.0, 2.0, d));
		cv = max(cv, 0.9 * smoothstep(0.08, 0.16, n1 + 0.05 * (houle.y - 1.0)) * exp(-f * 11.0) * step(f, 0.5) * smoothstep(12.0, 22.0, d));      // au large, quelques moutons
		float mousse = smoothstep(1.0 - cv, 1.28 - cv, maille * 0.96 + 0.02);
		if (plages) {
			vec3 na = nappe(p);
			float bout = na.x + d;                         // mètres jusqu'au bout de la nappe
			voile = smoothstep(0.0, 0.10, bout);
			float monte = 1.0 - smoothstep(0.25, 0.6, na.z);
			float ourlet = smoothstep(0.75, 0.10, bout) * (0.55 + 0.45 * monte);
			mousse = max(mousse, smoothstep(1.0 - ourlet, 1.25 - ourlet, maille * 0.9 + 0.12 * monte + 0.05) * smoothstep(3.0, 1.0, d));
			mousse = max(mousse, smoothstep(0.55, 0.85, maille) * (0.75 - 0.5 * na.z) * smoothstep(2.5, 0.0, d));
		}
		ec = mix(ec, mousse, min(part * 2.0, 1.0));
	}
	if (riv > 0.0) {             // des filets d'écume filent avec le courant ; où l'eau dévale, elle blanchit
		float amas = texture(bruit_monde, p * 0.06).r * 0.65 + texture(bruit_monde, p * 0.14 + 0.2).r * 0.35;
		float seuil = 0.585 - 0.10 * COLOR.b - 0.45 * (amas - 0.46);
		float fi = smoothstep(seuil, seuil + 0.17, eaux.y) * (0.20 + 0.55 * COLOR.b) * smoothstep(0.25, 0.8, allure);
		ec = max(ec * mix(1.0, 0.6, riv), fi * smoothstep(0.02, 0.10, prof));
		float s2 = 0.72 - 0.36 * COLOR.b;      // dans une chute, l'eau est toute blanche
		ec = max(ec, smoothstep(s2, s2 + 0.13, eaux.y + 0.25 * (amas - 0.46)) * smoothstep(0.25, 0.7, COLOR.b) * 0.95);
	}
	vec3 blanc = ciel_bas.rgb * 0.45 + soleil_teinte.rgb * 0.5;
	if (part > 0.01) {                     // l'écume de mer a du relief : bulles, creux, et un côté au soleil
		float b0 = texture(bruit_monde, p * 1.3).r;
		float b1 = texture(bruit_monde, p * 1.3 + soleil_dir.xz * 0.07).r;
		blanc = (ciel_bas.rgb * 0.50 + soleil_teinte.rgb * 0.62 * clamp(0.72 + 1.5 * (b0 - b1) + 0.55 * dot(n.xz, soleil_dir.xz), 0.25, 1.15)) * (0.84 + 0.28 * b0);
		blanc = max(blanc, vec3(0.50, 0.53, 0.55) * clamp(ciel_bas.g * 1.6, 0.0, 1.0) * (0.8 + 0.4 * b0));      // sous l'orage aussi, elle reste claire
	}
	c = mix(c, blanc, clamp(ec, 0.0, 1.0) * mix(0.75, 0.92, min(part * 2.0, 1.0)));
	ALBEDO = vec3(0.0);
	EMISSION = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = smoothstep(0.0, 0.03 - 0.02 * step(0.01, part), prof) * voile * mix(smoothstep(-0.12, 0.16, rive), 1.0, step(0.01, part));
}
