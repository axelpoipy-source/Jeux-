shader_type canvas_item;
// Un personnage de la cinématique fondu dans son décor : éclairé du côté de la lumière de la scène, dans l'ombre de
// l'autre, contour teinté au lieu d'être noir, brume selon la distance, pieds pris dans l'herbe, la neige ou la poussière.
// Reprend les teintes choisies d'apparence.gdshader (« de » -> « vers ») : un sprite n'a qu'un seul matériau.
uniform vec3 de[72];
uniform vec3 vers[72];
uniform int nombre = 0;
uniform vec2 source = vec2(0.0, -1.0);   // direction de la lumière, vue du personnage
uniform float sens = 1.0;                // -1 : dessin retourné
uniform vec3 clair : source_color = vec3(1.0);
uniform vec3 sombre : source_color = vec3(0.6);
uniform vec3 contour : source_color = vec3(0.1);
uniform vec3 brume : source_color = vec3(0.5);
uniform float voile = 0.0;               // part de brume
uniform float force = 1.0;               // force de la lumière (elle baisse loin du feu)
uniform float face = 0.0;                // 1 : la lumière est devant lui (on le voit éclairé), -1 : derrière lui (à contre-jour)
uniform float pieds = 0.0;               // hauteur des brins devant les pieds, en pixels d'art
uniform float grain = 1.0;               // pixels d'atelier par pixel d'art
varying vec2 local;
varying float decor;     // colonne du décor : les brins restent en place quand on passe derrière
varying vec4 teinte;      // teinte et opacité de la scène

void vertex() {
	local = VERTEX * 2.0;
	decor = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x / grain;
	teinte = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	for (int i = 0; i < nombre && c.a > 0.5; i++) {
		vec3 e = abs(c.rgb - de[i]);
		if (max(e.r, max(e.g, e.b)) < 0.0018) {
			c.rgb = vers[i];
			break;
		}
	}
	c.rgb *= teinte.rgb;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float colonne = floor(decor);
	float brin = fract(sin(colonne * 12.9898) * 43758.5453);
	if (-local.y < brin * brin * pieds) {
		c.a = 0.0;
	}
	if (c.a > 0.5) {
		// distance au bord, vers la lumière et à l'opposé : le modelé, en quatre tons francs
		vec2 pas = normalize(source) * vec2(sens, 1.0) * px;
		float devant = 7.0;
		float derriere = 7.0;
		for (int k = 6; k >= 1; k--) {
			if (step(0.5, texture(TEXTURE, UV + pas * float(k)).a) < 0.5) {
				devant = float(k);
			}
			if (step(0.5, texture(TEXTURE, UV - pas * float(k)).a) < 0.5) {
				derriere = float(k);
			}
		}
		float t = clamp(0.5 + face * 0.4 + (derriere - devant) / 9.0, 0.0, 1.0);
		t = floor(t * 3.0 + 0.5) / 3.0;
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		float libre = step(0.5, texture(TEXTURE, UV + vec2(px.x, 0.0)).a) * step(0.5, texture(TEXTURE, UV - vec2(px.x, 0.0)).a) * step(0.5, texture(TEXTURE, UV + vec2(0.0, px.y)).a) * step(0.5, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
		vec3 fonce = c.rgb * sombre;
		vec3 vif = c.rgb * mix(vec3(1.0), clair * 1.25, force);
		vec3 r = mix(fonce, vif, t * mix(0.55, 1.0, force));
		if (libre < 0.5 && lum < 0.3) {
			r = mix(contour, r, 0.35);
			if (devant < 1.5) {
				r = mix(r, clair, 0.5 * force);      // le liseré de lumière
			}
		} else if (devant < 2.5) {
			r = mix(r, clair, 0.16 * force);
		}
		r *= mix(0.72, 1.0, smoothstep(0.0, 9.0, -local.y));     // le sol assombrit les chevilles
		c.rgb = mix(r, brume, voile);
	}
	COLOR = vec4(c.rgb, c.a * teinte.a);
}
