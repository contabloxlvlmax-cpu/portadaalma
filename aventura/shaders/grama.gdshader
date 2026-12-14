// Soulgate Aventura — grama em tufos (MultiMesh) com vento e cor variando pelo chão.
// COLOR.r = altura na folha (0 na base, 1 na ponta).
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, world_vertex_coords;

uniform vec3 cor_base : source_color = vec3(0.10, 0.33, 0.18);
uniform vec3 cor_ponta : source_color = vec3(0.62, 0.79, 0.29);
uniform vec3 cor_seca : source_color = vec3(0.78, 0.74, 0.36);
uniform sampler2D ruido : repeat_enable, filter_linear;
uniform vec3 passo = vec3(0.0, -100.0, 0.0);
uniform float vento = 1.0;
uniform float sumir_inicio = 26.0;
uniform float sumir_fim = 38.0;

varying float faixa;
varying float altura;
varying vec3 pos_mundo;

void vertex() {
	altura = COLOR.r;
	vec3 w = VERTEX;   // world_vertex_coords: já está no mundo
	float t = TIME;
	float n = texture(ruido, w.xz * 0.025 + vec2(t * 0.04, t * 0.025)).r;
	float rajada = smoothstep(0.35, 0.85, n);
	vec2 bal = vec2(sin(t * 1.7 + w.x * 0.35 + w.z * 0.2), cos(t * 1.3 + w.z * 0.3 + w.x * 0.1));
	vec2 empurra = (bal * 0.12 + vec2(0.55, 0.35) * rajada * 0.5) * vento * altura * altura;
	// Dobra as pontas, preservando a raiz. Não reage sob pontes altas.
	vec3 delta_p = w - passo;
	float peso = altura * altura * (1.0 - smoothstep(0.05, 0.84, dot(delta_p.xz, delta_p.xz)));
	peso *= 1.0 - smoothstep(0.7, 1.35, abs(delta_p.y));
	empurra += delta_p.xz * peso * 0.73;
	VERTEX.y -= peso * 0.2;
	faixa = rajada;
	VERTEX += vec3(empurra.x, -0.15 * rajada * altura * altura, empurra.y);
	// some devagar longe da câmera (economiza e não dá para ver)
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = distance(w.xz, cam.xz);
	float base_y = VERTEX.y - altura * 0.5;
	VERTEX.y = mix(VERTEX.y, base_y - 0.05, smoothstep(sumir_inicio, sumir_fim, d));
	pos_mundo = w;
	// normal "de cima": a grama fica iluminada por igual, como nos jogos estilizados
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}

void fragment() {
	float v = texture(ruido, pos_mundo.xz * 0.012).r;
	float v2 = texture(ruido, pos_mundo.xz * 0.06 + 0.3).r;
	vec3 c = mix(cor_base, cor_ponta, smoothstep(0.0, 1.0, altura));
	c = mix(c, cor_seca * mix(0.8, 1.0, altura), smoothstep(0.55, 0.85, v) * 0.55);
	c *= mix(0.88, 1.12, v2);
	c = mix(c, vec3(0.67,0.72,0.23), faixa*altura*0.28);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	AO = mix(0.55, 1.0, altura);
	AO_LIGHT_AFFECT = 0.6;
}
