extends SceneTree
# Missão dos javalis: chegar perto do primeiro javali congela o jogo e mostra o tutorial dos botões (só uma vez).
const SAVE := preload("res://aventura/save.gd")
const ESTADO := preload("res://aventura/estado.gd")
var f := 0
var fase := 0
func _initialize() -> void:
	SAVE.apagar_tudo()
	var e := ESTADO.new()
	e.carregar()
	e.marcos["acordou"] = true
	e.marcos["viu_arinar"] = true
	e.receber_kit()
	e.missao = 1
	e.falou_missao = true
	e.salvar()
	change_scene_to_file("res://aventura/arinar.tscn")
func _process(_d: float) -> bool:
	f += 1
	var c := current_scene
	if c == null or not ("javalis" in c) or c.javalis.is_empty() or c.hud == null:
		return f > 5000
	if fase == 0 and f > 40:
		var j: Node3D = c.javalis[0]
		c.heroi.global_position = j.global_position + Vector3(12, 1.0, 0)
		fase = 1
		set_meta("f1", f)
	elif fase == 1 and f - int(get_meta("f1")) > 30:
		var pausado := paused
		root.get_viewport().get_texture().get_image().save_jpg("/tmp/tutorial.jpg", 0.88)
		printerr("TUTORIAL jogo congelado: ", pausado, " | marco: ", c.estado.marcos.get("tutorial_luta", false))
		var ok_btn: Button = null
		for n in c.hud.find_children("*", "Button", true, false):
			if (n as Button).text == "Entendi!":
				ok_btn = n
		if ok_btn:
			ok_btn.pressed.emit()
		set_meta("ok", pausado and ok_btn != null)
		fase = 2
		set_meta("f2", f)
	elif fase == 2 and f - int(get_meta("f2")) > 20:
		printerr("TUTORIAL depois do Entendi: congelado = ", paused)
		printerr("TESTE TUTORIAL ", "OK" if bool(get_meta("ok")) and not paused else "FALHOU")
		return true
	return false
