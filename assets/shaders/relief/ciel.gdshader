shader_type sky;
#include "res://assets/shaders/relief/ciel.gdshaderinc"

void sky() {
	COLOR = peindre_ciel(EYEDIR, TIME, true);
}
