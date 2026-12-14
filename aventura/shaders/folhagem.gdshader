// Soulgate Aventura — folhas de árvores, arbustos e flores: textura recortada + cor do vértice + vento.
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;

uniform sampler2D textura : source_color, filter_linear_mipmap;
uniform vec4 cor : source_color = vec4(1.0);
uniform bool usar_cor_vertice = true;
uniform float recorte = 0.35;
uniform float vento = 1.0;
uniform float altura_ref = 3.0;
uniform float brilho_luz = 0.25;
uniform vec4 tinta = vec4(1.0, 1.0, 1.0, 0.0);   // árvore florida: troca a cor (a = quanto)

varying float copa;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / altura_ref, 0.0, 1.5);
	copa = smoothstep(0.24,1.12,h);
	float t = TIME;
	vec3 bal = vec3(sin(t * 1.1 + w.x * 0.3 + VERTEX.y * 0.6), 0.0, cos(t * 0.9 + w.z * 0.3 + VERTEX.x * 0.5));
	VERTEX += bal * 0.06 * vento * h * h;
	VERTEX.y += sin(t * 2.3 + VERTEX.x * 2.0 + VERTEX.z * 2.0) * 0.02 * vento * h;
}

void fragment() {
	vec4 tx = texture(textura, UV);
	vec3 c = tx.rgb * cor.rgb;
	if (usar_cor_vertice) {
		c *= COLOR.rgb;
	}
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * tinta.rgb * 2.3, tinta.a);
	vec3 luz = mix(vec3(0.63,0.83,0.93),vec3(1.20,1.11,0.82),copa);
	ALBEDO = c * luz;
	ROUGHNESS = 1.0;
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = recorte;
	BACKLIGHT = vec3(brilho_luz) * c * (0.65 + copa);
}
