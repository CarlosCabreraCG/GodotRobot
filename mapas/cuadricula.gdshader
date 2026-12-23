shader_type spatial;
// Color liso con lineas cada metro en coordenadas del mundo, para medir a simple vista.
uniform vec3 color : source_color = vec3(0.6);
varying vec3 posicion;
varying vec3 normal_mundo;

void vertex() {
	posicion = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float linea(float valor) {
	float distancia = abs(fract(valor + 0.5) - 0.5);
	float ancho = max(fwidth(valor), 0.0001);
	return (1.0 - smoothstep(0.02, 0.02 + ancho * 1.5, distancia)) * clamp(1.0 - ancho * 3.0, 0.0, 1.0);
}

void fragment() {
	vec3 n = abs(normal_mundo);
	float marca;
	if (n.y > 0.5) {
		marca = max(linea(posicion.x), linea(posicion.z));
	} else if (n.x > n.z) {
		marca = max(linea(posicion.y), linea(posicion.z));
	} else {
		marca = max(linea(posicion.x), linea(posicion.y));
	}
	ALBEDO = color * (1.0 - 0.25 * marca);
	ROUGHNESS = 0.95;
}
