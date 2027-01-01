shader_type sky;
#include "res://assets/shaders/relief/ciel.gdshaderinc"

uniform vec4 vide : source_color = vec4(0.0);      // dans un grand bâtiment : l'épaisseur des murs et des planchers, unie

void sky() {
	COLOR = vide.a > 0.5 ? vide.rgb : peindre_ciel(EYEDIR, TIME, true);
}
