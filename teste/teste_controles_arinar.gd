extends SceneTree
# Rodar com um perfil de teste isolado. A travessia usa o progresso da missão.

func _initialize() -> void:
	_prova.call_deferred()


func _prova() -> void:
	if not preload("res://aventura/save.gd").slots().is_empty():
		push_error("Use um perfil de teste vazio para preservar os personagens.")
		quit(1)
		return
	var vila = load("res://aventura/arinar.tscn").instantiate()
	root.add_child(vila)
	current_scene = vila
	var hud = vila.hud
	var h = vila.heroi
	var ciclo = vila.ciclo
	hud.teclado.pc = false
	hud.teclado.botoes_tela = true
	vila.estado.missao = 1
	vila.estado.missao_estado = 0
	vila.estado.falou_missao = true
	vila.estado.salvar()
	await create_timer(1.1).timeout
	hud._exibir_destino(1.0)
	assert(hud.minimapa.objetivo != null)
	hud.quadro_missao.pressed.emit()
	assert(hud.menu.visible and not vila.guia.ativo)
	var botao = hud.menu.find_child("Caminhada", true, false)
	assert(botao != null)
	botao.pressed.emit()
	assert(not hud.menu.visible and vila.guia.ativo)
	vila.guia.parar(true)
	print("OK missão manual, minimapa e guia opcional")
	ciclo.hora = 21.5
	ciclo.atualizar_agora()
	var perto := 0
	for luz in ciclo.luzes:
		if luz.visible:
			perto += 1
	print("Luzes próximas ", perto, " de ", ciclo.luzes.size())
	assert(perto > 0 and perto < ciclo.luzes.size() and ciclo.brilhos[0].visible)
	for f in ciclo.fumacas:
		if f.global_position.distance_to(vila.camera.cam.global_position) > 38.0:
			assert(not f.emitting)
	ciclo.hora = 12.0
	ciclo.atualizar_agora()
	for luz in ciclo.luzes:
		assert(not luz.visible)
	for f in ciclo.fumacas:
		assert(not f.emitting)
	await create_timer(0.3).timeout
	var iniciou: bool = h.rolar()
	assert(iniciou)
	for i in 20:
		await physics_frame
		hud.controles._apertar("rolar")
		assert(h._buffer != "rolar")
	for i in 24:
		if h.estado != "rolando":
			break
		hud.controles._apertar("rolar")
		assert(h._buffer != "rolar")
		await physics_frame
	iniciou = h.rolar()
	assert(iniciou)
	print("Segundo giro ", h.anim.current_animation, " em ", h.anim.current_animation_position)
	assert(h.anim.current_animation == "av/av_rolar" and h.anim.current_animation_position < 0.05)
	await create_timer(0.7).timeout
	assert(h.estado == "livre")
	print("OK rolamento sem repetição e segundo giro")
	for destino in ["guilda", "arinar"]:
		current_scene.get("hud").ir_para("res://aventura/" + destino + ".tscn")
		await scene_changed
		var nova = current_scene.get("hud")
		assert(nova.lugar_id == destino and not Engine.has_meta("porta_rapida"))
		assert(not nova.cortina.get_node("texto").visible)
		await create_timer(0.4).timeout
		assert(nova.cortina.color.a < 0.01 and nova.camera.giro_extra == 0.0)
		print("OK porta ", destino)
	print("TESTE OK")
	quit()
