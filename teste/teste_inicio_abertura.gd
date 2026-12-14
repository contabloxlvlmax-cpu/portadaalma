extends SceneTree
# (14/12) A tela inicial tem só "Jogar"; save novo -> abertura (com "Pular" no canto) -> jogo.
const SAVE := preload("res://aventura/save.gd")
var f := 0
var fase := 0
func _initialize() -> void:
	SAVE.apagar_tudo()
	change_scene_to_file("res://aventura/inicio.tscn")
func _botoes(n: Node, l: Array) -> Array:
	if n is Button:
		l.append(n)
	for c in n.get_children():
		_botoes(c, l)
	return l
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null:
		return f > 3000
	if fase == 0 and f > 90:
		root.get_texture().get_image().save_png("/tmp/menu_inicio.png")
		var textos := []
		for b in _botoes(c, []):
			if b.visible:
				textos.append(b.text)
		printerr("TESTE botões na tela inicial: ", textos)
		var ok := textos.has("Jogar") and not textos.has("Ver a abertura")
		printerr("TESTE só 'Jogar' (sem 'Ver a abertura'): ", "ok" if ok else "FALHOU")
		for b in _botoes(c, []):
			if b.text == "Jogar":
				b.pressed.emit()
		fase = 1
		f = 0
	elif fase == 1 and c.scene_file_path.ends_with("abertura.tscn") and f > 200:
		root.get_texture().get_image().save_png("/tmp/abertura_pular.png")
		var p = c.get("pular")
		printerr("TESTE save novo foi para a abertura: ok  | botão Pular: ", "ok" if p != null and p.visible else "FALHOU")
		c._terminar()
		fase = 2
		f = 0
	elif fase == 1 and f > 2500:
		printerr("TESTE save novo foi para a abertura: FALHOU (", c.scene_file_path, ")")
		return true
	elif fase == 2 and f > 120:
		printerr("TESTE depois de pular vai para: ", c.scene_file_path, " ", "ok" if c.scene_file_path.ends_with("guilda.tscn") else "FALHOU")
		SAVE.apagar_tudo()
		return true
	return false
