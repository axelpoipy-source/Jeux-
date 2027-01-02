shader_type canvas_item;
render_mode unshaded;
// Les bords des feuilles et des brins sont découpés dans leur matière : le lissage du moteur ne les voit pas. On cherche
// ici, sur l'image finie, le sens de chaque bord et l'on fond ses marches le long de lui (principe du FXAA).
uniform sampler2D image : hint_screen_texture, repeat_disable, filter_linear;
// Les points que le moteur a vraiment dessinés, quand il en dessine moins que l'écran n'en a (agrandi.gdshader les agrandit
// ensuite) ; zéro : autant que l'écran.
uniform vec2 dessines = vec2(0.0);

// (la copie de l'écran se lit sans fondu entre pixels : on mêle les deux voisins nous-mêmes)
float clarte(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 p = dessines.x > 0.0 ? 1.0 / dessines : SCREEN_PIXEL_SIZE;
	vec2 u = dessines.x > 0.0 ? (floor(SCREEN_UV * dessines) + 0.5) * p : SCREEN_UV;
	vec3 ici = textureLod(image, u, 0.0).rgb;
	float m = clarte(ici);
	float n = clarte(textureLod(image, u + vec2(0.0, -p.y), 0.0).rgb);
	float s = clarte(textureLod(image, u + vec2(0.0, p.y), 0.0).rgb);
	float e = clarte(textureLod(image, u + vec2(p.x, 0.0), 0.0).rgb);
	float o = clarte(textureLod(image, u + vec2(-p.x, 0.0), 0.0).rgb);
	float haut = max(m, max(max(n, s), max(e, o)));
	float bas = min(m, min(min(n, s), min(e, o)));
	float ecart = haut - bas;
	if (ecart < max(0.045, haut * 0.14)) {
		// loin d'un bord, le dessin des matières se raffermit un peu, sans jamais dépasser ses voisins : les textures restent nettes au loin
		float vif = clamp(m + 0.55 * (m - 0.25 * (n + s + e + o)), bas, haut);
		COLOR = vec4(ici * (vif + 0.01) / (m + 0.01), 1.0);
	} else {
		float ne = clarte(textureLod(image, u + vec2(p.x, -p.y), 0.0).rgb);
		float no = clarte(textureLod(image, u + vec2(-p.x, -p.y), 0.0).rgb);
		float se = clarte(textureLod(image, u + p, 0.0).rgb);
		float so = clarte(textureLod(image, u + vec2(-p.x, p.y), 0.0).rgb);
		float couche = abs(no + so - 2.0 * o) + 2.0 * abs(n + s - 2.0 * m) + abs(ne + se - 2.0 * e);
		float debout = abs(no + ne - 2.0 * n) + 2.0 * abs(o + e - 2.0 * m) + abs(so + se - 2.0 * s);
		bool horizontal = couche >= debout;
		float a = horizontal ? n : o;
		float b = horizontal ? s : e;
		float ga = abs(a - m);
		float gb = abs(b - m);
		vec2 vers = horizontal ? vec2(0.0, p.y) : vec2(p.x, 0.0);
		if (ga >= gb) { vers = -vers; }
		float moitie = 0.5 * (m + (ga >= gb ? a : b));
		float seuil = 0.25 * max(ga, gb);
		vec2 pas = horizontal ? vec2(p.x, 0.0) : vec2(0.0, p.y);
		// jusqu'où court le bord, de chaque côté
		float d1 = 1.0, d2 = 1.0, l1 = 0.0, l2 = 0.0;
		bool f1 = false, f2 = false;
		for (int i = 0; i < 9; i++) {
			if (!f1) { l1 = 0.5 * (clarte(textureLod(image, u - pas * d1, 0.0).rgb) + clarte(textureLod(image, u + vers - pas * d1, 0.0).rgb)) - moitie; f1 = abs(l1) >= seuil; if (!f1) { d1 += i < 4 ? 1.0 : 2.0; } }
			if (!f2) { l2 = 0.5 * (clarte(textureLod(image, u + pas * d2, 0.0).rgb) + clarte(textureLod(image, u + vers + pas * d2, 0.0).rgb)) - moitie; f2 = abs(l2) >= seuil; if (!f2) { d2 += i < 4 ? 1.0 : 2.0; } }
			if (f1 && f2) { break; }
		}
		float d = min(d1, d2);
		bool bon = ((d1 < d2 ? l1 : l2) < 0.0) != (m - moitie < 0.0);
		float fondu = bon ? 0.5 - d / (d1 + d2) : 0.0;
		// un grain seul, plus petit qu'une marche
		float moy = (2.0 * (n + s + e + o) + ne + no + se + so) / 12.0;
		float seul = smoothstep(0.0, 1.0, clamp(abs(moy - m) / ecart, 0.0, 1.0));
		fondu = max(fondu, seul * seul * 0.45);
		COLOR = vec4(mix(ici, textureLod(image, u + vers, 0.0).rgb, fondu), 1.0);
	}
}
