extends SceneTree
# Menu: a aba Missões rola arrastando o dedo (e o botão embaixo do dedo não dispara); a tela de Som muda os volumes.
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var f := 0
var fase := 0
var t_fase := 0
var apertou := false
var _p0 := Vector2.ZERO
var res := {}
func _initialize() -> void:
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.marcos["viu_arinar"] = true
	e.receber_kit()
	e.missao = 1
	e.salvar()
	change_scene_to_file("res://aventura/arinar.tscn")
func _toque(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	Input.parse_input_event(ev)
func _arrasta(pos: Vector2, rel: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	ev.relative = rel
	Input.parse_input_event(ev)
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("hud" in c) or c.hud == null or c.hud.cortina.color.a > 0.05:
		return f > 6000
	var hud = c.hud
	t_fase += 1
	match fase:
		0:
			hud.abrir_menu("opcoes")
			fase = 1; t_fase = 0
		1:
			if t_fase == 10:
				# um botão qualquer da aba (o primeiro) vira "armadilha": se disparar, o arrasto falhou
				var b: Button = null
				for x in hud.conteudo.find_children("*", "Button", true, false):
					b = x
					break
				if b:
					b.pressed.connect(func(): apertou = true)
					var p0: Vector2 = b.get_global_rect().get_center()
					res["alto_conteudo"] = hud.conteudo.size.y
					res["alto_vista"] = hud.rolagem_menu.size.y
					_p0 = p0
					_toque(p0, true)
			# um passo de arrasto por quadro, como um dedo de verdade
			if t_fase > 10 and t_fase <= 18:
				var k := t_fase - 10
				_arrasta(_p0 - Vector2(0, 12 * k), Vector2(0, -12))
			if t_fase == 19:
				_toque(_p0 - Vector2(0, 96), false)
			if t_fase == 22:
				res["rolou"] = hud.rolagem_menu.scroll_vertical
				res["botao_disparou"] = apertou
				hud.aba_atual = "som"
				hud._mostrar_aba()
				fase = 2; t_fase = 0
		2:
			if t_fase == 5:
				var barra: HSlider = hud.conteudo.find_child("volume_musica", true, false)
				barra.value = 30
				res["bus_musica_db"] = snappedf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Musica")), 0.1)
				var conf := ConfigFile.new()
				conf.load("user://config.cfg")
				res["salvo"] = conf.get_value("som", "musica", -1)
				res["musica_da_vila_no_canal"] = c.musicas["vila"].bus
				res["som_de_golpe_no_canal"] = "Efeitos" if AudioServer.get_bus_index("Efeitos") >= 0 else "?"
				root.get_node("Efeitos").mudar_volume("musica", 80)
				for k in res:
					printerr("MENU ", k, ": ", res[k])
				var ok: bool = res["rolou"] > 20 and not res["botao_disparou"] and res["salvo"] == 30 and res["bus_musica_db"] < -9.0 and res["musica_da_vila_no_canal"] == "Musica"
				printerr("TESTE MENU SOM ", "OK" if ok else "FALHOU")
				return true
	return false
