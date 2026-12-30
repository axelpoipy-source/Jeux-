shader_type canvas_item;
// L'ombre couchée d'un personnage : pleine à ses pieds, de plus en plus légère vers la tête.
uniform vec3 teinte : source_color = vec3(0.0);
uniform float force = 0.5;
uniform float doux = 0.0;     // une image lisse garde un bord fondu, une image au pixel un bord franc
varying float haut;
varying float opacite;

void vertex() {
	haut = -VERTEX.y;
	opacite = COLOR.a;
}

void fragment() {
	COLOR = vec4(teinte, (doux > 0.0 ? smoothstep(0.5 - doux, 0.5 + doux, texture(TEXTURE, UV).a) : step(0.5, texture(TEXTURE, UV).a)) * opacite * force * mix(1.0, 0.5, clamp(haut / 30.0, 0.0, 1.0)));
}
