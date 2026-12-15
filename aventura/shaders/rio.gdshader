// Soulgate Aventura — rio estilizado: corre ao longo da malha (UV.x = metros ao longo do rio, UV.y = metros
// para o lado a partir do meio), mais escuro no meio, espuma nas beiradas, brilho do céu.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, depth_draw_always;

uniform vec3 cor_rasa : source_color = vec3(0.32, 0.75, 0.70);
uniform vec3 cor_funda : source_color = vec3(0.07, 0.38, 0.47);
uniform vec3 cor_espuma : source_color = vec3(0.9, 0.96, 1.0);
uniform sampler2D ruido : filter_linear, repeat_enable;
uniform float velocidade = 0.9;     // metros por segundo
uniform float meia_largura = 6.5;

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.4 + UV.x * 0.9 + UV.y * 0.7) * 0.025;
}

void fragment() {
	vec2 fluxo = vec2(UV.x - TIME * velocidade, UV.y);
	float a = texture(ruido, fluxo * vec2(0.06, 0.12)).r;
	float b = texture(ruido, (fluxo + vec2(-TIME * velocidade * 0.4, 0.0)) * vec2(0.14, 0.22) + 0.31).r;
	float c2 = texture(ruido, fluxo * vec2(0.3, 0.45) + 0.77).r;
	float onda = a * 0.45 + b * 0.35 + c2 * 0.2;
	float lado = abs(UV.y) / meia_largura;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 c = mix(cor_funda, cor_rasa, clamp(smoothstep(0.2, 1.0, lado) * 0.8 + onda * 0.35 + fres * 0.45, 0.0, 1.0));
	// riscos de correnteza e espuma na beira
	float fio = a*0.6 + b*0.4 + (c2-0.5)*0.14;
	float risco = (1.0-smoothstep(0.006,0.023,abs(fio-0.62)))*0.34;
	float espuma = smoothstep(0.82, 1.0, lado + (b - 0.5) * 0.3) * 0.75;
	c = mix(c, cor_espuma, clamp(risco + espuma, 0.0, 1.0));
	// Reflexos em faixas; a luz da cena também escurece a água à noite.
	float reflexo = smoothstep(0.55,0.58,onda)*0.15 + smoothstep(0.68,0.705,onda)*0.29;
	c = mix(c, vec3(0.34,0.73,0.76),fres*0.38);
	ALBEDO = mix(c, cor_espuma, reflexo);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	vec3 n = normalize(vec3((a - 0.5) * 0.7 + (c2 - 0.5) * 0.3, (b - 0.5) * 0.48, 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.7;
}
