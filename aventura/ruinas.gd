extends Node3D
## Só existe durante a Noite em Chamas. A estrutura do térreo e as colisões continuam intactas.
const MATERIAL := preload("res://aventura/shaders/casa_incendio.gdshader")
# Lado que cede, início da quebra ao longo do telhado, altura restante na frente.
const PERFIS := {
	3: Vector3(-1, 0.67, 3.52), 4: Vector3(1, 0.58, 4.65),
	5: Vector3(-1, 0.75, 5.15), 13: Vector3(1, 0.49, 3.14),
	11: Vector3(-1, 0.57, 3.18), 1: Vector3(1, 0.78, 3.46),
}
var originais := {}
var fundos := {}
var chamines: Array = []
var miolo: MultiMesh
var pecas: Array[Transform3D] = []
var cores: Array[Color] = []
var madeira: Array[int] = []
var entulho: Array[int] = []
var sorte := RandomNumberGenerator.new()


func preparar(vila: Node3D) -> void:
	sorte.seed = 156
	miolo = vila.get_node("Fachadas/Fundos").multimesh



func atingir(vila: Node3D, i: int) -> Array:
	var c: Array = vila.info.casas[i]
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(c[4])), Vector3(c[0], c[7], c[1]))
	var tam := Vector3(c[2], c[5] - c[7], c[3])
	# A torre da Guilda ocupa parte_001 antes das residências.
	var casa := vila.find_child("parte_%03d__*" % (i + 1), true, false) as MeshInstance3D
	if not casa or casa.get_aabb().get_center().distance_to(t.origin + Vector3.UP * tam.y * 0.5) > 4.0:
		push_warning("Casa fora do lugar no incêndio " + str(i))
		return []
	var perfil: Vector3 = PERFIS[i]
	_carbonizar(vila, casa, t, tam, perfil)
	# Baixa o fundo das janelas para que ele não atravesse as paredes quebradas.
	fundos[i] = miolo.get_instance_transform(i)
	miolo.set_instance_transform(i, t * Transform3D(Basis.from_scale(Vector3(tam.x-0.49, 2.95, tam.z-0.49)), Vector3.UP*1.48))
	for f in vila.ciclo.fumacas:
		var p: Vector3 = t.affine_inverse() * f.position
		if absf(p.x) < tam.x/2 and absf(p.z) < tam.z/2:
			chamines.append(f)
			f.hide()
	return _quebrar(t, tam, perfil)


func concluir() -> void:
	_agrupar(madeira, true)
	_agrupar(entulho, false)


func _carbonizar(vila: Node3D, casa: MeshInstance3D, t: Transform3D, tam: Vector3, perfil: Vector3) -> void:
	originais[casa] = []
	var estilo := str(casa.name).get_slice("__", 1)
	for s in casa.mesh.get_surface_count():
		originais[casa].append(casa.get_surface_override_material(s))
		var base := casa.mesh.surface_get_material(s) as StandardMaterial3D
		if not base:
			continue
		var m := ShaderMaterial.new()
		m.shader = MATERIAL
		m.set_shader_parameter("para_casa", t.affine_inverse() * casa.global_transform)
		m.set_shader_parameter("tamanho", tam)
		m.set_shader_parameter("quebra", perfil)
		m.set_shader_parameter("textura", base.albedo_texture)
		m.set_shader_parameter("janela", base.resource_name.begins_with("MI_WindowGlass"))
		var papel: Array = vila.PAPEIS.get(base.resource_name, [])
		if not papel.is_empty() and vila.ESTILOS[estilo][papel[0]] != null:
			m.set_shader_parameter("tinta", vila.ESTILOS[estilo][papel[0]])
			m.set_shader_parameter("referencia", papel[1])
			m.set_shader_parameter("paleta", papel[2])
		casa.set_surface_override_material(s, m)


func _peca(t: Transform3D, a: Vector3, b: Vector3, largura: float, altura: float, cor: Color, viga := true) -> void:
	var eixo := b - a
	var guia := Vector3.RIGHT if absf(eixo.normalized().y) > 0.97 else Vector3.UP
	var giro := Basis.looking_at(eixo, guia)
	var escala := Basis.from_scale(Vector3(largura, altura, eixo.length()))
	if viga:
		madeira.append(pecas.size())
	else:
		entulho.append(pecas.size())
	pecas.append(t * Transform3D(giro * escala, (a + b) * 0.5))
	cores.append(cor)


func _quebrar(t: Transform3D, tam: Vector3, perfil: Vector3) -> Array:
	var x := tam.x * 0.5
	var z := tam.z * 0.5
	var h := tam.y
	var lado := perfil.x
	var y := perfil.z
	var carvao := Color("473530")
	var queimado := Color("89604b")
	# Piso exposto, esteios partidos e travessas tombadas sobre a sala.
	_peca(t, Vector3(0,2.99,-z), Vector3(0,2.99,z), tam.x, 0.17, carvao)
	for sinal in [-1.0, 1.0]:
		var ponta := Vector3(sinal*x, y + sorte.randf_range(0.2, 1.2), z-0.1)
		_peca(t, Vector3(sinal*x, 3, z-0.1), ponta, 0.23, 0.25, carvao)
		_peca(t, ponta, Vector3(sinal*x*0.22, 3.12, z-1.3), 0.18, 0.22, queimado)
	# Caibros ainda apoiados nas paredes laterais, partidos em alturas diferentes.
	for j in 5:
		var fundo := lerpf(-z*0.24, z*0.91, j/4.0)
		var apoio := Vector3(-lado*x, lerpf(h-0.12, y, j/4.0), fundo)
		var fim := Vector3(lado*x*sorte.randf_range(-0.3,0.48), apoio.y + (x*0.78 if j < 2 else sorte.randf_range(-0.45,1.5)), fundo+0.32)
		_peca(t, apoio, fim, 0.18, 0.25, carvao)
		_peca(t, apoio, Vector3(apoio.x,3.0,fundo), 0.15, 0.15, queimado)
		_peca(t, fim, fim + Vector3(lado*0.32,0.14,0), 0.07, 0.09, queimado)
	# Telhas e pedras no andar aberto e junto aos cantos, sem ocupar a porta.
	for j in 38:
		var a := Vector3(sorte.randf_range(-x+0.4,x-0.4), 3.14, sorte.randf_range(0,z-0.3))
		if j < 18:
			a = Vector3((1 if j%2 else -1)*sorte.randf_range(x-0.84,x+0.1), 0.08, z+sorte.randf_range(0.03,0.88))
		var b := a + Vector3(sorte.randf_range(-0.27,0.27),sorte.randf_range(-0.05,0.26),0.32)
		_peca(t,a,b,0.28,0.09 if j%3 else 0.24,Color("813823") if j%3 else Color("67584c"), false)
	return [t*Vector3(0,y-0.38,z-0.44), t*Vector3(lado*(x-0.45),y-0.28,z*0.48), t*Vector3(-lado*0.7,h+0.25,z*0.03)]


func _agrupar(indices: Array[int], viga: bool) -> void:
	if indices.is_empty():
		return
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	if viga:
		# Faixa superior do atlas da própria vila, onde ficam os veios compridos.
		m.albedo_texture = load("res://aventura/modelos/arinar/tex/T_WoodTrim_BaseColor.jpg")
		m.uv1_scale = Vector3(0.97, 0.24, 1)
		m.uv1_offset = Vector3(0.01, 0.03, 0)
		m.albedo_color = Color(1.7, 1.7, 1.7)
	var cubo := BoxMesh.new()
	cubo.material = m
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_colors = true
	lote.mesh = cubo
	lote.instance_count = indices.size()
	for i in indices.size():
		lote.set_instance_transform(i, pecas[indices[i]])
		lote.set_instance_color(i, cores[indices[i]])
	var destrocos := MultiMeshInstance3D.new()
	destrocos.multimesh = lote
	destrocos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(destrocos)


func restaurar() -> void:
	for casa in originais:
		for s in originais[casa].size():
			casa.set_surface_override_material(s, originais[casa][s])
	for i in fundos:
		miolo.set_instance_transform(i, fundos[i])
	for f in chamines:
		f.show()
