shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_mix, shadows_disabled;
// Nube acotada: mide cuanto vapor atraviesa la mirada hasta lo primero que hay detras.
uniform sampler2D fondo : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 claro : source_color = vec3(0.93, 0.95, 0.94);
uniform vec3 umbra : source_color = vec3(0.66, 0.74, 0.75);
uniform vec3 media = vec3(3.0, 1.8, 3.0);
uniform float densidad = 0.95;
uniform float cantidad = 0.0;
varying vec3 pixel;
varying flat vec3 camara;

void vertex() {
	pixel = VERTEX;
	camara = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

float ondas(vec3 p) {
	return sin(p.x * 1.7 + TIME * 0.9) * sin(p.y * 2.1 - TIME * 1.6) + sin(p.z * 1.9 - TIME * 0.7) * sin(p.x * 1.1 + p.y * 1.3);
}

void fragment() {
	vec3 rayo = normalize(pixel - camara);
	vec3 a = (-media - camara) / rayo;
	vec3 b = (media - camara) / rayo;
	vec3 cerca = min(a, b);
	vec3 lejos = max(a, b);
	float entra = max(max(cerca.x, max(cerca.y, cerca.z)), 0.0);
	float sale = min(lejos.x, min(lejos.y, lejos.z));
	float z = texture(fondo, SCREEN_UV).r;
	vec4 vista = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, z) * 2.0 - 1.0, 1.0);
	sale = min(sale, length(vista.xyz / vista.w));
	// Cuatro muestras: los bordes se deshacen en bocanadas y el centro es macizo.
	float tramo = max(sale - entra, 0.0);
	float suma = 0.0;
	float bulto = 0.0;
	for (int i = 0; i < 4; i++) {
		vec3 p = camara + rayo * (entra + tramo * (float(i) + 0.5) / 4.0);
		vec3 al_borde = media - abs(p);
		// El suelo no es un borde: ahi la nube es igual de espesa.
		float borde = min(min(al_borde.x, al_borde.z), media.y - p.y);
		float o = ondas(p);
		suma += smoothstep(0.0, 0.9, borde + o * 0.25);
		bulto += o;
	}
	float espesor = tramo * suma / 4.0 * densidad * cantidad;
	ALBEDO = mix(umbra, claro, clamp(0.55 + bulto * 0.1, 0.0, 1.0));
	ALPHA = 1.0 - exp(-espesor);
}
