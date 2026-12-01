shader_type spatial;
// Soulgate Aventura — o anel de pedra do Portão das Almas (abertura).
// Pedra escura com runas que acendem na frente e rachaduras vermelhas ("rachado" 0..1).
// O anel é um TorusMesh (plano XZ do modelo; a frente é +Y do modelo).

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 cor_pedra : source_color = vec3(0.17, 0.17, 0.21);
uniform vec3 cor_runa : source_color = vec3(1.0, 0.78, 0.4);
uniform float runas = 0.0;
uniform float rachado = 0.0;
uniform float raio = 6.0;
uniform float tubo = 0.7;
varying vec3 v_pos;
varying vec3 v_nor;

void vertex() {
	v_pos = VERTEX;
	v_nor = NORMAL;
}

float h1(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	float n = texture(ruido, v_pos.xz * 0.09 + v_pos.y * 0.05).r;
	float nf = texture(ruido, v_pos.xz * 0.6 + v_pos.y * 0.3).r;
	vec3 base = cor_pedra * (0.65 + n * 0.6 + nf * 0.25);
	float frente = smoothstep(0.55, 0.8, abs(v_nor.y));
	// runas: uma por "célula" ao longo do anel, só na face da frente
	float ang = atan(v_pos.z, v_pos.x) / 6.2831853 + 0.5;
	float celulas = 40.0;
	float ci = floor(ang * celulas);
	float u = fract(ang * celulas);
	float rad = length(v_pos.xz);
	float v = (rad - (raio - tubo * 0.55)) / (tubo * 1.1);
	vec2 g = vec2((u - 0.2) / 0.6, (v - 0.15) / 0.7);
	float d = 9.0;
	if (g.x > -0.1 && g.x < 1.1 && g.y > -0.1 && g.y < 1.1) {
		d = seg(g, vec2(0.5, 0.0), vec2(0.5, 1.0));
		float k = h1(ci);
		float k2 = h1(ci + 7.0);
		if (k > 0.5) { d = min(d, seg(g, vec2(0.5, 0.65), vec2(0.95, 1.0))); }
		else { d = min(d, seg(g, vec2(0.05, 1.0), vec2(0.5, 0.6))); }
		if (k2 > 0.4) { d = min(d, seg(g, vec2(0.15, 0.3), vec2(0.85, 0.3))); }
		if (k2 > 0.75) { d = min(d, seg(g, vec2(0.5, 0.35), vec2(0.1, 0.0))); }
		if (k < 0.3) { d = min(d, seg(g, vec2(0.75, 0.0), vec2(0.75, 0.25))); }
	}
	float runa = (1.0 - smoothstep(0.06, 0.12, d)) * frente;
	// rachaduras
	float c = abs(texture(ruido, v_pos.xz * 0.16 + v_pos.y * 0.13 + vec2(0.31)).r - 0.5);
	float linha = 1.0 - smoothstep(0.012, 0.035, c);
	float revela = step(texture(ruido, v_pos.xz * 0.045 + vec2(0.77)).r, rachado * 1.25 - 0.05);
	float racha = linha * revela;
	ALBEDO = base * (1.0 - runa * 0.5) * (1.0 - racha * 0.8);
	ROUGHNESS = 0.75 - n * 0.2;
	METALLIC = 0.2;
	EMISSION = cor_runa * runa * runas * 2.2 + vec3(1.0, 0.22, 0.08) * racha * 5.0;
}
