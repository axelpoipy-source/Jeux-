shader_type canvas_item;
// Teintes choisies par le joueur (scripts/apparence.gd) : chaque couleur « de » du dessin devient la
// couleur « vers » de même rang. Comprend aussi la coupe à la ligne d'eau de dans_l_eau.gd : un
// sprite n'a qu'un seul matériau.
uniform vec3 de[72];
uniform vec3 vers[72];
uniform int nombre = 0;
uniform float coupe = 1000.0;     // ordonnée locale du sprite sous laquelle on ne voit plus rien
uniform vec4 eau : source_color = vec4(0.0);
varying float ly;

void vertex() {
	ly = VERTEX.y;
}

void fragment() {
	if (ly > coupe) {
		discard;
	}
	vec3 c = texture(TEXTURE, UV).rgb;
	for (int i = 0; i < nombre; i++) {
		vec3 e = abs(c - de[i]);
		if (max(e.r, max(e.g, e.b)) < 0.0018) {     // moins d'un demi-niveau sur 255
			COLOR.rgb = vers[i];
			break;
		}
	}
	// le corps se teinte d'eau juste au-dessus de la surface
	if (coupe - ly < 1.5) {
		COLOR.rgb = mix(COLOR.rgb, eau.rgb, 0.45 * COLOR.a);
	}
}
