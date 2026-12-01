// Soulgate Aventura — paredes, telhados e madeira das casas com a COR de cada casa.
// Troca a cor da textura do kit pela cor da paleta, mantendo o desenho (claro/escuro) da textura.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D textura : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relevo : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool tem_relevo = true;
uniform vec3 cor : source_color = vec3(1.0);
uniform float forca = 1.0;          // 0 = cor original da textura, 1 = cor da paleta
uniform float lum_ref = 0.2;        // brilho médio (linear) da textura original
uniform float contraste = 1.0;      // >1 realça o desenho da textura
uniform float relevo_forca = 1.0;

void fragment() {
	vec3 tx = texture(textura, UV).rgb;
	float l = dot(tx, vec3(0.299, 0.587, 0.114));
	vec3 nova = cor * pow(max(l, 0.0001) / lum_ref, contraste);
	vec3 c = mix(tx, nova, forca);
	ALBEDO = c;
	ROUGHNESS = 0.88;
	SPECULAR = 0.3;
	if (tem_relevo) {
		NORMAL_MAP = texture(relevo, UV).rgb;
		NORMAL_MAP_DEPTH = relevo_forca;
	}
}
