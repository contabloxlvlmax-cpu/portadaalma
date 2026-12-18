// Soulgate Aventura — chão: grama pintada, terra batida, calçada de pedra (máscara), rocha nos barrancos,
// areia molhada na beira do rio e neve no alto das montanhas.
shader_type spatial;
render_mode specular_disabled;

uniform bool usar_mosaico = false;
uniform sampler2D mosaico : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mascara : filter_linear, repeat_disable;   // r = pedra, g = terra, b = casa
uniform sampler2D tex_pedra : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_pedra : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear, repeat_enable;
uniform sampler2D tex_grama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_lajota : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_lajota : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 grama_media = vec3(0.1378, 0.2858, 0.0379);   // cor média (linear) da textura de grama
uniform float escala_lajota = 0.34;
uniform vec2 origem = vec2(-150.0, -150.0);
uniform float tamanho = 400.0;
uniform float escala_pedra = 0.3;
uniform float agua = -1.0;
uniform vec3 grama_escura : source_color = vec3(0.13, 0.36, 0.20);
uniform vec3 grama_clara : source_color = vec3(0.48, 0.66, 0.26);
uniform vec3 terra_cor : source_color = vec3(0.6, 0.48, 0.32);
uniform vec3 terra_escura : source_color = vec3(0.45, 0.35, 0.24);
uniform vec3 pedra_tinta : source_color = vec3(0.86, 0.82, 0.8);
uniform vec3 rocha_clara : source_color = vec3(0.62, 0.6, 0.66);
uniform vec3 rocha_escura : source_color = vec3(0.36, 0.34, 0.4);
uniform vec3 areia : source_color = vec3(0.66, 0.6, 0.46);

varying vec3 pos_mundo;
varying vec3 n_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv_m = (pos_mundo.xz - origem) / tamanho;
	vec3 m = texture(mascara, uv_m).rgb;
	float r1 = texture(ruido, pos_mundo.xz * 0.018).r;
	float r2 = texture(ruido, pos_mundo.xz * 0.09 + 0.37).r;
	float r3 = texture(ruido, pos_mundo.xz * 0.35 + 0.71).r;
	// grama pintada: manchas grandes claras/escuras + pinceladas pequenas
	vec3 grama = mix(grama_escura, grama_clara, smoothstep(0.3, 0.75, r1));
	grama *= mix(0.86, 1.1, r2);
	grama = mix(grama, grama * vec3(1.05, 1.0, 0.8), smoothstep(0.6, 0.9, r3) * 0.4);
	// mais alto: grama um pouco mais seca/amarelada
	grama = mix(grama, grama * vec3(1.08, 1.02, 0.78), smoothstep(30.0, 60.0, pos_mundo.y) * 0.6);
	// folhinhas pintadas (textura em duas escalas giradas: não aparece a repetição)
	vec2 q = pos_mundo.xz;
	vec3 gt1 = texture(tex_grama, q * 0.34).rgb;
	vec3 gt2 = texture(tex_grama, vec2(q.x * 0.8 - q.y * 0.6, q.x * 0.6 + q.y * 0.8) * 0.13).rgb;
	vec3 gt = mix(gt1, gt2, 0.4) / grama_media;
	float lg = dot(gt, vec3(0.3, 0.59, 0.11));
	grama *= mix(vec3(lg), gt, 0.45);
	// terra com bordas irregulares
	float t = smoothstep(0.35, 0.6, m.g + (r2 - 0.5) * 0.45);
	vec3 terra = mix(terra_escura, terra_cor, r3) * mix(0.9, 1.08, r1);
	// calçada: lajotas irregulares
	float p = smoothstep(0.3, 0.55, m.r + (r2 - 0.5) * 0.35);
	// 17/12 (otimização): as partes com peso zero não leem textura (a maior parte do chão é só grama/terra)
	vec2 uv_p = pos_mundo.xz * escala_lajota + 0.09*(vec2(r1,r2)-0.5);
	vec3 pedra = vec3(0.0);
	vec3 np = vec3(0.5, 0.5, 1.0);
	float disco = 0.0;
	if (p > 0.0) {
		pedra = texture(tex_lajota, uv_p).rgb * pedra_tinta * mix(0.88, 1.06, r1);
		// pé de grama nas juntas, perto da borda da calçada
		pedra = mix(pedra, grama * 0.8, (1.0-smoothstep(0.45, 0.75, m.r + (r3 - 0.5) * 0.3)) * (1.0-smoothstep(0.2, 0.35, dot(pedra, vec3(0.33)))) * 0.8);
		// Manchas frias e quentes quebram a repetição das mesmas lajotas.
		pedra *= mix(vec3(0.82,0.94,0.99),vec3(1.1,1.04,0.87),smoothstep(0.22,0.78,r1));
		float cinza = dot(pedra,vec3(0.28,0.57,0.15));
		pedra = mix(pedra,vec3(cinza)*vec3(1.03,1.0,0.97),0.58);
		vec2 praca = pos_mundo.xz - vec2(58.0,62.0);
		disco = usar_mosaico ? 1.0-smoothstep(9.41,11.86,length(praca)+0.24*(r2-0.5)) : 0.0;
		if (disco > 0.0) {
			vec3 calcario = texture(mosaico,praca/24.+0.5).rgb;
			pedra = mix(pedra,calcario,disco);
		}
		np = texture(normal_lajota, uv_p).rgb;
	}
	vec3 c = mix(grama, terra, max(t, m.b * 0.85));
	// beira do rio: areia/terra molhada
	float beira = 1.0 - smoothstep(agua + 0.9, agua + 2.2, pos_mundo.y + (r2 - 0.5) * 0.8);
	c = mix(c, mix(areia, areia * 0.62, 1.0 - smoothstep(agua - 0.2, agua + 0.8, pos_mundo.y)), beira);
	// barranco íngreme: rocha em camadas (triplanar simples pelos lados)
	float inclin = 1.0 - n_mundo.y;
	float rocha = smoothstep(0.32, 0.5, inclin + (r2 - 0.5) * 0.25) * (1.0 - p);
	float q1 = 0.5;
	float q2 = 0.5;
	if (rocha > 0.0) {
		vec2 lado = abs(n_mundo.x) > abs(n_mundo.z) ? pos_mundo.zy : pos_mundo.xy;
		q1 = texture(ruido, lado * vec2(0.08, 0.3)).r;
		q2 = texture(ruido, lado * 0.45 + 0.21).r;
		float camadas = smoothstep(0.35, 0.65, fract(pos_mundo.y * 0.55 + q1 * 1.6));
		vec3 pedra_morro = mix(rocha_escura, rocha_clara, camadas * 0.6 + q2 * 0.5) * mix(0.85, 1.08, r1);
		c = mix(c, pedra_morro, rocha);
	}
	// neve no topo das montanhas
	float neve = smoothstep(58.0, 66.0, pos_mundo.y + (r1 - 0.5) * 10.0) * (1.0-smoothstep(0.3, 0.55, inclin));
	c = mix(c, vec3(0.92, 0.94, 0.98), neve);
	c = mix(c, pedra, p);
	// Penumbra na base do muro e nas plataformas.
	c *= 1.0 - 0.19*smoothstep(0.18,0.87,m.b);
	c *= mix(0.86,1.04,smoothstep(0.28,0.54,r1));
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.55, beira * (1.0 - smoothstep(agua, agua + 0.6, pos_mundo.y)));
	vec3 nr = vec3(0.5 + (q2 - 0.5) * 0.9, 0.5 + (q1 - 0.5) * 0.9, 1.0);
	NORMAL_MAP = mix(mix(vec3(0.5, 0.5, 1.0), nr, rocha), np, p * mix(0.54,0.085,disco));
}
