// Soulgate Aventura — coluna de luz no destino do guia da missão.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

void fragment() {
	float v = UV.y;                       // 0 em cima, 1 embaixo
	float a = pow(v, 1.6) * (0.55 + 0.25 * sin(TIME * 3.0 + v * 6.0));
	float borda = 1.0 - abs(dot(NORMAL, VIEW));
	a *= mix(1.0, 0.35, borda);
	ALBEDO = vec3(1.0, 0.8, 0.35) * a;
}
