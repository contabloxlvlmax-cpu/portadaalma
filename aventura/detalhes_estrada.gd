extends RefCounted
# Cada trecho vira uma única malha estática. Os pontos são locais ao centro
# do trecho para que a distância de visibilidade acompanhe a câmera.
var _superficie := SurfaceTool.new()
var _sorte := RandomNumberGenerator.new()
var _material := StandardMaterial3D.new()
var _centro: Vector3
var _mapa: Node3D

const BRONZE := Color("926039")
const OURO := Color("edb85c")
const FERRO := Color("39404b")
const LINHO := Color("f4d493")


func montar(mapa: Node3D, dados: Dictionary, platos: Dictionary, pas: Node3D) -> void:
	_mapa = mapa
	_sorte.seed = 4521
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.roughness = 0.92
	for ponte in dados["pontes"]:
		for lado: int in [-1, 1]:
			var x: float = ponte[0] + lado * (ponte[3] * 0.5 - 0.3)
			_iniciar(Vector3(x, ponte[2] + 1.27, ponte[1]))
			for margem in [-1, 1]:
				_lampiao(Vector3(0, 0, margem * (ponte[4] * 0.5 - 0.27)))
			_instalar("Lampioes", 68.0)

	if pas:
		_iniciar(Vector3.ZERO)
		_velas()
		_instalar("Velas", 95.0, pas)

	var casa: Array = platos["fazenda"]
	_iniciar(Vector3(casa[0], casa[3], casa[1]))
	for lado: int in [-1, 1]:
		for i in 4:
			_feixe(Vector3(lado * (6.9 + i % 2 * 0.73), 0, 2.1 + (i / 2.0) * 0.79))
	_instalar("Colheita", 42.0)

	var torre: Array = platos["torre"]
	_iniciar(Vector3(torre[0], torre[3], torre[1]))
	_hera()
	_instalar("Hera", 55.0)

	var fogo: Array = dados["fogueira"]
	_iniciar(Vector3(fogo[0], fogo[1], fogo[2]))
	_acampamento()
	_instalar("Tecidos", 36.0)

	# Pequenos grupos nas duas margens da estrada, fora da faixa de passagem.
	for ponto in [Vector2(-53, 46), Vector2(-1, 55), Vector2(20, 41),
			Vector2(35, 13), Vector2(46, 43), Vector2(70, 35),
			Vector2(92, 59), Vector2(116, 48), Vector2(139, 49)]:
		_iniciar(Vector3(ponto.x, mapa.altura(ponto.x, ponto.y), ponto.y))
		_flores()
		_instalar("Flores", 27.0)


func _iniciar(centro: Vector3) -> void:
	_centro = centro
	_superficie.begin(Mesh.PRIMITIVE_TRIANGLES)
	_superficie.set_smooth_group(-1)


func _instalar(nome: String, alcance: float, pai: Node3D = null) -> void:
	_superficie.generate_normals()
	_superficie.index()
	var detalhe := MeshInstance3D.new()
	detalhe.name = nome
	detalhe.mesh = _superficie.commit()
	detalhe.material_override = _material
	detalhe.position = _centro
	detalhe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	detalhe.visibility_range_end = alcance
	detalhe.visibility_range_end_margin = 2.0
	var destino := pai if pai else _mapa
	destino.add_child(detalhe)


func _triangulo(a: Vector3, b: Vector3, c: Vector3, cor: Color) -> void:
	_superficie.set_color(cor)
	_superficie.add_vertex(a)
	_superficie.add_vertex(b)
	_superficie.add_vertex(c)


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cor: Color) -> void:
	_triangulo(a, b, c, cor)
	_triangulo(a, c, d, cor)


# Perfil de revolução em anéis de altura e raio variáveis.
func _perfil(base: Vector3, lados: int, aneis: Array, cores: Array) -> void:
	for i in lados:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / lados)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / lados)
		for j in cores.size():
			var p := base + Vector3.UP * float(aneis[j][0])
			var q := base + Vector3.UP * float(aneis[j + 1][0])
			var r: float = aneis[j][1]
			var s: float = aneis[j + 1][1]
			if s == 0:
				_triangulo(p + a * r, q, p + b * r, cores[j])
			else:
				_face(p + a * r, q + a * s, q + b * s, p + b * r, cores[j])


func _lampiao(p: Vector3) -> void:
	_perfil(p, 8, [[-0.02, 0.35], [0.09, 0.35], [0.17, 0.21], [0.24, 0.26],
		[0.64, 0.26], [0.68, 0.39], [0.73, 0.39], [0.91, 0.12], [0.96, 0.1], [1.09, 0]],
		[FERRO, BRONZE, OURO, Color("ffb13e"), BRONZE, OURO, FERRO, BRONZE, OURO])
	for i in 8:
		var raio := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8)
		var borda := raio.cross(Vector3.UP) * 0.024
		var pe := p + raio * 0.267 + Vector3.UP * 0.215
		var topo := pe + Vector3.UP * 0.445
		_face(pe - borda, topo - borda, topo + borda, pe + borda, BRONZE)


# Medidas locais de moinho() em vila_arinar.py. A lona acompanha o eixo
# existente e deixa duas lacunas nas travessas do moinho abandonado.
func _velas() -> void:
	for i in 4:
		var angulo := PI * i / 2.0 + 0.3
		var eixo := Vector3.RIGHT.rotated(Vector3.BACK, angulo)
		var transversal := Vector3.UP.rotated(Vector3.BACK, angulo)
		for faixa in 8:
			if (i == 1 and faixa == 4) or (i == 3 and faixa == 2):
				continue
			var inicio := eixo * (1.4 + faixa * 0.6)
			var fim := inicio + eixo * 0.6
			var meio := transversal * 0.74 + Vector3.FORWARD * 0.13
			var borda := transversal * 1.5
			var cor := Color("a9442e") if faixa == 6 else LINHO
			_face(inicio, fim, fim + meio, inicio + meio, cor.darkened(0.12))
			_face(inicio + meio, fim + meio, fim + borda, inicio + borda, cor)


func _feixe(p: Vector3) -> void:
	var palha := OURO.darkened(_sorte.randf_range(0.02, 0.24))
	_perfil(p, 8, [[-0.12, 0.39], [0.58, 0.21], [0.67, 0.21], [1.02, 0.35], [1.12, 0]],
		[palha, BRONZE, palha.lightened(0.16), LINHO])
	for i in 8:
		var raio := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8)
		var meio := p + raio * 0.29 + Vector3.UP * 0.99
		var ponta := meio + raio * 0.14 + Vector3.UP * _sorte.randf_range(0.1, 0.36)
		_triangulo(meio - raio * 0.12, ponta, meio + raio * 0.06, LINHO)


func _hera() -> void:
	# Faces altas a oeste. Deixa livres a porta e a abertura na alvenaria.
	for segmento in [10, 11, 12, 13]:
		var normal := Vector3(cos(TAU * (segmento + 0.5) / 22), 0, sin(TAU * (segmento + 0.5) / 22))
		var eixo := normal.cross(Vector3.UP)
		for ramo in 3:
			var topo := _sorte.randf_range(5.8, 7.8)
			var comprimento := _sorte.randi_range(9, 20)
			for i in comprimento:
				var lado := 1 if i % 2 == 0 else -1
				var x := (ramo - 1) * 0.32 + 0.07 * sin(i * 0.65)
				var p := normal * 3.71 + eixo * x + Vector3.UP * (topo - i * 0.25)
				var largura := eixo * lado * _sorte.randf_range(0.21, 0.36)
				var ponta := p + largura + Vector3.DOWN * 0.48 + normal * 0.09
				var cor := Color("819739").darkened(_sorte.randf_range(0.0, 0.42))
				var nervura := p + largura * 0.5 + normal * 0.14 + Vector3.DOWN * 0.22
				_face(p, p + largura, ponta, nervura, cor)
				_face(p, nervura, ponta, p + Vector3.DOWN * 0.33, cor.darkened(0.19))


func _acampamento() -> void:
	# Manta tecida no platô, entre o fogo e a carroça.
	var centro := Vector3(3.8, 0.035, -0.8)
	var longo := Vector3(0.32, 0, 0.95)
	var largo := longo.cross(Vector3.UP)
	var vermelho := Color("ab4431")
	var azul := Color("285462")
	for lado: int in [-1, 1]:
		var faixas := [0.0, 0.74, 0.8, 0.87, 1.06, 1.13, 1.17]
		var cores := [azul, LINHO, vermelho, OURO, vermelho, azul]
		for i in cores.size():
			var a := centro + longo * lado * float(faixas[i])
			var b := centro + longo * lado * float(faixas[i + 1])
			_face(a - largo, a + largo, b + largo, b - largo, cores[i])
		for i in 15:
			var p := centro + longo * lado * 1.17 + largo * ((i - 7) * 0.13)
			_triangulo(p - largo * 0.05, p + largo * 0.05, p + longo * lado * 0.14, LINHO)
	for i in 3:
		var p := centro + largo * (i - 1) * 0.61
		# Losangos costurados, em duas camadas.
		for escala in [1.0, 0.65]:
			p.y += 0.009
			var a: Vector3 = longo * 0.51 * escala
			var b: Vector3 = largo * 0.28 * escala
			_face(p - a, p + b, p + a, p - b, LINHO if escala == 1.0 else vermelho)
	# Jarros de barro com ocre e faixas de esmalte.
	for i in 3:
		var p := Vector3(4.8 + cos(i * 2.1) * 0.34, 0, -2.85 + sin(i * 2.1) * 0.34)
		_perfil(p, 8, [[-0.04, 0.14], [0.22, 0.24], [0.29, 0.24], [0.41, 0.11],
			[0.47, 0.11], [0.49, 0.14], [0.52, 0.14], [0.52, 0.09], [0.45, 0]],
			[vermelho, LINHO, vermelho, azul, BRONZE, OURO, BRONZE, Color("39222a")])


func _flores() -> void:
	var tons := [Color("fbd05c"), Color("f8e8cb"), Color("9093ed")]
	for grupo in 5:
		var centro := Vector3(_sorte.randf_range(-3.6, 3.6), 0, _sorte.randf_range(-1.3, 1.3))
		for i in 8:
			var pe := centro + Vector3(_sorte.randf_range(-0.65, 0.65), 0, _sorte.randf_range(-0.55, 0.55))
			pe.y = _mapa.altura(_centro.x + pe.x, _centro.z + pe.z) - _centro.y - 0.07
			var topo := pe + Vector3(0.09, _sorte.randf_range(0.42, 0.79), 0.04)
			var folha := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
			_triangulo(pe - folha * 0.045, topo, pe + folha * 0.045, Color("679143"))
			_triangulo(pe, pe + folha * 0.24 + Vector3.UP * 0.41, pe + Vector3.UP * 0.24, Color("9fa941"))
			for j in 5:
				var a := folha.rotated(Vector3.UP, TAU * j / 5)
				var b := a.cross(Vector3.UP) * 0.048
				var ponta := topo + a * 0.102 + Vector3.UP * (0.05 + a.z * 0.046)
				_triangulo(topo, ponta - b, ponta + b, tons[grupo % 3])
