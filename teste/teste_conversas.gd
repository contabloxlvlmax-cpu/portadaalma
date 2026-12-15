extends Node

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
	for nome in sala.moradores:
		assert(falas.FALAS.has(nome))
		sala.heroi.global_position = sala.moradores[nome].global_position + Vector3.FORWARD * 0.7
		sala._interacoes()
		assert(sala.hud._acao_inter.get_bound_arguments() == [nome])
		sala.hud._acao_inter.call()
		await get_tree().create_timer(0.3).timeout
		assert(sala.hud.dialogo.ativo)
		while sala.hud.dialogo.ativo:
			sala.hud.dialogo._avancar()
			await get_tree().create_timer(0.2).timeout
		print("TESTE conversa com ", nome)
	print("TESTE OK. Falas de saudade em 100 conversas: ", saudades)
	get_tree().quit()
