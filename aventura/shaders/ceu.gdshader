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
	c = mix(c, chao, (1.0 - smoothstep(-0.15, 0.0, y)));
	// sol (some à noite) e lua
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	c += cor_sol * (smoothstep(0.9993, 0.9996, s) * 3.2 + pow(s, 95.0) * 0.72 + pow(s, 9.0) * 0.27) * (1.0 - noite);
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
		float forma = smoothstep(cobertura, cobertura + 0.055, n);
		// Três massas de valor em vez de um gradiente uniforme.
		float luz = smoothstep(cobertura+0.055, cobertura+0.085, n);
		float miolo = smoothstep(cobertura + 0.05, cobertura + 0.3, n);
		vec3 nv = mix(sombra_nuvem, cor_nuvem, 0.42*luz + 0.58*miolo);
		nv += cor_sol * forma * (1.0-luz) * pow(s, 6.0) * 0.42 * (1.0-noite);
		float some = smoothstep(0.02, 0.22, y);
		c = mix(c, nv, forma * some * 0.95);
	}
	// Cristas distantes pintadas no céu. A direção horizontal fecha sem emenda.
	if (y < 0.31 && y > -0.12) {
		vec2 rumo = normalize(d.xz);
		float detalhe = texture(ruido, rumo * 2.4).r - 0.5;
		float longe = 0.08 + 0.19*texture(ruido, rumo*0.65).r + 0.042*detalhe;
		float perto = 0.018 + 0.14*texture(ruido, rumo*0.94+0.22).r + 0.032*detalhe;
		float neblina = smoothstep(-0.105, 0.045, y);
		vec3 pedra = mix(horizonte, topo, 0.44) * vec3(0.66,0.83,0.88);
		c = mix(c, pedra, (1.0-smoothstep(longe-0.004,longe,y))*neblina*0.77);
		c = mix(c, pedra*vec3(0.57,0.78,0.78), (1.0-smoothstep(perto-0.003,perto,y))*neblina*0.87);
	}
	COLOR = c;
}
