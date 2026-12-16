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
	for par in [["en","Play"],["es","Jugar"],["pt_BR","Jogar"]]:
		tela.engrenagem.pressed.emit()
		assert(tela.idiomas.visible)
		tela._trocar_idioma(par[0])
		assert(not tela.idiomas.visible)
		assert(tela.tr("Jogar") == par[1])
		assert(estado.objetivo() == alvo)
		print(par[0]," ",tela.tr("Jogar")," ",estado._preparativos({}).obj)
	tela._trocar_idioma(anterior)
	print("TESTE OK")
	quit()
