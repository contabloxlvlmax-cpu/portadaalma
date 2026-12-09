extends Node
# Teste da DEFESA (etapa 2) e dos DETALHES DE TELA (Dark Souls) na pista:
#   esquiva perfeita (rola bem na hora do golpe) -> câmera lenta, clarão, fôlego de volta, contra-golpe mais forte
#   número de dano que SOMA, barra do inimigo só depois de apanhar, pedaço AMARELO na vida/vigor, ouro SUBINDO CONTANDO
# env SHOTS=pasta (fotos)
var p
var h
var pasta := ""
var falhas: Array = []
var avisos: Array = []
var bot_rolar := false
var _rolou_no := -1


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	p = load("res://aventura/prototipo.tscn").instantiate()
	add_child(p)
	h = p.heroi
	h.aviso.connect(func(t): avisos.append(t))
	for i in 3:
		await RenderingServer.frame_post_draw
	var es: Array = get_tree().get_nodes_in_group("inimigos")
	var e = es[0]
	for x in es:
		if x != e:
			x.set_physics_process(false)        # só um inimigo lutando
			x.global_position += Vector3(30, 0, 0)
	h.vida_propria = 100000.0
	# ficha de herói para a tela (a pista não tem): vida, vigor e ouro
	printerr("TESTE etapa: ficha")
	var est = preload("res://aventura/estado.gd").new()
	est.carregar()
	p.hud.estado = est
	p.hud._painel_heroi()
	p.hud._quadro_missao()
	est.mudou.connect(p.hud._atualizar_textos)
	p.hud._atualizar_textos()

	printerr("TESTE etapa: barra")
	# 1) barra do inimigo: focado mas sem apanhar -> escondida
	h.global_position = e.global_position + Vector3(0, 0.3, -2.0)
	e.set_physics_process(false)
	h.rumo = h._yaw_para(e.global_position)
	p.camera.atras_do_heroi()
	await _esperar(0.3)
	h.focar()
	await _esperar(0.3)
	var antes_visivel: bool = p.hud.alvo_painel.visible
	printerr("TESTE barra do inimigo antes de apanhar: ", "aparece" if antes_visivel else "escondida")
	if antes_visivel:
		falhas.append("barra do inimigo aparece antes de ele apanhar")

	printerr("TESTE etapa: numero")
	# 2) número que SOMA: 3 golpes seguidos
	var vida0: float = e.vida
	e.vida_max = 9999.0
	e.vida = 9999.0
	vida0 = e.vida
	for g in 3:
		h.atacar()
		await _esperar_ate(func(): return h.golpe_acertou, 3.0)
		await _esperar(0.05)
		if g == 2:
			await _foto("numero_soma")
		await _esperar_ate(func(): return h.estado != "atacando" or h.combo != g, 3.0)
	var soma := 0.0
	for k in Efeitos._numeros:
		soma = float(Efeitos._numeros[k]["soma"])
	printerr("TESTE número somado: %.0f  (dano real %.0f)" % [soma, vida0 - e.vida])
	if absf(soma - (vida0 - e.vida)) > 1.0 or soma <= 0.0:
		falhas.append("número de dano não somou")
	printerr("TESTE barra do inimigo depois de apanhar: ", "aparece" if p.hud.alvo_painel.visible else "escondida")
	if not p.hud.alvo_painel.visible:
		falhas.append("barra do inimigo não apareceu depois do golpe")
	h.focar()   # solta o foco

	# 3) pedaço amarelo na vida e no vigor
	await _esperar(0.6)
	est.hp = est.hp_max
	h.vigor = h.VIGOR_MAX
	await _esperar(0.4)
	est.hp = est.hp_max * 0.55
	h._gastar(45.0)
	await _esperar(0.25)
	var bv = p.hud.barra_vida
	var bg = p.hud.barra_vigor
	var amarelo_vida: bool = bv.mostrado > bv.valor + 0.05
	var amarelo_vigor: bool = bg.mostrado > bg.valor + 0.05
	await _foto("barra_amarela")
	printerr("TESTE pedaço amarelo: vida %s, vigor %s" % [amarelo_vida, amarelo_vigor])
	if not amarelo_vida or not amarelo_vigor:
		falhas.append("barra sem pedaço amarelo")
	await _esperar(1.4)
	if bv.mostrado > bv.valor + 0.01:
		falhas.append("pedaço amarelo da vida não desceu")

	# 4) ouro sobe contando
	var ouro0: int = est.ouro
	p.hud.ganhar(5, 120)
	await _esperar(0.25)
	var no_meio := int(p.hud.ouro_lbl.text)
	await _foto("ouro_contando")
	await _esperar(1.0)
	var no_fim := int(p.hud.ouro_lbl.text)
	printerr("TESTE ouro: %d -> no meio %d -> %d" % [ouro0, no_meio, no_fim])
	if not (no_meio > ouro0 and no_meio < ouro0 + 120) or no_fim != ouro0 + 120:
		falhas.append("ouro não subiu contando")

	# 5) esquiva perfeita: o robô rola bem na hora em que o golpe vai pegar
	e.set_physics_process(true)
	e.vida = 9999.0
	h.vigor = 20.0
	h.global_position = e.global_position + Vector3(0, 0.3, -2.0)
	avisos.clear()
	bot_rolar = true
	await _esperar_ate(func(): return avisos.has("Esquiva perfeita!"), 20.0)
	var vigor_depois: float = h.vigor
	await _foto("esquiva_perfeita")
	bot_rolar = false
	printerr("TESTE esquiva perfeita: %s, vigor %.0f, bônus %.2f s" % [avisos.has("Esquiva perfeita!"), vigor_depois, h.bonus_esquiva])
	if not avisos.has("Esquiva perfeita!"):
		falhas.append("não fez esquiva perfeita")
	else:
		if vigor_depois < 40.0:
			falhas.append("esquiva perfeita não devolveu fôlego")
		# contra-golpe: volta para perto e golpeia dentro do tempo do bônus
		await _esperar_ate(func(): return h.estado == "livre", 2.0)
		e.set_physics_process(false)
		h.global_position = e.global_position + Vector3(0, 0.3, -1.9)
		h.rumo = h._yaw_para(e.global_position)
		h.visual.rotation.y = h.rumo
		var v0: float = e.vida
		h.t_ultimo_golpe = 9.0
		h.atacar()
		await _esperar_ate(func(): return h.golpe_acertou, 2.0)
		await _esperar(0.03)
		await _foto("contra_golpe")
		printerr("TESTE contra-golpe: %s, dano %.0f" % [avisos.has("Contra-golpe!"), v0 - e.vida])
		if not avisos.has("Contra-golpe!"):
			falhas.append("sem contra-golpe depois da esquiva perfeita")
	printerr("TESTE ", "OK" if falhas.is_empty() else "FALHOU " + str(falhas))
	get_tree().quit()


func _physics_process(_d: float) -> void:
	if h == null or not bot_rolar:
		return
	for e in get_tree().get_nodes_in_group("inimigos"):
		if e.estado != "golpe" or e.global_position.distance_to(h.global_position) > 4.0:
			continue
		var j: Array = e.golpe["acerta"]
		var pos: float = e.anim.current_animation_position / e._dur(e.golpe["anim"])
		if pos >= float(j[0]) - 0.05 and _rolou_no != e.get_instance_id() and h.estado == "livre":
			_rolou_no = e.get_instance_id()
			# rola para o lado
			var para: Vector3 = e.global_position - h.global_position
			h.rumo = atan2(para.x, para.z) + PI * 0.5
			h.rolar(false)
	if h.estado == "livre" and _rolou_no != -1:
		_rolou_no = -1
	# fica de frente para o inimigo
	if h.estado == "livre":
		for e in get_tree().get_nodes_in_group("inimigos"):
			if e.is_physics_processing():
				h.rumo = h._yaw_para(e.global_position)
				h.visual.rotation.y = h.rumo


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _esperar_ate(cond: Callable, maximo: float) -> void:
	var t := 0.0
	while t < maximo and not cond.call():
		await get_tree().create_timer(0.05).timeout
		t += 0.05


func _foto(nome: String) -> void:
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
