shader_type spatial;
// Soulgate Aventura — o "espelho" do Portão das Almas (abertura): redemoinho de luz dentro do anel.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 cor1 : source_color = vec3(0.35, 0.65, 1.0);
uniform vec3 cor2 : source_color = vec3(0.85, 0.55, 1.0);
uniform vec3 cor_centro : source_color = vec3(1.0, 0.95, 0.85);
uniform float forca = 1.0;
uniform float velocidade = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float a = atan(p.y, p.x) / 6.2831853;
	float t = TIME * 0.06 * velocidade;
	// espiral: o ângulo gira mais perto do centro
	vec2 q1 = vec2(a * 2.0 + 0.25 / (r + 0.12) + t, log(r + 0.02) * 0.35 - t * 2.0);
	vec2 q2 = vec2(a * 3.0 - 0.18 / (r + 0.1) - t * 1.3, log(r + 0.02) * 0.5 - t * 3.1);
	float n1 = textureLod(ruido, q1, 1.0).r;
	float n2 = textureLod(ruido, q2 * 1.3, 1.0).r;
	float fios = pow(smoothstep(0.35, 0.95, n1 * 0.65 + n2 * 0.55), 1.6);
	vec3 cor = mix(cor1, cor2, smoothstep(0.3, 0.8, n2));
	float centro = exp(-r * r * 16.0);
	float borda = smoothstep(0.7, 0.98, r) * (1.0 - smoothstep(0.98, 1.0, r));
	float fundo = 0.1 * (1.0 - r);
	vec3 c = cor * (fios * 1.1 + fundo + borda * 0.9) + cor_centro * centro * 1.1;
	c *= smoothstep(1.0, 0.92, r);
	ALBEDO = c * forca;
}
