extends Node3D
# Uma malha compartilhada para cada desenho, sem luzes ou sombras extras.
const BREU := Color("100621")
const ROXO := Color("993cff")
const LILAS := Color("ebcaff")
const DISPARO := 1.32
const INTERVALO := 0.38
const FIM := 2.65
static var desenho: ArrayMesh
static var lamina: ArrayMesh
static var rastro: ArrayMesh
var selos: Array[MeshInstance3D] = []
var espadas: Array[MeshInstance3D] = []
var rumos := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var distancias := [0.0, 0.0, 0.0]
var lancadas := 0
var som := AudioStreamPlayer3D.new()


static func _malha() -> SurfaceTool:
	var m := SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tinta := StandardMaterial3D.new()
	tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tinta.vertex_color_use_as_albedo = true
	tinta.vertex_color_is_srgb = true
	tinta.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.set_material(tinta)
	return m


static func _face(m: SurfaceTool, cor: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	m.set_color(cor)
	for v in [a,b,c,a,c,d]:
		m.add_vertex(v)


static func selo() -> MeshInstance3D:
	if desenho == null:
		var m := _malha()
		for i in 96:
			var a := Vector3.RIGHT.rotated(Vector3.BACK, i * TAU / 96)
			var b := Vector3.RIGHT.rotated(Vector3.BACK, (i + 1) * TAU / 96)
			for faixa in [[0.45,0.48,LILAS],[0.48,0.53,ROXO],[0.53,0.73,BREU],[0.73,0.76,ROXO],[0.76,0.93,BREU],[0.93,0.95,LILAS]]:
				_face(m, faixa[2], a*faixa[0], b*faixa[0], b*faixa[1], a*faixa[1])
			if i % 8 < 6:
				_face(m, ROXO, a*0.97, b*0.97, b, a)
			if i % 8 == 0:
				var t := Vector3(-a.y,a.x,0)
				var z := Vector3.BACK * 0.006
				var p := a*0.84 + z
				_face(m, LILAS, p-a*0.07, p+t*0.045, p+a*0.07, p-t*0.045)
				var q := a.rotated(Vector3.BACK, TAU/3)
				_face(m, ROXO, a*0.72+z, q*0.72+z, q*0.69+z, a*0.69+z)
		desenho = m.commit()
	return _peca(desenho)


static func _peca(m: Mesh) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func _espada() -> ArrayMesh:
	# Fio violeta, centro escuro, guarda partida e cristal no pomo.
	var m := _malha()
	for lado in [-1,1]:
		var x: Vector3 = Vector3.RIGHT * lado
		for frente in [-1,1]:
			var y: Vector3 = Vector3.UP * frente
			var ponta := Vector3.FORWARD * 1.28
			var raiz := Vector3.BACK * 0.46
			var ombro := raiz + x*0.18
			var fio := x*0.115 - Vector3.BACK*0.82
			var meio := y*0.04 + Vector3.FORWARD*0.82
			var faceta := BREU if lado == frente else Color("2e1456")
			_face(m, faceta, raiz+y*0.075, ombro, fio, meio)
			_face(m, faceta, meio, fio, ponta, ponta)
			_face(m, ROXO, ombro, ombro+x*0.04, fio+x*0.035, fio)
			_face(m, LILAS, fio, fio+x*0.035, ponta, ponta)
			_face(m, ROXO, raiz+y*0.078, raiz+y*0.078+x*0.026, meio+y*0.005, meio+y*0.005)
			var garra := raiz+x*0.49-Vector3.BACK*0.24
			_face(m, Color("452078"), raiz+y*0.12, garra, raiz+x*0.32+Vector3.BACK*0.12, raiz+Vector3.BACK*0.17)
			_face(m, LILAS, raiz+y*0.12, garra, garra, raiz+y*0.12+Vector3.BACK*0.05)
			_face(m, BREU, raiz+x*0.07, raiz+y*0.07, Vector3.BACK+y*0.05, Vector3.BACK+x*0.05)
			_face(m, ROXO, Vector3.BACK*0.92, Vector3.BACK+x*0.1, Vector3.BACK*1.19, Vector3.BACK+y*0.1)
			_face(m, LILAS, raiz+y*0.13-Vector3.BACK*0.2, raiz+y*0.13+x*0.08, raiz+y*0.13+Vector3.BACK*0.14, raiz+y*0.17)
	return m.commit()


static func _rastro() -> ArrayMesh:
	var m := _malha()
	for i in 5:
		var eixo := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/5)
		var a := eixo*0.12
		var b := eixo*0.06 + Vector3.BACK*(2.1+0.21*i)
		_face(m, ROXO if i%2 else LILAS, a, a+eixo*0.04, b, b)
	return m.commit()


func _ready() -> void:
	add_child(som)
	som.max_distance = 28
	som.max_polyphony = 3
	if lamina == null:
		lamina = _espada()
		rastro = _rastro()
	for i in 3:
		var s := selo()
		add_child(s)
		s.position = [Vector3(-2,3,-1.5), Vector3(2,3,-1.5), Vector3(0,4.5,-1.5)][i]
		selos.append(s)
		var e := _peca(lamina)
		add_child(e)
		e.add_child(_peca(rastro))
		espadas.append(e)
	cancelar()


func cancelar() -> void:
	som.stop()
	som.pitch_scale = 1.0
	lancadas = 0
	for i in 3:
		selos[i].hide()
		espadas[i].hide()
		espadas[i].get_child(0).hide()
		espadas[i].top_level = false
		distancias[i] = 0.0


func iniciar() -> void:
	cancelar()
	som.stream = preload("res://aventura/sons/chefe_poder.wav")
	som.play()


func invocar(t: float, alvo: Vector3) -> void:
	for i in 3:
		var s := selos[i]
		var e := espadas[i]
		var idade := t - i * INTERVALO
		if idade <= 0:
			continue
		var tamanho := smoothstep(0,0.32,idade) * (1.0 - smoothstep(DISPARO,DISPARO+0.23,idade))
		s.visible = tamanho > 0.01
		s.scale = Vector3.ONE * maxf(0.01, tamanho * 1.03)
		s.rotation.z = idade * (1.6 if i == 1 else -1.6)
		if i < lancadas or idade < 0.22:
			continue
		e.show()
		e.global_position = s.global_position + global_basis.z * 0.55
		var dir := e.global_position.direction_to(alvo + Vector3.UP)
		if absf(dir.y) > 0.999 or dir.is_zero_approx():
			dir = (dir + global_basis.z * 0.06).normalized()
		var giro := smoothstep(0.62,1.17,idade)
		e.global_basis = Basis.looking_at(dir,Vector3.UP) * Basis(Vector3.RIGHT, (1.0-giro)*1.25)
		e.scale = Vector3.ONE * maxf(0.01,smoothstep(0.22,0.6,idade))
		if idade >= DISPARO:
			lancadas += 1
			rumos[i] = dir
			distancias[i] = 22.0
			e.top_level = true
			e.get_child(0).show()
			Efeitos.faiscas(s.global_position, ROXO, 12, 1.1)
			if i == 0:
				som.stream = preload("res://aventura/sons/chefe_vuuush.wav")
			som.pitch_scale = 0.88 + i*0.12
			som.play()


# A mira fica fixa após o disparo. Varre o trecho entre quadros mesmo com FPS baixo.
func voar(dt: float, h: CharacterBody3D) -> bool:
	for i in lancadas:
		if distancias[i] <= 0:
			continue
		var e := espadas[i]
		var passo := minf(14.0 * dt, distancias[i])
		var a := e.global_position
		var b: Vector3 = a + rumos[i] * passo
		var raio := PhysicsRayQueryParameters3D.create(a,b,1,[get_parent().get_rid(),h.get_rid()])
		var parede := get_world_3d().direct_space_state.intersect_ray(raio)
		var centro := h.global_position + Vector3.UP
		var acertou := parede.is_empty() and Geometry3D.get_closest_point_to_segment(centro,a,b).distance_to(centro) < 0.63
		e.global_position = b
		distancias[i] -= passo
		if acertou or not parede.is_empty() or distancias[i] <= 0:
			e.hide()
			distancias[i] = 0.0
			Efeitos.faiscas(parede.get("position",b), ROXO, 10, 1.0)
			if acertou and h.receber_golpe(58.0,get_parent()) == "aparado":
				cancelar()
				return true
	return false
