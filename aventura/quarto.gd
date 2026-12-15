extends RefCounted

# O mezanino da Guilda é uma malha agrupada por material. Reaproveitamos
# as peças do próprio salão, inclusive as coordenadas de textura e o verso do piso.
const SUBIDA := Vector3(6, 3.3, 0)
const CAMA := SUBIDA + Vector3(10.35, 3.0, 4.75)
const MESA := SUBIDA + Vector3(11.14, 3.0, 7.44)
const MADEIRA := "MI_WoodTrim"
const PEDRA := "MI_UnevenBrick"
const TAPETE := "Guilda_Tapete"
var materiais := {}
var lotes := {}
var eixo := Basis.IDENTITY
var origem := Vector3.ZERO
var cubo := BoxMesh.new().get_mesh_arrays()


func montar(antigo: MeshInstance3D, dados: Dictionary) -> void:
	for objeto in antigo.get_parent().find_children("*", "MeshInstance3D", true, false):
		for i in objeto.mesh.get_surface_count():
			var material: Material = objeto.mesh.surface_get_material(i)
			if material:
				materiais[material.resource_name] = material
	for chave in [MADEIRA, PEDRA, TAPETE]:
		var lote := SurfaceTool.new()
		lote.begin(Mesh.PRIMITIVE_TRIANGLES)
		lotes[chave] = lote
	_abrir_teto(antigo.get_parent().find_child("teto", true, false))
	_reorganizar(antigo)
	_escada()
	origem = SUBIDA
	_paredes()
	_tecidos()
	_colisoes(dados)
	var malha := ArrayMesh.new()
	for chave in lotes:
		var lote: SurfaceTool = lotes[chave]
		lote.index()
		lote.generate_tangents()
		lote.set_material(materiais[chave])
		lote.commit(malha)
	var quarto := MeshInstance3D.new()
	quarto.name = "Quarto"
	quarto.mesh = malha
	antigo.get_parent().add_child(quarto)


func _reorganizar(no: MeshInstance3D) -> void:
	var nova := ArrayMesh.new()
	for i in no.mesh.get_surface_count():
		var dados := no.mesh.surface_get_arrays(i)
		var mat := no.mesh.surface_get_material(i)
		if mat.resource_name == MADEIRA:
			_ampliar(dados)
		else:
			_moveis(dados)
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
		nova.surface_set_material(i, mat)
	no.mesh = nova


func _moveis(dados: Array) -> void:
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = dados[Mesh.ARRAY_NORMAL]
	var escala := Vector3(1.18, 1.49, 1.25)
	for i in pontos.size():
		var p := pontos[i]
		if p.y < 2.95:
			continue
		if p.x < 5.8:
			pontos[i] += SUBIDA
			if p.z > 5:
				pontos[i].z += 1.65
		elif p.x < 9.2:
			# Mesa do kit, três cadeiras, castiçal, livros e pergaminho.
			pontos[i] += MESA - Vector3(7.6, 3, 5)
		elif p.z < 3.7:
			pontos[i] += SUBIDA - Vector3(4,0,0)
		else:
			pontos[i] = CAMA + (p - Vector3(10.15, 3, 5.15)) * escala
			normais[i] = (normais[i] / escala).normalized()
	dados[Mesh.ARRAY_VERTEX] = pontos
	dados[Mesh.ARRAY_NORMAL] = normais


func _ampliar(dados: Array) -> void:
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = dados[Mesh.ARRAY_INDEX]
	var manter := PackedInt32Array()
	var piso := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := pontos[indices[i]]
		var b := pontos[indices[i+1]]
		var c := pontos[indices[i+2]]
		var centro := (a+b+c) / 3
		var topo := maxf(a.y, maxf(b.y, c.y))
		if centro.x > 5 and centro.x < 7 and centro.z < 5 and centro.y > 2.95 and topo < 3.02:
			piso.append_array(indices.slice(i, i+3))
		# Mantém o assoalho do patamar.
		if centro.x < 5.0 and centro.z < 7 and centro.y > 2.95 and topo < 3.02:
			manter.append_array(indices.slice(i, i+3))
	dados[Mesh.ARRAY_INDEX] = manter
	for x in range(10,19,2):
		for z in [4,6,8]:
			if x != 10 or z != 6:
				_copiar(dados, piso, Vector3(x-6,3.3,z-4))
			_copiar(dados, piso, Vector3(x-6,7.4,z-4))
	for x in [6,8]:
		_copiar(dados,piso,Vector3(x-6,7.4,2))


# Retira três módulos inteiros do teto, sem alterar o recurso compartilhado.
func _abrir_teto(no: MeshInstance3D) -> void:
	var malha := ArrayMesh.new()
	var dados := no.mesh.surface_get_arrays(0)
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = dados[Mesh.ARRAY_INDEX]
	var manter := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var p := (pontos[indices[i]] + pontos[indices[i+1]] + pontos[indices[i+2]]) / 3
		if p.x < 5 or p.x > 11 or p.z < 5 or p.z > 7:
			manter.append_array(indices.slice(i,i+3))
	dados[Mesh.ARRAY_INDEX] = manter
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,dados)
	malha.surface_set_material(0,no.mesh.surface_get_material(0))
	no.mesh = malha


func _copiar(dados: Array, indices: PackedInt32Array, deslocamento: Vector3) -> void:
	var lote: SurfaceTool = lotes[MADEIRA]
	for i in indices:
		lote.set_uv(dados[Mesh.ARRAY_TEX_UV][i])
		lote.set_normal(dados[Mesh.ARRAY_NORMAL][i])
		lote.add_vertex(dados[Mesh.ARRAY_VERTEX][i] + deslocamento)


# Mesmo atlas da Guilda. O veio segue o eixo comprido em cada face.
func _viga(pos: Vector3, tamanho: Vector3, giro := 0.0, pedra := false) -> void:
	var lote: SurfaceTool = lotes[PEDRA if pedra else MADEIRA]
	var dados := cubo
	var base := Basis(Vector3.FORWARD, giro)
	for i in dados[Mesh.ARRAY_INDEX]:
		var n: Vector3 = dados[Mesh.ARRAY_NORMAL][i]
		var p: Vector3 = dados[Mesh.ARRAY_VERTEX][i] * tamanho
		var a := (n.abs().max_axis_index()+1)%3
		var b := (a+1)%3
		if tamanho[a] < tamanho[b]:
			var aux := a
			a = b
			b = aux
		var uv := Vector2(p[a] + pos[a], 0.03 + (p[b]+tamanho[b]*0.5)*0.42)
		if pedra:
			var lado := p.z if absf(n.x) > 0.5 else p.x
			uv = Vector2(lado * 0.5, -p.y * 0.475)
		lote.set_uv(uv)
		lote.set_normal(eixo*base*n)
		lote.add_vertex(origem + eixo*(pos + base*p))


# Dois apoios inclinados, degraus com borda saliente e balaústres torneados.
func _escada() -> void:
	origem = Vector3(4,0,11.6)
	eixo = Basis(Vector3.UP, PI/2)
	_lance(4.6,3.0,16)
	origem = Vector3(5,3,6)
	eixo = Basis.IDENTITY
	_lance(6.0,3.3,20)
	origem = Vector3.ZERO
	for z in [5.13,6.87]:
		_viga(Vector3(8,6.15,z+signf(z-6)*0.15),Vector3(6.22,0.3,0.19))
	_viga(Vector3(11.07,6.15,6),Vector3(0.14,0.3,2.2))
	_viga(Vector3(4,2.93,7.04),Vector3(1.93,0.14,0.08))
	_viga(Vector3(4.93,2.78,5),Vector3(0.19,0.38,4))
	_viga(Vector3(4.94,4,4),Vector3(0.13,0.12,2))
	for i in 8:
		_viga(Vector3(4.94,3.47,3.15+0.24*i),Vector3(0.075,1,0.075))
	for y in [0.15,2.77]:
		_viga(Vector3(4,y,6.94),Vector3(2,0.24,0.16))
	for i in 15:
		_viga(Vector3(4.86,1.38,3.18+0.26*i),Vector3(0.1,2.65,0.254))
	for z in [3.2,6.85]:
		_viga(Vector3(4.85,1.46,z),Vector3(0.22,2.92,0.22))
		_viga(Vector3(4.85,0.2,z),Vector3(0.32,0.4,0.32),0,true)


func _lance(comprimento: float, altura: float, quantidade: int) -> void:
	var passo := comprimento/quantidade
	var espelho := altura/quantidade
	var inclinacao := -atan2(altura,comprimento)
	var diagonal := Vector2(comprimento,altura).length()
	var tecido: SurfaceTool = lotes[TAPETE]
	for i in quantidade:
		var p := Vector3((i+0.5)*passo,i*espelho,0)
		var topo := espelho*0.5
		_viga(p + Vector3(0,topo-0.035,0),Vector3(passo+0.02,0.07,1.86))
		_viga(p + Vector3(-passo*0.5+0.03,-0.03,0),Vector3(0.055,espelho,1.78))
		_viga(p + Vector3(-passo*0.5,topo-0.04,0),Vector3(0.055,0.047,1.89))
		# A passadeira dobra sobre a borda de cada degrau.
		var perfil := [Vector2(-passo*0.5-0.03,-topo), Vector2(-passo*0.5-0.03,topo+0.009), Vector2(passo*0.5-0.03,topo+0.009)]
		for j in 2:
			for k in [0,1,2,0,2,3]:
				var u := float(k>1)
				var v := j + int(k==1 or k==2)
				var xy: Vector2 = perfil[v]
				tecido.set_normal(eixo*(Vector3.LEFT if j==0 else Vector3.UP))
				tecido.set_uv(Vector2(u,(i%8+v*0.5)/8.0))
				tecido.add_vertex(origem+eixo*(p+Vector3(xy.x,xy.y,u-0.5)))
	for z in [-0.87,0.87]:
		var meio := Vector3(comprimento/2,altura/2,z)
		_viga(meio-Vector3.UP*0.2,Vector3(diagonal+0.1,0.32,0.19),inclinacao)
		_viga(meio+Vector3.UP*0.99,Vector3(diagonal+0.05,0.115,0.145),inclinacao)
		_viga(meio+Vector3.UP*0.89,Vector3(diagonal,0.09,0.085),inclinacao)
		for i in quantidade+1:
			var p := Vector3(i*passo,i*espelho,z)
			if i%int(quantidade/4) == 0:
				_viga(p+Vector3.UP*0.46,Vector3(0.14,1.29,0.14))
				for y in [0.14,0.86,1.09]:
					_viga(p+Vector3.UP*y,Vector3(0.2,0.075,0.2))
				_viga(p+Vector3.UP*1.16,Vector3(0.13,0.065,0.13))
			else:
				_viga(p+Vector3.UP*0.46,Vector3(0.066,0.99,0.066))
				_viga(p+Vector3.UP*0.49,Vector3(0.099,0.24,0.099))


func _paredes() -> void:
	# Pé-direito de quatro metros. Só a caixa da escada atravessa o forro.
	for z in [3,9]:
		_viga(Vector3(8,5,z),Vector3(10,4.2,0.18),0,true)
		for y in [3.12,6.85]:
			_viga(Vector3(8,y,z),Vector3(10,0.2,0.32))
		for x in range(3,14,2):
			_viga(Vector3(x,5,z),Vector3(0.18,4.1,0.32))
	for x in [3,13]:
		for z in [4,6,8]:
			if x == 3 and z == 6:
				continue
			_viga(Vector3(x,5,z),Vector3(0.18,4.2,2),0,true)
			for y in [3.12,6.85]:
				_viga(Vector3(x,y,z),Vector3(0.32,0.2,2))
		for z in [5,7]:
			_viga(Vector3(x,5,z),Vector3(0.3,4.1,0.18))
	for z in [5,7]:
		_viga(Vector3(1,4.95,z),Vector3(4,4.3,0.16),0,true)
	_viga(Vector3(-1,4.95,6),Vector3(0.17,4.3,2),0,true)
	for x in [-1,1,3,5,7,9,11,13]:
		_viga(Vector3(x,6.93,6),Vector3(0.2,0.25,2 if x<3 else 6))
	_viga(Vector3(8,5.49,3.31), Vector3(1.52,0.066,0.07))
	for x in [7.25,8.75]:
		_viga(Vector3(x,5.49,3.31),Vector3(0.09,0.11,0.11))
	# Moldura e painel da cabeceira.
	for x in [9.5,11.2]:
		_viga(Vector3(x,3.69,3.49),Vector3(0.12,1.38,0.13))
	for i in 8:
		_viga(Vector3(9.65+i*0.2,3.82,3.49),Vector3(0.196,0.83,0.08))
	for y in [3.59,4.19,4.28]:
		_viga(Vector3(10.35,y,3.49),Vector3(1.82,0.085,0.16))


func _tecidos() -> void:
	# Tapeçaria do salão no piso e uma manta dobrada sobre os pés da cama.
	var lote: SurfaceTool = lotes[TAPETE]
	for i in [0,1,2,0,2,3]:
		var uv: Vector2 = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN][i]
		lote.set_uv(uv)
		lote.set_normal(Vector3.UP)
		lote.add_vertex(SUBIDA + Vector3(6.15+uv.x*2.7,3.025,4.55+uv.y*3.8))
	# Bandeira de tecido com pregas e ponta central.
	for j in 16:
		for k in [0,1,2,0,2,3]:
			var u := (j + int(k == 1 or k == 2)) / 16.0
			var v := float(k > 1)
			var onda := u * TAU * 4
			lote.set_uv(Vector2(u,v))
			lote.set_normal(Vector3(-0.45*cos(onda),0,1).normalized())
			lote.add_vertex(SUBIDA + Vector3(7.41+u*1.18,5.47-v*(1.72-0.5*absf(u-0.5)),3.31+0.024*sin(onda)))
	# Perfil arredondado nas laterais, com pequenas dobras na barra.
	var perfil := [Vector2(-0.68,0.33),Vector2(-0.68,0.56),Vector2(-0.62,0.63),
		Vector2(-0.53,0.65),Vector2(0.53,0.65),Vector2(0.62,0.63),Vector2(0.68,0.56),Vector2(0.68,0.33)]
	var faixas := [0.0,0.11,0.16,0.21,0.79,0.84,0.89,1.0]
	for j in 12:
		for i in range(perfil.size()-1):
			for k in [0,1,2,0,2,3]:
				var a := i + int(k == 1 or k == 2)
				var b := j + int(k > 1)
				var p: Vector2 = perfil[a]
				var tangente: Vector2 = perfil[mini(a+1,7)] - perfil[maxi(a-1,0)]
				lote.set_uv(Vector2(faixas[a],0.66+b*0.027))
				lote.set_normal(Vector3(-tangente.y,tangente.x,0).normalized())
				lote.add_vertex(CAMA + Vector3(p.x,p.y+0.012*sin(b*1.4),0.32+b*0.055))


func _colisoes(dados: Dictionary) -> void:
	# As quatro faixas substituem o teto maciço, deixando a escada livre.
	for c in dados.colisoes.duplicate():
		if c[1] == 6.25 or c[0] in [10.15,11.035] or c[2] == 6.965 or (c[0] == 7 and c[1] == 1.5):
			dados.colisoes.erase(c)
	dados.colisoes.append_array([
		[16,6.12,4,26,0.36,2,0,0], [16,6.12,14,26,0.36,14,0,0],
		[4,6.12,6,2,0.36,2,0,0], [20,6.12,6,18,0.36,2,0,0],
		[6,0.55,6.2,0.78,1.1,0.78,0,0], [5.9,0.5,3.8,0.78,1,0.78,0,0],
		[7.3,1,3.8,1.13,2,1.13,12,0], [9.2,0.26,3.9,1.65,0.52,0.8,0,0],
		[4,1.5,5,2,3,4,0,0], [4.94,3.5,4,0.13,1,2,0,0],
		[14,8.3,3,10,4.2,0.2,0,0], [14,8.3,9,10,4.2,0.2,0,0],
		[19,8.3,6,0.2,4.2,6,0,0], [9,8.3,4,0.2,4.2,2,0,0],
		[9,8.3,8,0.2,4.2,2,0,0], [5,8.3,6,0.2,4.2,2,0,0],
		[12,10.39,6,14,0.16,6,0,0],
		[CAMA.x,6.65,CAMA.z,1.77,0.7,2.42,0,0],
		[MESA.x,6.78,MESA.z,2.48,0.96,2.48,0,0],
		[11.35,7.5,3.24,3,2.4,0.46,0,0], [9.72,6.85,8.05,0.8,1.1,0.8,0,0]])
	# A rampa lisa acompanha os degraus e evita solavancos ao andar.
	var angulo := atan2(3.3,6.0)
	var meio := Vector3(8,4.65,6) + Vector3(sin(angulo),-cos(angulo),0)*0.15
	dados.colisoes.append([meio.x,meio.y,6,1.8,0.3,Vector2(6,3.3).length(),-90,rad_to_deg(angulo)])
	for z in [5.1,6.9]:
		dados.colisoes.append([8,5.15,z,0.14,1.15,6.9,-90,rad_to_deg(angulo)])
		dados.colisoes.append([7,8.3,z,4,4.3,0.19,0,0])
		dados.colisoes.append([10,6.8,z,2,1.1,0.19,0,0])
	for x in [3.1,4.9]:
		dados.colisoes.append([x,2,9.3,0.14,1.1,5.49,0,33.11])
	dados.luzes.append([13,9.4,6,"#ffdbab",1.25,7.0,"lustre"])
	for lista in [dados.chamas,dados.luzes]:
		for p in lista:
			if is_equal_approx(p[0],7.6) and p[1] > 4:
				p[1] += SUBIDA.y
				p[0] = MESA.x
				p[2] = MESA.z
