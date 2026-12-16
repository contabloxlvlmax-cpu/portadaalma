// Só nas seis casas atingidas. A frente de cada casa é +Z no espaço local.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D textura : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tinta : source_color = vec3(1.0);
uniform float paleta = 0.0;
uniform float referencia = 0.2;
uniform mat4 para_casa;
uniform vec3 tamanho;
uniform vec3 quebra; // lado, profundidade da ruína, altura preservada na frente
uniform bool janela = false;
varying vec3 local;

void vertex() {
	local = (para_casa * vec4(VERTEX, 1.0)).xyz;
	float frente = local.z / tamanho.z + 0.5;
	float lado = local.x * quebra.x / tamanho.x + 0.5;
	float queda = smoothstep(0.23, 1.0, frente + lado * 0.26);
	float alto = smoothstep(tamanho.y - 2.7, tamanho.y + 1.0, local.y);
	VERTEX.y -= queda * alto * (0.65 + lado * 0.8);
}

void fragment() {
	float frente = local.z / tamanho.z + 0.5;
	float lado = local.x * quebra.x / tamanho.x + 0.5;
	// O recorte acompanha os andares, deixando um dos cantos e parte da cumeeira.
	float d = frente + 0.26 * lado - quebra.y;
	vec2 p = vec2(local.x + local.z * 0.73, local.y);
	float lasca = abs(fract(p.x * 1.73 + p.y * 0.31) - 0.5);
	float degrau = floor((local.x * quebra.x + local.z) * 1.6) * 0.625;
	float borda = mix(tamanho.y + 6.7, quebra.z, smoothstep(-0.11, 0.48, d));
	borda += 0.42 * sin(degrau * 2.1) + 0.6 * lasca;
	float sobra = borda - local.y;
	if (sobra < 0.0) { discard; }
	vec3 tx = texture(textura, UV).rgb;
	float luz = dot(tx, vec3(0.299, 0.587, 0.114));
	vec3 base = mix(tx, tinta * luz / referencia, paleta);
	float calor = 1.0 - smoothstep(0.0, 2.3, sobra);
	float cinza = smoothstep(0.6, tamanho.y, local.y + frente * 1.6);
	ALBEDO = mix(base * (1.0 - cinza * 0.57), vec3(0.021, 0.012, 0.010) * (0.55 + luz * 2.0), calor);
	ROUGHNESS = 0.97;
	float pulso = 0.84 + 0.16 * sin(TIME * 6.0 + local.x * 2.0 + local.z);
	float brasa = (1.0 - smoothstep(0.0, 0.16, sobra)) * (0.18 + lasca * 2.1);
	float reflexo = calor * calor * 0.32 + cinza * frente * 0.095;
	EMISSION = vec3(1.0, 0.135, 0.012) * (brasa + reflexo) * pulso;
	if (janela) {
		EMISSION = vec3(1.0, 0.21, 0.018) * pulso * (0.42 + 1.5 * frente);
	}
}
