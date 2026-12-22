shader_type canvas_item;
// La caméra de la cinématique : l'image peinte dans l'atelier, déplacée et agrandie sans aucun arrondi. Chaque pixel
// d'art garde ses bords nets, lissés sur un seul pixel d'écran : rien ne saute ni ne scintille quand elle bouge.
render_mode unshaded;
uniform vec2 decor;         // taille du décor, en unités
uniform vec2 tableau;       // taille montrée à l'écran
uniform vec2 lieu;          // place du milieu haut du décor dans le tableau
uniform float zoom = 1.0;

varying vec4 teinte;

void vertex() {
	teinte = COLOR;
}

void fragment() {
	vec2 u = (UV * tableau - lieu) / zoom;
	vec2 taille = vec2(textureSize(TEXTURE, 0));
	vec2 p = (u / decor + vec2(0.5, 0.0)) * taille;
	vec2 bord = floor(p + 0.5);
	p = bord + clamp((p - bord) / max(fwidth(p), vec2(0.0001)), -0.5, 0.5);
	COLOR = vec4(texture(TEXTURE, p / taille).rgb, 1.0) * teinte;
}
