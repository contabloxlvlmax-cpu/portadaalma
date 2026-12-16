extends Node3D
## Interlúdio do sino. Só a parte visual do salão é usada, sem iniciar outra missão ou trocar de mapa.
var prologo
var obsidiana := StandardMaterial3D.new()
var tremor := 0.0
var tempo_tremor := 0.0
signal atingiu(indice: int, teto: Vector3)

func _process(delta: float) -> void:
	if tremor <= 0 or not prologo._cam:
		return
	tremor = maxf(0, tremor - delta * 0.32)
	tempo_tremor += delta
	prologo._cam.h_offset = sin(tempo_tremor * 47) * tremor
	prologo._cam.v_offset = sin(tempo_tremor * 68) * tremor * 0.7


func _abalo(forca: float) -> void:
	if Efeitos.tremor_ligado:
		tremor = forca


func _luz(pai: Node3D, pos: Vector3, cor: Color, energia: float, alcance: float) -> OmniLight3D:
	var luz := OmniLight3D.new()
	luz.position = pos
	luz.light_color = cor
	luz.light_energy = energia
	luz.omni_range = alcance
	pai.add_child(luz)
	return luz


func conversa(pr, passo: Dictionary) -> void:
	prologo = pr
	var h = pr.heroi
	await pr.hud.tela_preta(true, 0.22)
	# Salão fora do alcance da câmera da vila. O corpo físico permanece junto à porta.
	var sala: Node3D = load("res://aventura/modelos/guilda/guilda.gltf").instantiate()
	sala.name = "SalaoDoSino"
	sala.position.y = 220
	add_child(sala)
	for mi in sala.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mirtes: Node3D = load("res://modelos/moradores/npc_mirtes.glb").instantiate()
	sala.add_child(mirtes)
	pr.vila._cores_vertice(mirtes)
	mirtes.position = Vector3(16,0,15.9)
	for ap in mirtes.find_children("*","AnimationPlayer",true,false):
		if ap.has_animation("idle"):
			ap.play("idle")
	var lampiao := _luz(sala,Vector3(14.9,2.7,17),Color("ffbd76"),3.8,8)
	_luz(sala,Vector3(17,3,11),Color("ffac5e"),3,9)
	pr.camera.set_process(false)
	h.set_physics_process(false)
	h.visual.visible = true
	h.visual.global_position = sala.position + Vector3(16,0,17.8)
	h.visual.rotation.y = PI
	h.tocar_cena("av_parado")
	pr._camera_cena(sala.position + Vector3(18.65,1.58,18.0), sala.position + Vector3(16,1.15,16.85),46)
	pr._cam.far = 34
	await pr.hud.tela_preta(false,0.24)
	await pr.hud.dialogo.falar(passo.conversa)
	pr._som_simples("chefe_explosao",-6)
	_abalo(0.135)
	var claridade := _luz(sala, Vector3(16,2,19.8),Color("bb79ff"),12,7)
	var tw := create_tween()
	tw.tween_property(claridade,"light_energy",0.0,0.48)
	tw.parallel().tween_property(lampiao,"light_energy",1.5,0.2)
	tw.tween_property(lampiao,"light_energy",3.2,0.35)
	var vozes := AudioStreamPlayer.new()
	vozes.bus = "Ambiente"
	vozes.stream = load("res://aventura/sons/gritos_arinar.ogg")
	vozes.volume_db = -25
	sala.add_child(vozes)
	vozes.play(5.0)
	await get_tree().create_timer(0.64).timeout
	pr._som_simples("final_impacto",-5)
	_abalo(0.1)
	create_tween().tween_property(mirtes,"rotation:y",0.55,0.4)
	create_tween().tween_property(h.visual,"rotation:y",0.3,0.45)
	pr._som_simples("sino",-6)
	await pr.hud.dialogo.falar(passo.alarme)
	h.tocar_cena("av_correr")
	create_tween().tween_property(h.visual,"position:z",h.visual.position.z + 2.2,0.48)
	await get_tree().create_timer(0.22).timeout
	await pr.hud.tela_preta(true,0.24)
	sala.queue_free()
	h.visual.position = Vector3.ZERO
	h.visual.rotation.y = 0.0
	h.rumo = 0.0
	h.velocity = Vector3.ZERO
	h.global_position = pr.lugares["Porta da Guilda"] + Vector3.UP * 0.06
	h.tocar_cena("av_parado")
	h.set_physics_process(true)
	pr.camera.set_process(true)
	pr._cam.far = 110
	var pos: Vector3 = h.global_position
	pr._camera_cena(pos + Vector3(-1.1,1.65,-1.25),pos + Vector3(2,2.0,4),61)
	await pr.hud.tela_preta(false,0.24)


func chuva() -> void:
	obsidiana.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	obsidiana.vertex_color_use_as_albedo = true
	obsidiana.cull_mode = BaseMaterial3D.CULL_DISABLED
	# A aparição usa só o visual e as animações do Carrasco, sem IA ou colisão.
	var chefe := preload("res://aventura/carrasco.gd").new()
	add_child(chefe)
	chefe.remove_from_group("inimigos")
	chefe.collision_layer = 0
	chefe.collision_mask = 0
	chefe.set_physics_process(false)
	chefe.position = prologo.lugares["Portão da vila"]
	chefe.visual.rotation.y = PI
	chefe._tocar("ch_canalizar",1.0,0.0,true)
	await get_tree().create_timer(0.46).timeout
	prologo._camera_cena(chefe.position + Vector3(1.8,1.1,-5.4),chefe.position + Vector3.UP*1.9,49)
	var luz := _luz(chefe,Vector3(0,2,-1.6),Color("a04aff"),0,7)
	create_tween().tween_property(luz,"light_energy",9.0,0.84)
	prologo._som_simples("chefe_poder",-9)
	await get_tree().create_timer(1.05).timeout
	chefe.queue_free()
	# Duas ondas curtas, primeiro junto à ponte e depois diante da Guilda.
	await _onda(Vector3(47,34,42), Vector3(64,24,86), [11,13,3])
	await _onda(Vector3(27,39,22), Vector3(53,31,52), [1,4,5])


func _onda(pos: Vector3, alvo: Vector3, casas: Array) -> void:
	prologo._camera_cena(pos, alvo, 69)
	create_tween().tween_property(prologo._cam,"position",pos.lerp(alvo,0.09),2.0)
	prologo._som_simples("chefe_vuuush",-9)
	for i in casas:
		var c: Array = prologo.vila.info.casas[i]
		var teto := Vector3(c[0], c[5]+c[6]*0.77, c[1])
		if i == casas.back():
			await _queda(i, teto)
		else:
			_queda(i, teto)
			await get_tree().create_timer(0.31).timeout
	await get_tree().create_timer(0.48).timeout


func _malha(pai: Node3D, forma: PrimitiveMesh, cor: Color) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = cor
	forma.material = m
	no.mesh = forma
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(no)
	return no


func _queda(i: int, alvo: Vector3) -> void:
	var raiz := Node3D.new()
	add_child(raiz)
	var rastro := Vector3(-6 if i%2 else 7,24,4)
	raiz.position = alvo + rastro
	raiz.basis = Basis(Quaternion(Vector3.UP,rastro.normalized()))
	var nucleo: Node3D = preload("res://aventura/modelos/meteoro.glb").instantiate()
	raiz.add_child(nucleo)
	for parte in nucleo.find_children("*", "MeshInstance3D", true, false):
		parte.material_override = obsidiana
		parte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := MeshInstance3D.new()
	var brilho: QuadMesh = prologo._quad_brilho(Color(0.55,0.09,1.0,0.75))
	brilho.material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	brilho.size = Vector2(7,7)
	halo.mesh = brilho
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(halo)
	var tw := create_tween()
	tw.tween_property(raiz,"position",alvo,0.92).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(nucleo,"rotation:y",5.2,0.92)
	await tw.finished
	raiz.queue_free()
	prologo.atingir_casa(i)
	atingiu.emit(i, alvo)
	Efeitos.faiscas(alvo,Color("ff913a"),18,1.65)
	_abalo(0.068)
	prologo._som_simples("chefe_explosao",-10 if i%2 else -14)
	var luz := _luz(self,alvo+Vector3.UP,Color("d29aff"),14,10)
	var aro := TorusMesh.new()
	aro.rings = 24
	aro.ring_segments = 5
	var anel := _malha(self,aro,Color("ffa872"))
	anel.position = alvo
	anel.rotation.z = 0.28
	var onda := create_tween()
	onda.tween_property(anel,"scale",Vector3(4.2,0.02,4.2),0.34)
	onda.parallel().tween_property(luz,"light_energy",0.0,0.38)
	onda.parallel().tween_property(anel.mesh.material,"albedo_color",Color("bb3820"),0.34)
	onda.tween_callback(anel.queue_free)
	onda.tween_callback(luz.queue_free)
