extends Node3D
## Interlúdio do sino. Só a parte visual do salão é usada, sem iniciar outra missão ou trocar de mapa.
var prologo
var filme: VideoStreamPlayer
var pular: Button
var pulou := false
var tela: Viewport
var antes_3d := false
var tremor := 0.0
var tempo_tremor := 0.0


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
	var corrida := create_tween()
	corrida.tween_property(h.visual,"position:z",h.visual.position.z + 2.2,0.48)
	await get_tree().create_timer(0.22).timeout
	await pr.hud.tela_preta(true,0.24)
	corrida.kill()
	sala.queue_free()
	h.visual.position = Vector3.ZERO
	h.visual.rotation.y = 0.0
	h.rumo = 0.0
	h.velocity = Vector3.ZERO
	# Deixa espaço entre a câmera e a parede da Guilda.
	var saida: Vector3 = pr.lugares["Porta da Guilda"] + Vector3.BACK * 2.5
	saida.y = pr.vila.altura(saida.x, saida.z) + 0.06
	h.global_position = saida
	h.tocar_cena("av_parado")
	tremor = 0


func _restaurar_tela() -> void:
	if is_instance_valid(tela):
		tela.disable_3d = antes_3d
	tela = null


func _exit_tree() -> void:
	_restaurar_tela()


func chuva() -> void:
	var arquivo := "res://aventura/chuva_arinar.ogv"
	if not ResourceLoader.exists(arquivo):
		push_warning("Vídeo dos meteoros ausente")
		return
	var fluxo := load(arquivo) as VideoStream
	if not fluxo:
		return
	var camada := CanvasLayer.new()
	camada.layer = 90
	add_child(camada)
	var fundo := ColorRect.new()
	fundo.color = Color.BLACK
	camada.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var quadro := AspectRatioContainer.new()
	quadro.ratio = 848.0 / 480.0
	fundo.add_child(quadro)
	quadro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	filme = VideoStreamPlayer.new()
	filme.expand = true
	filme.stream = fluxo
	filme.bus = "Efeitos"
	quadro.add_child(filme)
	pular = Button.new()
	pular.text = "Pular  »"
	pular.add_theme_font_size_override("font_size",26)
	pular.add_theme_color_override("font_color",Color("ffe2a6"))
	fundo.add_child(pular)
	pular.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pular.offset_left = -202
	pular.offset_right = -34
	pular.offset_top = 24
	pular.offset_bottom = 96
	pular.pressed.connect(func(): pulou = true)
	tela = get_viewport()
	antes_3d = tela.disable_3d
	tela.disable_3d = true
	filme.play()
	# Sai também se o decodificador do aparelho parar de responder.
	var limite := Time.get_ticks_msec() + 7500
	while not pulou and filme.is_playing() and Time.get_ticks_msec() < limite:
		await get_tree().process_frame
	filme.stop()
	camada.queue_free()
	_restaurar_tela()


func _input(evento: InputEvent) -> void:
	if not is_instance_valid(pular) or not pular.is_visible_in_tree():
		return
	if evento is InputEventScreenTouch and evento.pressed:
		var local: Vector2 = pular.get_global_transform_with_canvas().affine_inverse() * evento.position
		if Rect2(Vector2.ZERO, pular.size).has_point(local):
			pulou = true
			get_viewport().set_input_as_handled()
