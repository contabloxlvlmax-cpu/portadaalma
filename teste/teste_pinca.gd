extends SceneTree

var controles
var camera
var falhas := 0


func _initialize() -> void:
	executar.call_deferred()


func conferir(ok: bool, detalhe: String) -> void:
	if not ok:
		push_error(detalhe)
		falhas += 1


func toque(id: int, x: float, apertado := true) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = id
	ev.position = Vector2(x, 160)
	ev.pressed = apertado
	controles._input(ev)


func mover(id: int, x: float) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = id
	ev.position = Vector2(x, 160)
	controles._input(ev)


func executar() -> void:
	var h = load("res://aventura/heroi.gd").new()
	root.add_child(h)
	h.set_physics_process(false)
	camera = load("res://aventura/camera.gd").new()
	camera.alvo = h
	root.add_child(camera)
	controles = load("res://aventura/controles.gd").new()
	controles.heroi = h
	controles.camera = camera
	root.add_child(controles)
	controles.tela = Vector2(1920, 1080)
	controles.botoes = [{"nome":"defender", "centro":Vector2(1750,160), "raio":54.0, "base":"botao", "icone":"icone_defender"}]
	toque(4, 200)
	mover(4, 250)
	toque(2, 1000)
	toque(8, 1750)
	conferir(controles.pinca_id == -1 and controles.botao_id.has(8), "Defesa iniciou zoom")
	toque(8, 1750, false)
	toque(5, 1200)
	mover(5, 1400)
	conferir(is_equal_approx(camera.braco.spring_length, 1.85), "Aproximação")
	conferir(h.entrada.x > 0 and camera.yaw == 0, "Interferência no movimento ou giro")
	mover(2, 1390)
	conferir(is_equal_approx(camera.braco.spring_length, camera.DIST_MAX), "Limite distante")
	mover(2, 900)
	conferir(is_equal_approx(camera.braco.spring_length, camera.DIST_MIN), "Limite próximo")
	toque(2, 900, false)
	mover(5, 1410)
	conferir(is_equal_approx(camera.yaw, -0.065), "Salto ao voltar ao giro")
	toque(3, 1150)
	toque(3, 1150, false)
	conferir(controles.cam_id == 5 and controles.pinca_id == -1, "Soltar segundo dedo")
	# Perda da soltura seguida da reutilização do mesmo dedo.
	toque(5, 1100)
	var angulo: float = camera.yaw
	mover(5, 1120)
	conferir(controles.pinca_id == -1 and camera.yaw != angulo, "Giro após toque interrompido")
	angulo = camera.yaw
	controles._apertar("camera")
	conferir(camera.yaw == angulo and h.foco == null, "Foco sem alvo mudou a câmera")
	toque(6, 1200)
	controles.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	conferir(controles.pinca_id == -1 and controles.cam_id == -1, "Perda de foco")
	toque(0, 1200)
	mover(0, 1240)
	conferir(camera.yaw != angulo, "Giro após voltar ao jogo")
	controles.soltar_tudo()
	conferir(controles.pinca_id == -1 and controles.cam_id == -1 and controles.joy_id == -1, "Pausa")
	camera.ajustar_zoom(3.0)
	camera.limite_ambiente = 2.15
	controles.queue_free()
	for i in 5:
		await physics_frame
	camera._ajustar_distancia(1.0)
	conferir(camera.cam.position.z <= 2.16 and camera.braco.spring_length > 4.8, "Limite do quarto")
	camera.limite_ambiente = INF
	camera._ajustar_distancia(1.0)
	conferir(camera.cam.position.z > 4.8, "Recuperar zoom ao sair")
	print("TESTE ", "OK" if falhas == 0 else "FALHOU", " • pinça e câmera")
	quit(0 if falhas == 0 else 1)
