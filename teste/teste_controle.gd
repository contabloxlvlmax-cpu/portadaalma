extends Node
# Teste do controle (bluetooth): botões, gatilhos, analógicos, menu e mapeamento normal/automático.
var p
var h
var c
var pasta := ""
var falhas: Array = []


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://controle.cfg"))
	p = load(OS.get_environment("CENA") if OS.get_environment("CENA") != "" else "res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	h = p.heroi
	c = p.hud.controle
	for i in 3:
		await RenderingServer.frame_post_draw
	c.automatico()
	await _esperar(0.8)
	# RB ataca
	h.ultima_acao = ""
	await _botao(JOY_BUTTON_RIGHT_SHOULDER)
	_checar(h.ultima_acao.begins_with("Golpe"), "RB ataca", h.ultima_acao)
	await _esperar(0.8)
	# LB segura o escudo
	_ev_botao(JOY_BUTTON_LEFT_SHOULDER, true)
	await _esperar(0.3)
	_checar(h.defendendo, "LB segura o escudo", h.defendendo)
	_ev_botao(JOY_BUTTON_LEFT_SHOULDER, false)
	await _esperar(0.1)
	_checar(not h.defendendo, "soltar LB abaixa o escudo", h.defendendo)
	# L2 (gatilho) apara
	_ev_eixo(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _esperar(0.05)
	_checar(h.estado == "aparando", "L2 apara", h.estado)
	_ev_eixo(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _esperar(0.8)
	# analógico esquerdo anda
	var antes: Vector3 = h.global_position
	_ev_eixo(JOY_AXIS_LEFT_Y, -1.0)
	await _esperar(0.8)
	_ev_eixo(JOY_AXIS_LEFT_Y, 0.0)
	await _esperar(0.3)
	_checar(h.global_position.distance_to(antes) > 1.0, "analógico anda", h.global_position.distance_to(antes))
	_checar(h.entrada == Vector2.ZERO, "soltar o analógico para", h.entrada)
	# analógico direito gira a câmera
	var yaw0: float = p.camera.yaw
	_ev_eixo(JOY_AXIS_RIGHT_X, 1.0)
	await _esperar(0.4)
	_ev_eixo(JOY_AXIS_RIGHT_X, 0.0)
	_checar(absf(p.camera.yaw - yaw0) > 0.3, "analógico direito gira a câmera", p.camera.yaw - yaw0)
	_checar(p.hud.controles.modulate.a < 0.9, "botões da tela somem com o controle", p.hud.controles.modulate.a)
	# Start abre o menu, RB troca de aba, B fecha
	await _botao(JOY_BUTTON_START)
	await _esperar(0.2)
	_checar(p.hud.menu.visible, "Start abre o menu", p.hud.menu.visible)
	var aba0: String = p.hud.aba_atual
	await _botao(JOY_BUTTON_RIGHT_SHOULDER)
	_checar(p.hud.aba_atual != aba0, "RB troca de aba", p.hud.aba_atual)
	p.hud.abrir_menu("controle")
	await _esperar(0.3)
	await _foto("aba_controle")
	# mapeamento normal: Pular no Y
	c.mapear("pular")
	await _esperar(0.3)
	await _foto("mapeando")
	await _botao(JOY_BUTTON_Y)
	_checar(c.mapa.get("pular") == ["b", JOY_BUTTON_Y], "mapear Pular no Y", c.mapa.get("pular"))
	_checar(c.modo == "normal", "modo normal", c.modo)
	await _esperar(0.3)
	await _foto("mapeado")
	await _botao(JOY_BUTTON_B)
	await _esperar(0.2)
	_checar(not p.hud.menu.visible, "B fecha o menu", p.hud.menu.visible)
	await _esperar(0.3)
	await _botao(JOY_BUTTON_Y)
	await _esperar(0.1)
	_checar(h.ultima_acao == "Pulou", "Y pula depois de mapear", h.ultima_acao)
	# volta ao automático (e o arquivo salvo carrega de novo)
	c.automatico()
	_checar(c.mapa.get("pular") == ["b", JOY_BUTTON_A], "automático volta o A", c.mapa.get("pular"))
	print("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()


func _ev_botao(b: int, ap: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = ap
	Input.parse_input_event(e)


func _ev_eixo(eixo: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = eixo
	e.axis_value = v
	Input.parse_input_event(e)


func _botao(b: int) -> void:
	_ev_botao(b, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_ev_botao(b, false)
	await get_tree().process_frame


func _checar(ok: bool, nome: String, valor) -> void:
	print("TESTE %-40s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(nome: String) -> void:
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
