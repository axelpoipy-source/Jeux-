shader_type canvas_item;
// Comme incruste.gdshader, pour les figurants filmés en 3D (version 3D) : ils ont déjà leur modelé ; la scène leur donne
// sa lumière (un côté chaud, l'autre dans l'ombre, un liseré), sa brume, et ses brins devant les pieds. Tout en douceur.
uniform vec2 source = vec2(0.0, -1.0);   // direction de la lumière, vue du personnage
uniform float sens = 1.0;                // -1 : dessin retourné
uniform vec3 clair : source_color = vec3(1.0);
uniform vec3 sombre : source_color = vec3(0.6);
uniform vec3 contour : source_color = vec3(0.1);
uniform vec3 brume : source_color = vec3(0.5);
uniform float voile = 0.0;
uniform float force = 1.0;
uniform float face = 0.0;                // 1 : éclairé de devant, -1 : à contre-jour
uniform float pieds = 0.0;               // hauteur des brins devant les pieds, en demi-unités
uniform float grain = 1.0;
uniform float fin = 4.0;                 // pixels du dessin par unité
varying vec2 local;
varying float decor;
varying vec4 teinte;

void vertex() {
	local = VERTEX;
	decor = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x / grain * 0.5;
	teinte = COLOR;
}

float plein(sampler2D t, vec2 uv) {
	return textureLod(t, uv, 1.0).a;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb *= teinte.rgb;
	if (c.a > 0.01) {
		vec2 u = TEXTURE_PIXEL_SIZE * fin;       // une unité
		vec2 pas = normalize(source) * vec2(sens, 1.0) * u;
		float devant = 0.0;
		float derriere = 0.0;
		for (int k = 1; k <= 5; k++) {
			float f = float(k) * 0.8;
			devant += plein(TEXTURE, UV + pas * f);
			derriere += plein(TEXTURE, UV - pas * f);
		}
		float t = smoothstep(0.0, 1.0, 0.5 + face * 0.4 + (derriere - devant) * 0.13);
		vec3 fonce = c.rgb * sombre;
		vec3 vif = c.rgb * mix(vec3(1.0), clair * 1.25, force);
		vec3 r = mix(fonce, vif, t * mix(0.55, 1.0, force));
		// le liseré : le bord tourné vers la lumière
		float bord = 1.0 - smoothstep(0.25, 0.95, plein(TEXTURE, UV + pas * 0.55));
		r = mix(r, clair, bord * 0.42 * force);
		c.rgb = mix(r, brume, voile);
	}
	float haut = -local.y;                // hauteur au-dessus des pieds
	c.rgb *= mix(0.70, 1.0, smoothstep(-1.0, 5.0, haut));
	// les brins devant les pieds : des lames fines, en place dans le décor
	float col = decor * 1.6;
	float g = fract(sin(floor(col) * 12.9898) * 43758.5453);
	float lame = g * g * pieds * 0.5 * (1.0 - abs(fract(col) - 0.5) * 1.7);
	c.a *= smoothstep(-0.25, 0.25, haut + 1.2 - lame) * step(0.001, pieds) + 1.0 - step(0.001, pieds);
	COLOR = vec4(c.rgb, c.a * teinte.a);
}
