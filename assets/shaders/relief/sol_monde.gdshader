shader_type spatial;
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/sol.gdshaderinc"
// Le sol du monde. COLOR.rgb : matière du sol en ce point ; COLOR.a : part mouillée (rive) ; UV.x : part d'herbe ; sous zéro, de la terre ouverte.
// Brins et cailloux dessinés (outils/modeles3d/sols_peints.py) : le sol reste net de près, jamais une couleur floue.
// CUSTOM0, sur la plage : x, 40 mètres moins la distance à la mer (0 : loin d'elle) ; y, 1 sur la côte, 0 dans une embouchure.
// Loin de la mer (x nul), y : les galets d'une rivière.
#include "res://assets/shaders/relief/vagues.gdshaderinc"
uniform sampler2D herbe_peinte : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terre_peinte : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roche_peinte : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 monde;
varying vec3 debout;

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Des pavés sans rang : (distance au joint, tirage, pente).
vec4 pierres(vec2 p) {
	vec2 g = floor(p), f = fract(p);
	float a = 9.0, b = 9.0; vec2 ra = vec2(0.0), rb = vec2(0.0), ia = vec2(0.0);
	for (int y = -1; y <= 1; y++) { for (int x = -1; x <= 1; x++) {
		vec2 o = vec2(float(x), float(y));
		vec2 i = g + o;
		vec2 r = o + 0.18 + 0.64 * vec2(h1(i), h1(i + 31.7)) - f;
		float d = dot(r, r);
		if (d < a) { b = a; rb = ra; a = d; ra = r; ia = i; } else if (d < b) { b = d; rb = r; }
	} }
	vec2 n = normalize(rb - ra + 1e-5);
	float d = dot(0.5 * (ra + rb), n);
	return vec4(d, h1(ia + 3.0), n * (1.0 - smoothstep(0.05, 0.24, d)));
}

varying vec2 greve;
varying float galets;

void vertex() { greve = CUSTOM0.xy * step(0.001, CUSTOM0.x); galets = CUSTOM0.y * step(CUSTOM0.x, 0.001); debout = NORMAL; monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = monde.xz;
	float part = max(UV.x, 0.0);
	float ouverte = clamp(-UV.x, 0.0, 1.0);          // fossé, canal : la terre qu'on vient d'ouvrir (terrain_3d.creuser)
	float a = texture(bruit_monde, p * 0.011).r;
	float b = texture(bruit_monde, p * 0.16).r;
	float f = texture(bruit_monde, p * 0.8).r;
	vec3 c = lin(COLOR.rgb);
	c *= mix(0.86 + 0.28 * a, 0.80 + 0.40 * a, part) * (0.88 + 0.24 * mix(f, b, 0.5));
	float hp = texture(herbe_peinte, p * 0.36).r;
	float tp = texture(terre_peinte, p * 0.24).r;
	// au loin, un brin est plus petit qu'un point de l'image et tout devenait une couleur floue : les mêmes dessins, plus grands, prennent le relais
	float au_loin = smoothstep(0.012, 0.05, length(fwidth(p)));
	if (au_loin > 0.0) {
		vec2 gx = dFdx(p), gy = dFdy(p);
		hp = mix(hp, clamp(0.45 + (textureGrad(herbe_peinte, p * 0.083 + 0.31, gx * 0.083, gy * 0.083).r - 0.45) * 1.15, 0.0, 1.0), au_loin * 0.75);
		tp = mix(tp, textureGrad(terre_peinte, p * 0.061 + 0.17, gx * 0.061, gy * 0.061).r, au_loin * 0.75);
	}
	// le bord d'une matière est découpé par les brins, il ne se dilue pas
	if (ouverte > 0.0) {                              // sur la paroi, la terre se voit de face, pas étirée depuis le dessus
		vec3 nd = normalize(debout);
		float cote_x = nd.x * nd.x / max(nd.x * nd.x + nd.z * nd.z, 0.001);
		float tv = mix(texture(terre_peinte, monde.xy * 0.24).r, texture(terre_peinte, monde.zy * 0.24).r, smoothstep(0.35, 0.65, cote_x));
		tp = mix(tp, tv, ouverte * smoothstep(0.85, 0.6, nd.y));
	}
	float net = mix(smoothstep(0.20, 0.32, part + (hp - 0.45) * 0.5) * 0.6, part, smoothstep(0.5, 0.65, part));
	c = max(c + (lin(vec3(0.44, 0.51, 0.29)) - lin(vec3(0.74, 0.64, 0.46))) * (net - part) * 0.7, vec3(0.01));
	c *= mix(0.35 + 1.36 * tp, 0.42 + 1.30 * hp, smoothstep(0.15, 0.45, net));
	vec3 limon = mix(mix(lin(vec3(0.46, 0.43, 0.37)), lin(vec3(0.57, 0.53, 0.44)), smoothstep(0.35, 0.65, b)), lin(vec3(0.80, 0.71, 0.54)), smoothstep(0.5, 14.0, greve.x));      // près de la mer, du sable
	float rive = smoothstep(0.28, 0.36, COLOR.a + (hp - 0.45) * 0.25) * max(smoothstep(0.0, 0.2, part), smoothstep(0.62, 0.80, COLOR.a));
	c = mix(c, limon * (0.35 + 1.36 * tp), rive);   // la rive est de limon, et le fond aussi
	vec2 creuse = vec2(0.0);
	if (galets > 0.02) {                      // des galets roulés : des gros, et des petits dans leurs vides
		float px = length(fwidth(p));
		vec4 gros = pierres(p / 0.19 + b);
		vec4 menu = pierres(p / 0.075 + 17.0);
		float amas = texture(bruit_monde, p * 0.10 + 0.3).r;
		float la = smoothstep(0.62, 0.50, 1.0 - galets + (amas - 0.5) * 1.1 + (menu.y - 0.5) * 0.25);
		float fin = smoothstep(0.06, 0.02, px);
		float g1 = step(0.45, gros.y) * smoothstep(0.03, 0.10, gros.x);
		float tire = mix(menu.y, fract(gros.y * 5.3), g1);
		vec3 gal = mix(lin(vec3(0.44, 0.43, 0.41)), lin(vec3(0.74, 0.71, 0.65)), tire);
		gal = mix(gal, lin(vec3(0.58, 0.45, 0.35)), step(0.80, fract(tire * 9.7)));
		gal *= mix(0.45 + 0.55 * smoothstep(0.0, 0.16, menu.x), 1.0, g1) * (0.85 + 0.3 * f);
		c = mix(c, mix(lin(vec3(0.57, 0.54, 0.48)) * (0.7 + 0.6 * f), gal, fin), la);
		creuse = mix(menu.zw * 0.35, gros.zw * 0.55, g1) * la * fin;
	}
	// les chemins : la terre battue que l'herbe mange au bord, les pavés dont les dernières pierres s'égrènent
	float foule = 0.0;
	if (max(UV2.x, UV2.y) > -0.9 && UV2 != vec2(0.0)) {
		foule = smoothstep(-0.05, 0.07, UV2.x + (hp - 0.45) * 0.22 + (b - 0.5) * 0.25);
		vec3 t = mix(lin(COLOR.rgb), lin(vec3(0.66, 0.56, 0.42)), 0.35 + 0.65 * part) * (0.42 + 1.22 * tp) * (0.86 + 0.28 * b);
		t *= 1.0 - 0.10 * smoothstep(0.25, 0.0, abs(UV2.x - 0.35));                    // deux ornières à peine marquées
		c = mix(c, t, foule * 0.95);
		if (UV2.x < -1.5 && UV2.y > -0.45) {                     // le goudron : un bas-côté de gravier, puis l'enrobé, plus lisse là où passent les roues
			float e = UV2.y + (f - 0.5) * 0.05;
			vec4 k = pierres(p / 0.05);
			float fin = smoothstep(0.5, 0.15, length(fwidth(p)) / 0.05);
			vec3 gravier = mix(lin(vec3(0.50, 0.46, 0.39)), lin(vec3(0.70, 0.66, 0.58)), mix(0.5, k.y, fin)) * (0.7 + 0.6 * f);
			c = mix(c, gravier, smoothstep(-0.13, -0.06, UV2.y + (b - 0.5) * 0.14 + (k.y - 0.5) * 0.06));
			vec3 g = lin(vec3(0.285, 0.29, 0.30)) * (0.80 + 0.28 * a + 0.22 * b) * (1.0 + (mix(0.5, k.y, fin) - 0.5) * 0.5);
			g *= 1.0 + 0.22 * smoothstep(0.13, 0.04, abs(UV2.y - 0.20));
			g = mix(g, g * 0.62, smoothstep(0.70, 0.74, b) * 0.7);      // une reprise plus noire
			float sur = smoothstep(-0.008, 0.012, e);
			c = mix(c, g, sur);
			creuse = k.zw * fin * sur * 0.10;
			foule = max(foule, smoothstep(-0.13, -0.05, UV2.y));
		} else if (UV2.y > -0.35) {
			vec4 k = pierres(p / 0.21);
			float px = length(fwidth(p)) / 0.21;
			float pav = step(0.0, UV2.y + (k.y - 0.5) * 0.22);
			float loin = smoothstep(0.7, 0.2, px);
			float plein = smoothstep(0.02, 0.075 + px, k.x);
			vec3 gris = mix(lin(vec3(0.62, 0.60, 0.56)), lin(vec3(0.82, 0.78, 0.70)), k.y) * (0.82 + 0.40 * f) * (0.86 + 0.28 * a);
			gris = mix(gris, gris * vec3(1.10, 0.97, 0.84), step(0.6, fract(k.y * 7.3)));
			vec3 joint = mix(lin(vec3(0.47, 0.41, 0.32)), lin(vec3(0.38, 0.45, 0.24)), smoothstep(0.55, 0.7, b));
			c = mix(c, mix(gris * 0.90, mix(joint, gris, plein), loin), pav);
			creuse = k.zw * plein * pav * loin * 0.55;
			foule = max(foule, pav);
		}
	}
	float raide = smoothstep(0.80, 0.60, normalize(debout).y) * (1.0 - smoothstep(0.2, 0.6, COLOR.a)) * (1.0 - smoothstep(0.0, 0.3, ouverte));                        // la paroi : des bancs de roche, jamais la grève
	vec3 taille = vec3(0.0);
	if (raide > 0.0) {
		vec3 nd = normalize(debout);
		float bancs = textureLod(bruit_monde, p * 0.014, 3.0).r;
		float y = monde.y + 3.0 * bancs + 0.05 * f;                                // des bancs à peine penchés
		float s = grain(monde * vec3(0.35, 1.6, 0.35), nd, 0.45);
		float r = grain(monde, nd, 0.5);
		float cote = smoothstep(0.3, 0.7, nd.x * nd.x / max(nd.x * nd.x + nd.z * nd.z, 0.001));
		vec4 ka = pierres(vec2(monde.x / 2.1 + 0.7 * b, y / 0.95));
		vec4 kb = pierres(vec2(monde.z / 2.1 + 0.7 * b + 40.0, y / 0.95));
		float net_r = smoothstep(1.2, 0.3, length(fwidth(monde)) / 0.3);
		float joint = mix(smoothstep(0.0, 0.05 + 0.10 * f, ka.x), smoothstep(0.0, 0.05 + 0.10 * f, kb.x), cote);
		float bloc = mix(ka.y, kb.y, cote);
		vec3 rr = lin(COLOR.rgb) * (0.72 + 0.62 * (0.55 * s + 0.45 * r)) * mix(1.0, 0.80 + 0.40 * bloc, net_r);
		// la même pierre dessinée que les rochers, nette de près comme de loin
		vec2 qa = vec2(mix(monde.x, monde.z, cote), -monde.y);
		float px = length(fwidth(monde));
		float cassure = texture(roche_peinte, qa * 0.42).r;
		cassure = mix(cassure, texture(roche_peinte, qa * 0.11 + 0.4).r, 0.25 + 0.55 * smoothstep(0.01, 0.05, px));
		rr *= 0.30 + 1.45 * cassure;
		rr = mix(rr, rr * vec3(1.08, 0.97, 0.82), smoothstep(0.5, 0.72, texture(bruit_monde, vec2(p.x + p.y, y * 0.4) * 0.09).r) * 0.8);   // coulures d'ocre
		rr *= mix(1.0, 0.62 + 0.38 * joint, net_r);
		float lit = fract(y / 0.37 + 0.3 * r);                                         // les lits de la pierre, fins et serrés
		rr *= 1.0 - 0.26 * smoothstep(0.24, 0.0, lit) * net_r;
		rr = mix(rr, rr * 0.74, smoothstep(0.42, 0.25, fract(y / 2.6)) * 0.45);       // un banc plus sombre sur deux
		c = mix(c, rr, raide);
		taille = (vec3(1.0, 0.0, 0.0) * ka.z + vec3(0.0, 1.0, 0.0) * ka.w) * (1.0 - cote) + (vec3(0.0, 0.0, 1.0) * kb.z + vec3(0.0, 1.0, 0.0) * kb.w) * cote;
		taille = (taille * 0.55 + (vec3(ka.y, 0.0, kb.y) - 0.5) * 0.55) * raide * net_r;      // chaque bloc a sa facette
	}
	c = mix(c, c * vec3(1.18, 1.08, 0.80), smoothstep(0.5, 0.75, b) * 0.5 * part * (1.0 - foule));
	c *= mix(1.0, 0.78, smoothstep(0.45, 0.7, COLOR.a + (b - 0.5) * 0.2));
	c = mix(c, c * vec3(1.06, 0.95, 0.72), saison.x * 0.7 * part * (1.0 - foule) * (1.0 - UV.y));       // l'herbe jaunit
	c *= 1.0 - 0.35 * saison.w;
	float ng = saison.z * (1.0 - UV.y) * (1.0 - smoothstep(0.35, 0.7, COLOR.a));
	c = mix(c, vec3(0.80, 0.87, 0.95) * (0.93 + 0.07 * b), smoothstep(0.30, 0.55, ng * mix(0.95, 0.72, foule) - (b - 0.5) * 0.7));
	float mouille = 0.0;
	if (greve.x > 0.5 && greve.y > 0.01) {                       // la plage : le sable que les vagues viennent de lécher
		float x = 40.0 - greve.x;
		vec3 na = nappe(p);
		float sable = greve.y * (1.0 - smoothstep(0.05, 0.3, UV.x));
		mouille = smoothstep(-0.45, 0.25, na.y - x) * sable;
		float frais = smoothstep(8.0, 3.5, x + (b - 0.5) * 5.0) * sable;
		vec3 sec = mix(c, lin(vec3(0.90, 0.82, 0.64)) * (0.62 + 0.55 * tp) * (0.90 + 0.20 * a), 0.75 * sable * (1.0 - foule) * (1.0 - smoothstep(0.3, 0.55, ng)));
		c = sec * mix(vec3(1.0), vec3(0.84, 0.81, 0.78), frais);
		c *= mix(vec3(1.0), vec3(0.80, 0.78, 0.77), mouille);
		mouille *= 1.0 - smoothstep(0.0, 1.6, max(x - na.x, 0.0) * na.z);      // l'eau bue, le sable ne brille plus
	}
	ALBEDO = c * a_l_ombre(monde);
	float h0 = texture(bruit_monde, p * 0.55).r;
	vec2 g = vec2(texture(bruit_monde, (p + vec2(0.06, 0.0)) * 0.55).r, texture(bruit_monde, (p + vec2(0.0, 0.06)) * 0.55).r) - h0;
	g *= 1.0 - 0.9 * ouverte * smoothstep(0.9, 0.6, normalize(debout).y);      // vu du dessus, ce grain rayerait la paroi
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-g.x * 1.3 - creuse.x, 0.0, -g.y * 1.3 - creuse.y, 0.0)).xyz - (VIEW_MATRIX * vec4(taille, 0.0)).xyz);
	ROUGHNESS = 0.95;
	creux = 1.0;
	reflet = max(smoothstep(0.5, 0.75, COLOR.a) * 0.6, mouille * 0.75);
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet);
}
