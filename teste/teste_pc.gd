extends Node
# Teste do teclado e mouse (aba PC): andar, olhar com o mouse, atacar, escudo, aparar, focar, menu e mapeamento.
var p
var h
var t
var pasta := ""
var falhas: Array = []


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://teclado.cfg"))
	p = load("res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	h = p.heroi
	t = p.hud.teclado
	for i in 3:
		await RenderingServer.frame_post_draw
	t.automatico()
	await _esperar(0.8)
	_checar(not p.hud.controles.visible, "botões de toque escondidos no PC", p.hud.controles.visible)
	# W anda
	var antes: Vector3 = h.global_position
	_tecla(KEY_W, true)
	await _esperar(0.8)
	_tecla(KEY_W, false)
	await _esperar(0.3)
	_checar(h.global_position.distance_to(antes) > 1.0, "W anda", h.global_position.distance_to(antes))
	_checar(h.entrada == Vector2.ZERO, "soltar W para", h.entrada)
	# clique prende o mouse; depois o clique ataca
	await _clique(MOUSE_BUTTON_LEFT)
	_checar(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "clique prende o mouse", Input.mouse_mode)
	h.ultima_acao = ""
	await _clique(MOUSE_BUTTON_LEFT)
	_checar(h.ultima_acao.begins_with("Golpe"), "clique esquerdo ataca", h.ultima_acao)
	await _esperar(0.7)
	# mouse gira a câmera
	var yaw0: float = p.camera.yaw
	for i in 5:
		var m := InputEventMouseMotion.new()
		m.relative = Vector2(60, 0)
		Input.parse_input_event(m)
		await get_tree().process_frame
	_checar(absf(p.camera.yaw - yaw0) > 0.5, "mouse gira a câmera", p.camera.yaw - yaw0)
	# clique direito segura o escudo
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _esperar(0.2)
	_checar(h.defendendo, "clique direito segura o escudo", h.defendendo)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _esperar(0.1)
	_checar(not h.defendendo, "soltar o clique direito", h.defendendo)
	# Q apara
	await _aperta(KEY_Q)
	_checar(h.estado == "aparando" or h.ultima_acao == "Aparar", "Q apara", h.ultima_acao)
	await _esperar(0.7)
	# Esc abre o menu e solta o mouse; Esc fecha
	await _aperta(KEY_ESCAPE)
	await _esperar(0.2)
	_checar(p.hud.menu.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "Esc abre o menu e solta o mouse", Input.mouse_mode)
	p.hud.abrir_menu("pc")
	await _esperar(0.4)
	await _foto("aba_pc")
	# mapear Pular no J
	t.mapear("pular")
	await _esperar(0.3)
	await _foto("mapeando_pc")
	await _aperta(KEY_J)
	_checar(t.mapa.get("pular") == ["k", KEY_J], "mapear Pular no J", t.mapa.get("pular"))
	await _aperta(KEY_ESCAPE)
	await _esperar(0.3)
	_checar(not p.hud.menu.visible, "Esc fecha o menu", p.hud.menu.visible)
	_checar(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "fechar o menu prende o mouse de novo", Input.mouse_mode)
	h.ultima_acao = ""
	await _aperta(KEY_J)
	await _esperar(0.1)
	_checar(h.ultima_acao == "Pulou", "J pula depois de mapear", h.ultima_acao)
	t.automatico()
	_checar(t.mapa.get("pular") == ["k", KEY_SPACE], "automático volta o Espaço", t.mapa.get("pular"))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()


func _tecla(k: int, ap: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = ap
	Input.parse_input_event(e)


func _aperta(k: int) -> void:
	_tecla(k, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_tecla(k, false)
	await get_tree().process_frame


func _mouse(b: int, ap: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = ap
	e.position = Vector2(800, 360)
	Input.parse_input_event(e)


func _clique(b: int) -> void:
	_mouse(b, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_mouse(b, false)
	await get_tree().process_frame


func _checar(ok: bool, nome: String, valor) -> void:
	print("TESTE %-42s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(nome: String) -> void:
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
