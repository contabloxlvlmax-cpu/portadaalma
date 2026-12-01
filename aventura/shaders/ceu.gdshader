// Soulgate Aventura — céu pintado: degradê, brilho do sol e nuvens estilizadas paradas
// (sem TIME: assim o céu não é redesenhado toda hora, o que pesaria no celular).
shader_type sky;

uniform vec3 topo : source_color = vec3(0.26, 0.52, 0.9);
uniform vec3 horizonte : source_color = vec3(0.75, 0.87, 0.97);
uniform vec3 chao : source_color = vec3(0.55, 0.66, 0.6);
uniform vec3 cor_nuvem : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 sombra_nuvem : source_color = vec3(0.68, 0.76, 0.9);
uniform sampler2D ruido : filter_linear, repeat_enable;
uniform float cobertura = 0.48;
uniform float noite = 0.0;          // 0 = dia, 1 = noite (estrelas e lua)
uniform vec3 cor_sol : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 dir_lua = vec3(0.3, 0.6, -0.7);

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 c = mix(horizonte, topo, smoothstep(0.0, 0.55, y));
	c = mix(c, chao, smoothstep(0.0, -0.15, y));
	// sol (some à noite) e lua
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	c += cor_sol * (pow(s, 600.0) * 3.0 + pow(s, 10.0) * 0.25) * (1.0 - noite);
	float l = max(dot(d, normalize(dir_lua)), 0.0);
	c += vec3(0.95, 0.97, 1.0) * (smoothstep(0.9993, 0.9996, l) * 1.6 + pow(l, 40.0) * 0.12) * noite;
	// estrelas
	if (noite > 0.01 && y > 0.0) {
		vec2 g = floor(d.xz / (y + 0.4) * 140.0);
		float h = fract(sin(dot(g, vec2(12.9898, 78.233))) * 43758.5453);
		c += vec3(smoothstep(0.996, 1.0, h)) * noite * smoothstep(0.0, 0.3, y);
	}
	// nuvens: projetadas num "teto" plano, achatadas perto do horizonte
	if (y > 0.02) {
		vec2 uv = d.xz / (y + 0.12) * 0.35;
		float n = texture(ruido, uv * 0.35).r * 0.65 + texture(ruido, uv * 1.1 + 0.4).r * 0.35;
		float forma = smoothstep(cobertura, cobertura + 0.12, n);
		float miolo = smoothstep(cobertura + 0.05, cobertura + 0.3, n);
		vec3 nv = mix(sombra_nuvem, cor_nuvem, miolo);
		float some = smoothstep(0.02, 0.22, y);
		c = mix(c, nv, forma * some * 0.95);
	}
	COLOR = c;
}
