extends RefCounted

# Coordenadas locais ao piso do mezanino. A escada original termina em (4, 7).
const CAMA := Vector3(10.35, 3, 4.58)
const MADEIRA := Color("874324")
const NOGUEIRA := Color("49251b")
const MEL := Color("c78242")
const VINHO := Color("942f32")
const OURO := Color("e6ac53")
const FERRO := Color("38303a")
const LINHO := Color("efd4a3")
const AZUL := Color("36405a")
var opaco := SurfaceTool.new()
var luz := SurfaceTool.new()
var caixa := BoxMesh.new()
var cilindro := CylinderMesh.new()
var bola := SphereMesh.new()
var aleatorio := RandomNumberGenerator.new()


func montar(sala: Node3D, antigo: MeshInstance3D, dados: Dictionary) -> void:
	aleatorio.seed = 1612
	_liberar_piso(antigo)
	_colisoes(dados)
	caixa.size = Vector3.ONE
	cilindro.top_radius = 0.5
	cilindro.bottom_radius = 0.5
	cilindro.radial_segments = 16
	cilindro.height = 1
	bola.radial_segments = 10
	bola.rings = 5
	opaco.begin(Mesh.PRIMITIVE_TRIANGLES)
	luz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ampliar()
	_cama()
	_estante()
	_janela()
	_escrivaninha()
	_bau()
	_tapete()
	for lote in [opaco, luz]:
		var no := MeshInstance3D.new()
		no.name = "Quarto" if lote == opaco else "LuzDaManha"
		no.position.y = 3
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.9
		if lote == luz:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.mesh = lote.commit()
		no.material_override = mat
		sala.add_child(no)


# O cenário importado junta escada, piso, grades e móveis numa só malha.
# Mantém a estrutura e a biblioteca oeste, retirando os móveis centrais e a grade leste.
func _liberar_piso(no: MeshInstance3D) -> void:
	var nova := ArrayMesh.new()
	for i in no.mesh.get_surface_count():
		var dados := no.mesh.surface_get_arrays(i)
		var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = dados[Mesh.ARRAY_INDEX]
		var manter := PackedInt32Array()
		var mat := no.mesh.surface_get_material(i)
		var estrutura := mat.resource_name == "MI_WoodTrim"
		for j in range(0, indices.size(), 3):
			var centro := (pontos[indices[j]] + pontos[indices[j+1]] + pontos[indices[j+2]]) / 3
			if estrutura:
				if centro.x > 10.94 and centro.z < 7 and centro.y > 2.98:
					continue
			elif centro.y > 2.95 and centro.x > 5.8:
				continue
			manter.append(indices[j])
			manter.append(indices[j+1])
			manter.append(indices[j+2])
		if manter.is_empty():
			continue
		dados[Mesh.ARRAY_INDEX] = manter
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
		nova.surface_set_material(nova.get_surface_count() - 1, mat)
	no.mesh = nova


func _colisoes(dados: Dictionary) -> void:
	for c in dados.colisoes:
		if is_equal_approx(c[0], 10.15) and c[1] > 3:
			c[0] = CAMA.x
			c[2] = CAMA.z
			c[3] = 1.64
			c[5] = 2.32
		elif is_equal_approx(c[0], 11.035):
			c[0] = 12.96
			c[1] = 4.5
			c[4] = 3
		elif is_equal_approx(c[2], 6.965):
			c[0] = 9
			c[3] = 8
	dados.colisoes.append_array([
		[12, 2.91, 5, 2, 0.18, 4, 0, 0],
		[12.41, 3.43, 5.26, 0.89, 0.86, 2.45, 0, 0],
		[11.74, 3.45, 5.44, 0.51, 0.9, 0.56, 0, 0],
		[10.35, 3.26, 6.08, 1.18, 0.52, 0.55, 0, 0],
		[9.42, 4.18, 4.04, 0.12, 2.36, 1.48, 0, 0]])
	dados.janelas.append([12.61, 4.84, 5.18, -1, 0, 2])
	for p in dados.chamas:
		if is_equal_approx(p[0], 7.6) and p[1] > 4:
			p[0] = 12.48
			p[1] = 4.19
			p[2] = 6.01
	for p in dados.luzes:
		if is_equal_approx(p[0], 7.6) and p[1] > 4:
			p[0] = 12.04
			p[1] = 4.96
			p[2] = 4.76
			p[3] = "#ffbb68"
			p[4] = 1.45


# Dois lotes de vértices para todo o quarto, sem um nó por enfeite.
func _peca(pos: Vector3, tam: Vector3, cor: Color, giro := Vector3.ZERO, forma: PrimitiveMesh = null, acesa := false) -> void:
	var a: Array = (forma if forma else caixa).get_mesh_arrays()
	var pontos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var base := Basis.from_euler(giro)
	var lote := luz if acesa else opaco
	for i in a[Mesh.ARRAY_INDEX]:
		lote.set_normal(base * (normais[i] / tam).normalized())
		lote.set_color(cor)
		lote.add_vertex(pos + base * (pontos[i] * tam))


func _ampliar() -> void:
	for i in 16:
		_peca(Vector3(12,-0.08,3.125+i*0.25), Vector3(2,0.16,0.245), MADEIRA.darkened(aleatorio.randf_range(0,0.22)))
	_peca(Vector3(12,2.86,5), Vector3(2,0.14,4), NOGUEIRA)
	for y in [-0.13,0.2,1.02]:
		_peca(Vector3(12,y,6.96), Vector3(2.08,0.14,0.14), MADEIRA)
	for i in 9:
		_peca(Vector3(11.12+i*0.23,0.55,6.96), Vector3(0.085,0.95,0.085), NOGUEIRA)
	_peca(Vector3(12.96,1.5,5), Vector3(0.14,3,4), FERRO)
	for fila in 10:
		for i in 7:
			var z := 3.04 + i*0.59 + (fila%2)*0.27
			if z < 3.22 or z > 6.8:
				continue
			_peca(Vector3(12.87,0.15+fila*0.3,z), Vector3(0.09,0.284,0.575), Color("927863").darkened(aleatorio.randf_range(0,0.24)))
	for z in [3.23,3.99,6.35,6.8]:
		_peca(Vector3(12.76,1.49,z), Vector3(0.2,3,0.18), NOGUEIRA)
	for y in [0.15,2.67]:
		_peca(Vector3(12.72,y,5), Vector3(0.22,0.19,4), MADEIRA)


func _cama() -> void:
	var centro := CAMA - Vector3.UP * 3
	for lado in [-1,1]:
		for ponta in [-1,1]:
			var altura := 1.24 if ponta < 0 else 0.63
			var p := centro + Vector3(lado*0.8,0,ponta*1.11)
			_peca(p+Vector3.UP*altura/2, Vector3(0.12,altura,0.12), MADEIRA)
			_peca(p+Vector3.UP*altura, Vector3.ONE*0.17, MEL, Vector3.ZERO, bola)
	_peca(centro+Vector3(0,0.67,-1.12),Vector3(1.6,0.92,0.09),MADEIRA)
	_peca(centro+Vector3(0,1.1,-1.12),Vector3(1.68,0.35,0.11),NOGUEIRA,Vector3.ZERO,bola)
	_peca(centro+Vector3.UP*0.36, Vector3(1.69,0.19,2.29), NOGUEIRA)
	_peca(centro+Vector3.UP*0.52, Vector3(1.55,0.17,2.19), LINHO)
	for x in [-0.33,0.33]:
		_peca(centro+Vector3(x,0.637,-0.83),Vector3(0.85,0.16,0.52),LINHO,Vector3(0.12,x*0.16,0),bola)
	var cores := [VINHO,Color("bd5d34"),AZUL,Color("cb944e"),Color("7d3131")]
	for i in 9:
		for j in 8:
			var borda := absi(i-4) == 4
			var p := centro + Vector3((i-4)*0.199,0.517 if borda else 0.621,-0.477+j*0.206)
			_peca(p,Vector3(0.048,0.25,0.205) if borda else Vector3(0.198,0.045,0.205),cores[(i*2+j*3+j/3)%5])
			if not borda and (i+j)%3 == 0:
				_peca(p+Vector3.UP*0.024,Vector3(0.06,0.004,0.06),OURO,Vector3(0,PI/4,0))
	# Cortina recolhida, com pregas e barra bordada.
	_peca(Vector3(9.42,2.38,4.12),Vector3(0.085,0.08,1.81),MEL)
	_peca(Vector3(9.42,1.2,4.86),Vector3(0.09,2.4,0.09),NOGUEIRA)
	for i in 14:
		var x := 9.42 + sin(i*1.5)*0.048
		_peca(Vector3(x,1.27,3.32+i*0.076),Vector3(0.105,2.13,0.112),VINHO.darkened(0.14+0.12*cos(i*1.5)))
		_peca(Vector3(x,0.31,3.32+i*0.076),Vector3(0.108,0.032,0.114),OURO)


func _estante() -> void:
	for y in [1.68,2.32]:
		_peca(Vector3(10.53,y,3.38),Vector3(2.07,0.09,0.46),MADEIRA)
		_peca(Vector3(10.53,y,3.61),Vector3(2.09,0.038,0.03),MEL)
	for x in [9.57,11.49]:
		_peca(Vector3(x,1.94,3.38),Vector3(0.09,1.04,0.46),NOGUEIRA)
	for i in 12:
		var x := 9.73 + i*0.106 + (0.44 if i >= 7 else 0.0)
		var h := aleatorio.randf_range(0.31,0.52)
		_peca(Vector3(x,1.73+h/2,3.42),Vector3(0.1,h,0.29),[VINHO,AZUL,NOGUEIRA,Color("34534b")][i%4])
		for y in [1.8,1.68+h]:
			_peca(Vector3(x,y,3.57),Vector3(0.095,0.018,0.015),OURO)
	_peca(Vector3(10.69,1.92,3.4),Vector3(0.29,0.39,0.29),Color("466354"),Vector3.ZERO,cilindro)
	_peca(Vector3(10.69,2.13,3.4),Vector3(0.31,0.055,0.31),MEL,Vector3.ZERO,cilindro)
	for i in 12:
		_peca(Vector3(10.69+sin(i*4)*0.11,1.78+i*0.025,3.55),Vector3.ONE*0.027,Color("fff384"),Vector3.ZERO,bola,true)


func _janela() -> void:
	var centro := Vector3(12.78,1.84,5.18)
	var giro := Vector3(0,0,PI/2)
	_peca(centro,Vector3(1.53,0.14,1.53),NOGUEIRA,giro,cilindro)
	_peca(centro-Vector3.RIGHT*0.075,Vector3(1.4,0.06,1.4),MEL,giro,cilindro)
	_peca(centro-Vector3.RIGHT*0.12,Vector3(1.28,0.04,1.28),Color("ffedaf"),giro,cilindro,true)
	for i in 2:
		_peca(centro-Vector3.RIGHT*0.16,Vector3(0.08,1.36,0.066),MADEIRA,Vector3(i*PI/2,0,0))
	_peca(Vector3(12.55,1.11,5.18),Vector3(0.55,0.08,1.65),MEL)
	var vaso := Vector3(12.46,1.28,5.62)
	_peca(vaso,Vector3(0.28,0.27,0.28),Color("a34a2d"),Vector3.ZERO,cilindro)
	_peca(vaso+Vector3.UP*0.11,Vector3(0.32,0.06,0.32),MEL,Vector3.ZERO,cilindro)
	for i in 10:
		var a := i*2.4
		var p := vaso + Vector3(sin(a)*0.14,0.24+i*0.013,cos(a)*0.14)
		_peca(p,Vector3(0.12,0.05,0.42),Color("64833c").lightened(0.03*i),Vector3(-0.3-i*0.062,a,0),bola)
	var lampiao := Vector3(12.43,1.98,3.86)
	_peca(lampiao+Vector3.UP*0.41,Vector3(0.76,0.07,0.07),NOGUEIRA)
	_peca(lampiao+Vector3.UP*0.28,Vector3(0.035,0.23,0.035),FERRO)
	_peca(lampiao,Vector3(0.25,0.37,0.25),Color("ffb534"),Vector3.ZERO,cilindro,true)
	for lado in [-1,1]:
		_peca(lampiao+Vector3.UP*lado*0.19,Vector3(0.34,0.07,0.34),FERRO,Vector3.ZERO,cilindro)
		for z in [-1,1]:
			_peca(lampiao+Vector3(lado*0.098,0,z*0.098),Vector3(0.029,0.38,0.029),NOGUEIRA)


func _escrivaninha() -> void:
	for cadeira in [false,true]:
		var p := Vector3(11.74,0,5.44) if cadeira else Vector3(12.41,0,5.26)
		var h := 0.46 if cadeira else 0.83
		var largura := 0.54 if cadeira else 0.86
		var fundo := 0.56 if cadeira else 2.45
		_peca(p+Vector3.UP*h,Vector3(largura,0.093,fundo),MADEIRA)
		for i in [-1,1]:
			for j in [-1,1]:
				_peca(p+Vector3(i*(largura/2-0.06),h/2,j*(fundo/2-0.06)),Vector3(0.085,h,0.085),NOGUEIRA)
	_peca(Vector3(11.5,0.79,5.44),Vector3(0.08,0.68,0.53),MADEIRA)
	_peca(Vector3(11.44,0.87,5.44),Vector3(0.055,0.57,0.35),AZUL)
	_peca(Vector3(12.32,0.885,5.33),Vector3(0.57,0.014,0.82),LINHO,Vector3(0,0.12,0))
	for i in 12:
		_peca(Vector3(12.31+sin(i*0.63)*0.12,0.894,5.05+i*0.05),Vector3(0.019,0.003,0.087),MADEIRA,Vector3(0,cos(i*0.63),0))
	_peca(Vector3(12.22,0.951,4.66),Vector3(0.14,0.15,0.14),FERRO,Vector3.ZERO,cilindro)
	_peca(Vector3(12.22,1.14,4.59),Vector3(0.024,0.37,0.083),LINHO,Vector3(-0.45,0,0),bola)
	_peca(Vector3(12.48,0.99,6.01),Vector3(0.1,0.22,0.1),LINHO,Vector3.ZERO,cilindro)
	_peca(Vector3(12.48,1.17,6.01),Vector3(0.055,0.15,0.055),Color("ffdc68"),Vector3.ZERO,bola,true)


func _bau() -> void:
	var p := Vector3(10.35,0.25,6.08)
	_peca(p,Vector3(1.17,0.49,0.54),MADEIRA)
	for y in [-0.18,0.11,0.21]:
		_peca(p+Vector3.UP*y,Vector3(1.19,0.034,0.56),NOGUEIRA)
	for x in [-0.42,0.42]:
		_peca(p+Vector3.RIGHT*x,Vector3(0.07,0.51,0.57),FERRO)
		for y in [-0.16,0.15]:
			_peca(p+Vector3(x,y,0.29),Vector3.ONE*0.031,OURO,Vector3.ZERO,bola)
	_peca(p+Vector3(0,0.08,0.296),Vector3(0.13,0.15,0.044),OURO)
	_peca(p+Vector3(0,0.08,0.32),Vector3(0.03,0.065,0.01),FERRO)


func _tapete() -> void:
	var p := Vector3(7.87,0.018,5.41)
	cilindro.radial_segments = 48
	for i in 5:
		var d := [2.64,2.58,2.51,2.22,2.17][i] as float
		_peca(p+Vector3.UP*0.004*i,Vector3(d,0.013,d),[NOGUEIRA,MEL,VINHO,OURO,Color("772436")][i],Vector3.ZERO,cilindro)
	for i in 32:
		var a := i*TAU/32
		_peca(p+Vector3(1.18*sin(a),0.018,1.18*cos(a)),Vector3(0.082,0.004,0.082),MEL,Vector3(0,a+PI/4,0))
