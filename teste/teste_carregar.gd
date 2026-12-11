extends SceneTree
# Abre a tela inicial, aperta Jogar e confere a tela de carregamento e a chegada no jogo.
var f := 0
var t0 := 0
var apertou := false
var fotos := 0

func _initialize() -> void:
	change_scene_to_file("res://aventura/inicio.tscn")

func _achar(n: Node, txt: String) -> Button:
	if n is Button and (n as Button).text.strip_edges() == txt:
		return n
	for c in n.get_children():
		var b := _achar(c, txt)
		if b: return b
	return null

func _foto(nome: String) -> void:
	root.get_viewport().get_texture().get_image().save_jpg("/tmp/carga_%s.jpg" % nome, 0.85)

func _process(_d: float) -> bool:
	f += 1
	var cena := current_scene
	if not apertou and f > 20 and cena and cena.name != "":
		var b := _achar(cena, "Jogar")
		if b:
			b.pressed.emit()
			apertou = true
			t0 = Time.get_ticks_msec()
			printerr("CARGA apertou Jogar em ", cena.name)
		return false
	if apertou:
		if cena and cena.scene_file_path.ends_with("inicio.tscn"):
			if fotos < 2 and (Time.get_ticks_msec() - t0) > 300 * (fotos + 1):
				_foto("tela%d" % fotos); fotos += 1
		elif cena:
			printerr("CARGA chegou em ", cena.scene_file_path, " depois de ", Time.get_ticks_msec() - t0, " ms")
			printerr("TESTE CARREGAR OK" if fotos > 0 else "TESTE CARREGAR SEM FOTO")
			return true
	if f > 3000:
		printerr("TESTE CARREGAR FALHOU (tempo)")
		return true
	return false
