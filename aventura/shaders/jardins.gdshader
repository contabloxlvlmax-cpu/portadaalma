shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform int tipo = 0;
varying vec3 ponto;
void vertex(){
	ponto = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	if(tipo==1){
		VERTEX.xz += vec2(0.085,0.043)*sin(ponto.x*1.24+ponto.z*0.67+TIME*1.6)*smoothstep(3.0,7.0,VERTEX.y);
		NORMAL = normalize(NORMAL+vec3(0.,0.68,0.));
	}
}
void fragment(){
	vec3 cor = pow(COLOR.rgb,vec3(2.2));
	if(tipo==1){
		float manchas = sin(ponto.x*8.+ponto.z*3.)*sin(ponto.y*9.-ponto.z*6.);
		cor *= 0.93+0.18*smoothstep(-0.25,0.26,manchas);
		EMISSION = cor*0.045;
	}else if(tipo==2){
		float borda = 1.-abs(dot(NORMAL,VIEW));
		EMISSION = cor*(0.72+0.24*sin(TIME*2.))+vec3(0.09,0.66,0.68)*borda*borda;
	}else if(COLOR.b>0.82 && COLOR.g>0.92 && COLOR.r<0.56){
		EMISSION = cor*0.64;
	}
	ALBEDO = cor;
	ROUGHNESS = 0.89;
}
