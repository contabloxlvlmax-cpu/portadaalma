extends Node3D
## Efeitos de Arinar. Sem física nem sorteios no gerador que posiciona a vila.
var flores: Array[MultiMeshInstance3D] = []
var luzes: Array[MultiMeshInstance3D] = []
var _noite := -1.0
var _nivel := -1
var _rng := RandomNumberGenerator.new()
var _materiais: Array[ShaderMaterial] = []

func montar(arvores: Array, fonte: Array, cais: Array, nivel: int) -> void:
	_rng.seed = 7419
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = preload("res://aventura/shaders/brisa.gdshader")
		m.set_shader_parameter("tipo", i)
		_materiais.append(m)
	for arvore in arvores:
		var t: Transform3D = arvore[0]
		_lote(t.origin, 1 if arvore[1] else 0, 44, 3.2, 5.4 * t.basis.x.length())
	_lote(Vector3(fonte[0], fonte[2] + 0.74, fonte[1]), 2, 34, 2.65, 2.4)
	_lote(Vector3(cais[0], cais[2] + 0.7, cais[1]), 2, 52, 6.0, 2.0)
	qualidade(nivel)
	atualizar(0.0)

func _lote(origem: Vector3, tipo: int, total: int, raio: float, altura: float) -> void:
	var malha := QuadMesh.new()
	malha.size = Vector2(0.13, 0.13) if tipo == 2 else Vector2(0.1, 0.065)
	malha.material = _materiais[tipo]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = malha
	mm.instance_count = total
	for i in total:
		var a := _rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * sqrt(_rng.randf()) * raio
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), altura / 12.0))
	var lote := MultiMeshInstance3D.new()
	lote.multimesh = mm
	lote.position = origem
	lote.custom_aabb = AABB(Vector3(-raio-2, -1, -raio-2), Vector3(raio*2+4, altura+3, raio*2+4))
	lote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lote)
	if tipo == 2:
		luzes.append(lote)
	else:
		flores.append(lote)

func qualidade(n: int) -> void:
	_nivel = n
	for lote in flores + luzes:
		lote.visibility_range_end = [36.0, 27.0, 18.0][n]
		lote.multimesh.visible_instance_count = int(lote.multimesh.instance_count * [1.0, 0.6, 0.25][n])
		lote.visible = n < 2 and (lote in flores or _noite > 0.01)

func atualizar(noite: float) -> void:
	if absf(noite - _noite) < 0.005 and noite != 0.0 and noite != 1.0:
		return
	if noite == _noite:
		return
	_noite = noite
	for mat in _materiais:
		mat.set_shader_parameter("noite", noite)
	for lote in luzes:
		lote.visible = noite > 0.01 and _nivel < 2
