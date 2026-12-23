shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_lambert, specular_disabled;
// Marca de la zona de salida. UV va de 0 a 1; v = 0 junto a la pared.
uniform vec3 color : source_color = vec3(0.4);
uniform vec3 franja_oscura : source_color = vec3(0.086, 0.196, 0.227);
uniform vec3 franja_clara : source_color = vec3(0.95, 0.46, 0.18);
uniform vec2 medidas = vec2(4.0, 3.5);
uniform float relleno = 0.0;   // Opacidad del interior.
uniform float brillo = 0.0;
uniform bool alarma = false;   // Borde de franjas y avance de la cuenta.
uniform float avance : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 lugar = UV * medidas;
	vec2 al_borde = min(lugar, medidas - lugar);
	float distancia = al_borde.x;
	distancia = min(distancia, al_borde.y);
	float borde = 1.0 - step(0.22, distancia);
	vec3 tinta = color;
	if (alarma) {
		float onda = (lugar.x + lugar.y) * 1.6;
		float ancho = max(fwidth(onda), 0.001);
		float banda = abs(fract(onda) - 0.5) * 2.0;
		vec3 franja = mix(franja_oscura, franja_clara, smoothstep(0.5 - ancho, 0.5 + ancho, banda));
		tinta = mix(color, franja, borde);
	}
	float lleno = alarma ? 1.0 - step(avance * medidas.y, lugar.y) : 0.0;
	ALBEDO = tinta;
	EMISSION = tinta * (brillo + lleno * 0.35 * (1.0 - borde));
	ALPHA = max(borde * 0.95, relleno + lleno * 0.5);
	ROUGHNESS = 0.9;
}
