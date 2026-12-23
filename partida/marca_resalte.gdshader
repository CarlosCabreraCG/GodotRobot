shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Marca sobre lo resaltado, siempre de frente y con un tamano minimo en pantalla:
// una diana para el robot y ondas de radar para quien escanea.

uniform vec4 tinte : source_color = vec4(0.1, 0.9, 1.0, 1.0);
uniform float fuerza : hint_range(0.0, 1.0) = 1.0;
uniform bool radar = false;

void vertex() {
	vec3 centro = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float escala = max(1.0, -centro.z * 0.07);
	centro.y += (escala - 1.0) * 0.7;
	POSITION = PROJECTION_MATRIX * vec4(centro + vec3(VERTEX.xy * escala, 0.0), 1.0);
}

float trazo(float d, float grosor) {
	return 1.0 - smoothstep(grosor - 0.02, grosor + 0.02, abs(d));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float lleno;
	float contorno;
	if (radar) {
		// Punto y tres arcos que se abren hacia arriba.
		vec2 q = p + vec2(0.0, 0.65);
		float r = length(q);
		float abertura = smoothstep(0.62, 0.68, q.y / max(r, 0.001));
		float onda = 0.0;
		float halo = 1.0 - smoothstep(0.24, 0.28, r);
		lleno = 1.0 - smoothstep(0.15, 0.19, r);
		for (int i = 1; i <= 3; i++) {
			float d = r - 0.2 - 0.34 * float(i);
			float viva = 0.45 + 0.55 * step(fract(TIME * 1.6) * 3.0, float(i)) ;
			onda = max(onda, trazo(d, 0.075) * abertura * viva);
			halo = max(halo, trazo(d, 0.14) * abertura);
		}
		lleno = max(lleno, onda);
		contorno = halo;
	} else {
		// Rombo hueco con un punto en el centro y cuatro muescas.
		float d = abs(p.x) + abs(p.y);
		float late = 0.72 + 0.06 * sin(TIME * 8.0);
		lleno = max(trazo(d - late, 0.09), 1.0 - smoothstep(0.2, 0.24, d));
		contorno = max(trazo(d - late, 0.18), 1.0 - smoothstep(0.32, 0.36, d));
	}
	ALBEDO = mix(vec3(0.03, 0.03, 0.06), mix(tinte.rgb, vec3(1.0), 0.25), lleno);
	ALPHA = fuerza * max(lleno, contorno * 0.85);
}
