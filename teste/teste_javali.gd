extends Node
# Teste do JAVALI CORROMPIDO na pista: vê o herói -> cava (aviso) -> investida -> (robô rola para o lado) -> derrapa
# -> cansado -> herói bate até matar. Confere estados, dano, morte, recompensa. Fotos com env SHOTS.
var p
var h
var j
var falhas: Array = []
var vistos := {}
var pasta := ""


func _checar(ok: bool, nome: String, valor) -> void:
	printerr("TESTE %-44s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	p = load("res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	h = p.heroi
	for i in 3:
		await RenderingServer.frame_post_draw
	for e in get_tree().get_nodes_in_group("inimigos"):
		e.set_physics_process(false)
		e.global_position += Vector3(60, 0, 0)
	h.vida_propria = 100000.0
	# ficha do herói novo (Guerreiro nível 4: ataque ~93), com vida enorme para o teste
	var est = preload("res://aventura/estado.gd").new()
	est.carregar()
	est.atributos = {}
	est.nivel = 4
	est.equip = {}
	est.calcular()
	est.hp_max = 100000
	est.hp = 100000.0
	h.ficha = est
	j = preload("res://aventura/javali.gd").new()
	p.add_child(j)
	j.global_position = h.global_position + Vector3(0, 0.3, 9.0)
	_checar(j.anim != null and j.anim.has_animation("Cavar") and j.anim.has_animation("Ataque"), "modelo e animações carregaram", j.anim.get_animation_list() if j.anim else "sem anim")
	h.rumo = h._yaw_para(j.global_position)
	h.visual.rotation.y = h.rumo
	p.camera.atras_do_heroi()
	# 1) cavar (o aviso)
	await _esperar_estado("cavar", 8.0)
	await _esperar(0.5)
	await _foto("1_cavar_aviso")
	# 2) investida: o robô rola para o lado quando ele chega perto
	await _esperar_estado("investida", 3.0)
	var rolou := false
	var t := 0.0
	while j.estado == "investida" and t < 2.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if not rolou and j.global_position.distance_to(h.global_position) < 4.2:
			rolou = true
			await _foto("2_investida")
			var para: Vector3 = j.global_position - h.global_position
			h.rumo = atan2(para.x, para.z) + PI * 0.5
			h.rolar(false)
	_checar(vistos.has("investida"), "fez a investida", vistos.keys())
	await _esperar_estado("cansado", 3.0)
	_checar(j.estado == "cansado" or vistos.has("cansado"), "errou, derrapou e ficou cansado", j.estado)
	await _foto("3_cansado")
	# 3) bate até matar
	var vida0: float = j.vida
	var golpes := 0
	while j.vivo() and golpes < 10:
		j.set_physics_process(false)
		h.global_position = j.global_position - Vector3(sin(j.rumo + 0.6), 0, cos(j.rumo + 0.6)) * 1.5
		h.rumo = h._yaw_para(j.global_position)
		h.visual.rotation.y = h.rumo
		j.set_physics_process(true)
		h.estado = "livre"
		h.t_ultimo_golpe = 0.0 if golpes > 0 else 9.0
		h.atacar()
		await _esperar_ate(func(): return h.golpe_acertou, 1.5)
		golpes += 1
		printerr("TESTE golpe %d: vida %.0f estado %s heroi %s dist %.2f acertou %s" % [golpes, j.vida, j.estado, h.estado, h.global_position.distance_to(j.global_position), h.golpe_acertou])
		await _esperar(0.25)
	_checar(not j.vivo(), "morreu", "%d golpes (vida inicial %.0f)" % [golpes, vida0])
	_checar(golpes <= 4, "cai em até 4 golpes", golpes)
	await _esperar(0.35)
	await _foto("4_morte_cristal")
	await _esperar(1.2)
	await _foto("5_morto")
	printerr("TESTE estados vistos: ", vistos.keys())
	printerr("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()


func _physics_process(_d: float) -> void:
	if j != null:
		vistos[j.estado] = true


func _esperar_estado(e: String, maximo: float) -> void:
	await _esperar_ate(func(): return j.estado == e, maximo)


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _esperar_ate(cond: Callable, maximo: float) -> void:
	var t := 0.0
	while t < maximo and not cond.call():
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _foto(nome: String) -> void:
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
