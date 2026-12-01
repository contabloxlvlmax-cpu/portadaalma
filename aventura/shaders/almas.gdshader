shader_type spatial;
// Soulgate Aventura — almas (luzinhas) da abertura, num MultiMesh de quadrados.
// Cada instância: origem = ponto de partida (ou de chegada); INSTANCE_CUSTOM = (semente, velocidade, tamanho, -).
// modo 0: vêm em espiral até "alvo" (entrando no portão)
// modo 1: saem de "alvo" até a origem (renascendo / vazando)
// modo 2: flutuam paradas (poeira)
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform vec3 alvo = vec3(0.0);
uniform float modo = 0.0;
uniform vec3 cor : source_color = vec3(0.6, 0.85, 1.0);
uniform float forca = 1.0;
uniform float giro = 1.6;
uniform float tamanho = 1.0;
varying float v_alfa;

void vertex() {
	vec3 ini = MODEL_MATRIX[3].xyz;
	float s = INSTANCE_CUSTOM.x;
	float f = fract(TIME * INSTANCE_CUSTOM.y + s);
	vec3 pos;
	v_alfa = 1.0;
	if (modo < 0.5) {
		float e = f * f * (3.0 - 2.0 * f);
		vec3 rel = ini - alvo;
		float ang = e * giro;
		vec3 rr = vec3(rel.x * cos(ang) - rel.y * sin(ang), rel.x * sin(ang) + rel.y * cos(ang), rel.z);
		pos = alvo + rr * pow(1.0 - e, 1.15);
		v_alfa = smoothstep(0.0, 0.15, f) * (1.0 - smoothstep(0.85, 1.0, f));
	} else if (modo < 1.5) {
		float e = 1.0 - pow(1.0 - f, 2.0);
		pos = mix(alvo, ini, e);
		pos += vec3(sin(f * 9.0 + s * 30.0), cos(f * 7.0 + s * 20.0), 0.0) * 0.4 * f;
		v_alfa = smoothstep(0.0, 0.08, f) * (1.0 - smoothstep(0.6, 1.0, f));
	} else {
		pos = ini + vec3(sin(TIME * 0.21 + s * 40.0), sin(TIME * 0.17 + s * 25.0), cos(TIME * 0.19 + s * 33.0)) * 0.5;
		v_alfa = 0.5 + 0.5 * sin(TIME * 1.3 + s * 50.0);
	}
	vec3 vista = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	VERTEX = vista + vec3(VERTEX.xy * INSTANCE_CUSTOM.z * tamanho, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	float a = exp(-r2 * 6.0) + exp(-r2 * 40.0) * 1.5;
	ALBEDO = cor * a * v_alfa * forca;
}
