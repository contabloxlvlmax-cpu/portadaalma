extends SceneTree

func _initialize() -> void:
	_prova.call_deferred()


func _prova() -> void:
	var vila = load("res://aventura/arinar.tscn").instantiate()
	root.add_child(vila)
	current_scene = vila
	for i in 4:
		await physics_frame
	var hud = vila.hud
	var heroi = vila.heroi
	var ficha = vila.estado
	ficha.missao = 1
	ficha.missao_estado = 0
	ficha.falou_missao = true
	hud.teclado.pc = true
	hud.teclado.mouse_camera = true
	hud.teclado.botoes_tela = false
	hud._exibir_destino(1.0)
	assert(hud._sinal.visible)
	var antes: String = hud._metros.text
	var ponto = hud._ponto_guia
	print("Pasto ", antes)
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.pressed = true
	root.push_input(alt)
	assert(hud.teclado._cursor_livre)
	for apertou in [true, false]:
		var clique := InputEventMouseButton.new()
		clique.position = hud.quadro_missao.get_global_rect().get_center()
		clique.button_index = MOUSE_BUTTON_LEFT
		clique.pressed = apertou
		root.push_input(clique, true)
	alt.pressed = false
	root.push_input(alt)
	assert(not hud.teclado._cursor_livre)
	assert(vila.guia.ativo)
	assert(vila.guia.destino == vila._destino_missao().para)
	print("Clique no cartão iniciou o guia")
	await create_timer(0.7).timeout
	hud._exibir_destino(1.0)
	print("Distância atual ", hud._metros.text)
	assert(antes != hud._metros.text)
	hud.controles.joy_id = 7
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_S
	tecla.pressed = true
	root.push_input(tecla)
	for i in 4:
		await physics_frame
	assert(hud.controles.joy_id == -1 and heroi.entrada.y < 0 and not vila.guia.ativo)
	tecla.pressed = false
	root.push_input(tecla)
	ficha.missao_estado = 1
	hud._exibir_destino(1.0)
	assert(hud._ponto_guia != ponto)
	print("Destino atualizado para a Guilda")
	var parede := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(0.4, 3, 4)
	forma.shape = caixa
	parede.add_child(forma)
	vila.add_child(parede)
	parede.global_position = Vector3(0, 100, 0)
	await physics_frame
	assert(not heroi._cabe_no_destino(Vector3(0.35, 100, 0)))
	assert(heroi._cabe_no_destino(Vector3(1, 100, 0)))
	var origem: Vector3 = heroi.global_position
	heroi._subir(origem + Vector3.FORWARD, Vector3.BACK, origem.y + 1.2, 1.2, "Teste", 0.5)
	heroi._movimento_parkour.kill()
	for i in 3:
		await physics_frame
	assert(heroi.estado == "livre")
	tecla.pressed = true
	root.push_input(tecla)
	await create_timer(0.35).timeout
	assert(heroi.global_position.distance_to(origem) > 0.3)
	print("TESTE OK guia, teclado e espaço na parede")
	quit()
