// Soulgate Aventura — água estilizada (fonte, lago): cor por profundidade fingida, brilho e ondinhas.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 cor_rasa : source_color = vec3(0.35, 0.72, 0.78);
uniform vec3 cor_funda : source_color = vec3(0.08, 0.32, 0.5);
uniform vec3 cor_espuma : source_color = vec3(0.92, 0.97, 1.0);
uniform sampler2D ruido : filter_linear, repeat_enable;
uniform float velocidade = 0.05;
uniform float escala = 0.35;
uniform vec2 centro = vec2(0.0);
uniform float raio = 3.0;

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.6 + pos_mundo.x * 1.3 + pos_mundo.z * 1.1) * 0.015;
}

void fragment() {
	vec2 uv = pos_mundo.xz * escala;
	float a = texture(ruido, uv + vec2(TIME * velocidade, TIME * velocidade * 0.6)).r;
	float b = texture(ruido, uv * 1.7 - vec2(TIME * velocidade * 0.8, -TIME * velocidade)).r;
	float onda = a * 0.5 + b * 0.5;
	float borda = smoothstep(raio * 0.72, raio, distance(pos_mundo.xz, centro));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 c = mix(cor_funda, cor_rasa, clamp(borda * 0.8 + onda * 0.35 + fres * 0.4, 0.0, 1.0));
	float espuma = smoothstep(0.62, 0.72, onda) * 0.35 + smoothstep(0.9, 1.0, borda + onda * 0.1) * 0.6;
	c = mix(c, cor_espuma, espuma);
	ALBEDO = c;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	vec3 n = normalize(vec3((a - 0.5) * 0.6, 1.0, (b - 0.5) * 0.6));
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.6;
	ALPHA = mix(0.8, 0.95, fres);
}
