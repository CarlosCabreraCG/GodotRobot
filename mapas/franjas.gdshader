shader_type spatial;
// Franjas diagonales de peligro, en las coordenadas de la pieza.
uniform vec3 oscura : source_color = vec3(0.086, 0.196, 0.227);
uniform vec3 clara : source_color = vec3(0.95, 0.46, 0.18);
varying vec3 lugar;

void vertex() {
	lugar = VERTEX;
}

void fragment() {
	float onda = (lugar.x + lugar.y) * 0.9;
	float ancho = max(fwidth(onda), 0.001);
	float banda = abs(fract(onda) - 0.5) * 2.0;
	ALBEDO = mix(oscura, clara, smoothstep(0.5 - ancho, 0.5 + ancho, banda));
	ROUGHNESS = 0.6;
}
