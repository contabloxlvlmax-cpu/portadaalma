shader_type canvas_item;
render_mode unshaded;

// Mantém a lenha, as faíscas e o cenário imóveis.
void fragment() {
	vec2 uv = UV;
	vec2 p = (uv - vec2(0.499, 0.716)) / vec2(0.054, 0.11);
	if (dot(p,p) < 1.0) {
		float peso = (1.0 - smoothstep(0.25, 1.0, dot(p,p))) * (1.0 - smoothstep(0.12,0.8,p.y));
		uv.x += peso * (0.0035*sin(TIME*4.5+p.y*4.0)+0.0017*sin(TIME*8.0+p.x*5.0));
		uv.y += peso * 0.008*sin(TIME*5.5+p.x*6.0);
	}
	COLOR = texture(TEXTURE, uv);
}
