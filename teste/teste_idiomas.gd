extends SceneTree

func _initialize() -> void:
	_testar.call_deferred()

func _testar() -> void:
	var tela = load("res://aventura/inicio.tscn").instantiate()
	root.add_child(tela)
	await process_frame
	var estado = load("res://aventura/estado.gd").new()
	estado.carregar()
	var alvo = estado.objetivo()
	var idioma = root.get_node("Idiomas")
	var anterior = idioma.atual
	var catalogo = JSON.parse_string(FileAccess.get_file_as_string("res://data/idiomas.json"))
	var item := {"n": "Espada do Corvo", "s": "w", "u": 2}
	var itens = load("res://scripts/itens.gd")
	var indice := 0
	for par in [["en","Play"],["es","Jugar"],["pt_BR","Jogar"]]:
		tela.engrenagem.pressed.emit()
		assert(tela.idiomas.visible)
		tela._trocar_idioma(par[0])
		assert(not tela.idiomas.visible)
		assert(tela.tr("Jogar") == par[1])
		assert(estado.objetivo() == alvo)
		for original in catalogo:
			var esperado: String = original if indice == 2 else catalogo[original][indice]
			assert(not esperado.is_empty() and tela.tr(original) == esperado, original)
		assert(itens.nome(item) == tela.tr("Espada do Corvo") + " +2")
		assert(item.n == "Espada do Corvo")
		indice += 1
		print(par[0]," ",tela.tr("Jogar")," ",estado._preparativos({}).obj)
	tela._trocar_idioma(anterior)
	print("TESTE OK")
	quit()
