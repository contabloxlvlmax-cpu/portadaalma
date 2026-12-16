extends SceneTree

func _initialize() -> void:
	call_deferred("_testar")

func _testar() -> void:
	for nome in ["arinar", "estrada_leste"]:
		var mapa = load("res://aventura/" + nome + ".gd").new()
		var erro: String = mapa._ler_mapa()
		if erro != "":
			printerr("FALHOU ", erro)
			quit(1)
			return
		print("OK ", nome, " blocos ", mapa._blocos_mapa.size(), " colisão ", mapa._colisao_mapa.size())
		mapa.AREA = "sem_arquivos"
		assert(mapa._ler_mapa() != "")
		mapa.free()
	quit()
