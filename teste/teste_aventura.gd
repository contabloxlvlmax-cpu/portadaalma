extends Node
# Teste do protótipo Soulgate Aventura (fase 1): o herói anda sozinho até cada obstáculo
# e o teste confere se ele subiu, pulou por cima, escalou ou recusou como devia.
var p
var h
var pasta := ""
var n_foto := 0
var falhas: Array = []
var acoes: Array = []


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	p = load("res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	h = p.heroi
	h.aviso.connect(func(t): acoes.append(t))
	await _esperar(1.0)
	var aabb := _aabb(h.modelo)
	print("altura do modelo: %.2f m" % aabb.size.y)
	await _foto("inicio")

	await _caso("degrau", Vector3(-15, 0, 4), 1.3, func(): return _perto(h.global_position.y, 0.3, 0.06), "")
	await _caso("mureta_06", Vector3(-10, 0, 3), 1.6, func(): return h.global_position.z < -0.6 and h.global_position.y < 0.1, "Pulou por cima", 0.55)
	await _caso("mureta_11", Vector3(-5, 0, 3), 1.6, func(): return h.global_position.z < -0.6 and h.global_position.y < 0.1, "Pulou por cima", 0.6)
	await _caso("bloco_11", Vector3(0, 0, 4), 1.5, func(): return _perto(h.global_position.y, 1.1, 0.06), "Subiu")
	await _caso("muro_18", Vector3(5, 0, 4), 1.8, func(): return _perto(h.global_position.y, 1.8, 0.06), "Escalou", 0.75)
	await _caso("muro_22", Vector3(10, 0, 4), 2.0, func(): return _perto(h.global_position.y, 2.2, 0.06), "Escalou")
	await _caso("muro_26", Vector3(15, 0, 4), 2.2, func(): return _perto(h.global_position.y, 2.6, 0.06), "Escalou", 0.9)
	await _caso("muro_31", Vector3(-15, 0, -10), 2.0, func(): return h.global_position.y < 0.1, "Alto demais")
	await _caso("poste", Vector3(-10, 0, -11), 2.0, func(): return h.global_position.y < 0.1, "Estreito")
	await _caso("laje", Vector3(-5, 0, -10), 2.0, func(): return h.global_position.y < 0.1, "Sem espaço", 1.6)
	await _caso("passagem", Vector3(0, 0, -10), 3.0, func(): return h.global_position.z < -15.6, "Abaixou", 1.5)
	if h.agachado:
		await _esperar(0.3)
		if h.agachado:
			falhas.append("passagem: continuou agachado depois de sair")
	await _caso("escada", Vector3(9, 0, -8), 3.0, func(): return _perto(h.global_position.y, 2.4, 0.08), "", 1.2)
	# pula o vão de 1 m entre as duas plataformas
	h.dir_teste = Vector3(0, 0, -1)
	await _esperar(0.25)
	h.pular()
	await _esperar(0.3)
	await _foto("vao_no_ar")
	for i in 120:
		await get_tree().physics_frame
		if h.is_on_floor() or h.estado != "livre":
			break
	h.dir_teste = Vector3.ZERO
	await _esperar(0.6)
	_conferir("vao", h.global_position.z < -18.3 and _perto(h.global_position.y, 2.4, 0.1), "Pulou")
	await _caso("trave", Vector3(22, 0, 8), 8.5, func(): return h.global_position.z < -6.2 and _perto(h.global_position.y, 1.0, 0.06), "Equilibrando", 5.0)
	await _caso("rampa", Vector3(-23, 0, 4), 3.0, func(): return h.global_position.y > 1.6, "")
	# rolar e pular no chão aberto
	_colocar(Vector3(0, 0, 18))
	await _esperar(0.3)
	var z0: float = h.global_position.z
	h.rolar()
	await _esperar(0.2)
	await _foto("rolando")
	await _esperar(0.5)
	_conferir("rolar", z0 - h.global_position.z > 2.5, "Rolou")
	h.dir_teste = Vector3.ZERO
	await _esperar(0.3)
	var maior := 0.0
	h.pular()
	for i in 40:
		await get_tree().physics_frame
		maior = maxf(maior, h.global_position.y)
	print("altura do pulo: %.2f m" % maior)
	_conferir("pulo", maior > 0.8 and maior < 1.4, "Pulou")
	# câmera girada com o dedo: o "para frente" do joystick segue a câmera
	h.dir_teste = null
	p.camera.girar(-240, 0)   # gira ~90 graus
	h.entrada = Vector2(0, 1)
	await _esperar(0.6)
	var v: Vector3 = h.velocity
	h.entrada = Vector2.ZERO
	var frente := Vector3(-sin(p.camera.yaw), 0, -cos(p.camera.yaw))
	if Vector3(v.x, 0, v.z).normalized().dot(frente) < 0.9:
		falhas.append("joystick não seguiu a câmera")
	await _foto("camera_girada")
	# toque de verdade: dedo na esquerda = joystick, PULAR na direita
	var c = p.controles
	var tl: Vector2 = c.get_viewport_rect().size
	var ev := InputEventScreenTouch.new()
	ev.index = 3
	ev.pressed = true
	ev.position = Vector2(200, tl.y - 170)
	c._input(ev)
	var dr := InputEventScreenDrag.new()
	dr.index = 3
	dr.position = ev.position + Vector2(0, -90)
	c._input(dr)
	await _esperar(0.5)
	if Vector2(h.velocity.x, h.velocity.z).length() < 3.0:
		falhas.append("toque no joystick não fez o herói andar")
	await _foto("joystick_toque")
	var bp := InputEventScreenTouch.new()
	bp.index = 4
	bp.pressed = true
	bp.position = _centro(c, "pular")
	c._input(bp)
	await _esperar(0.15)
	if h.global_position.y < 0.2:
		falhas.append("botão PULAR não pulou")
	bp.pressed = false
	c._input(bp)
	ev.pressed = false
	c._input(ev)
	await _esperar(0.8)
	# ATACAR: golpe com animação e combo
	h.dir_teste = Vector3.ZERO
	await _esperar(0.3)
	var ba := InputEventScreenTouch.new()
	ba.index = 5
	ba.pressed = true
	ba.position = _centro(c, "atacar")
	c._input(ba)
	await _esperar(0.12)
	if h.estado != "atacando":
		falhas.append("ATACAR não fez o golpe")
	await _foto("golpe")
	ba.pressed = false
	c._input(ba)
	await _esperar(1.2)
	# menu de pausa
	var bm := InputEventScreenTouch.new()
	bm.index = 6
	bm.pressed = true
	bm.position = _centro(c, "menu")
	c._input(bm)
	await get_tree().process_frame
	if not get_tree().paused:
		falhas.append("menu não pausou")
	await _foto("pausa")
	p.hud.fechar_pausa()
	bm.pressed = false
	c._input(bm)
	# troca de herói
	p._botao("heroi")
	await _esperar(0.5)
	await _foto("outro_heroi")

	if falhas.is_empty():
		print("TESTE OK")
	else:
		for f in falhas:
			print("FALHA: ", f)
	get_tree().quit()


func _centro(c, nome: String) -> Vector2:
	for b in c.botoes:
		if b["nome"] == nome:
			return b["centro"]
	return Vector2.ZERO


func _colocar(pos: Vector3) -> void:
	h.estado = "livre"
	h._agachar(false)
	h.velocity = Vector3.ZERO
	h.global_position = pos + Vector3(0, 0.05, 0)
	h.rumo = PI
	h.visual.rotation.y = PI
	h.dir_teste = Vector3.ZERO
	p.camera.atras_do_heroi()


func _caso(nome: String, de: Vector3, tempo: float, ok: Callable, acao: String, t_foto := -1.0) -> void:
	_colocar(de)
	await _esperar(0.35)
	acoes.clear()
	h.dir_teste = Vector3(0, 0, -1)
	var passou := 0.0
	var tirou := false
	while passou < tempo:
		await get_tree().process_frame
		passou += get_process_delta_time()
		if t_foto >= 0.0 and not tirou and passou >= t_foto:
			tirou = true
			await _foto(nome)
		if h.estado == "livre" and ok.call() and _achou(acao) and (tirou or t_foto < 0.0):
			break
	h.dir_teste = Vector3.ZERO
	await _esperar(0.25)
	if t_foto < 0.0:
		await _foto(nome)
	_conferir(nome, ok.call() and _achou(acao), acao)


func _achou(acao: String) -> bool:
	if acao == "":
		return true
	for a in acoes:
		if str(a).begins_with(acao):
			return true
	return false


func _conferir(nome: String, ok: bool, acao: String) -> void:
	print("%-10s %s  pos=%s  ações=%s" % [nome, "ok" if ok else "FALHOU", str(h.global_position.snapped(Vector3.ONE * 0.01)), str(acoes)])
	if not ok:
		falhas.append("%s (esperava '%s')" % [nome, acao])


func _perto(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


func _aabb(no: Node) -> AABB:
	var total := AABB()
	var primeiro := true
	for n in no.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var a: AABB = mi.global_transform * mi.get_aabb()
		if primeiro:
			total = a
			primeiro = false
		else:
			total = total.merge(a)
	return total


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	if pasta != "":
		n_foto += 1
		get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [pasta, n_foto, nome])
