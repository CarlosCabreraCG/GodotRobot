shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Flechas que avanzan a la velocidad real de la cinta. En reposo, hacia -Z.
uniform vec3 goma : source_color = vec3(0.13, 0.2, 0.22);
uniform vec3 flecha : source_color = vec3(0.93, 0.8, 0.5);
uniform vec2 medidas = vec2(2.4, 10.0);
uniform float rapidez = 3.0;
uniform float sentido = 1.0;

void fragment() {
	vec2 lugar = (UV - 0.5) * medidas;
	float avance = lugar.y * sentido + TIME * rapidez;
	float lado = abs(lugar.x) / (medidas.x * 0.5);
	// Galones en punta cada 2 m.
	float galon = fract((avance - lado * 0.8) / 2.0);
	float borde = max(fwidth(avance) * 0.5, 0.002);
	float pinta = smoothstep(0.0, borde, galon) * (1.0 - smoothstep(0.28, 0.28 + borde, galon));
	pinta *= 1.0 - step(0.72, lado);
	float lama = step(0.93, fract(avance * 2.0)) * 0.35;
	ALBEDO = mix(goma * (1.0 - lama), flecha, pinta);
	EMISSION = flecha * pinta * 0.25;
	ROUGHNESS = 0.9;
}
