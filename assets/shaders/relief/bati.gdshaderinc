// Ce qui est bâti : briques, pierres, tuiles, ardoises, planches, tôle, béton, verre… chaque matière est dessinée ici, en
// mètres sur le mur (UV2), nette à toute distance ; UV.y dit laquelle (outils/modeles3d/architecture.py « MAT »), COLOR sa
// teinte. Même lumière que le reste (lumiere.gdshaderinc).
#include "res://assets/shaders/relief/lumiere.gdshaderinc"
#include "res://assets/shaders/relief/saison.gdshaderinc"

global uniform float nuit;
global uniform vec4 ciel_bas : source_color;
uniform vec4 teinte : source_color = vec4(1.0);
uniform float monte = 100000.0;
uniform float allume = 1.0;          // les vitres éclairées la nuit ; 0 : plus de courant

#ifdef DEDANS
uniform float coupe = -0.85;         // ce qui passe entre l'oeil et le personnage s'efface : de tant de mètres au-dessus de sa poitrine
uniform float lampes = 1.0;          // ce qui luit dans une pièce : 0 éteint, 1 allumé
#endif

varying vec3 monde;
varying vec3 debout;
varying flat vec3 centre;
varying float lustre;
varying flat float noir;               // 1 : sa rue n'a pas de courant, ses fenêtres restent noires

void vertex() {
	lustre = UV.x;
	noir = INSTANCE_CUSTOM.y;
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	debout = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	centre = MODEL_MATRIX[3].xyz;
}

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float bruit2(vec2 p) { return texture(bruit_monde, p).r; }

// Un appareil de blocs : case t, une rangée sur deux décalée, joint j. Rend (distance au joint, tirage, pente u, pente v).
vec4 blocs(vec2 p, vec2 t, float decal, float j, float arrondi) {
	float r = floor(p.y / t.y);
	float u = p.x / t.x + decal * mod(r, 2.0);
	float c = floor(u);
	vec2 q = (vec2(fract(u), fract(p.y / t.y)) - 0.5) * t;
	vec2 e = t * 0.5 - abs(q) - j * 0.5;
	vec2 s = 1.0 - smoothstep(vec2(0.0), vec2(arrondi), e);
	return vec4(min(e.x, e.y), h1(vec2(c, r) + 7.0), sign(q.x) * s.x, sign(q.y) * s.y);
}

// Des pierres sans rang : (distance au joint, tirage, pente u, pente v).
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

float raie(float x, float pas, float l) {      // un trait tous les pas, net à toute distance
	float q = x / pas;
	float w = fwidth(q);
	float d = abs(fract(q) - 0.5) - 0.5 + l / pas * 0.5;
	return mix(smoothstep(-w, w, d), l / pas, smoothstep(0.35, 0.9, w));
}

void fragment() {
	if (monde.y > monte) { discard; }
#ifdef DEDANS
	vec3 versl = oeil_vu - heros_vu;
	float devant = dot(monde.xz - heros_vu.xz, normalize(versl.xz));
	if (devant > 0.35 && monde.y > heros_vu.y + coupe + devant * versl.y / max(length(versl.xz), 0.1) * 0.55) { discard; }
#endif
	int m = int(UV.y * 64.0);
	vec2 p = UV2;
	vec3 c = COLOR.rgb * teinte.rgb;
	float px = max(length(fwidth(p)) * 0.7, 1e-5);      // la taille d'un point de l'image sur le mur (m)
	vec2 pente = vec2(0.0);
	float relief = 0.0, g = lustre, luit = 0.0, sale = 0.0;
	vec3 lueur = vec3(0.0);
	float gros = bruit2(p * 0.11 + centre.xz * 0.37), fin = bruit2(p * 0.9);
	vec3 joint = c * 0.55;
	if (m == 1 || m == 2 || m == 17 || m == 24) {           // briques, pierre de taille, carreaux, parpaings
		vec2 t = m == 1 ? vec2(0.26, 0.088) : (m == 2 ? vec2(0.62, 0.31) : (m == 17 ? vec2(0.34, 0.34) : vec2(0.5, 0.22)));
		float j = m == 1 ? 0.014 : (m == 2 ? 0.014 : 0.010);
		vec4 b = blocs(p, t, m == 17 ? 0.0 : 0.5, j, m == 1 ? 0.012 : 0.022);
		float net = smoothstep(0.75, 0.25, px / t.y);
		joint = m == 1 ? mix(vec3(0.66, 0.60, 0.52), c, 0.25) : c * 0.50;
		vec3 k = c * (m == 1 ? mix(0.72, 1.28, b.y) : mix(0.88, 1.10, b.y));
		if (m == 1) { k = mix(k, k * vec3(0.72, 0.62, 0.66), step(0.86, b.y)); }
		k *= 0.82 + 0.36 * fin;
		float plein = smoothstep(-px * 0.5, px * 0.5 + 0.003, b.x);
		c = mix(c * 0.94, mix(joint, k, plein), net);
		pente = b.zw * net * plein; relief = m == 17 ? 0.15 : 0.42; sale = m == 17 ? 0.0 : 1.0;
		g *= plein;
	} else if (m == 3 || m == 12) {                          // moellons ; pavés
		vec2 t = m == 3 ? vec2(0.40, 0.25) : vec2(0.24, 0.24);
		vec4 b = pierres(p / t);
		float net = smoothstep(0.7, 0.2, px / t.y);
		vec3 k = c * mix(0.74, 1.22, b.y) * (0.80 + 0.40 * fin);
		k = mix(k, k * vec3(1.10, 1.0, 0.86), step(0.6, fract(b.y * 7.3)));
		float plein = smoothstep(0.035, 0.075 + px / t.y, b.x);
		c = mix(c * 0.92, mix(m == 3 ? mix(c, vec3(0.62, 0.57, 0.48), 0.45) * 0.72 : c * 0.42, k, plein), net);
		pente = b.zw * net * plein; relief = 0.65; sale = m == 3 ? 1.0 : 0.0;
	} else if (m == 4 || m == 5 || m == 16) {                // tuiles plates, ardoises, tuiles vernissées : v monte la pente
		vec2 t = m == 5 ? vec2(0.20, 0.155) : vec2(0.175, 0.19);
		float r = floor(p.y / t.y);
		float u = p.x / t.x + 0.5 * mod(r, 2.0);
		vec2 f = vec2(fract(u) - 0.5, fract(p.y / t.y));
		float bas = m == 5 ? 0.0 : 0.30 * (4.0 * f.x * f.x);          // le bas arrondi laisse voir la rangée du dessous
		float cote = step(bas, f.y);
		vec2 id = vec2(floor(u) + (cote < 0.5 ? (f.x > 0.0 ? 0.5 : -0.5) : 0.0), r - (1.0 - cote));
		float tir = h1(id * 2.0 + 11.0);
		float net = smoothstep(0.75, 0.25, px / t.y);
		vec3 base = c;
		if (m == 16) {
			vec2 q = vec2(id.x + 0.5 * mod(id.y, 2.0), id.y * 0.5);
			float a = abs(mod(q.x + q.y, 7.0) - 3.5), b = abs(mod(q.x - q.y, 7.0) - 3.5);
			float d = min(a, b);
			base = d < 0.75 ? vec3(0.80, 0.55, 0.14) : (d < 1.45 ? vec3(0.13, 0.20, 0.12) : (max(a, b) < 2.4 ? vec3(0.16, 0.33, 0.17) : c));
			net = max(net, 0.35);
		}
		vec3 k = base * mix(0.70, 1.26, tir) * (0.84 + 0.32 * fin);
		float ombre = smoothstep(0.0, 0.16 + px / t.y, abs(f.y - bas));                 // l'ombre sous le bord
		float bout = cote > 0.5 ? smoothstep(0.0, 0.09 + px / t.x, 0.5 - abs(f.x)) : 1.0;
		k *= mix(0.45, 1.0, cote > 0.5 ? 1.0 : ombre * 0.55) * mix(0.62, 1.0, bout) * mix(1.12, 0.92, clamp(f.y, 0.0, 1.0));
		c = mix(base * 0.90, k, net);
		c = mix(c, vec3(0.30, 0.34, 0.16), smoothstep(0.60, 0.80, bruit2(p * 0.17 + centre.zx * 0.21)) * 0.35 * (m == 16 ? 0.3 : 1.0));
		pente = vec2((f.x * 1.1) * step(0.0, cote - 0.5), -0.25) * net; relief = 0.35;
	} else if (m == 23) {                                    // tuiles rondes à la romaine
		float t = 0.21;
		float f = fract(p.x / t) - 0.5;
		float r = floor(p.y / 0.36 + 0.5 * step(0.27, abs(f)));
		float fy = fract(p.y / 0.36 + 0.5 * step(0.27, abs(f)));
		float net = smoothstep(0.75, 0.25, px / t);
		float dessus = step(abs(f), 0.27);
		vec3 k = c * mix(0.76, 1.22, h1(vec2(floor(p.x / t) * 2.0 + dessus, r))) * (0.85 + 0.3 * fin);
		k *= dessus > 0.5 ? mix(0.62, 1.0, smoothstep(0.27, 0.18, abs(f))) : 0.62;
		k *= mix(0.62, 1.0, smoothstep(0.0, 0.10, fy));
		c = mix(c * 0.86, k, net);
		pente = vec2(dessus > 0.5 ? f * 3.4 : (f > 0.0 ? -0.7 : 0.7) * 0.6, -0.2) * net; relief = 0.55;
	} else if (m == 6 || m == 7) {                           // planches debout, ou couchées à clins
		vec2 q = m == 6 ? p : p.yx;
		float t = m == 6 ? 0.165 : 0.150;
		float i = floor(q.x / t);
		float f = fract(q.x / t);
		float net = smoothstep(0.7, 0.2, px / t);
		float bout = floor(q.y / 1.9 + h1(vec2(i, 2.0)));
		float tir = h1(vec2(i, bout));
		float veine = bruit2(vec2(q.x * 3.1 + tir * 5.0, q.y * 0.16 + tir));
		float fil = bruit2(vec2(q.x * 9.0, q.y * 0.5 + tir * 3.0));
		float e = min(f, 1.0 - f) * t;
		vec3 k = c * mix(0.78, 1.20, tir) * (0.66 + 0.50 * veine + 0.20 * fil);
#ifdef DEDANS
		k = mix(k, c * 1.05, 0.45);          // ciré : des veines plus discrètes
		c = mix(c, k * mix(0.55, 1.0, smoothstep(0.003, 0.008 + px, e)), net);
#else
		c = mix(c * 0.92, k * mix(0.38, 1.0, smoothstep(0.004, 0.011 + px, e)), net);
#endif
		pente = (m == 6 ? vec2(sign(f - 0.5) * (1.0 - smoothstep(0.0, 0.03, e)), 0.0) : vec2(0.0, -0.45 + 0.9 * step(0.93, f))) * net; relief = 0.4; sale = 1.0;
	} else if (m == 8) {                                     // tôle ondulée
		float a = p.x / 0.105 * 6.2832;
		float net = smoothstep(0.7, 0.2, px / 0.105);
		c *= 1.0 + (0.10 * cos(a)) * net;
		c = mix(c, vec3(0.42, 0.23, 0.13), smoothstep(0.60, 0.78, bruit2(p * vec2(0.35, 0.12) + centre.xz)) * 0.55);
		c *= mix(1.0, 0.55, raie(p.y, 1.8, 0.014));
		pente = vec2(sin(a), 0.0) * net; relief = 0.5;
	} else if (m == 9) {                                     // béton coffré
		vec4 b = blocs(p, vec2(1.6, 0.95), 0.0, 0.012, 0.02);
		c *= mix(0.95, 1.05, b.y) * (0.86 + 0.20 * fin + 0.10 * gros) * mix(0.62, 1.0, smoothstep(0.0, 0.006 + px, b.x));
		pente = b.zw; relief = 0.12; sale = 0.7;
	} else if (m == 11) {                                    // paille en rangs
		float r = p.y / 0.34 + 0.18 * bruit2(vec2(p.x * 0.8, floor(p.y / 0.34)));
		float brin = bruit2(vec2(p.x * 4.2, p.y * 0.30));
		float f = fract(r);
		c *= (0.52 + 0.85 * brin) * mix(0.55, 1.08, smoothstep(0.0, 0.22, f)) * mix(0.84, 1.14, bruit2(vec2(p.x * 1.1, floor(r) * 0.37)));
		pente = vec2((brin - 0.5) * 2.2, -0.3); relief = 0.5;
	} else if (m == 10 || m == 18 || m == 14) {              // vitres, murs de verre, panneaux solaires
		vec2 t = m == 10 ? vec2(0.30, 0.36) : (m == 18 ? vec2(0.95, 1.45) : vec2(0.20, 0.20));
		vec4 b = blocs(p, t, 0.0, m == 10 ? 0.030 : (m == 18 ? 0.055 : 0.010), 0.02);
		float verre = smoothstep(-px, px, b.x);
		vec3 n = normalize(debout), v = normalize(monde - oeil_vu);
		vec3 r = reflect(v, n + 0.02 * vec3(b.y - 0.5, 0.0, fract(b.y * 7.0) - 0.5));
		vec3 ciel = mix(ciel_bas.rgb, ciel_haut.rgb, clamp(r.y * 1.6 + 0.1, 0.0, 1.0)) * 0.74;
		float f = 0.12 + 0.62 * pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 2.5);
		vec3 dedans = m == 14 ? vec3(0.020, 0.045, 0.16) : (m == 18 ? c * 0.26 : vec3(0.05, 0.07, 0.09));
		float bande = smoothstep(0.02, 0.0, abs(fract((p.x + p.y) * 0.42 + centre.x * 0.1) - 0.5) - 0.13);        // le trait clair du reflet
		vec3 vitre = mix(dedans * (0.8 + 0.4 * b.y), ciel, f) + bande * 0.045 * ciel_haut.rgb;
		c = mix(c, vitre, verre);
		g = mix(0.25, 0.92, verre);
		if (m != 14) {
			float qui = h1(vec2(floor(fract(UV.y * 64.0) * 40.0) * 1.37, 3.0) + floor(centre.xz * 4.0));      // chaque vitre a son tirage (outils/modeles3d/vitres.py)
			float vit = step(m == 10 ? 0.30 : 0.45, qui) * smoothstep(0.35, 0.75, nuit) * allume * (1.0 - noir);
			lueur = vec3(1.0, 0.62, 0.26) * (m == 18 && fract(qui * 9.0) > 0.5 ? vec3(0.75, 1.15, 1.9) : vec3(1.0)) * vit * verre * (0.75 + 0.5 * bruit2(p * 0.4 + qui)) * 1.15;
		}
	} else if (m == 13) {                                    // vitrail
		vec4 b = pierres(p / vec2(0.17, 0.21));
		float k = b.y * 5.0;
		vec3 v = k < 1.0 ? vec3(0.62, 0.06, 0.07) : (k < 2.0 ? vec3(0.06, 0.13, 0.55) : (k < 3.0 ? vec3(0.80, 0.52, 0.08) : (k < 4.0 ? vec3(0.07, 0.36, 0.20) : vec3(0.10, 0.26, 0.60))));
		float plein = smoothstep(0.03, 0.06 + px * 4.0, b.x);
		c = mix(vec3(0.03), v * 0.72, plein);
		g = 0.75 * plein;
		lueur = v * plein * (0.10 + 0.95 * smoothstep(0.35, 0.75, nuit) * allume);
	} else if (m == 19) {                                    // toile rayée
		c = mix(c, vec3(0.88, 0.82, 0.68), smoothstep(-px / 0.24, px / 0.24, abs(fract(p.x / 0.48) - 0.5) - 0.25));
		c *= 0.92 + 0.16 * fin;
	} else if (m == 20) {                                    // eau d'un bassin
		vec2 q = monde.xz * 0.55;
		float a = bruit2(q + TIME * vec2(0.020, 0.013)), b = bruit2(q * 1.7 - TIME * vec2(0.017, 0.024));
		pente = vec2(a - b, a + b - 1.0) * 1.1; relief = 0.5;
		vec3 v = normalize(monde - oeil_vu);
		float f = 0.12 + 0.75 * pow(1.0 - clamp(-v.y, 0.0, 1.0), 3.0);
		c = mix(c * (0.85 + 0.5 * smoothstep(0.52, 0.66, a * 0.5 + b * 0.5)), mix(ciel_bas.rgb, ciel_haut.rgb, 0.6), f);
		g = 0.95;
	} else if (m == 21) {                                    // terre battue, gravier
		c *= 0.62 + 0.42 * fin + 0.34 * gros;
		pente = vec2(dFdx(fin), dFdy(fin)) * 0.0;
	} else if (m == 22) {                                    // ce qui luit
		
#ifdef DEDANS
		lueur = c * mix(0.15, 1.7, lampes) * allume * (1.0 - noir);
#else
		lueur = c * mix(0.35, 1.9, nuit) * allume * (1.0 - noir);
#endif
	} else if (m == 15) {                                    // métal lisse
		c *= 0.90 + 0.20 * gros;
	} else if (m == 25) {                                    // jardin : terre et rangs de verdure
		float r = raie(p.y, 0.42, 0.24);
		float t = bruit2(p * 1.4);
		c = mix(vec3(0.13, 0.085, 0.05) * (0.7 + 0.6 * fin), c * (0.55 + 0.95 * t), r * smoothstep(0.35, 0.5, t));
	} else {                                                 // enduit
		c *= 0.84 + 0.14 * fin + 0.18 * gros;
		sale = 1.0;
	}
	float bas = 1.0;
#ifdef DEDANS
	sale = 0.0;                           // à l'abri, pas de coulures
#endif
	if (sale > 0.0 && abs(debout.y) < 0.5) {                 // le pied des murs est sale, des coulures descendent
		float h = p.y;
		bas = mix(1.0, 0.68 + 0.32 * smoothstep(0.0, 0.55, h + 0.35 * (gros - 0.5)), sale);
		bas *= 1.0 - 0.14 * sale * smoothstep(0.55, 0.75, bruit2(vec2(p.x * 0.55, p.y * 0.05 + centre.x)));
	}
	c *= bas * 0.78;
	if (relief > 0.0) {                                      // la matière prend la lumière
		vec3 x = dFdx(VERTEX), y = dFdy(VERTEX);
		vec2 a = dFdx(UV2), b = dFdy(UV2);
		vec3 q1 = cross(y, NORMAL), q2 = cross(NORMAL, x);
		vec3 t = q1 * a.x + q2 * b.x, s = q1 * a.y + q2 * b.y;
		float k = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-20));
		NORMAL = normalize(NORMAL + (t * pente.x + s * pente.y) * k * relief);
	}
	c /= 1.0 + 0.75 * max(0.0, dot(c, vec3(0.3, 0.59, 0.11)) - 0.42);        // les blancs gardent leur dessin au grand soleil
	float ng = m == 20 ? 0.0 : neige_ici(monde, normalize(debout), 0.0);      // elle fond dans l'eau
	c = mix(c, vec3(0.80, 0.87, 0.95), ng);
	g *= 1.0 - ng;
	c = mix(c, vec3(0.012, 0.010, 0.009), 0.94 * roussi(monde));
#ifdef DEDANS
	if (!FRONT_FACING) {                  // l'épaisseur d'un mur coupé
		c = vec3(0.0);
		lueur = vec3(0.31, 0.20, 0.145);      // uni, sans lumière : on lit le mur plein
		g = 0.0;
	}
#endif
	ALBEDO = c * a_l_ombre(monde);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = mix(0.95, 0.12, g);
	SPECULAR = 0.5;
	reflet = g;
	creux = COLOR.a;
	EMISSION = lisere(NORMAL, VIEW, ALBEDO, COLOR.a) + lueur * (1.0 - ng);
#ifdef DEDANS
	if (!FRONT_FACING) { NORMAL = vec3(0.0, 0.0, 1.0); EMISSION = lueur; AO = 1.0; creux = 1.0; }
#endif
}

void light() {
	DIFFUSE_LIGHT += eclaire(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, creux);
	SPECULAR_LIGHT += brille(NORMAL, LIGHT, VIEW, ATTENUATION, LIGHT_COLOR, reflet);
}
