shader_type spatial;
// Soulgate Aventura — FILTRO "DESENHO" (13/12/2026), Menu > Opções > Estilo.
// Um quadrado na frente da câmera que pinta a tela inteira como desenho animado:
//  - cores em faixas (sombra / meio-tom / luz), mais saturadas, como cel shading;
//  - contorno escuro onde a profundidade pula (borda dos objetos), mais fino longe;
//  - um pouco de brilho quente nas luzes.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D tela : hint_screen_texture, filter_linear;
uniform sampler2D profundidade : hint_depth_texture, filter_nearest;
uniform bool arinar = false;
uniform float faixas = 4.0;
uniform float saturacao = 1.35;
uniform float forca_faixas = 0.65;
uniform vec4 cor_contorno : source_color = vec4(0.13, 0.08, 0.06, 1.0);
uniform float grossura = 1.7;
uniform float limite_borda = 0.06;

void vertex() {
	// cobre a tela inteira, onde quer que a câmera esteja
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float distancia(vec2 uv, mat4 inv_proj) {
	float d = texture(profundidade, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;
#endif
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = textureLod(tela, uv, 0.0).rgb;
	// ---- cores em faixas, mantendo o tom
	float lum = max(dot(c, vec3(0.299, 0.587, 0.114)), 0.0001);
	float lf = floor(lum * faixas + 0.5) / faixas;
	lf = mix(lum, max(lf, 0.06), forca_faixas);
	if (arinar) {
		// Degraus no espaço perceptual. Não clarear os pretos nem cortar os brilhos.
		float tom = sqrt(lum) * 6.0;
		float patamar = (floor(tom) + smoothstep(0.32,0.68,fract(tom))) / 6.0;
		lf = mix(lum, patamar*patamar, forca_faixas*smoothstep(0.01,0.08,lum));
	}
	vec3 cel = c * (lf / lum);
	float l2 = dot(cel, vec3(0.299, 0.587, 0.114));
	cel = mix(vec3(l2), cel, saturacao);
	// luz quente nas partes claras, sombra levemente azulada (estilo pintado)
	cel *= mix(vec3(0.92, 0.95, 1.08), vec3(1.06, 1.02, 0.94), smoothstep(0.25, 0.75, l2));
	// ---- contorno pela profundidade
	vec2 px = grossura / VIEWPORT_SIZE;
	float d0 = distancia(uv, INV_PROJECTION_MATRIX);
	float dl = distancia(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float dr = distancia(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float du = distancia(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float dd = distancia(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	// diferença relativa (o chão inclinado longe não vira borda)
	float salto = (abs(dl + dr - 2.0 * d0) + abs(du + dd - 2.0 * d0)) / max(d0, 0.5);
	float borda = smoothstep(limite_borda, limite_borda * 2.5, salto);
	// some aos poucos bem longe (céu e montanhas sem rabisco)
	borda *= 1.0 - smoothstep(60.0, 140.0, d0);
	if (arinar) {
		float profundidade_fundo = smoothstep(28.0,85.0,d0);
		cel = mix(cel,c,profundidade_fundo);
		borda *= 1.0-profundidade_fundo;
	}
	ALBEDO = max(vec3(0.0),mix(cel, cor_contorno.rgb, borda * cor_contorno.a));
}
