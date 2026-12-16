extends Node3D

const VIOLETA := Color("aa53ff")
const BREU := Color("10091c")
var portal := preload("res://aventura/magia_sombria.gd").selo()
var esfera: MeshInstance3D
var direcao := Vector3.ZERO
var restante := 0.0
var som := AudioStreamPlayer3D.new()

func _ready() -> void:
	add_child(portal)
	portal.hide()
	portal.position = Vector3(0,2.1,0.86)
	add_child(som)
	som.max_distance = 28
	var bola := SphereMesh.new()
	bola.radial_segments = 14
	bola.rings = 7
	esfera = _peca(bola, BREU)
	for i in 2:
		var aro := _aro(esfera, VIOLETA if i == 0 else Color("ffe2ff"))
		aro.rotation.x = 0.7 + i * 1.5
		aro.scale = Vector3.ONE * (0.68 + i * 0.12)
	esfera.hide()


func _peca(malha: Mesh, cor: Color, pai: Node3D = self) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = malha
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(p)
	return p


func _aro(pai: Node3D, cor: Color) -> MeshInstance3D:
	var malha := TorusMesh.new()
	malha.rings = 36
	malha.ring_segments = 5
	malha.inner_radius = 0.94
	malha.outer_radius = 1.0
	return _peca(malha, cor, pai)


func onda(raio: float, altura: float) -> void:
	for i in 2:
		var aro := _aro(self, VIOLETA if i == 0 else Color("f3caff"))
		aro.position.y = altura + i * 0.12
		aro.scale = Vector3.ONE * 0.1
		var anim := aro.create_tween()
		anim.tween_interval(i * 0.09)
		anim.tween_property(aro, "scale", Vector3(raio, 0.1, raio), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		anim.tween_callback(aro.queue_free)


func espinhos() -> void:
	som.stream = preload("res://aventura/sons/chefe_pancada.wav")
	som.play()
	onda(4.1, 0.15)
	var conjunto := Node3D.new()
	add_child(conjunto)
	var ponta := CylinderMesh.new()
	ponta.radial_segments = 5
	ponta.top_radius = 0
	ponta.bottom_radius = 0.32
	ponta.height = 2
	for i in 24:
		var a := i * TAU / 24
		var p := _peca(ponta, BREU, conjunto)
		p.position = Vector3(sin(a), 0, cos(a)) * (3.35 if i % 2 else 1.95)
		p.position.y = 0.64
		p.rotation = Vector3(0.32, a, 0)
		p.scale.y = 0.85 + 0.28 * sin(i * 4.2)
		var veio := _peca(ponta, VIOLETA, p)
		veio.scale = Vector3(0.25, 0.88, 0.25)
		veio.position.z = -0.17
	conjunto.scale.y = 0.01
	var anim := conjunto.create_tween()
	anim.tween_property(conjunto, "scale:y", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	anim.tween_interval(0.32)
	anim.tween_property(conjunto, "scale:y", 0.01, 0.36)
	anim.tween_callback(conjunto.queue_free)


func carregar(f: float) -> void:
	if not esfera.visible:
		som.stream = preload("res://aventura/sons/chefe_poder.wav")
		som.play()
	portal.show()
	portal.scale = Vector3.ONE * (0.1 + smoothstep(0,0.6,f))
	portal.rotation.z = -f * 2.6
	esfera.show()
	esfera.position = Vector3(0, 2.1, 1.22)
	esfera.scale = Vector3.ONE * (0.08 + 0.88 * smoothstep(0, 0.92, f))
	esfera.rotation.y = f * 10


func lancar(alvo: Vector3) -> void:
	portal.hide()
	direcao = esfera.global_position.direction_to(alvo + Vector3.UP)
	esfera.top_level = true
	restante = 19
	som.stream = preload("res://aventura/sons/chefe_vuuush.wav")
	som.play()


func cancelar() -> void:
	restante = 0
	portal.hide()
	esfera.hide()
	esfera.top_level = false


func voar(dt: float, h: Node3D) -> bool:
	if restante <= 0:
		return false
	var inicio := esfera.global_position
	# Só corrige a mira no começo. A esquiva lateral continua valendo.
	if restante > 14.5:
		var alvo := inicio.direction_to(h.global_position + Vector3.UP)
		if direcao.dot(alvo) > 0.65:
			direcao = direcao.lerp(alvo, minf(1.0,dt*2.0)).normalized()
	var fim := inicio + direcao * dt * 11
	var raio := PhysicsRayQueryParameters3D.create(inicio, fim, 1, [get_parent().get_rid(), h.get_rid()])
	var parede := get_world_3d().direct_space_state.intersect_ray(raio)
	var centro := h.global_position + Vector3.UP
	var acertou := parede.is_empty() and Geometry3D.get_closest_point_to_segment(centro, inicio, fim).distance_to(centro) < 0.83
	esfera.global_position = fim
	esfera.rotation.y += dt * 13
	restante -= dt * 11
	if acertou or not parede.is_empty() or restante <= 0:
		Efeitos.faiscas(fim, VIOLETA, 18, 1.4)
		cancelar()
		return acertou
	return false
