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
// 15/12: Estrada do Leste — a mata gigante de Aurelle no horizonte, com brilho rosa e verde no céu
uniform float floresta = 0.0;
uniform vec2 rumo_floresta = vec2(1.0, 0.4);
uniform vec3 cor_mata : source_color = vec3(0.42, 0.3, 0.42);

// copa de árvore gigante: elipse achatada (x em "células", y em altura do céu)
float copa(float f, float y, float cy, float rx, float ry) {
	float a = f / rx;
	float b = (y - cy) / ry;
	return 1.0 - smoothstep(0.85, 1.0, a * a + b * b);
}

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
	// mata gigante: janela de direção em volta de rumo_floresta
	float janela = 0.0;
	float ang_f = 0.0;
	if (floresta > 0.0) {
		vec2 rr = normalize(d.xz);
		ang_f = atan(rr.y, rr.x) - atan(rumo_floresta.y, rumo_floresta.x);
		ang_f = mod(ang_f + PI, 2.0 * PI) - PI;
		janela = (1.0 - smoothstep(0.4, 0.75, abs(ang_f))) * floresta;
		// brilho rosa e verde subindo da mata (fiapos parados)
		if (y > 0.0 && janela > 0.0) {
			float fi = texture(ruido, vec2(ang_f * 1.3 + 0.2, y * 2.2)).r;
			float fi2 = texture(ruido, vec2(ang_f * 2.1 - 0.4, y * 3.1 + 0.5)).r;
			float faixa = smoothstep(0.05, 0.16, y) * (1.0 - smoothstep(0.2, 0.42, y));
			vec3 rosa = vec3(1.0, 0.42, 0.62);
			vec3 verde = vec3(0.45, 1.0, 0.45);
			vec3 aur = mix(rosa, verde, smoothstep(0.45, 0.62, fi2));
			c += aur * smoothstep(0.4, 0.68, fi) * faixa * janela * 0.9 * (1.0 - noite * 0.4);
			c += rosa * pow(max(1.0 - abs(ang_f) * 2.2, 0.0), 2.0) * (1.0 - smoothstep(0.0, 0.18, y)) * 0.22 * janela;
		}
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
		if (janela > 0.0) {
			// mata gigante: duas camadas de copas largas e chatas (a de trás mais clara), troncos finos
			for (int camada = 0; camada < 2; camada++) {
				float cf = float(camada);
				float dens = mix(46.0, 30.0, cf);
				float morro = mix(0.085, 0.06, cf) + 0.08 * cos(clamp(ang_f * 2.4, -1.5708, 1.5708));
				float k = ang_f * dens + cf * 7.3;
				float id = floor(k);
				float silh = 1.0 - smoothstep(morro - 0.004, morro, y);
				float luz_topo = 0.0;
				for (int i = -1; i <= 1; i++) {
					float idi = id + float(i);
					float hr = fract(sin(idi * 12.9898 + 3.1 + cf * 5.0) * 43758.5453);
					float hr2 = fract(sin(idi * 78.233 + 1.7 + cf * 9.0) * 23421.631);
					float f = k - (idi + 0.5 + (hr2 - 0.5) * 0.6);
					float base_m = morro;
					float cy = base_m + (0.035 + 0.06 * hr) * (1.0 - abs(ang_f) * 1.1) * mix(1.15, 0.8, cf);
					float rx = 0.75 + hr2 * 0.45;
					float ry = 0.011 + hr * 0.006;
					// copa em "andares" (duas elipses) — parece árvore gigante, não pirulito
					float cp = max(copa(f, y, cy, rx, ry), copa(f + (hr2 - 0.5) * 0.4, y, cy - ry * 1.6, rx * 1.25, ry * 0.9));
					float tronco = (1.0 - smoothstep(0.06, 0.11, abs(f))) * step(y, cy) * step(base_m - 0.01, y);
					silh = max(silh, max(cp, tronco));
					luz_topo = max(luz_topo, cp * smoothstep(cy - ry * 0.2, cy + ry, y));
				}
				vec3 mata = mix(vec3(0.13, 0.14, 0.2), cor_mata, 0.35);
				mata = mix(mata, horizonte, mix(0.12, 0.34, cf));
				mata = mix(mata, vec3(1.0, 0.5, 0.62), luz_topo * 0.3);
				c = mix(c, mata, silh * janela * mix(1.0, 0.9, cf));
			}
		}
		perto *= 1.0 - 0.75 * janela;
		c = mix(c, pedra*vec3(0.57,0.78,0.78), (1.0-smoothstep(perto-0.003,perto,y))*neblina*0.87);
	}
	COLOR = c;
}
