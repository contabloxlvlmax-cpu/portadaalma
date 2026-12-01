// Soulgate Aventura — luzinhas da trilha do guia da missão (pulsam em onda indo para o destino).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

varying float fase;

void vertex() {
	fase = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c) * 2.0;
	float onda = 0.5 + 0.5 * sin(TIME * 5.0 - fase);
	float miolo = smoothstep(0.55, 0.0, r);
	float halo = smoothstep(1.0, 0.2, r) * 0.45;
	float a = (miolo + halo) * mix(0.45, 1.0, onda);
	ALBEDO = vec3(1.0, 0.78, 0.32) * a * 2.4;
}
