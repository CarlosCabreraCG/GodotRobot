shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// Material unico del mapa. Lo usa piezas_repetidas.gd, que guarda en cada vertice:
//   CUSTOM0 = color fijo; UV.x = 1 si usa el tono de la copia, con el brillo UV.y;
//   UV2 = (rugosidad, emision).
// Datos de cada copia: INSTANCE_CUSTOM = (tono, giro en rad/s sobre z, fase, emision; negativa oscurece).
const int TONO_PELIGRO = 31;
uniform vec3 tonos[32] : source_color;
uniform vec3 color_foso : source_color = vec3(0.45, 0.09, 0.04);
uniform vec3 color_nave : source_color = vec3(0.06, 0.14, 0.17);
varying vec3 tinta;
varying vec3 lugar;
varying vec2 acabado;
varying float franjas;

void vertex() {
	float angulo = INSTANCE_CUSTOM.y * TIME + INSTANCE_CUSTOM.z;
	float s = sin(angulo);
	float c = cos(angulo);
	mat2 giro = mat2(vec2(c, s), vec2(-s, c));
	VERTEX.xy = giro * VERTEX.xy;
	NORMAL.xy = giro * NORMAL.xy;
	lugar = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	int tono = int(INSTANCE_CUSTOM.x + 0.5);
	tinta = UV.x > 0.5 ? tonos[tono] * UV.y : CUSTOM0.rgb;
	tinta *= 1.0 + min(INSTANCE_CUSTOM.w, 0.0);
	acabado = vec2(UV2.x, UV2.y + max(INSTANCE_CUSTOM.w, 0.0));
	franjas = tono == TONO_PELIGRO ? 1.0 : 0.0;
}

void fragment() {
	vec3 color = tinta;
	if (franjas > 0.5) {
		float onda = (lugar.x + lugar.z + lugar.y) * 1.25;
		float ancho = max(fwidth(onda), 0.001);
		float banda = abs(fract(onda) - 0.5) * 2.0;
		color = mix(tonos[0], tonos[3], smoothstep(0.5 - ancho, 0.5 + ancho, banda));
	}
	// El foso se hunde en rojo y lo alto de la nave, en penumbra.
	float hondo = smoothstep(-0.4, -6.5, lugar.y);
	float alto = smoothstep(8.5, 16.0, lugar.y) * (1.0 - min(acabado.y, 1.0));
	ALBEDO = mix(color * (1.0 - hondo * 0.6), color_nave, alto * 0.75);
	ROUGHNESS = acabado.x;
	SPECULAR = 0.35;
	EMISSION = color * acabado.y + color_foso * hondo;
}
