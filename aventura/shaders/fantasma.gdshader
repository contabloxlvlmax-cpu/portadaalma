shader_type spatial;
// Soulgate Aventura — alma em forma de gente (Lyra na abertura): só o contorno brilha.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform vec3 cor : source_color = vec3(0.6, 0.85, 1.0);
uniform float forca = 1.0;

void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	ALBEDO = cor * (0.12 + fr * 1.5) * forca;
}
