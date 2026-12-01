extends Node
# Teste da luta (Soulgate Aventura) na pista: escudo, defesa, aparar, contra-ataque, foco e morte.
# env SHOTS=pasta (fotos), CENA=res://... (padrão: a pista)
var p
var h
var pasta := ""
var n := 0
var falhas: Array = []
var avisos: Array = []
var bot_aparar := false
var bot_defender := false
var _estado_visto := {}


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	var cena := OS.get_environment("CENA")
	p = load(cena if cena != "" else "res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	h = p.heroi
	h.aviso.connect(func(t): avisos.append(t))
	for i in 3:
		await RenderingServer.frame_post_draw
	var es: Array = get_tree().get_nodes_in_group("inimigos")
	print("TESTE inimigos: ", es.size())
	if es.is_empty():
		falhas.append("sem inimigos")
		_fim()
		return
	var e = es[0]
	h.vida_propria = 100000.0
	if OS.get_environment("POSES") != "":
		await _poses(e)
		_fim()
		return
	# 1) herói de frente com o escudo (parado e defendendo)
	var base: Vector3 = e.ponto_inicio
	h.global_position = base + Vector3(3, 0.3, -13)
	h.rumo = 0.0
	h.visual.rotation.y = 0.0
	p.camera.yaw = 0.0 + 0.5    # olhando o herói de frente
	p.camera.pitch = -0.15
	await _esperar(0.6)
	await _foto("escudo_parado")
	h.defender(true)
	await _esperar(0.6)
	await _foto("escudo_defendendo")
	h.defender(false)
	# 2) foco: herói perto dos inimigos, câmera atrás
	h.global_position = base + Vector3(3, 0.3, -6)
	h.rumo = 0.0
	h.visual.rotation.y = 0.0
	p.camera.atras_do_heroi()
	await _esperar(0.3)
	var focou: bool = h.focar()
	print("TESTE focou: ", focou, " em ", h.foco.nome if h.foco else "nada")
	if not focou:
		falhas.append("não focou")
	await _esperar(1.2)
	await _foto("foco")
	# andar de lado focado (torção do tronco)
	h.dir_teste = Vector3(1, 0, 0)
	await _esperar(0.8)
	await _foto("foco_de_lado")
	h.dir_teste = null
	# 3) defender: segura o escudo e deixa o inimigo bater
	h.global_position = e.global_position + Vector3(0, 0.3, -2.4)
	avisos.clear()
	bot_defender = true
	h.defender(true)
	await _esperar_ate(func(): return avisos.has("Defendeu") or avisos.has("Guarda quebrada!"), 12.0)
	print("TESTE defesa: ", avisos.filter(func(t): return t in ["Defendeu", "Guarda quebrada!"]))
	if not (avisos.has("Defendeu") or avisos.has("Guarda quebrada!")):
		falhas.append("não defendeu nenhum golpe")
	await _foto("defendeu")
	bot_defender = false
	h.defender(false)
	# 4) aparar no tempo certo e contra-atacar
	h.vigor = h.VIGOR_MAX
	h.global_position = e.global_position + Vector3(0, 0.3, -2.4)
	avisos.clear()
	bot_aparar = true
	await _esperar_ate(func(): return avisos.has("Aparou!"), 15.0)
	bot_aparar = false
	var tonto = null
	for x in get_tree().get_nodes_in_group("inimigos"):
		if x.estado == "tonto":
			tonto = x
	print("TESTE aparou: ", avisos.has("Aparou!"), " inimigo tonto: ", tonto != null)
	if tonto == null:
		falhas.append("aparada não deixou o inimigo tonto")
	else:
		var vida_antes: float = tonto.vida
		await _foto("aparou")
		h.atacar()
		await _esperar(0.5)
		await _foto("contra_ataque")
		await _esperar(0.8)
		print("TESTE contra-ataque: vida ", vida_antes, " -> ", tonto.vida, " estado ", tonto.estado)
		if tonto.vida >= vida_antes:
			falhas.append("contra-ataque sem dano")
		await _esperar(0.5)
		await _foto("caido")
	# 5) golpes normais até matar
	for x in get_tree().get_nodes_in_group("inimigos"):
		x.vida = 30.0
	h.vigor = h.VIGOR_MAX
	var alvo = h.foco
	for k in 10:
		if alvo == null or not alvo.vivo():
			break
		h.rumo = h._yaw_para(alvo.global_position)
		h.atacar()
		await _esperar(0.45)
	print("TESTE matou: ", alvo != null and not alvo.vivo(), " avisos ", avisos.slice(-3))
	await _esperar(0.6)
	await _foto("derrotado")
	# 6) morte do herói
	bot_aparar = false
	h.vida_propria = 10.0
	h.morrer()
	await _esperar(2.4)
	await _foto("voce_morreu")
	await _esperar(2.6)
	print("TESTE reviveu: ", h.estado, " em ", h.global_position)
	if h.estado != "livre":
		falhas.append("não reviveu")
	_fim()


var _t_log := 0.0


func _physics_process(_d: float) -> void:
	if h == null:
		return
	_t_log += _d
	if _t_log > 1.0 and OS.get_environment("LOG") != "":
		_t_log = 0.0
		var linha := "LOG heroi %s %s |" % [h.estado, h.global_position.snapped(Vector3.ONE * 0.1)]
		for e in get_tree().get_nodes_in_group("inimigos"):
			linha += " %s %s d=%.1f" % [e.estado, e.global_position.snapped(Vector3.ONE * 0.1), e.global_position.distance_to(h.global_position)]
		print(linha)
	# robô que aperta APARAR quando o inimigo começa o golpe
	for e in get_tree().get_nodes_in_group("inimigos"):
		var antes: String = _estado_visto.get(e, "")
		if e.estado != antes:
			_estado_visto[e] = e.estado
			if e.estado == "golpe" and bot_aparar and e.global_position.distance_to(h.global_position) < 4.0:
				h.rumo = h._yaw_para(e.global_position)
				h.aparar()
	if bot_defender or bot_aparar:
		# fica de frente para o inimigo mais perto
		var perto = null
		for e in get_tree().get_nodes_in_group("inimigos"):
			if e.vivo() and (perto == null or e.global_position.distance_to(h.global_position) < perto.global_position.distance_to(h.global_position)):
				perto = e
		if perto and h.estado == "livre":
			h.rumo = h._yaw_para(perto.global_position)
			h.visual.rotation.y = h.rumo


# fotos de perto: andar com o escudo, andar de lado focado, aparar e contra-atacar (várias classes)
func _poses(e) -> void:
	for x in get_tree().get_nodes_in_group("inimigos"):
		x.set_physics_process(false)
	var base: Vector3 = e.global_position
	var classes: Array = OS.get_environment("POSES").split(",")
	for ci in classes:
		var c: Dictionary = p.dados_classes[ci]
		h.trocar_modelo(str(c.get("modelo")), "res://aventura/modelos/anim/%s.glb" % ci)
		h.global_position = base + Vector3(0, 0.05, -4)
		h.rumo = 0.0
		h.visual.rotation.y = 0.0
		p.camera.yaw = 2.3
		p.camera.pitch = -0.12
		p.camera.braco.spring_length = 3.0
		h.defender(true)
		h.dir_teste = Vector3(0, 0, 0.25)
		await _esperar(0.9)
		await _foto(ci + "_andando_com_escudo")
		h.dir_teste = null
		h.defender(false)
		h.global_position = base + Vector3(0, 0.05, -4)
		h.foco = e
		h.dir_teste = Vector3(1, 0, 0)
		await _esperar(0.8)
		p.camera.yaw = 2.6
		await _foto(ci + "_de_lado_focado")
		h.dir_teste = Vector3(0, 0, -1)
		await _esperar(0.6)
		await _foto(ci + "_para_tras_focado")
		h.dir_teste = null
		h.foco = null
		h.velocity = Vector3.ZERO
		await _esperar(0.3)
		h.rumo = 0.0
		h.visual.rotation.y = 0.0
		h.aparar()
		await _esperar(0.18)
		await _foto(ci + "_aparando")
		await _esperar(0.6)


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _esperar_ate(cond: Callable, maximo: float) -> void:
	var t := 0.0
	while t < maximo and not cond.call():
		await get_tree().create_timer(0.1).timeout
		t += 0.1


func _foto(nome: String) -> void:
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	n += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [pasta, n, nome])


func _fim() -> void:
	print("FPS ", Engine.get_frames_per_second())
	print("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()
