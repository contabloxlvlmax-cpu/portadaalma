extends Node
# Teste da ESTRADA DO LESTE (15/12/2026): abre a área, confere chão, construções, colisões, javalis, placas,
# e tira fotos (env SHOTS) dos pontos principais, inclusive a mesma vista da imagem de referência.
# Env: SHOTS=pasta (fotos), SO_FOTO=nome (só uma vista), SAIDA=1 (testa a volta para Arinar).
const SAVE := preload("res://aventura/save.gd")
var falhas: Array = []
var pasta := ""
var area: Node3D


func _checar(ok: bool, nome: String, valor) -> void:
	printerr("TESTE %-52s %s  (%s)" % [nome, "ok" if ok else "FALHOU", str(valor)])
	if not ok:
		falhas.append(nome)


func _ready() -> void:
	pasta = OS.get_environment("SHOTS")
	Engine.set_meta("teste_ir_para", "")
	SAVE.apagar_tudo()
	var e = preload("res://aventura/estado.gd").new()
	e.carregar()
	e.marcos["acordou"] = true
	e.marcos["viu_estrada"] = true
	e.receber_kit()
	e.nivel = 6
	e.missao = e.missoes.size()      # prólogo concluído
	e.salvar()
	area = load(OS.get_environment("CENA") if OS.get_environment("CENA") != "" else "res://aventura/estrada_leste.tscn").instantiate()
	if OS.get_environment("CENA") != "":
		add_child(area)
		await _esperar(3.0)
		var c := Camera3D.new()
		area.add_child(c)
		c.global_position = Vector3(150.0, area.altura(150.0, 70.0) + 3.0, 70.0)
		c.look_at(Vector3(110.0, area.altura(110.0, 50.0) + 2.0, 50.0))
		c.current = true
		await _esperar(2.0)
		await _foto("outra")
		get_tree().quit()
		return
	add_child(area)
	await _esperar(2.5)
	_checar(area.heroi != null, "herói criado", area.heroi)
	var h: Vector3 = area.heroi.global_position
	_checar(h.x < -50.0 and absf(h.z - 50.5) < 2.0, "herói começa antes da ponte", h)
	_checar(absf(h.y - area.altura(h.x, h.z)) < 1.0, "herói no chão", h.y - area.altura(h.x, h.z))
	_checar(area.info["colisoes"].size() > 30, "colisões das construções", area.info["colisoes"].size())
	_checar(area.javalis.size() >= 5, "javalis nos campos", area.javalis.size())
	_checar(area.pas_moinho != null, "pás do moinho giram", area.pas_moinho)
	_checar(area.n_grama > 10000, "grama", area.n_grama)
	_checar(area.fogo_luz != null, "fogueira acesa", area.fogo_luz)
	_checar(area.ciclo.hora < 8.0, "chega de manhãzinha", area.ciclo.hora)
	# a ponte segura o herói
	area.heroi.global_position = Vector3(-27.0, 4.0, 50.0)
	await _esperar(1.5)
	_checar(area.heroi.global_position.y > 1.8, "em cima da ponte (não cai no rio)", area.heroi.global_position.y)
	if OS.get_environment("ESQUELETOS") == "1":
		await _testar_esqueletos()
	# fotos
	var cam := Camera3D.new()
	cam.fov = 62.0
	area.add_child(cam)
	var vistas := {
		"referencia": [Vector3(-36.0, 0, 50.0), 3.2, Vector3(60.0, 0, 52.0), 6.0],
		"heroi": [Vector3(-21.0, 0, 50.0), 2.6, Vector3(20.0, 0, 50.0), 2.0],
		"ponte": [Vector3(-14.0, 0, 62.0), 3.5, Vector3(-30.0, 0, 50.0), 1.0],
		"fazenda": [Vector3(12.0, 0, 46.0), 2.6, Vector3(22.0, 0, 18.0), 4.0],
		"acampamento": [Vector3(30.0, 0, 52.0), 3.0, Vector3(44.0, 0, 70.0), 1.5],
		"torre": [Vector3(52.0, 0, 62.0), 3.0, Vector3(78.0, 0, 88.0), 6.0],
		"barreira": [Vector3(130.0, 0, 46.0), 3.0, Vector3(158.0, 0, 40.0), 3.0],
		"alto": [Vector3(-40.0, 0, 90.0), 40.0, Vector3(80.0, 0, 45.0), 0.0],
	}
	var so := OS.get_environment("SO_FOTO")
	area.heroi.global_position = Vector3(-27.0, 4.0, 50.0)
	for nome in vistas:
		if so != "" and so != nome:
			continue
		var v: Array = vistas[nome]
		var p: Vector3 = v[0]
		var a: Vector3 = v[2]
		p.y = area.altura(p.x, p.z) + float(v[1])
		a.y = area.altura(a.x, a.z) + float(v[3])
		if nome == "heroi":
			area.heroi.global_position = Vector3(-16.0, area.altura(-16.0, 50.0) + 2.4, 50.0)
			area.heroi.rumo = deg_to_rad(90.0)
			area.heroi.visual.rotation.y = area.heroi.rumo
		if nome == "referencia":
			area.heroi.global_position = Vector3(-31.0, area.altura(-31.0, 50.0) + 2.6, 50.4)
			area.heroi.rumo = deg_to_rad(90.0)
			area.heroi.visual.rotation.y = area.heroi.rumo
		cam.global_position = p
		cam.look_at(a)
		cam.current = true
		await _esperar(2.0)
		await _foto(nome)
	if OS.get_environment("SAIDA") != "":
		area.heroi.global_position = Vector3(-108.0, area.altura(-108.0, 52.5) + 0.3, 52.5)
		await _esperar(1.0)
		_checar(str(Engine.get_meta("teste_ir_para", "")).contains("arinar"), "volta para Arinar pelo oeste", Engine.get_meta("teste_ir_para", ""))
	printerr("RESULTADO: %s" % ("OK" if falhas.is_empty() else "FALHOU " + str(falhas)))
	get_tree().quit(0 if falhas.is_empty() else 1)


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(nome: String) -> void:
	if pasta == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])

func _testar_esqueletos() -> void:
	var grupo := get_tree().get_nodes_in_group("inimigos").filter(func(x): return x.get("tipo") == "esqueleto")
	_checar(grupo.size() == 4, "grupo da torre", grupo.size())
	if grupo.size() != 4:
		return
	var chefe = grupo[0]
	_checar(chefe.e_chefe and chefe.escala > 1.9 * grupo[1].escala, "escala do chefe", chefe.escala)
	var jogador = area.heroi
	await _testar_abissal(chefe, jogador, grupo)
	jogador.ficha.hp = 20000
	jogador.global_position = Vector3(74, area.altura(74, 74) + 0.2, 74)
	await _esperar(13.0)
	for inimigo in grupo:
		_checar(inimigo.sequencia > 0, inimigo.nome + " atacou", inimigo.sequencia)
	_checar(chefe.sequencia >= 4, "garras, abalo e salto", chefe.sequencia)
	_checar(jogador.vida_atual() < 20000, "dano do encontro", jogador.vida_atual())
	for inimigo in grupo:
		inimigo.receber_dano(5000, jogador, 2)
		_checar(not inimigo.vivo(), "derrota", inimigo.nome)
	await _esperar(0.8)
	var cristais := area.get_children().filter(func(n): return n.get_script() == preload("res://aventura/cristal_corrupcao.gd"))
	_checar(cristais.size() == 1, "um cristal só do chefe", cristais.size())
	if cristais.size() == 1:
		var cristal = cristais[0]
		_checar(cristal.legenda.is_visible_in_tree() and cristal.legenda.text == tr("Thalion: Ué, mas o que é isso?"), "fala do Thalion", cristal.legenda.text)
		await _foto("cristal")
		await _esperar(2.5)
		_checar(cristal.absorvido and not cristal.visible and not jogador.em_cena, "absorção sem travar", cristal.absorvido)
		_checar(cristal.legenda.is_visible_in_tree() and cristal.legenda.text == tr("Você absorveu a Corrupção Pura."), "aviso da absorção", cristal.legenda.text)
		await _esperar(2.4)
		_checar(not is_instance_valid(cristal), "cristal removido", area.name)

func _testar_abissal(chefe, h, grupo: Array) -> void:
	for inimigo in grupo:
		inimigo.set_physics_process(false)
	h.ficha.hp = 20000
	chefe.rotation.y = PI
	h.global_position = chefe.global_position + Vector3.FORWARD * 1.65
	h.rumo = 0
	h.estado = "aparando"
	h.t_estado = 0.12
	chefe.golpe = "garra"
	chefe._impacto(h, h.global_position - chefe.global_position)
	_checar(h._inimigo_para_estocada() == chefe, "parry abre contra-ataque", chefe.estado)
	h._estocada(chefe)
	await _esperar(1.5)
	_checar(h.estado == "livre" and chefe.vida < chefe.vida_max, "estocada termina", h.estado)
	h.global_position = chefe.global_position + Vector3.FORWARD * 8
	await _esperar(0.55)
	var antes: float = h.vida_atual()
	chefe.recarga = 0
	chefe._mudar("caça")
	chefe.set_physics_process(true)
	await _esperar(2.1)
	_checar(chefe.recarga > 0 and h.vida_atual() < antes, "magia à distância", h.vida_atual())
	chefe.recarga = 0
	chefe.espera = 0
	await _esperar(1.23)
	_checar(chefe.estado == "espadas" and chefe.magia.selos.all(func(s): return s.visible), "Abissal abre três círculos", chefe.estado)
	await _esperar(0.28)
	chefe.set_physics_process(false)
	_checar(chefe.magia.lancadas == 1, "primeiro disparo", chefe.magia.lancadas)
	h.estado = "aparando"
	h.t_estado = 0.12
	h.rumo = 0
	chefe._physics_process(0.6)
	_checar(chefe.estado == "tonto" and chefe.magia.lancadas == 0, "aparo interrompe a sequência", chefe.estado)
	await _esperar(1.0)
	h.global_position = chefe.global_position + Vector3.FORWARD * 2
	antes = h.vida_atual()
	chefe.vida = chefe.vida_max / 2
	chefe._mudar("caça")
	chefe.set_physics_process(true)
	await _esperar(1.3)
	_checar(chefe.gritou and chefe.reforcos.size() == 2, "dois reforços", chefe.reforcos.size())
	_checar(h.vida_atual() == antes and h.global_position.distance_to(chefe.global_position) > 4, "grito afasta sem dano", h.vida_atual())
	chefe._renascer()
	await _esperar(0.15)
	_checar(chefe.reforcos.is_empty(), "reinício limpa reforços", chefe.reforcos.size())
	for inimigo in grupo:
		inimigo.set_physics_process(true)
