class_name Houle3D
## La houle de la mer pour ce qui flotte : le même calcul que assets/shaders/relief/vagues.gdshaderinc (vague_mer), à
## retoucher ensemble. p : mètres de la vue 3D ; d : mètres de la ligne d'eau, vers le large. Réglages : data/vue3d.json « vagues ».

const VAGUE_S := 6.5


static func hauteur(p: Vector2, d: float, t: float, force: float) -> float:
	if d <= 0.0:
		return 0.0
	var retard := 0.50 * sin(p.x * 0.047 + p.y * 0.019 + 0.8) + 0.38 * sin(p.y * 0.061 - p.x * 0.031 + 2.1)
	var u := t / VAGUE_S + retard + 2.6 * log(1.0 + d / 22.0)
	var f := u - floorf(u)
	var k := floorf(u + 0.5)
	var s := maxf(1.0 - f / 0.56 if f < 0.5 else 1.0 - (1.0 - f) / lerpf(0.17, 0.44, smoothstep(8.0, 26.0, d)), 0.0)
	s = lerpf(s * s, s * s * (3.0 - 2.0 * s), smoothstep(8.0, 20.0, d))
	var b := (d - 8.0) / 5.5
	var haut := (0.17 + 0.38 * exp(-b * b)) * smoothstep(0.0, 5.0, d) * (1.0 - 0.45 * smoothstep(40.0, 90.0, d))
	return s * haut * (0.70 + 0.30 * sin(k * 2.4 + p.x * 0.11 + p.y * 0.083)) * force
