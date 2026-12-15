extends RefCounted

# O mezanino da Guilda é uma malha agrupada por material. Reaproveitamos
# as peças do próprio salão, inclusive as coordenadas de textura e o verso do piso.
const CAMA := Vector3(10.35, 3.0, 4.75)
const MESA := Vector3(11.14, 3.0, 7.44)
const MADEIRA := "MI_WoodTrim"
const PEDRA := "MI_UnevenBrick"
const TAPETE := "Guilda_Tapete"
var materiais := {}
var lotes := {}
var caixa := BoxMesh.new()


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
	_reorganizar(antigo)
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
		if p.y < 2.95 or p.x < 5.8:
			continue
		if p.x < 9.2:
			# Mesa do kit, três cadeiras, castiçal, livros e pergaminho.
			pontos[i] += MESA - Vector3(7.6, 3, 5)
		elif p.z < 3.7:
			pontos[i].x -= 4.0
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
	var grade := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := pontos[indices[i]]
		var b := pontos[indices[i+1]]
		var c := pontos[indices[i+2]]
		var centro := (a+b+c) / 3
		var topo := maxf(a.y, maxf(b.y, c.y))
		if centro.x > 5 and centro.x < 7 and centro.z < 5 and centro.y > 2.95 and topo < 3.02:
			piso.append_array(indices.slice(i, i+3))
		# A faixa frontal vai para z=9. A lateral antiga dá lugar à alvenaria.
		if topo > 3.02 and centro.x >= 5:
			if centro.z > 6.94 and centro.x < 7:
				grade.append_array(indices.slice(i, i+3))
			continue
		manter.append(indices[i])
		manter.append(indices[i+1])
		manter.append(indices[i+2])
	dados[Mesh.ARRAY_INDEX] = manter
	for x in [6, 8, 10, 12]:
		_copiar(dados, piso, Vector3(x-6, 0, 4))
		_copiar(dados, grade, Vector3(x-6, 0, 2))
	for z in [4, 6]:
		_copiar(dados, piso, Vector3(6, 0, z-4))


func _copiar(dados: Array, indices: PackedInt32Array, deslocamento: Vector3) -> void:
	var lote: SurfaceTool = lotes[MADEIRA]
	for i in indices:
		lote.set_uv(dados[Mesh.ARRAY_TEX_UV][i])
		lote.set_normal(dados[Mesh.ARRAY_NORMAL][i])
		lote.add_vertex(dados[Mesh.ARRAY_VERTEX][i] + deslocamento)


# Mesmo atlas da Guilda. O veio segue o eixo comprido em cada face.
func _viga(pos: Vector3, tamanho: Vector3, giro := 0.0, pedra := false) -> void:
	var lote: SurfaceTool = lotes[PEDRA if pedra else MADEIRA]
	var dados := caixa.get_mesh_arrays()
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
		lote.set_normal(base*n)
		lote.add_vertex(pos + base*p)


func _paredes() -> void:
	# As duas laterais fecham até o teto. A abertura da escada fica livre.
	for x in [5, 13]:
		var inicio := 7.0 if x == 5 else 3.0
		var meio := (inicio+9)/2
		_viga(Vector3(x,4.52,meio), Vector3(0.18,3.04,9-inicio), 0, true)
		for y in [3.13, 5.91]:
			_viga(Vector3(x,y,meio), Vector3(0.32,0.19,9-inicio))
		for z in range(int(inicio), 10, 2):
			_viga(Vector3(x,4.5,z), Vector3(0.31,3.06,0.18))
	# Estrutura visível a partir do salão, com mãos francesas nas extremidades.
	for x in [5, 9, 13]:
		_viga(Vector3(x,1.49,8.9), Vector3(0.23,2.98,0.23))
		_viga(Vector3(x,2.69,8.9), Vector3(0.34,0.2,0.32))
		_viga(Vector3(x,0.17,8.9), Vector3(0.34,0.34,0.32))
		for sinal in [-1,1]:
			if x+sinal > 4 and x+sinal < 14:
				_viga(Vector3(x+sinal*0.48,2.39,8.9), Vector3(1.3,0.15,0.16), -sinal*0.76)
	_viga(Vector3(9,2.85,8.93), Vector3(8.25,0.26,0.21))
	_viga(Vector3(13,2.85,6), Vector3(0.23,0.26,6))
	_viga(Vector3(5,2.85,8), Vector3(0.21,0.26,2))
	# Fecho de alvenaria diante do arco antigo, com varão de madeira.
	_viga(Vector3(8,4.5,3.05), Vector3(1.86,3.0,0.32), 0, true)
	for x in [7.1,8.9]:
		_viga(Vector3(x,4.5,3.17), Vector3(0.14,3.0,0.22))
	for y in [3.13,5.91]:
		_viga(Vector3(8,y,3.2), Vector3(1.85,0.16,0.13))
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
		lote.add_vertex(Vector3(6.15+uv.x*2.7,3.025,4.55+uv.y*3.8))
	# Bandeira de tecido com pregas e ponta central.
	for j in 16:
		for k in [0,1,2,0,2,3]:
			var u := (j + int(k == 1 or k == 2)) / 16.0
			var v := float(k > 1)
			var onda := u * TAU * 4
			lote.set_uv(Vector2(u,v))
			lote.set_normal(Vector3(-0.45*cos(onda),0,1).normalized())
			lote.add_vertex(Vector3(7.41+u*1.18,5.47-v*(1.72-0.5*absf(u-0.5)),3.31+0.024*sin(onda)))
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
	for c in dados.colisoes:
		if is_equal_approx(c[0],10.15) and c[1] > 3:
			c[0] = CAMA.x
			c[2] = CAMA.z
			c[3] = 1.77
			c[5] = 2.42
		elif is_equal_approx(c[0],11.035):
			c[0] = 13
			c[1] = 4.5
			c[2] = 6
			c[4] = 3
			c[5] = 6
		elif is_equal_approx(c[2],6.965):
			c[0] = 9
			c[2] = 8.965
			c[3] = 8
	dados.colisoes.append_array([
		[12,2.91,5,2,0.18,4,0,0], [9,2.91,8,8,0.18,2,0,0],
		[5,4.5,8,0.2,3,2,0,0], [MESA.x,3.48,MESA.z,2.48,0.96,2.48,0,0],
		[5.35,4.2,3.24,3,2.4,0.46,0,0], [9.9,4.5,3.15,6.2,3,0.36,0,0]])
	for x in [5,9,13]:
		dados.colisoes.append([x,1.42,8.9,0.24,2.84,0.24,0,0])
	for lista in [dados.chamas,dados.luzes]:
		for p in lista:
			if is_equal_approx(p[0],7.6) and p[1] > 4:
				p[0] = MESA.x
				p[2] = MESA.z
