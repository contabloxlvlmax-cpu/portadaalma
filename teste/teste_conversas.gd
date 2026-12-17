extends Node

class FichaDeTeste extends "res://aventura/estado.gd":
	func salvar() -> void:
		pass


func _tecla(codigo: int, repetida := false) -> void:
	var evento := InputEventKey.new()
	evento.physical_keycode = codigo
	evento.pressed = true
	evento.echo = repetida
	get_viewport().push_input(evento)


func _ready() -> void:
	var falas := preload("res://aventura/conversas.gd").new()
	falas.sorteio.seed = 42
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moradores.json"))
	for pessoa in dados.moradores:
		assert(falas.FALAS.has(pessoa.nome))
	for nome in falas.FALAS:
		var frases: Array = falas.FALAS[nome]
		assert(frases.size() == 3 and frases[0] != frases[1] and frases[1] != frases[2])
		if nome != "Mestre Edgar":
			assert(falas.fala(nome, 8) == frases[0])
			assert(falas.fala(nome, 14) == frases[1])
			assert(falas.fala(nome, 2) == frases[2])
	var saudades := 0
	var anterior := false
	for i in 100:
		var saudade := falas.fala("Mestre Edgar", 15) in falas.SAUDADE
		assert(not (anterior and saudade))
		saudades += int(saudade)
		anterior = saudade
	assert(saudades > 0)
	var estado := preload("res://aventura/estado.gd").new()
	estado.carregar()
	estado.marcos["acordou"] = true
	estado.salvar()
	Engine.set_meta("hora_entrada_guilda", 21.0)
	var sala = load("res://aventura/guilda.tscn").instantiate()
	add_child(sala)
	await get_tree().create_timer(2.0).timeout
	assert(sala._hora_local() > 21 and sala.moradores.size() == 5)
	var teclado = sala.hud.teclado
	teclado.pc = true
	assert(teclado.ACOES.has(["interagir", "Interagir", "aperta"]))
	var mapa_anterior = teclado.mapa.duplicate(true)
	var modo_anterior = teclado.modo
	teclado.mapa = teclado.PADRAO.duplicate(true)
	for nome in sala.moradores:
		assert(falas.FALAS.has(nome))
		sala.heroi.global_position = sala.moradores[nome].global_position + Vector3.FORWARD * 0.7
		sala._interacoes()
		assert(sala.hud._acao_inter.get_bound_arguments() == [nome])
		assert(sala.hud._botao_inter.text.begins_with("[E]"))
		_tecla(KEY_E, true)
		assert(sala.hud._botao_inter.visible)
		_tecla(KEY_E)
		await get_tree().create_timer(0.3).timeout
		assert(sala.hud.dialogo.ativo)
		while sala.hud.dialogo.ativo:
			_tecla(KEY_E)
			await get_tree().create_timer(0.2).timeout
		print("TESTE conversa com ", nome)
	# Usa o passo guardado de coleta apenas nesta sessão de teste.
	sala.set_process(false)
	var motor = sala.missoes
	var dados_missoes = JSON.parse_string(FileAccess.get_file_as_string("res://data/missoes.json"))
	var ficha := FichaDeTeste.new()
	motor.estado = ficha
	ficha.missoes = dados_missoes.missoes_guardadas
	ficha.missao = 2
	ficha.falou_missao = true
	ficha.missao_estado = 0
	ficha.missao_prog = 0
	ficha.marcos.erase("col_" + str(ficha.missao_atual().id))
	motor.altura = func(_x, _z): return 0.0
	motor._atualizar_cristais(0.0)
	assert(motor._cristais.size() >= 2)
	for indice in 2:
		sala.heroi.global_position = motor._cristais[0][1].global_position
		motor._process(0.0)
		if indice == 1:
			sala.hud.esconder_interacao()
			teclado.mapear("interagir")
			_tecla(KEY_F)
			assert(teclado.capturando == "")
			motor._process(0.0)
			assert(sala.hud._botao_inter.text.begins_with("[F]"))
			_tecla(KEY_E)
			assert(ficha.missao_prog == 1)
		_tecla(KEY_E if indice == 0 else KEY_F)
		assert(ficha.missao_prog == indice + 1)
	teclado.mapa = mapa_anterior
	teclado.modo = modo_anterior
	teclado.salvar_opcoes()
	print("TESTE coleta com E e F ok")
	print("TESTE OK. Falas de saudade em 100 conversas: ", saudades)
	get_tree().quit()
