extends Node
# Teste do CHEFE Vorhal no Salão do Uivo: acorda, cada golpe (com foto), aparar + contra-ataque,
# derrubar o herói, juntar poder (interrompido e completo), fúria, luta livre (IA) e morte.
# env SHOTS=pasta (fotos). LIVRE=segundos de luta livre (padrão 25).
var p
var h
var c
var pasta := ""
var falhas: Array = []
var golpes_vistos := {}


func _ready() -> void:
	OS.set_environment("CHEFE_SALAO", "1")      # 14/12: o Vorhal só aparece no Salão com isto
	pasta = OS.get_environment("SHOTS")
	p = load("res://aventura/salao.tscn").instantiate()
	add_child(p)
	h = p.heroi
	c = p.chefe
	for i in 3:
		await RenderingServer.frame_post_draw
	h.ficha.hp_max = 100000
	h.ficha.hp = 100000
	await _esperar(0.5)
	await _foto("00_chegada")
	# 1) entra na arena: o chefe acorda, uiva, aparece a barra, a névoa fecha
	h.global_position = Vector3(0, 0.1, 8.5)
	p.camera.atras_do_heroi()
	await _esperar(0.9)
	await _foto("01_acordando")
	_checar(c.estado == "despertar", "chefe acorda quando o herói entra", c.estado)
	await _esperar(1.6)
	await _foto("02_uivo")
	_checar(p.nevoa_corpo.collision_layer == 1, "névoa fecha a saída", p.nevoa_corpo.collision_layer)
	_checar(p.hud.chefe_painel != null and p.hud.chefe_painel.visible, "barra do chefe aparece", "")
	await _esperar(2.0)
	_checar(c.estado != "despertar", "chefe começa a lutar", c.estado)
	# daqui em diante: golpes um por um, com o herói parado na frente (câmera de lado)
	c.set_physics_process(true)
	var so := OS.get_environment("SO")
	var lista := [["corte_diag", 2.6], ["corte_horiz", 2.6], ["corte_baixo", 2.6], ["estocada_leve", 2.8],
		["golpe_cima", 2.6], ["corte_largo", 2.8], ["giro", 2.4], ["estocada_desliza", 8.0], ["corte_arrastado", 7.0],
		["salto", 8.5], ["mortal", 6.5], ["recuo", 2.2], ["brasas", 5.0], ["uivo", 4.0]]
	for item in lista:
		if so == "" or item[0] in so.split(","):
			await _golpe_com_foto(item[0], item[1])
	if OS.get_environment("SO") != "" and OS.get_environment("CONTINUA") == "":
		get_tree().quit()
		return
	# 2) aparar um golpe leve -> tonto -> contra-ataque -> caído
	c.G["corte_diag"]["atraso"] = 0.0
	await _posicionar(2.6)
	c._comecar_golpe("corte_diag")
	var aparou := false
	for i in 200:
		await get_tree().physics_frame
		var f: float = c.anim.current_animation_position / c._dur("ch_corte_diag")
		if c.estado == "golpe" and f >= 0.26 and not aparou:
			h.aparar()
			aparou = true
		if c.estado == "tonto":
			break
	_checar(c.estado == "tonto", "aparar deixa o chefe tonto", c.estado)
	await _foto("20_aparado")
	var vida_antes: float = c.vida
	h.atacar()
	await _esperar(0.45)
	await _foto("21_contra_ataque")
	await _esperar(0.7)
	_checar(c.vida < vida_antes - 50.0 and c.estado in ["caido", "estocado"], "contra-ataque derruba o chefe", "%s %d" % [c.estado, vida_antes - c.vida])
	await _esperar(3.0)
	# 3) golpe de cima sem defesa derruba o herói
	await _posicionar(2.4)
	c._comecar_golpe("golpe_cima")
	var derrubou := false
	for i in 220:
		await get_tree().physics_frame
		if h.estado == "derrubado":
			derrubou = true
			break
	_checar(derrubou, "golpe de cima derruba o herói", h.estado)
	await _esperar(0.25)
	await _foto("22_heroi_derrubado")
	await _esperar(2.2)
	# 4) poder: interrompido batendo nele
	await _posicionar(2.2)
	c.vida = c.vida_max * 0.58
	c.poder_usado = 0
	c.t_pensar = 0.0
	c._mudar("andar")
	for i in 60:
		await get_tree().physics_frame
		if c.estado == "poder":
			break
	_checar(c.estado == "poder", "com 60% de vida ele junta poder", c.estado)
	await _esperar(0.6)
	await _foto("30_juntando_poder")
	for k in 4:
		h.global_position = c.global_position + Vector3(sin(c.rumo), 0, cos(c.rumo)) * 1.6
		h.rumo = atan2(c.global_position.x - h.global_position.x, c.global_position.z - h.global_position.z)
		h.estado = "livre"
		h.t_ultimo_golpe = 9.0            # sempre o golpe 1 (o golpe agora tem preparo: espera ele acertar)
		h.atacar()
		for q in 90:
			await get_tree().physics_frame
			if h.golpe_acertou:
				break
		await _esperar(0.15)
	_checar(c.estado == "tonto", "bater 4 vezes interrompe o poder", c.estado)
	await _esperar(2.5)
	# 5) poder completo: explosão + fúria
	await _posicionar(3.5)
	c._comecar_poder()
	await _esperar(3.45)
	await _foto("31_explosao")
	await _esperar(1.0)
	_checar(c.furia > 0.0, "poder completo deixa em fúria", c.furia)
	await _esperar(0.8)
	await _posicionar(3.0)
	c._comecar_golpe("golpe_cima")
	await _esperar(0.75)
	await _foto("32_furia_golpe")
	await _esperar(2.0)
	# 5b) fase 2: com 40% ele acende o espadão (explosão em volta + fogo na lâmina) e a onda de fogo
	await _posicionar(5.0)
	c._fim_furia()
	c.vida = c.vida_max * 0.39
	c.t_pensar = 0.0
	c._mudar("andar")
	for i in 60:
		await get_tree().physics_frame
		if c.estado == "transformar":
			break
	_checar(c.estado == "transformar", "com 40% ele entra na fase 2", c.estado)
	await _esperar(0.75)
	await _foto("33_fase2")
	await _esperar(2.0)
	_checar(c.fase == 2 and c._chamas.emitting, "fase 2: espadão em chamas", c.fase)
	await _posicionar(5.5)
	c.G["golpe_cima"]["atraso"] = 0.0
	c._comecar_golpe("golpe_cima")
	await _esperar(1.05)
	await _foto("34_onda_fogo")
	await _esperar(1.5)
	# 6) luta livre: a IA escolhe sozinha (o herói só fica andando de lado e defendendo às vezes)
	var livre := float(OS.get_environment("LIVRE")) if OS.get_environment("LIVRE") != "" else 25.0
	c.vida = c.vida_max * 0.9
	c._fim_furia()
	c.poder_usado = 2
	await _posicionar(6.0)
	c._mudar("andar")
	c.t_pensar = 0.6
	var t := 0.0
	var foto_n := 0
	var antes := ""
	while t < livre:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		h.ficha.hp = 100000
		if c.estado == "golpe" and c.golpe.get("nome", "") != antes:
			antes = c.golpe["nome"]
			golpes_vistos[antes] = golpes_vistos.get(antes, 0) + 1
		elif c.estado != "golpe":
			antes = ""
		# herói anda de lado em volta do chefe
		var v: Vector3 = c.global_position - h.global_position
		v.y = 0
		var lado := Vector3(v.z, 0, -v.x).normalized()
		h.entrada = Vector2(0.8 if int(t / 3.0) % 2 == 0 else -0.8, 0.3 if v.length() > 5 else -0.3)
		if int(t * 10) % 37 == 0 and foto_n < 4 and c.estado == "golpe":
			foto_n += 1
			await _foto("40_livre_%d" % foto_n)
	h.entrada = Vector2.ZERO
	print("TESTE golpes na luta livre: ", golpes_vistos)
	_checar(golpes_vistos.size() >= 4, "IA usa golpes variados", golpes_vistos.size())
	# 7) morte do chefe: letreiro, névoa some
	await _posicionar(2.0)
	c.vida = 5.0
	h.atacar()
	await _esperar(0.6)
	_checar(c.estado == "morto", "chefe morre", c.estado)
	await _esperar(1.2)
	await _foto("50_derrotado")
	await _esperar(4.5)
	_checar(not p.nevoa.visible, "névoa some depois da vitória", p.nevoa.visible)
	await _foto("51_depois")
	print("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()


func _posicionar(dist: float) -> void:
	# herói na frente do chefe, câmera de lado (foco ligado)
	c.seq.clear()
	c.mortais = 0
	if c.estado in ["golpe", "pausa", "recuperar", "dor", "tonto", "caido", "estocado"]:
		c._mudar("andar")
	c.pivo.rotation = Vector3.ZERO
	c.pivo.position.y = 1.15
	c.t_pensar = 99.0
	c.global_position = Vector3(0, 0.05, -2)
	c.rumo = 0.0
	h.estado = "livre"
	h.global_position = c.global_position + Vector3(0, 0.05, dist)
	h.rumo = PI
	h.visual.rotation.y = PI
	h.vigor = 100.0
	h.ficha.hp = 100000
	p.camera.yaw = -PI * 0.5 + 0.35
	p.camera.pitch = -0.12
	await _esperar(0.25)


func _golpe_com_foto(qual: String, dist: float) -> void:
	await _posicionar(dist)
	c._comecar_golpe(qual)
	var g: Dictionary = c.golpe
	var alvo: float = g["prep"] + 0.04
	if g["janelas"].size() > 0:
		alvo = (float(g["janelas"][0][0]) + float(g["janelas"][0][1])) * 0.5
	if g.has("mortal"):
		alvo = 0.45
	if g.has("salto"):
		alvo = 0.4
	var dur: float = c._dur(g["anim"])
	var fotografou := false
	var t := 0.0
	var resultado := ""
	var vida0: float = h.ficha.hp
	while t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if c.estado != "golpe":
			break
		if not fotografou and c.anim.current_animation_position / dur >= alvo:
			fotografou = true
			await _foto("10_" + qual)
	await _esperar(0.3)
	if h.ficha.hp < vida0 or h.estado in ["atingido", "derrubado"]:
		resultado = "acertou"
	print("TESTE golpe %-16s %s  (herói %s, dano %d)" % [qual, resultado, h.estado, vida0 - h.ficha.hp])
	if qual not in ["uivo", "recuo"]:
		_checar(resultado == "acertou", "golpe " + qual + " acerta o herói parado", h.estado)


func _checar(ok: bool, nome: String, valor) -> void:
	print("TESTE %-44s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(nome: String) -> void:
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
