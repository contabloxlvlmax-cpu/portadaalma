shader_type sky;
// Soulgate Aventura — céu do Entremundos (abertura): vazio escuro com nebulosa e estrelas.
// "vermelho" (0..1) tinge a nebulosa de sangue depois que os Selos racham.

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 cor_a : source_color = vec3(0.20, 0.10, 0.42);
uniform vec3 cor_b : source_color = vec3(0.05, 0.30, 0.48);
uniform vec3 cor_fundo : source_color = vec3(0.006, 0.008, 0.025);
uniform float vermelho = 0.0;
uniform float brilho = 1.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float estrelas(vec3 d, float esc, float limite) {
	vec3 p = d * esc;
	vec3 c = floor(p);
	vec3 f = fract(p) - 0.5;
	float h = hash(c);
	if (h < limite) {
		return 0.0;
	}
	vec3 o = vec3(hash(c + 1.3), hash(c + 2.7), hash(c + 5.1)) - 0.5;
	float dist = length(f - o * 0.6);
	return smoothstep(0.09, 0.0, dist) * (0.4 + 0.6 * (h - limite) / (1.0 - limite));
}

float tri(vec3 d, float esc) {
	vec3 w = pow(abs(d), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(ruido, d.yz * esc).r * w.x + texture(ruido, d.xz * esc).r * w.y + texture(ruido, d.xy * esc).r * w.z;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	// faixa da "galáxia" inclinada
	float faixa = exp(-pow(dot(d, normalize(vec3(0.35, 1.0, 0.25))), 2.0) * 5.0);
	float n1 = tri(d, 0.55);
	float n2 = tri(d * 1.7 + vec3(0.3), 1.1);
	float neb = smoothstep(0.35, 0.85, n1 * 0.7 + n2 * 0.45) * (0.25 + faixa);
	vec3 a = mix(cor_a, vec3(0.55, 0.06, 0.05), vermelho);
	vec3 b = mix(cor_b, vec3(0.30, 0.02, 0.06), vermelho);
	vec3 cor = cor_fundo + mix(a, b, smoothstep(0.3, 0.7, n2)) * neb * 0.5;
	// poeira escura cortando a faixa
	cor *= 1.0 - smoothstep(0.55, 0.8, tri(d * 2.3, 1.6)) * faixa * 0.6;
	float e = estrelas(d, 90.0, 0.9) + estrelas(d, 170.0, 0.93) * 0.7 + estrelas(d, 40.0, 0.975) * 1.6;
	e *= 0.6 + faixa * 0.8;
	vec3 tom = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.85, 0.7), hash(floor(d * 90.0)));
	COLOR = (cor + tom * e * 1.4) * brilho;
}
