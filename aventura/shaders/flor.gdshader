// Soulgate Aventura — florzinhas no meio da grama (MultiMesh com cor por instância).
// UV.x = 0 no caule (verde), 1 nas pétalas (cor da instância). UV.y = altura (para o vento).
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap, world_vertex_coords;

uniform sampler2D ruido : repeat_enable, filter_linear;
uniform vec3 cor_caule : source_color = vec3(0.2, 0.42, 0.12);
uniform float sumir_inicio = 24.0;
uniform float sumir_fim = 33.0;

varying vec3 cor_inst;
varying float petala;

void vertex() {
	cor_inst = COLOR.rgb;
	petala = UV.x;
	float a = UV.y;
	vec3 w = VERTEX;
	float t = TIME;
	float n = texture(ruido, w.xz * 0.025 + vec2(t * 0.04, t * 0.025)).r;
	float rajada = smoothstep(0.35, 0.85, n);
	vec2 bal = vec2(sin(t * 1.9 + w.x * 0.4 + w.z * 0.2), cos(t * 1.4 + w.z * 0.3));
	vec2 emp = (bal * 0.06 + vec2(0.4, 0.25) * rajada * 0.3) * a * a;
	VERTEX += vec3(emp.x, 0.0, emp.y);
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = distance(w.xz, cam.xz);
	VERTEX.y -= smoothstep(sumir_inicio, sumir_fim, d) * 0.5;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.7));
}

void fragment() {
	ALBEDO = mix(cor_caule, cor_inst, step(0.5, petala));
	ROUGHNESS = 1.0;
	EMISSION = cor_inst * step(0.5, petala) * 0.06;
}
