shader_type canvas_item;
// Teinte de saison par échange de couleurs de la palette : chaque couleur source (src) est
// remplacée par sa couleur de saison (dst), ou par dst_chaud dans les zones chaudes (désert),
// où il ne neige pas. force : 0 = couleurs d'origine, 1 = saison pleinement installée.

uniform int n = 0;
uniform vec4 src[8];
uniform vec4 dst[8];
uniform vec4 dst_chaud[8];
uniform int nz = 0;
uniform vec2 zones[8];
uniform float force = 1.0;
// Vent : la cime se déplace de vent * souplesse px par px de hauteur, le pied reste fixe.
// L'origine des sprites est en bas au centre : la hauteur est -VERTEX.y.
uniform float vent = 0.0;
uniform float souplesse = 0.0;

varying vec2 monde_pos;

void vertex() {
	monde_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	if (souplesse > 0.0) {
		// chaque plante est un peu décalée : la rafale traverse le paysage
		float local_v = vent * (0.8 + 0.2 * sin(monde_pos.x * 0.05 - TIME * 1.7));
		VERTEX.x += local_v * souplesse * max(0.0, -VERTEX.y);
	}
}

void fragment() {
	vec4 c = COLOR;
	bool chaud = false;
	for (int i = 0; i < nz; i++) {
		if (monde_pos.x >= zones[i].x && monde_pos.x < zones[i].y) {
			chaud = true;
		}
	}
	for (int i = 0; i < n; i++) {
		if (distance(c.rgb, src[i].rgb) < 0.02) {
			vec3 cible = chaud ? dst_chaud[i].rgb : dst[i].rgb;
			c.rgb = mix(c.rgb, cible, force);
			break;
		}
	}
	COLOR = c;
}
