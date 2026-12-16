extends SceneTree
# (14/12) A tela inicial tem só "Jogar"; save novo -> abertura (com "Pular" no canto) -> jogo.
const SAVE := preload("res://aventura/save.gd")
var f := 0
var fase := 0
var voo := OS.get_environment("TESTAR_VOO") != ""
var viu_casas := false
var viu_cesto := false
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
	# (15/12) capa nova: espera a vila, toca na tela e espera o mergulho até o menu
	if fase == 0 and c.get("fase") == "preparando" and OS.get_environment("TOQUE_CEDO") != "":
		var toque := InputEventScreenTouch.new()
		toque.pressed = true
		toque.position = Vector2(320,180)
		root.push_input(toque)
		printerr("TESTE toque durante a carga ", "ok" if c.fase == "menu" and c.bloco_menu.visible else "FALHOU")
		if c.fase != "menu":
			quit(1)
		fase = -1
		f = 0
		return false
	if fase == 0 and c.get("fase") == "capa" and f > 60:
		if DisplayServer.get_name() != "headless":
			root.get_texture().get_image().save_png("/tmp/menu_capa.png")
		c.tocar()
		fase = -1
		f = 0
		return false
	if fase == -1 and c.get("fase") == "menu" and f > 20:
		fase = 0
		f = 91
	if fase == 0 and f > 90 and c.get("fase") == "menu":
		if DisplayServer.get_name() != "headless":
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
	elif fase == 1 and voo and c.scene_file_path.ends_with("abertura.tscn"):
		if c.vila and not viu_casas:
			var v = c.vila
			var blocos := v.find_children("ChaoDoVoo_*", "MeshInstance3D", true, false) as Array
			var guilda = v.find_child("*__guilda", true, false)
			viu_casas = blocos.size() == 12 and guilda != null and guilda.visible and guilda.visibility_range_end == 0
			viu_casas = viu_casas and v.find_children("*","CollisionShape3D",true,false).is_empty() and not v.sol.shadow_enabled
			viu_casas = viu_casas and v.brisa == null and v.n_grama == 0 and c.cam.is_position_in_frustum(c.porta)
			printerr("TESTE voo sobre as casas ", "ok" if viu_casas else "FALHOU", " blocos ", blocos.size(), " nós ", v.find_children("*","Node",true,false).size())
			if not viu_casas:
				quit(1)
		if c.t >= 103.0 and not viu_cesto:
			viu_cesto = c.cam.is_position_in_frustum(c.cesto.global_position) and c.cam.global_position.distance_to(c.cesto.global_position) < 4.0
			printerr("TESTE chegada ao cesto ", "ok" if viu_cesto else "FALHOU")
			if not viu_cesto:
				quit(1)
	elif fase == 1 and voo and c.scene_file_path.ends_with("guilda.tscn"):
		printerr("TESTE fim do voo na Guilda ", "ok" if viu_casas and viu_cesto else "FALHOU")
		quit(0 if viu_casas and viu_cesto else 1)
	elif fase == 1 and c.scene_file_path.ends_with("abertura.tscn") and f > 200:
		if DisplayServer.get_name() != "headless":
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
