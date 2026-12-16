extends Node
# Teste do PRÓLOGO DA LORE (14/12/2026): Noite das Lanternas -> Noite em Chamas (Carrasco, Roderic, fúria)
# -> (cripta: teste separado) -> Partida ao amanhecer -> "Fim do Prólogo".
# Robô: teleporta o herói, conversa, passa as falas e bate nos inimigos. Fotos com env SHOTS.
const SAVE := preload("res://aventura/save.gd")
var falhas: Array = []
var pasta := ""
var vila: Node3D
var reproduziu := false
var terminou_video := false

func _ver_video(ataque) -> void:
	await _esperar_ate(func(): return not is_instance_valid(ataque) or ataque.filme != null, 15)
	if not is_instance_valid(ataque) or not ataque.filme:
		return
	reproduziu = ataque.filme.is_playing() and get_viewport().disable_3d
	ataque.filme.finished.connect(func(): terminou_video = true)
	var pular := OS.get_environment("PULAR_VIDEO") == "1"
	var inicio := Engine.get_process_frames()
	if pular:
		await get_tree().process_frame
		for pressionado in [true, false]:
			var toque := InputEventScreenTouch.new()
			toque.position = ataque.pular.get_global_transform_with_canvas() * (ataque.pular.size / 2.0)
			toque.pressed = pressionado
			get_viewport().push_input(toque, true)
	while is_instance_valid(ataque):
		await get_tree().process_frame
	var quadros := Engine.get_process_frames() - inicio
	_checar(quadros < 10 and not terminou_video if pular else terminou_video, "pular ou assistir ao vídeo", quadros)


func _acompanhar_ataque() -> void:
	var pr = vila.prologo
	await _esperar_ate(func(): return pr.ataque != null and vila.hud.dialogo.ativo, 8.0)
	_checar(pr.ataque != null and pr.ataque.has_node("SalaoDoSino"), "conversa no salão", pr.fase)
	if pr.ataque:
		_ver_video(pr.ataque)
	await _foto("l4_sino")
	await _passar()
	await _esperar_ate(func(): return not vila.missoes.ocupado, 12.0)
	_checar(reproduziu and not get_viewport().disable_3d, "vídeo e retorno ao 3D", reproduziu)
	_checar(pr.ruinas.originais.size() == 6, "seis casas atingidas", pr.ruinas.originais.size())
	await _esperar(0.65)
	var h = vila.heroi
	_checar(h.visual.is_visible_in_tree() and h.visual.position.is_zero_approx() and h.is_physics_processing(), "Thalion visível no corpo", h.visual.position)
	_checar(pr._cam == null and vila.hud.visible and vila.camera.cam.current and not vila.heroi.em_cena and vila.hud.controles.is_processing_input(), "controle devolvido", pr.fase)



func _checar(ok: bool, nome: String, valor) -> void:
	printerr("TESTE %-52s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	if OS.get_environment("TELA_TESTE") != "":
		var tam := OS.get_environment("TELA_TESTE").split("x")
		get_viewport().size = Vector2i(int(tam[0]),int(tam[1]))
	Engine.set_meta("teste_ir_para", "")
	SAVE.apagar_tudo()
	var e = preload("res://aventura/estado.gd").new()
	e.carregar()
	e.marcos["acordou"] = true
	e.receber_kit()
	e.nivel = 6
	for i in e.missoes.size():
		if str(e.missoes[i]["id"]) == "lanternas":
			e.missao = i
	e.falou_missao = OS.get_environment("SO_PARTIDA") != "" or OS.get_environment("FOTO_FOGO") != "" or OS.get_environment("SO_CHAMAS") != ""
	e.salvar()
	if OS.get_environment("RETOMAR_SINO") != "":
		e.missao_estado = 5
		e.falou_missao = true
		e.salvar()
		await _abrir_vila()
		await _acompanhar_ataque()
		printerr("TESTE RESULTADO: ", "OK" if falhas.is_empty() else falhas)
		get_tree().quit(0 if falhas.is_empty() else 1)
		return
	if OS.get_environment("FOTO_FOGO") != "":
		for i in e.missoes.size():
			if str(e.missoes[i]["id"]) == "chamas":
				e.missao = i
		e.missao_estado = 4
		e.salvar()
		await _abrir_vila()
		vila.prologo.carrasco.set_physics_process(false)
		vila.heroi.global_position = Vector3(20.0, vila.altura(20.0, 75.0) + 0.3, 75.0)
		var cam := Camera3D.new()
		vila.add_child(cam)
		var pr = vila.prologo
		var y: float = vila.altura(58.0, 62.0)
		for k in 3:
			var pos: Vector3 = [Vector3(46.0, y + 9.0, 98.0), Vector3(62.0, y + 5.0, 84.0), Vector3(56.0, y + 2.0, 80.0)][k]
			var alvo: Vector3 = [Vector3(60.0, y + 3.0, 58.0), Vector3(55.0, y + 3.0, 52.0), pr.carrasco.global_position + Vector3(0, 1.8, 0)][k]
			cam.global_position = pos
			cam.look_at(alvo)
			cam.current = true
			await _esperar(1.5)
			await _foto("fogo_%d" % k)
		get_tree().quit()
		return
	if OS.get_environment("SO_CHAMAS") != "":
		for i in e.missoes.size():
			if str(e.missoes[i]["id"]) == "chamas":
				e.missao = i
		e.salvar()
		await _abrir_vila()
		await _chamas()
		printerr("TESTE RESULTADO: ", "OK" if falhas.is_empty() else "FALHAS " + str(falhas))
		get_tree().quit(0 if falhas.is_empty() else 1)
		return
	if OS.get_environment("SO_PARTIDA") == "":
		await _lanternas()
		await _chamas()
	await _partida()
	printerr("TESTE RESULTADO: ", "OK" if falhas.is_empty() else "FALHAS " + str(falhas))
	get_tree().quit(0 if falhas.is_empty() else 1)


func _abrir_vila() -> void:
	if vila:
		vila.queue_free()
		await _esperar(0.3)
	vila = load("res://aventura/arinar.tscn").instantiate()
	add_child(vila)
	await _esperar(2.0)


func _usar_ponto(chave: int) -> void:
	var pr = vila.prologo
	_checar(pr._pontos.has(chave), "ponto disponível", chave)
	if not pr._pontos.has(chave):
		return
	vila.heroi.global_position = pr._pontos[chave][0] + Vector3(0.4, 0.2, 0)
	await _esperar(0.1)
	if pr.interagir_festa(vila.heroi.global_position):
		vila.hud._acao_inter.call()
	await _esperar(0.15)


func _lanternas() -> void:
	await _abrir_vila()
	var pr = vila.prologo
	_checar(pr != null and pr.fase == "lanternas", "fase: Noite das Lanternas", pr.fase if pr else "-")
	_checar(not vila.ciclo.e_noite() and pr._luzes_festa.is_empty(), "tarde sem festa", vila.ciclo.hora)
	_checar(pr.find_child("ParedeDosNomes",true,false) == null, "praça livre nos preparativos", pr.fase)
	await _falar_com("Anciã Mirtes")
	_checar(not vila.estado.precisa_quadro(), "Mirtes pediu ajuda", vila.estado.falou_missao)
	await _falar_com("Dona Carlota")
	await _foto("preparo_dia")
	vila.guiar_missao()
	_checar(vila.guia.ativo, "guia dos postes", vila.estado.objetivo())
	await _esperar_ate(func(): return not vila.guia.ativo, 15.0)
	_checar(vila.heroi.global_position.distance_to(pr.destino_festa()) < 2.0, "chegou ao poste", vila.heroi.global_position)
	vila.guia.parar()
	await _usar_ponto(vila.estado.CESTA)
	await _usar_ponto(1)
	await _abrir_vila()
	pr = vila.prologo
	_checar(pr._papeis.size() == 1 and pr._pontos.has(vila.estado.MESA), "recuperou cesta e poste", vila.estado.missao_prog)
	await _usar_ponto(vila.estado.PAVIO)
	await _usar_ponto(vila.estado.MESA)
	for i in range(1, 5):
		await _usar_ponto(1 << i)
	_checar(vila.estado.texto_objetivo().contains("3/3"), "preparativos completos", vila.estado.texto_objetivo())
	await _falar_com("Dona Carlota")
	_checar(vila._lugar_pos(vila.estado.objetivo().substr(6)) == pr._pontos[vila.estado.BANCO][0], "guia do banco", vila.estado.objetivo())
	await _usar_ponto(vila.estado.BANCO)
	await _esperar(1.8)
	await _foto("preparo_entardecer")
	await _esperar(2.4)
	await _foto("preparo_acendendo")
	await _esperar_ate(func(): return not vila.missoes.ocupado, 5.0)
	_checar(vila.ciclo.e_noite() and not pr._luzes_festa.is_empty(), "festa à noite", vila.ciclo.hora)
	_checar(vila.estado.missao_estado == 1, "Carlota deu a lanterna", vila.estado.missao_estado)
	var mural: Node3D = pr.find_child("ParedeDosNomes",true,false)
	_checar(mural != null and mural.find_children("*","StaticBody3D",true,false).size() == 1, "mural com colisão na festa", mural)
	if mural:
		_checar(mural.global_position.distance_to(vila.npcs["Anita"].global_position) > 2.5, "Anita longe dos nomes", vila.npcs["Anita"].global_position)
	await _foto("l1_festa_praca")
	await _ir_lugar("Parede dos Nomes")
	_checar(vila.estado.missao_estado == 2, "leu a Parede dos Nomes", vila.estado.missao_estado)
	await _foto("l2_parede")
	await _falar_com("Nina")
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 8.0)
	await _esperar(1.0)
	await _foto("l3_lanterna_teo")
	await _passar()
	await _esperar_ate(func(): return not vila.missoes.ocupado, 15.0)
	_checar(vila.estado.missao_estado == 3, "soltou a lanterna do Teo", vila.estado.missao_estado)
	await _falar_com("Bóris, o Queijeiro")
	_checar(vila.estado.missao_estado == 4, "Bóris contou da cantoria", vila.estado.missao_estado)
	await _esperar(0.5)
	var mirtes: Node3D = vila.npcs.get("Anciã Mirtes")
	_checar(mirtes == null or not mirtes.visible, "Mirtes aguarda dentro da Guilda", mirtes)
	vila.heroi.global_position = vila._lugar_pos("Porta da Guilda") + Vector3.UP * 0.4
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 6.0)
	while vila.hud.dialogo.ativo:
		vila.hud.dialogo._avancar()
		await _esperar(0.1)
	await _acompanhar_ataque()
	_checar(str(vila.estado.missao_atual().get("id", "")) == "chamas", "o sino levou para a Noite em Chamas", vila.estado.missao_atual().get("id", ""))


func _chamas() -> void:
	await _esperar(1.0)
	var pr = vila.prologo
	_checar(pr.fase == "chamas", "fase: Noite em Chamas", pr.fase)
	_checar(pr.find_child("ParedeDosNomes",true,false) == null and not pr.lugares.has("Parede dos Nomes"), "mural removido após a festa", pr.fase)
	_checar(pr.ruinas != null and pr.ruinas.originais.size() == 6, "seis casas em ruínas", pr.ruinas.originais.size())
	_checar(pr.gritos.playing and pr.gritos.bus == "Ambiente", "vozes do incêndio", pr.gritos.stream.get_length())
	_checar(pr._fogos.size() == 6, "uma luz por casa", pr._fogos.size())
	for casa in pr.ruinas.originais:
		var m = casa.get_surface_override_material(0)
		_checar(m is ShaderMaterial and m.shader == pr.ruinas.MATERIAL, "fachada queimada", casa.name)
	await _foto("c0_incendio")
	await _ir_lugar("Portão da vila")
	await _esperar(0.6)
	_checar(vila.estado.missao_estado == 1, "Edgar confessou no portão", vila.estado.missao_estado)
	await _esperar(0.5)
	_checar(pr._profanados.size() == 4, "4 Profanados entraram", pr._profanados.size())
	for i in pr._profanados.size():
		var inimigo = pr._profanados[i]
		var arquivo := "esqueleto.glb" if i == 0 else "esqueleto_menor.glb"
		_checar(inimigo.visual.scene_file_path.ends_with("/" + arquivo), "modelo no portão", inimigo.visual.scene_file_path)
	await _foto("c1_profanados")
	var abissal = pr._profanados[0]
	abissal.vida = abissal.vida_max / 2
	abissal._mudar("caça")
	await _esperar(1.2)
	_checar(abissal.reforcos.size() == 2, "reforços no portão", abissal.reforcos.size())
	for soldado in abissal.reforcos:
		soldado.receber_dano(9999, vila.heroi)
	await _esperar(0.2)
	_checar(vila.estado.missao_prog == 0, "reforços fora da contagem", vila.estado.missao_prog)
	if OS.get_environment("RECARREGAR_PORTAO") != "":
		var primeiro := 0 if OS.get_environment("RECARREGAR_PORTAO") == "chefe" else 1
		var alvo = pr._profanados[primeiro]
		alvo.receber_dano(9999.0, vila.heroi)
		await _esperar(0.4)
		alvo._renascer()
		_checar(not alvo.vivo(), "abate preservado ao reviver", alvo.vida)
		await _abrir_vila()
		pr = vila.prologo
		_checar(pr._profanados.size() == 3, "restam três após carregar", pr._profanados.size())
		var chefes = pr._profanados.filter(func(p): return p.e_chefe)
		_checar(chefes.size() == primeiro, "chefes após carregar", chefes.size())
	for p in pr._profanados:
		if is_instance_valid(p):
			p.receber_dano(9999.0, vila.heroi)
			await _esperar(0.3)
	await _esperar(1.0)
	_checar(vila.estado.missao_estado == 2, "Profanados derrotados", vila.estado.missao_estado)
	await _ir_lugar("Padaria")
	_checar(vila.estado.missao_estado == 3, "salvou a Carlota", vila.estado.missao_estado)
	await _foto("c2_padaria")
	await _ir_lugar("Poço")
	_checar(vila.estado.missao_estado == 4, "achou a Nina no poço", vila.estado.missao_estado)
	await _esperar(0.5)
	var c = pr.carrasco
	_checar(c != null, "o Carrasco está na praça", c)
	if c == null:
		return
	var h: CharacterBody3D = vila.heroi
	var cp: Vector3 = c.global_position
	h.global_position = cp + Vector3(-7.5, 0.3, 0.0)
	h.rumo = PI * 0.5
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 8.0)
	await _esperar(0.8)
	await _foto("c3_carrasco_entrada")
	await _passar()
	await _esperar_ate(func(): return not vila.missoes.ocupado, 6.0)
	await _esperar(1.0)
	await _foto("c4_luta")
	await _esperar_ate(func(): return c.magia.lancadas == 1, 8.0)
	_checar(c.magia.lancadas == 1 and c.anim_atual == "ch/ch_explodir", "Carrasco invocou a primeira espada", c.anim_atual)
	var rumo: Vector3 = c.magia.rumos[0]
	h.global_position.z += 2.0
	await _esperar(0.38)
	_checar(c.magia.lancadas == 2 and c.magia.rumos[0] == rumo, "segunda espada com a primeira em linha reta", c.magia.lancadas)
	await _esperar(0.4)
	_checar(c.magia.lancadas == 3, "três espadas em sequência", c.magia.lancadas)
	c.receber_dano(c.vida_max * 0.5, h)
	_checar(c.magia.lancadas == 0 and not c.magia.espadas[2].visible, "cena de Roderic limpa a magia", c.estado)
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 6.0)
	await _passar()
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 8.0)
	await _esperar(0.6)
	await _foto("c5_roderic_caiu")
	await _passar()
	await _esperar_ate(func(): return not vila.missoes.ocupado, 6.0)
	_checar(h.furia, "Thalion entrou em fúria", h.furia)
	await _esperar(0.8)
	await _foto("c6_furia")
	c.receber_dano(c.vida_max, h)
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 6.0)
	await _passar()
	await _esperar(2.4)
	await _foto("c7_olhos_roxos")
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 6.0)
	await _passar()
	await _esperar_ate(func(): return not vila.missoes.ocupado, 8.0)
	_checar(vila.estado.missao_estado == 5 and not h.furia, "Carrasco fugiu e a fúria passou", "%d %s" % [vila.estado.missao_estado, h.furia])
	await _foto("c8_roderic_ferido")
	await _falar_com("Anciã Mirtes")
	await _esperar(3.0)
	_checar(str(Engine.get_meta("teste_ir_para")) == "res://aventura/cripta.tscn", "a Mirtes leva para a cripta", Engine.get_meta("teste_ir_para"))
	_checar(str(vila.estado.missao_atual().get("id", "")) == "partida", "próxima missão: a Partida", vila.estado.missao_atual().get("id", ""))


func _partida() -> void:
	var e = preload("res://aventura/estado.gd").new()
	e.carregar()
	if OS.get_environment("SO_PARTIDA") != "":
		for i in e.missoes.size():
			if str(e.missoes[i]["id"]) == "partida":
				e.missao = i
		e.missao_estado = 0
	e.marcos["cripta"] = true
	e.salvar()
	Engine.set_meta("veio_da_cripta", true)
	Engine.set_meta("teste_ir_para", "")
	await _abrir_vila()
	var pr = vila.prologo
	_checar(pr.fase == "partida", "fase: Partida", pr.fase)
	_checar(not vila.ciclo.e_noite(), "amanheceu", vila.ciclo.hora)
	_checar(pr.gritos == null and pr.ruinas == null, "incêndio e gritos encerrados", pr.fase)
	await _foto("p0_amanhecer")
	for quem in ["Dona Carlota", "Nina", "Tomás, o Ferreiro", "Guarda Roderic", "Anciã Mirtes"]:
		var antes: int = vila.estado.missao_estado
		await _falar_com(quem)
		_checar(vila.estado.missao_estado == antes + 1, "despediu de " + quem, vila.estado.missao_estado)
		if quem == "Guarda Roderic":
			await _foto("p1_roderic_maca")
	var m_antes: int = vila.estado.missao
	await _ir_lugar("Fim da Ponte Velha")
	await _esperar(2.0)
	await _foto("p2_fim_prologo")
	_checar(vila.estado.missao > m_antes, "atravessou a ponte: Fim do Prólogo", vila.estado.missao)


# ---------------------------------------------------------------- ajudantes
func _falar_com(nome: String) -> void:
	var n: Node3D = vila.npcs.get(nome)
	if n == null:
		_checar(false, "existe " + nome, null)
		return
	var h: CharacterBody3D = vila.heroi
	var frente := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
	h.global_position = n.global_position + frente * 1.4 + Vector3(0, 0.3, 0)
	await _esperar(0.3)
	vila.missoes.conversar_com(nome)
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 4.0)
	await _passar()
	await _esperar_ate(func(): return not vila.missoes.ocupado, 6.0)
	await _esperar(0.4)


func _ir_lugar(nome: String) -> void:
	var p = vila._lugar_pos(nome)
	if p == null:
		_checar(false, "lugar " + nome, null)
		return
	vila.heroi.global_position = p + Vector3(0, 0.4, 0)
	await _esperar_ate(func(): return vila.hud.dialogo.ativo, 6.0)
	await _passar()
	await _esperar_ate(func(): return not vila.missoes.ocupado, 6.0)
	await _esperar(0.4)


var _n_fala := 0
func _passar() -> void:
	var d = vila.hud.dialogo
	var n := 0
	var ultimo := -1
	while n < 400:
		n += 1
		if d.ativo and OS.get_environment("FOTO_FALAS") != "" and d._i != ultimo:
			ultimo = d._i
			await _esperar(0.6)
			_n_fala += 1
			await _foto("fala_%02d" % _n_fala)
		if d.ativo:
			if d._esperando_opcao:
				d._escolher(0)
			else:
				d._avancar()
		elif n > 3 and not vila.missoes.ocupado:
			break
		await _esperar(0.1)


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
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
