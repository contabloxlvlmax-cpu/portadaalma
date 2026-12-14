shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
void fragment(){
	float x = UV.x + sin(UV.y*14.0-TIME*5.1)*0.036;
	float borda = smoothstep(0.23,0.44,abs(x-0.5));
	float trilha = sin(31.0*x+sin(UV.y*9.0-TIME*4.0));
	float faixa = smoothstep(0.67,0.9,trilha)*smoothstep(-0.4,0.85,sin(UV.y*18.0-TIME*9.0));
	ALBEDO = mix(vec3(0.16,0.59,0.65),vec3(0.78,0.96,1.0),max(faixa,borda));
	ALPHA = 0.53+0.39*max(faixa,borda);
}
