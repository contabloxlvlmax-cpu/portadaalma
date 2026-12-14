shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform int tipo = 0;
uniform float noite = 0.0;
varying float intensidade;

void vertex(){
	vec4 seed = INSTANCE_CUSTOM;
	float fase = seed.r * 6.283185;
	float t = TIME * (0.65 + seed.g * 0.55) + fase;
	vec3 centro = MODEL_MATRIX[3].xyz;
	float queda = fract(TIME * (0.12 + seed.b * 0.07) + seed.r);
	float giro = t * 2.0;
	if (tipo == 2) {
		centro += vec3(sin(t)*0.7, 0.25 + seed.b * seed.a * 10.0 + 0.22*cos(t*1.6), cos(t)*0.6);
		intensidade = noite * (0.55 + 0.45*sin(3.0*t));
	} else {
		centro += vec3(1.6*queda + 0.4*sin(t*2.2), (1.0-queda)*seed.a*12.0, 0.65*cos(t));
		intensidade = smoothstep(0.0,0.14,queda)*(1.0-smoothstep(0.88,1.0,queda));
		VERTEX.y *= 0.35+0.65*abs(cos(t*2.4));
	}
	vec2 q = mat2(vec2(cos(giro),sin(giro)),vec2(-sin(giro),cos(giro))) * VERTEX.xy;
	vec4 vista = VIEW_MATRIX * vec4(centro,1.0);
	vista.xy += q*(0.65+seed.g*0.6);
	POSITION = PROJECTION_MATRIX * vista;
}
void fragment(){
	vec2 p = UV*2.0-1.0;
	float r = dot(p,p);
	if (tipo == 2) {
		ALBEDO = vec3(1.6,1.32,0.39);
		ALPHA = intensidade * (1.0-smoothstep(0.0,0.85,r));
	} else {
		vec3 flor = tipo == 0 ? vec3(1.0,0.48,0.52) : vec3(0.72,0.53,1.0);
		ALBEDO = flor * mix(0.94,0.21,noite);
		ALPHA = intensidade*(1.0-smoothstep(0.45,0.95,r));
	}
}
