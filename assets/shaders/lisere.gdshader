shader_type canvas_item;
render_mode unshaded;
// Liseré d'un pixel fin autour d'un personnage : ne peint que le bord extérieur de sa silhouette.
// cadre : l'image montrée dans la feuille (gauche, haut, droite, bas, en UV), pour ne jamais lire
// l'image voisine.
uniform vec4 couleur : source_color = vec4(1.0);
uniform float force = 1.0;
uniform vec4 cadre = vec4(0.0, 0.0, 1.0, 1.0);

float plein(sampler2D tex, vec2 uv) {
	if (uv.x < cadre.x || uv.y < cadre.y || uv.x >= cadre.z || uv.y >= cadre.w) {
		return 0.0;
	}
	return step(0.5, texture(tex, uv).a);
}

void fragment() {
	vec2 p = 1.0 / vec2(textureSize(TEXTURE, 0));      // un pixel fin de la feuille
	float dedans = plein(TEXTURE, UV);
	float bord = max(max(plein(TEXTURE, UV + vec2(p.x, 0.0)), plein(TEXTURE, UV - vec2(p.x, 0.0))),
		max(plein(TEXTURE, UV + vec2(0.0, p.y)), plein(TEXTURE, UV - vec2(0.0, p.y))));
	COLOR = vec4(couleur.rgb, couleur.a * bord * (1.0 - dedans) * force);
}
