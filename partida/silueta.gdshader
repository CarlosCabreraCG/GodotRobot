shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Silueta a traves de las paredes. El contorno claro y las franjas en movimiento la
// distinguen tambien sin ver el color.

uniform vec4 tinte : source_color = vec4(0.1, 0.9, 1.0, 1.0);
uniform float fuerza : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float franja = step(0.5, fract(FRAGCOORD.y / 14.0 + TIME * 1.5));
	ALBEDO = mix(tinte.rgb * mix(0.55, 1.0, franja), vec3(1.0), borde * 0.8);
	ALPHA = fuerza * mix(0.6, 0.95, borde);
}
